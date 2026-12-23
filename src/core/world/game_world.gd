class_name GameWorld
extends RefCounted
## Bölgenin bütün kuralları: savaş, yerdeki nesneler, envanterler, ölüm ve yeniden doğuş.
## step() bir 60 Hz adımdır. Sunucu bunu çalıştırır; tek başına oyun da aynı sunucudur (TECH.md).

const Type := CombatEvent.Type
const Press := CombatInput.Press
const PLAYER_KIND := "player"
## Oyuncunun ileti olarak gelen istekleri. Parametreler: bag_index, amount, target (NetMessages.Action).
enum Op {
	WEAR, DROP, USE,
	## target: çıkarılan yuva; target: yeni kare (x + y * en); target: onarılanın yeri (item_at).
	TAKE_OFF, MOVE, PATCH,
	## target: iş yeri; -; tarif; -; onarılanın yeri; -.
	OPEN, CLOSE, CRAFT, UPGRADE, REPAIR, STARTER,
	## amount: adet; target: eşya türü, amount: adet.
	SELL, BUY,
	## amount: bedel, target: adet; target: ilan, amount: görülen bedel; target: ilan; target: teslimat sırası.
	LIST, PURCHASE, WITHDRAW, COLLECT,
	## target: sigortalananın yeri; amount: fona konan para.
	INSURE, FUND,
	## Açık sandığa: çantadan, amount: adet; target: sandıktaki sıra, amount: görülen eşya türü.
	STORE, FETCH,
	## Açık kampta: ateşe odun at; topla.
	FUEL, PACK,
	## target: oyuncu, yakındakini alana davet et ya da daveti geri al; konuğu çıkar; target: alanın sahibi, 0 kendisi; -.
	INVITE, EXPEL, ENTER, LEAVE,
	## target: oyuncu; -; -; amount: para; target: teklifin görülen sürümü; -; -.
	TRADE_ASK, TRADE_OFFER, TRADE_TAKE_BACK, TRADE_MONEY, TRADE_LOCK, TRADE_CONFIRM, TRADE_CANCEL,
}

## item_at yerleri: çantadaki sıra ya da bu sayı + kuşanma yuvası.
const WORN_PLACE := 200
const ANY_ITEM := 0
## Op.OPEN hedefi: iş yeri sırası ya da bu sayı + kamp numarası.
const TENT_PLACE := 1000

var combat: CombatWorld
var objects: WorldObjects
var creatures: Creatures
var layout: RegionLayout
var risk: RiskZones
var nodes: ResourceNodes
var economy: Economy
var climate: Climate
var camps: Campsites
var maps: Cartography
var domains: Domains
var players: Dictionary[int, WorldPlayer] = {}
## Hesabı olan ama şu an bağlı olmayan oyuncular (B1 Dünya modeli).
var away: Dictionary[String, WorldPlayer] = {}
var random := RandomNumberGenerator.new()
var reach := 0.0
var max_load := 0.0

var _balance: Node
var _scene := Interaction.Scene.new()
var _starter: Array[ItemDef] = []
var _bag_grid := Vector2i.ZERO
var _capacity := 1.0
var _damaged_below := 0.0
var _respawn_ticks := 0
var _fatigue_ticks := 0
var _rest_wounds := 0.0
var _rest_fatigue := 0.0
var _job_ticks: Dictionary[Interaction.Kind, int] = {}
var _help_heavy_ticks := 0
var _invite_range := 0.0
var _station_reach := 0.0
## Adımlar arasında, iletiyle olan şeyler.
var _queued: Array[CombatEvent] = []

const REST_RANGE := 7.0
const GATE: Array[String] = ["gate"]
const DOOR: Array[String] = ["door"]


## zone: tek bölgeli haritanın B17 risk bölgesi; dilimli dünya kendi bölgelerini kullanır.
func _init(balance: Node, region: RegionLayout, zone: String, random_seed: int) -> void:
	_balance = balance
	layout = region
	random.seed = random_seed
	combat = CombatWorld.new(CombatRules.load_from(balance), region.arena)
	risk = RiskZones.new(balance, region.slices_or(zone))
	combat.risk = risk
	objects = WorldObjects.new(balance, random)
	creatures = Creatures.new(balance, region, combat, objects, random)
	nodes = ResourceNodes.new(balance, region, risk, random)
	economy = Economy.new(balance, region)
	climate = Climate.new(balance)
	camps = Campsites.new(balance)
	maps = Cartography.new(balance, region, risk)
	domains = Domains.new(balance, region)
	_invite_range = balance.num("trade.range")
	_station_reach = balance.num("stations.reach")
	_scene.fighters = combat.fighters
	_scene.defs = combat.defs
	_scene.objects = objects.all
	_scene.veins = nodes.active
	_scene.tents = camps.all
	_scene.layout = region
	_scene.reach = balance.num("world_objects.reach")
	reach = balance.num("world_objects.reach")
	max_load = balance.num("bag.max_load")
	_capacity = balance.num("bag.capacity_kg")
	_damaged_below = balance.num("condition.damaged_below")
	_starter = FighterDef.starter_gear(balance, PLAYER_KIND)
	var grid: Array = balance.list("bag.grid")
	_bag_grid = Vector2i(grid[0], grid[1])
	var ticks := func(path: String) -> int: return CombatRules.to_ticks(balance.num(path))
	_respawn_ticks = ticks.call("downed.respawn_s")
	_fatigue_ticks = ticks.call("fatigue.duration_s")
	_rest_wounds = balance.num("wounds.rest_factor") - 1.0
	_rest_fatigue = balance.num("fatigue.rest_factor") - 1.0
	_job_ticks = {
		Interaction.Kind.SELF_HELP: ticks.call("downed.self_help_s"),
		Interaction.Kind.HELP: ticks.call("downed.help_light_s"),
		Interaction.Kind.FINISH: ticks.call("downed.finish_s"),
		Interaction.Kind.GIVE_UP: ticks.call("downed.give_up_s"),
		Interaction.Kind.FORCE: ticks.call("camp.force_s"),
		Interaction.Kind.SURVEY: ticks.call("exploration.research_s"),
		Interaction.Kind.RITUAL: ticks.call("domain.ritual_s"),
	}
	_help_heavy_ticks = ticks.call("downed.help_heavy_s")


## account: kalıcı kimlik. Daha önce oynamışsa kaldığı yerden döner.
func add_player(id: int, account: String = "") -> FighterState:
	var player: WorldPlayer = away.get(account)
	away.erase(account)
	if player == null:
		player = WorldPlayer.new()
		player.account = account
		player.inventory = new_inventory()
		player.chart = maps.new_chart()
		player.vault = new_chest("domain.vault")
		player.inventory.fill_with(_starter)
	players[id] = player
	camps.link(player.account, id)
	if player.is_dead_away:
		player.inventory.fill_with(_starter)
	var spawn := _free_spawn(player.bound)
	var s := combat.add_fighter(id, _def_of(player), spawn.origin, spawn.basis.get_euler().y)
	if player.is_dead_away:
		_tire(id)
	elif player.left_as:
		s.position = layout.arena.push_out(player.left_as.position, BodyZones.RADIUS, BodyZones.HEIGHT)
		s.position.y = layout.arena.ground_height(s.position + Vector3.UP * 0.5)
		for field: StringName in [&"yaw", &"health", &"stamina", &"wounds", &"fatigue_ticks", &"chill"]:
			s.set(field, player.left_as.get(field))
	player.is_dead_away = false
	player.left_as = null
	if player.income_away > 0:
		player.tell(WorldPlayer.Note.SALE, null, player.income_away)
		player.income_away = 0
	sync_gear(id)
	return s


## Ayrılan oyuncu. Yerdeyken ayrılmak ölümden kaçırmaz (B9 Bağlantı kopması). Hesabı varsa dünyada kaydı kalır.
func remove_player(id: int) -> void:
	var player := players[id]
	if combat.fighters[id].is_down() and player.respawn_ticks == 0:
		_queued.append(combat.kill(id, -1))
		_die(id)
	economy.leave(self, id)
	domains.leave(id, self)
	for other: WorldPlayer in players.values():
		other.guests.erase(id)
	player.guests.clear()
	if player.drink:
		Potions.stop(player, combat.fighters[id])
	remember_fighter(id)
	player.respawn_ticks = 0
	player.open_station = -1
	player.open_tent = 0
	camps.link(player.account, 0)
	player.held_buttons = 0
	player.messages.clear()
	players.erase(id)
	combat.remove_fighter(id)
	if player.account:
		away[player.account] = player


## Oyuncunun dönünce süreceği durumu kaydına yazar.
func remember_fighter(id: int) -> void:
	players[id].is_dead_away = combat.fighters[id].is_down()
	players[id].left_as = null if players[id].is_dead_away else combat.fighters[id].copy()
	if players[id].room >= 0:
		# Inner Domain'den çıkan girdiği yere döner (10.36).
		players[id].left_as.position = players[id].outside
		players[id].left_as.yaw = players[id].outside_yaw


func find_account(account: String) -> WorldPlayer:
	for player: WorldPlayer in players.values():
		if player.account == account:
			return player
	return away.get(account)


func step(inputs: Dictionary[int, CombatInput], seen_ticks: Dictionary[int, float] = {}) -> Array[CombatEvent]:
	var people := _people()
	var all_inputs := inputs.duplicate()
	creatures.think(all_inputs, people)
	var events := _queued.duplicate()
	_queued.clear()
	events.append_array(combat.step(all_inputs, seen_ticks))
	var disturbed: Dictionary[int, bool] = {}
	for event: CombatEvent in events:
		if event.type == Type.HIT or event.type == Type.BLOCKED:
			disturbed[event.target] = true
	_wear_down(events)
	for id: int in players:
		var input: CombatInput = inputs.get(id)
		_interact(id, input.buttons if input else 0, disturbed.has(id), events)
		_rest(id)
		_feel_weather(id)
		Potions.apply_effects(players[id], combat.fighters[id], combat.defs[id], combat.rules, _balance)
	for event: CombatEvent in events.duplicate():
		if event.type == Type.DIED and players.has(event.target):
			_die(event.target)
	creatures.after_step(events, people)
	_respawn_dead(events)
	nodes.step(combat.tick, people)
	economy.step(self)
	climate.advance()
	if combat.tick % Cartography.EVERY_TICKS == 0:
		for id: int in players:
			if not combat.fighters[id].is_down():
				maps.walk(players[id], combat.fighters[id].position)
	camps.step(combat.fighters)
	objects.clean(combat.tick, people)
	return events


## Oyuncunun isteği. item_id, istemcinin bag_index'te gördüğü eşyadır; tutmuyorsa istek eskimiştir.
func act(id: int, op: Op, bag_index: int = 0, item_id: int = ANY_ITEM, amount: int = 0, target: int = 0) -> bool:
	var player: WorldPlayer = players.get(id)
	if player == null or combat.fighters[id].is_down():
		return false
	var item := player.inventory.in_bag(bag_index)
	if item_id != ANY_ITEM and (item == null or item.def.id != item_id):
		return false
	# Takas sürerken yalnızca takasa dokunulur; teklif başka yoldan değişmesin.
	if op < Op.TRADE_ASK and op != Op.CLOSE and economy.trade_of(id):
		return false
	match op:
		Op.WEAR, Op.TAKE_OFF:
			# 9.13: bütün envanter savaşta serbest değildir.
			if combat.fighters[id].in_combat():
				return false
			if not (player.inventory.wear(bag_index) if op == Op.WEAR else player.inventory.take_off(target)):
				player.tell(WorldPlayer.Note.NO_ROOM)
				return false
			sync_gear(id)
			return true
		Op.MOVE:
			player.is_changed = true
			return player.inventory.move(bag_index, Vector2i(target % _bag_grid.x, target / _bag_grid.x))
		Op.DROP:
			return item != null and _drop(id, bag_index, amount)
		Op.USE:
			return item != null and _use(id, bag_index)
		Op.PATCH:
			return item != null and _patch(id, bag_index, target)
		Op.INVITE:
			return _invite(id, target)
		Op.EXPEL:
			return _expel(id, target)
		Op.ENTER:
			return layout.station_near(combat.fighters[id].position, _station_reach, GATE) >= 0 \
					and _enter_domain(id, target if target != 0 else id)
		Op.LEAVE:
			if player.room < 0 or layout.station_near(combat.fighters[id].position, _station_reach, DOOR) < 0:
				return false
			domains.leave(id, self)
			player.tell(WorldPlayer.Note.DOMAIN_LEFT)
			return true
	return economy.act(self, id, op, bag_index, amount, target)


## place: çantadaki sıra ya da WORN_PLACE + yuva.
func item_at(id: int, place: int) -> Item:
	var inventory := players[id].inventory
	if place < WORN_PLACE:
		return inventory.in_bag(place)
	return inventory.worn[place - WORN_PLACE] if place - WORN_PLACE < Inventory.SLOTS else null


## Eşyayı çantaya koyar; yer ya da güç yetmiyorsa oyuncuya bildirir ve false döner.
func give(id: int, item: Item, may_wear: bool = false) -> bool:
	var player := players[id]
	if load_of(player.inventory) + item.kg() / _capacity > max_load:
		player.tell(WorldPlayer.Note.TOO_HEAVY, item.def)
		return false
	if not player.inventory.take(item, may_wear):
		player.tell(WorldPlayer.Note.NO_ROOM, item.def)
		return false
	sync_gear(id)
	return true


## Boş ya da kırılmış başlangıç parçalarını ücretsiz yeniler; kaç parça verdiğini döndürür (B9: sınırsız temin).
func give_starter(id: int) -> int:
	var worn := players[id].inventory.worn
	for slot in worn.size():
		if worn[slot] and worn[slot].is_starter and worn[slot].durability <= 0.0:
			worn[slot] = null
	var given := players[id].inventory.fill_with(_starter)
	sync_gear(id)
	return given


## path: denge dosyasındaki [en, boy].
func new_chest(path: String) -> Inventory:
	var grid: Array = _balance.list(path)
	return Inventory.new(Vector2i(grid[0], grid[1]))


func new_inventory() -> Inventory:
	return Inventory.new(_bag_grid)


## Taşınanın kapasiteye oranı (9.17).
func load_of(inventory: Inventory) -> float:
	return inventory.kg() / _capacity


func is_heavily_wounded(s: FighterState) -> bool:
	return s.worst_wound() >= combat.rules.heavy_wound


## Tuşa basılı tutulan işleri ilerletir, ganimeti ve ruh bağını tek basışta yapar.
func _interact(id: int, buttons: int, is_disturbed: bool, events: Array[CombatEvent]) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var pressed := buttons & ~player.held_buttons
	player.held_buttons = buttons
	if player.drink:
		var drunk := Potions.advance(player, s, is_disturbed, combat.tick, _balance)
		if drunk:
			sync_gear(id)
			var event := CombatEvent.create(Type.DRANK, id, s.position)
			event.item = drunk.def.id
			events.append(event)
		return
	var job := Interaction.new()
	if buttons & Press.FINISH:
		job = Interaction.for_finish(s, combat.fighters, combat.defs, reach)
	elif buttons & Press.RITUAL:
		job = Interaction.for_ritual(s, layout)
	elif buttons & Press.INTERACT:
		_scene.stages = player.chart.stages
		job = Interaction.for_interact(s, _scene)
	if job.kind == Interaction.Kind.LOOT or job.kind == Interaction.Kind.BIND:
		if pressed & Press.INTERACT:
			if job.kind == Interaction.Kind.LOOT:
				_loot(id, objects.all[job.target], events)
			else:
				player.bound = job.target
				player.is_changed = true
				events.append(CombatEvent.create(Type.BOUND, id, s.position))
		job = Interaction.new()
	elif job.kind == Interaction.Kind.STATION or job.kind == Interaction.Kind.CAMP:
		# İş yeri ve kamp iletiyle açılır (Op.OPEN).
		job = Interaction.new()
	if not _may_continue(id, job, is_disturbed):
		job = Interaction.new()
	if job.kind != player.job.kind or job.target != player.job.target:
		s.channel_tick = 0
	player.job = job
	if job.kind == Interaction.Kind.NONE:
		s.channel_tick = 0
		s.channel_length = 0
		return
	if job.kind == Interaction.Kind.GATHER:
		s.channel_length = nodes.gather_ticks(job.target, _find_tool(id, nodes.tool_for(job.target)) >= 0)
	else:
		s.channel_length = _job_ticks[job.kind]
	if job.kind == Interaction.Kind.HELP:
		var target := combat.fighters[job.target]
		# Yardım eden kanamayı durdurur; süre yetmediği için ölünmesin.
		target.blood_ticks += 1
		if is_heavily_wounded(target):
			s.channel_length = _help_heavy_ticks
	if job.kind == Interaction.Kind.FORCE and camps.alarm(camps.all[job.target], combat.tick):
		players[camps.all[job.target].owner_id].tell(WorldPlayer.Note.CAMP_ALARM)
	s.channel_tick += 1
	if s.channel_tick >= s.channel_length:
		_finish_job(id, job, events)


func _may_continue(id: int, job: Interaction, is_disturbed: bool) -> bool:
	var s := combat.fighters[id]
	match job.kind:
		Interaction.Kind.HELP, Interaction.Kind.FINISH, Interaction.Kind.GATHER, Interaction.Kind.FORCE, \
				Interaction.Kind.RITUAL:
			return not is_disturbed and s.action == FighterState.Action.FREE and s.grounded \
					and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
		Interaction.Kind.SURVEY:
			return not is_disturbed and not s.in_combat() and s.action == FighterState.Action.FREE \
					and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
		Interaction.Kind.SELF_HELP:
			# Ağır yarada müdahale şart: sargı yoksa başkası yardım etmeli (B9 Yardım).
			return not is_heavily_wounded(s) or _find_bandage(id) >= 0
	return true


func _finish_job(id: int, job: Interaction, events: Array[CombatEvent]) -> void:
	var s := combat.fighters[id]
	s.channel_tick = 0
	s.channel_length = 0
	match job.kind:
		Interaction.Kind.HELP:
			events.append(combat.revive(job.target, id))
		Interaction.Kind.SELF_HELP:
			if is_heavily_wounded(s):
				_treat(id, _find_bandage(id))
			events.append(combat.revive(id, id))
		Interaction.Kind.FINISH, Interaction.Kind.GIVE_UP:
			events.append(combat.kill(job.target, id))
		Interaction.Kind.GATHER:
			_gather(id, job.target, events)
		Interaction.Kind.RITUAL:
			_enter_domain(id, id)
		Interaction.Kind.SURVEY:
			_survey(id, job.target)
		Interaction.Kind.FORCE:
			camps.all[job.target].is_forced = true
			players[id].tell(WorldPlayer.Note.CAMP_FORCED)


func _enter_domain(id: int, owner_id: int) -> bool:
	if players[id].room >= 0 or not Domains.may_travel(combat.fighters[id]):
		return false
	if not domains.enter(id, owner_id, self):
		players[id].tell(WorldPlayer.Note.DOMAIN_NONE_FREE)
		return false
	for inside in domains.people_in(players[id].room, players):
		if inside == id or owner_id == id:
			players[inside].tell(WorldPlayer.Note.DOMAIN_ENTERED)
	return true


## Davet karşı karşıya verilir; ikinci kez istenince geri alınır.
func _invite(id: int, other: int) -> bool:
	if other == id or not players.has(other) or layout.rooms.is_empty() \
			or combat.fighters[id].position.distance_to(combat.fighters[other].position) > _invite_range:
		return false
	if players[id].guests.has(other):
		return _expel(id, other)
	players[id].guests[other] = true
	players[id].tell(WorldPlayer.Note.DOMAIN_INVITE_SENT, null, other)
	players[other].tell(WorldPlayer.Note.DOMAIN_INVITED, null, id)
	return true


## Daveti kaldırır; konuk içerideyse girdiği yere döner.
func _expel(id: int, other: int) -> bool:
	if not players[id].guests.erase(other):
		return false
	players[id].tell(WorldPlayer.Note.DOMAIN_INVITE_ENDED, null, other)
	if players[other].room >= 0 and domains.owners[players[other].room] == id:
		domains.leave(other, self)
		players[other].tell(WorldPlayer.Note.DOMAIN_LEFT)
	players[id].is_stall_changed = true
	return true


## Yakındaki parti üyeleri ortak araştırmadan yararlanır (10.21). İlk keşif herkese duyurulur (10.22, 10.23).
func _survey(id: int, place: int) -> void:
	var finders: Array[WorldPlayer] = [players[id]]
	for other: int in players:
		if other != id and combat.fighters[id].party != 0 and combat.fighters[other].party == combat.fighters[id].party \
				and not combat.fighters[other].is_down() and maps.shares(combat.fighters[id].position, combat.fighters[other].position):
			finders.append(players[other])
	if maps.research(place, finders, climate.days):
		for player: WorldPlayer in players.values():
			player.is_chart_changed = true
			player.tell_place(WorldPlayer.Note.FIRST_FOUND, place, 0)


## Damardan bir birim; yer yoksa damar eksilmez (B12 Toplama).
func _gather(id: int, site: int, events: Array[CombatEvent]) -> void:
	var item := nodes.peek(site)
	var event := CombatEvent.create(Type.GATHERED, id, layout.sites[site].position)
	event.item = item.def.id
	if give(id, item):
		var tool := _find_tool(id, nodes.tool_for(site))
		nodes.take(site, combat.tick)
		if tool >= 0:
			var bag := players[id].inventory.bag
			WearRules.wear(bag[tool], _balance.num("condition.gather_wear"), _balance)
			if bag[tool].durability <= 0.0:
				bag.remove_at(tool)
			sync_gear(id)
		events.append(event)


func _loot(id: int, object: WorldObject, events: Array[CombatEvent]) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var event := CombatEvent.create(Type.PICKED_UP, id, object.position)
	event.item = object.items[0].def.id
	if give(id, object.items[0], not s.in_combat()):
		objects.take_from(object)
	else:
		event.type = Type.BAG_FULL
	events.append(event)


func _drop(id: int, bag_index: int, amount: int) -> bool:
	var s := combat.fighters[id]
	if players[id].room >= 0:
		# Oda sahibiyle birlikte kapanır; yerde kalan kaybolurdu.
		players[id].tell(WorldPlayer.Note.DOMAIN_KEEP)
		return false
	var item := players[id].inventory.remove_from_bag(bag_index, amount)
	if item == null:
		return false
	item.is_insured = false
	objects.drop_item(item, s.position + s.forward() * 0.6, combat.tick)
	sync_gear(id)
	return true


func _use(id: int, bag_index: int) -> bool:
	var s := combat.fighters[id]
	var item := players[id].inventory.in_bag(bag_index)
	if item.def.pitches:
		return _pitch(id, bag_index)
	if item.def.potion:
		if not Potions.start(players[id], s, item, combat.tick, _balance):
			players[id].tell(WorldPlayer.Note.POTION_WAIT, item.def)
			return false
		return true
	if s.in_combat() or item.def.heals_wound <= 0.0 or s.worst_wound() <= 0.0:
		return false
	_treat(id, bag_index)
	_queue(Type.TREATED, id, item.def.id)
	return true


## Kampı önüne kurar; savaşta kurulmaz (10.12).
func _pitch(id: int, bag_index: int) -> bool:
	var s := combat.fighters[id]
	var player := players[id]
	if s.in_combat() or s.action != FighterState.Action.FREE or not s.grounded:
		return false
	var at := s.position + s.forward() * 2.4
	at.y = layout.arena.base_height(at.x, at.z)
	var refusal := camps.refusal_at(at, layout, risk)
	if refusal != Campsites.Refusal.NONE:
		player.tell(WorldPlayer.Note.CAMP_LIMIT if refusal == Campsites.Refusal.TOO_MANY else WorldPlayer.Note.CAMP_BAD_GROUND)
		return false
	player.inventory.remove_from_bag(bag_index, 1)
	camps.pitch(at, s.yaw, player.account, id, risk)
	player.tell(WorldPlayer.Note.CAMP_PITCHED)
	sync_gear(id)
	return true


## Acil onarım arazide yapılır, savaşta yapılmaz (9.57).
func _patch(id: int, kit_index: int, place: int) -> bool:
	var player := players[id]
	var item := item_at(id, place)
	if item == null or combat.fighters[id].in_combat() or not player.inventory.bag[kit_index].def.repairs:
		return false
	if not WearRules.can_patch(item, _balance):
		player.tell(WorldPlayer.Note.CANNOT_REPAIR, item.def)
		return false
	WearRules.patch(item, _balance)
	player.inventory.remove_from_bag(kit_index, 1)
	player.tell(WorldPlayer.Note.REPAIRED, item.def)
	sync_gear(id)
	return true


func _find_tool(id: int, tool: String) -> int:
	return -1 if tool.is_empty() else players[id].inventory.find_in_bag(func(item: Item) -> bool: return item.def.tool == tool)


func _find_bandage(id: int) -> int:
	return players[id].inventory.find_in_bag(func(item: Item) -> bool: return item.def.heals_wound > 0.0)


## Sargı en ağır bölge yarasını azaltır.
func _treat(id: int, bag_index: int) -> void:
	var item := players[id].inventory.remove_from_bag(bag_index, 1)
	sync_gear(id)
	var s := combat.fighters[id]
	var zone := Array(s.wounds).find(s.worst_wound())
	s.wounds[zone] = maxf(0.0, s.wounds[zone] - item.def.heals_wound)


## Yerleşimde, ruh bağı taşının ya da yanan kamp ateşinin yanında dinlenmek yarayı ve yorgunluğu daha çabuk geçirir (B9, 11.2).
func _rest(id: int) -> void:
	var s := combat.fighters[id]
	if s.in_combat() or s.is_down():
		return
	for point in layout.bind_points:
		if s.position.distance_to(point.position) < REST_RANGE:
			FighterStep.recover(s, _rest_wounds, roundi(_rest_fatigue), combat.rules)
			return
	if camps.is_warm(s.position):
		FighterStep.recover(s, _rest_wounds, roundi(_rest_fatigue), combat.rules)


## Soğuk ve sıcak (B17 Sıcaklık). Ateş ve yerleşim ısıtır.
func _feel_weather(id: int) -> void:
	var s := combat.fighters[id]
	if s.is_down():
		return
	var goal := 0.0
	if not climate.is_sheltered(layout, s.position) and not camps.is_warm(s.position):
		goal = climate.chill_at(climate.temperature(layout, s.position), Climate.warmth_of(players[id].inventory.worn))
	climate.apply(s, goal)


func _die(id: int) -> void:
	var s := combat.fighters[id]
	var lost := DeathRules.take_losses(players[id].inventory, risk.loss_at(s.position), random, economy.cover.bind(players[id]))
	objects.leave_corpse(lost, s.position, s.yaw, id, combat.tick)
	players[id].respawn_ticks = _respawn_ticks
	economy.warn_if_short(players[id])
	sync_gear(id)


func _respawn_dead(events: Array[CombatEvent]) -> void:
	for id: int in players:
		var player := players[id]
		if player.respawn_ticks == 0:
			continue
		player.respawn_ticks -= 1
		if player.respawn_ticks > 0:
			continue
		player.inventory.fill_with(_starter)
		sync_gear(id)
		var spawn := _free_spawn(player.bound)
		combat.reset_fighter(id, spawn.origin, spawn.basis.get_euler().y)
		_tire(id)
		sync_gear(id)
		var s := combat.fighters[id]
		events.append(CombatEvent.create(Type.RESPAWNED, id, s.position))


## Ayaktaki savaşçılara en uzak doğuş yeri.
func _free_spawn(bound: int) -> Transform3D:
	var spawns := layout.bind_points[bound].spawns
	var best := spawns[0]
	var best_distance := -1.0
	for spawn in spawns:
		var nearest := INF
		for s: FighterState in combat.fighters.values():
			if not s.is_down():
				nearest = minf(nearest, s.position.distance_to(spawn.origin))
		if nearest > best_distance:
			best = spawn
			best_distance = nearest
	best.origin.y = layout.arena.ground_height(best.origin + Vector3.UP * 50.0)
	return best


## Ölümden dönen yorgundur (11.2).
func _tire(id: int) -> void:
	var s := combat.fighters[id]
	s.fatigue_ticks = _fatigue_ticks
	s.health = FighterStep.max_health(s, combat.defs[id], combat.rules)


## Envanter değişince savaşçının takımını ve yükünü günceller, istemciye yeniden gönderilmesini ister.
func sync_gear(id: int) -> void:
	var player := players[id]
	player.is_changed = true
	combat.change_def(id, _def_of(player))
	combat.fighters[id].load = load_of(player.inventory)


func _wear_down(events: Array[CombatEvent]) -> void:
	var inventories: Dictionary[int, Inventory] = {}
	for id in players:
		inventories[id] = players[id].inventory
	for id in WearRules.apply(events, inventories, _balance):
		sync_gear(id)


func _def_of(player: WorldPlayer) -> FighterDef:
	return FighterDef.for_gear(_balance, FighterDef.KINDS.find(PLAYER_KIND), player.inventory.gear(_damaged_below))


func _people() -> Array[FighterState]:
	var people: Array[FighterState] = []
	for id: int in players:
		people.append(combat.fighters[id])
	return people


func _queue(type: CombatEvent.Type, id: int, item: int) -> void:
	var event := CombatEvent.create(type, id, combat.fighters[id].position)
	event.item = item
	_queued.append(event)
