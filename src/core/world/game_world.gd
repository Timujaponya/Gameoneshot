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
	## Silahı yedek yere koy; target: sınıf; target: mastery (0 yok); target: beceri; target: meslek; -; -.
	SPARE, PATH, MASTERY, SURPASS, CRAFT_POINT, FREE_SURPASS, OATH,
	## target: kayıt sırası (Loadout).
	SAVE_LOADOUT, USE_LOADOUT,
	## MapDesk. Parşömen, amount: Part bitleri, target: 0 ya da risk bölgesi + 1, text: ad; harita; harita.
	DRAW_MAP, COPY_MAP, READ_MAP,
	## amount: MapInk.pack yeri, target: simge | açık << 8, text: not; target: işaret; target: işaret.
	MARK, UNMARK, SHARE_MARK,
	## text: noktalar; target: çizgi sırası; text: noktalar, boşsa siler.
	DRAW_LINE, RUB_LINE, SET_ROUTE,
	## target: Tracks.Gait.
	GAIT,
	## target: oyuncu, çağır ya da çağrısını kabul et; -; target: oyuncu, öncüysen çıkar (Parties). -: işaret taşı.
	PARTY_ASK, PARTY_LEAVE, PARTY_DROP, SIGN,
	## target: yer; -; - (Guides).
	HIRE_GUIDE, SEND_OFF, ASK_NEWS,
	## - (Crews).
	HIRE_CREW,
	## target: Workers.TRADES; açık işçide target: tarif; amount: yatırılan ücret; - (Workers).
	HIRE_WORKER, SET_WORK, PAY_WORKER, DISMISS_WORKER,
	## -; -; target: asker; target: asker (Soldiers).
	HIRE_SOLDIER, LEAD_SOLDIERS, DISMISS_SOLDIER, ORDER_SOLDIER,
	## - (Leases).
	RENT_HALL, END_LEASE, FORCE_HALL,
	## target: eşya türü, amount: yatak sayısı; - (Garden).
	SOW, REAP,
	## Kâtibe siparişteki eşyayı bırak; target: sözleşme (Notary).
	DELIVER_ORDER,
	## Kapısında: çantadaki özle aç; grubunun açtığına gir (Dungeons).
	OPEN_DUNGEON, ENTER_DUNGEON,
	## Konuşulan sakine: çantadan hediye; istediğini ver; yarana baksın (Townsfolk).
	FOLK_GIFT, FOLK_NEED, FOLK_AID,
	## Panoda: olaya çantadan mal ver, amount: adet; başka yerleşimden yardım iste (WorldEvents).
	EVENT_GIVE, EVENT_PLEAD,
	## Tek tuş: bin, in ya da çağır. Ahırda; target: Mounts.KEYS, amount: 1 kaynakla; ötekilerde target: binek (Mounts).
	RIDE, STABLE_BUY, STABLE_TAKE, STABLE_LEAVE, STABLE_CARE,
	## Ahırda target: araç; açık kasada target: varılacak ahır (Wagons). - (Escorts).
	WAGON_IN, WAGON_OUT, SEND_WAGON, HIRE_ESCORT,
	## target: eşyanın yeri (item_at), amount: rün; çantadaki özü target'taki eşyaya bağla (Legends).
	CARVE, BIND_LEGEND,
	## Efsanevi ustada; target: tarif; çantadaki öz ve target'taki eşya; - (Grandmaster).
	MASTER_GEAR, MASTER_BIND, MASTER_FETCH,
	## target: tarif; örneği iş yerinde sök, konuşulan ustadan öğren; target: atölye görevi (Workshops).
	STUDY, LEARN, DELIVER_WORK,
	## target: eşyanın yeri (item_at), amount: büyü (Enchanting).
	ENCHANT,
	## Kamerayı değiştirdi; kamera istemcidedir, yalnızca ilk adım işaretlenir (FirstSteps).
	SAW_CAMERA,
	## Pano (Society). target: tür | aranan << 8 | adet << 16, amount: ödül, text: açıklama; ötekilerde target: ilan.
	POST_JOB, TAKE_JOB, DROP_JOB, HAND_IN, APPROVE_JOB, REFUSE_JOB, CANCEL_JOB,
	## target: oyuncu numarası, amount: para; amount: koruma havuzu; target: korunan.
	BOUNTY, PROTECT, HIRE,
	## -; target: ilan, amount: kanıt, text; target: şikâyet, text; target: şikâyet, amount: 1 onay, 0 ret.
	EVIDENCE, COMPLAIN, EXPLAIN, JUDGE,
	## Üstadın imza sözü, text; target: oyuncu, amount: 1 onay, 0 ret (moderatör).
	SET_MOTTO, JUDGE_MOTTO,
	## -, teslim ol ya da vazgeç; target: oyuncu | suç << 16, amount: kanıt; -; - (Justice).
	SURRENDER, REPORT, PAY_FINE, EXILE,
	## text: ad; target: oyuncu; target: lonca; -; amount: para; target: tür | oyuncu << 4, amount: sayı; target: önerge, amount: 1 evet (GuildHall).
	## MOTION'da text: savaş ve ittifak önergesinde karşı loncanın adı.
	FOUND_GUILD, CALL_TO_GUILD, JOIN_GUILD, LEAVE_GUILD, GIVE_TO_GUILD, MOTION, VOTE,
	## target: Notary.pack, amount: ödeme, text: iş ya da savaşın numarası; ötekilerde target: sözleşme; SUE'da amount: kanıt; - (Notary).
	OFFER_CONTRACT, SIGN_CONTRACT, END_CONTRACT, CLAIM_CONTRACT, PAY_CONTRACT, REFUSE_CONTRACT, SUE, PAY_DEBT,
	## target: parça | malzeme << 4; önündekini sök; kapıyı aç ya da kapa; amount: para, target: 1 kasadan; - (Buildings).
	BUILD, DISMANTLE, SWING_GATE, UPKEEP, CLAIM,
	## target: oyuncu; -; -; amount: para; target: teklifin görülen sürümü; -; -.
	TRADE_ASK, TRADE_OFFER, TRADE_TAKE_BACK, TRADE_MONEY, TRADE_LOCK, TRADE_CONFIRM, TRADE_CANCEL,
	## Profil ekranını iste; target: Profiles.Kind, amount: Profiles.worn numarası, 0 çıkarır.
	PROFILE, WEAR_COSMETIC,
	## target: seçimin sırası; Yankı'nın ya da sorulan sakinin yanında (Story).
	LIVE_STORY,
}

## item_at yerleri: çantadaki sıra ya da bu sayı + kuşanma yuvası.
const WORN_PLACE := 200
const ANY_ITEM := 0
## Op.OPEN hedefi: iş yeri sırası ya da bu sayı + kamp numarası.
const TENT_PLACE := 1000
## Op.OPEN hedefi: önünde durulan yapı parçası.
const STRUCTURE_PLACE := 100000
## Op.OPEN hedefi: bu sayı + işçinin, sakinin ya da bineğin savaşçı numarası; arabada + Wagons.BED_PLACE + araç.
const WORKER_PLACE := 200000

var combat: CombatWorld
var objects: WorldObjects
var creatures: Creatures
var servants: Servants
var experience: Experience
var layout: RegionLayout
var risk: RiskZones
var nodes: ResourceNodes
var economy: Economy
var workshops: Workshops
var enchanting: Enchanting
var wildlife: Wildlife
var fishing: Fishing
var climate: Climate
var herds: Herds
var weathering: Weathering
var camps: Campsites
var maps: Cartography
var desk: MapDesk
var tracks: Tracks
var danger: Danger
var rigs: Rigs
var parties: Parties
var guides: Guides
var first_steps: FirstSteps
var domains: Domains
var story: Story
var dungeons: Dungeons
var garden: Garden
var society: Society
var profiles: Profiles
var senses: Senses
var buildings: Buildings
var engines: Engines
var crews: Crews
var workers: Workers
var soldiers: Soldiers
var leases: Leases
var folk: Townsfolk
var world_events: WorldEvents
var mounts: Mounts
var wagons: Wagons
var escorts: Escorts
var legends: Legends
var custody: Custody
var grandmaster: Grandmaster
var fires: Fires
var flying: FlyingWeapons
var scatter: Scatter
## Yalnızca test dünyasında (Admin); başka her dünyada null.
var admin: Admin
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
	risk = RiskZones.new(balance, region.slices_or(zone), region)
	combat.risk = risk
	combat.arrows = ArrowTip.shared(balance)
	servants = Servants.new(balance, combat)
	experience = Experience.new(balance)
	servants.companion_level = func(id: int) -> int:
		return experience.book.level_of(players[id].growth.companion) if players.has(id) else 0
	objects = WorldObjects.new(balance, random)
	creatures = Creatures.new(balance, region, combat, objects, random)
	dungeons = Dungeons.new(balance, region, creatures)
	flying = FlyingWeapons.new(balance)
	scatter = Scatter.new(balance, region)
	nodes = ResourceNodes.new(balance, region, risk, random)
	economy = Economy.new(balance, region)
	workshops = Workshops.new(balance, region, random_seed)
	enchanting = Enchanting.new(balance)
	wildlife = Wildlife.new(balance, region, risk, random_seed)
	fishing = Fishing.new(balance, random_seed)
	climate = Climate.new(balance)
	climate.weather_seed = random_seed & 0x7fffffff
	weathering = Weathering.new(balance)
	nodes.climate = climate
	creatures.climate = climate
	herds = Herds.new(balance, region, creatures, climate, risk, random_seed)
	for merchant: Merchant in economy.merchants.values():
		merchant.climate = climate
	combat.wind_at = func(at: Vector3) -> Vector2: return climate.sky_at(layout, at).wind
	camps = Campsites.new(balance)
	maps = Cartography.new(balance, region, risk)
	desk = MapDesk.new(balance)
	tracks = Tracks.new(balance)
	danger = Danger.new(balance)
	rigs = Rigs.new(balance, region.arena)
	_scene.rigs = rigs
	parties = Parties.new(balance)
	guides = Guides.new(balance, region)
	first_steps = FirstSteps.new(balance, region)
	domains = Domains.new(balance, region)
	story = Story.new(balance, region)
	garden = Garden.new(balance)
	society = Society.new(balance, region, random_seed)
	profiles = Profiles.new(balance)
	senses = Senses.new(balance, combat, climate, camps, region)
	creatures.senses = senses
	buildings = Buildings.new(balance, region.arena)
	_scene.buildings = buildings
	engines = Engines.new(balance, region.arena)
	_scene.engines = engines
	crews = Crews.new(balance)
	workers = Workers.new(balance)
	soldiers = Soldiers.new(balance, random_seed)
	leases = Leases.new(balance, region)
	folk = Townsfolk.new(balance, region, random_seed)
	world_events = WorldEvents.new(balance, region, random_seed)
	mounts = Mounts.new(balance)
	wagons = Wagons.new(balance)
	escorts = Escorts.new(balance, random_seed)
	legends = Legends.new(balance, random_seed)
	grandmaster = Grandmaster.new(balance)
	fires = Fires.new(balance)
	custody = Custody.new(balance)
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
		Interaction.Kind.TRACE: ticks.call("story.trace_s"),
		Interaction.Kind.RITUAL: ticks.call("domain.ritual_s"),
		Interaction.Kind.PREPARE: ticks.call("growth.prepare_s"),
		Interaction.Kind.BREAK: ticks.call("building.break_s"),
		Interaction.Kind.CLEAR: ticks.call("building.clear_s"),
		Interaction.Kind.MEND: ticks.call("building.mend_s"),
		Interaction.Kind.SEIZE: ticks.call("engines.seize_s"),
		Interaction.Kind.MEND_ENGINE: ticks.call("engines.mend_s"),
		Interaction.Kind.SABOTAGE: ticks.call("engines.sabotage_s"),
		Interaction.Kind.RIG: ticks.call("rigs.take_s"),
		Interaction.Kind.TRACK: ticks.call("tracks.read_s"),
		Interaction.Kind.DOUSE: ticks.call("fire.douse_s"),
		Interaction.Kind.SKIN: ticks.call("wildlife.skin_s"),
		Interaction.Kind.TIE: ticks.call("custody.tie_s"),
		Interaction.Kind.DELIVER: ticks.call("custody.deliver_s"),
		Interaction.Kind.CARRY: ticks.call("custody.carry_s"),
		Interaction.Kind.INSPECT: ticks.call("custody.inspect_s"),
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
		player.growth = Growth.new(experience.book)
		player.vault = new_chest("domain.vault")
		player.plots = garden.new_plots()
		player.inventory.fill_with(starter_of(player))
	if player.number == 0:
		player.number = id
	players[id] = player
	camps.link(player.account, id)
	if player.is_dead_away:
		player.inventory.fill_with(starter_of(player))
	var spawn := _free_spawn(player.bound)
	var s := combat.add_fighter(id, _def_of(player), spawn.origin, spawn.basis.get_euler().y)
	if player.is_dead_away:
		_tire(id)
	elif player.left_as:
		s.position = layout.arena.push_out(player.left_as.position, BodyZones.RADIUS, BodyZones.HEIGHT)
		s.position.y = layout.arena.ground_height(s.position + Vector3.UP * 0.5)
		for field: StringName in [&"yaw", &"health", &"stamina", &"essence", &"cooldowns", &"wounds", &"fatigue_ticks", &"chill", &"heat"]:
			s.set(field, player.left_as.get(field))
	player.is_dead_away = false
	player.left_as = null
	if player.income_away > 0:
		player.tell(WorldPlayer.Note.EARNED_AWAY, null, player.income_away)
		player.income_away = 0
	parties.welcome(self, id)
	mounts.welcome(self, id)
	sync_gear(id)
	creatures.tend_sleep(_people())
	return s


## Ayrılan oyuncu. Yerdeyken ayrılmak ölümden kaçırmaz (B9 Bağlantı kopması). Hesabı varsa dünyada kaydı kalır.
func remove_player(id: int) -> void:
	var player := players[id]
	if combat.fighters[id].is_down() and player.respawn_ticks == 0:
		_queued.append(combat.kill(id, -1))
		_die(id)
	custody.leave(self, id)
	economy.leave(self, id)
	domains.leave(id, self)
	for other: WorldPlayer in players.values():
		other.guests.erase(id)
	player.guests.clear()
	if player.drink:
		Potions.stop(player, combat.fighters[id])
	mounts.leave(self, id)
	fishing.reel_in(self, id)
	remember_fighter(id)
	player.respawn_ticks = 0
	player.open_station = -1
	player.open_tent = 0
	player.open_worker = 0
	player.open_piece = null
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
		# Inner Domain'den ya da zindandan çıkan girdiği yere döner (10.36).
		players[id].left_as.position = players[id].outside
		players[id].left_as.yaw = players[id].outside_yaw


func find_account(account: String) -> WorldPlayer:
	for player: WorldPlayer in players.values():
		if player.account == account:
			return player
	return away.get(account)


## Kalıcı numaranın hesabı; öyle biri yoksa boş.
func account_of(number: int) -> String:
	for player: WorldPlayer in players.values() + away.values():
		if player.number == number:
			return player.account
	return ""


## Hesabın kalıcı numarası; yoksa 0.
func number_of(account: String) -> int:
	var player := find_account(account) if account else null
	return player.number if player else 0


## Yalnızca bağlıysa haber verir.
func tell_account(account: String, note: WorldPlayer.Note, amount: int = 0) -> void:
	var player := find_account(account)
	if player and players.values().has(player):
		player.tell(note, null, amount)


## Para verir; sahibi bağlı değilse dönünce öğrenir.
func pay(account: String, amount: int, note: WorldPlayer.Note) -> void:
	var player := find_account(account)
	if player == null or amount <= 0:
		return
	player.money += amount
	player.is_changed = true
	if players.values().has(player):
		player.tell(note, null, amount)
	else:
		player.income_away += amount


func step(inputs: Dictionary[int, CombatInput], seen_ticks: Dictionary[int, float] = {}) -> Array[CombatEvent]:
	var people := _people()
	var all_inputs := inputs.duplicate()
	# Dumanın içindeki görünmez; çağrılar da hedef olur.
	var seen: Array[FighterState] = []
	seen.assign((people + servants.states() + guides.states(self) + crews.states(self) + workers.states(self) + soldiers.states(self) + folk.states(self) + mounts.states(self) + escorts.states(self)).filter(func(s: FighterState) -> bool: return not combat.is_hidden(s)))
	creatures.think(all_inputs, seen, people)
	wildlife.think(self, all_inputs, seen)
	society.justice.guards.think(self, all_inputs)
	guides.think(self, all_inputs)
	crews.think(self, all_inputs)
	workers.think(self, all_inputs)
	soldiers.think(self, all_inputs)
	folk.think(self, all_inputs)
	world_events.think(self, all_inputs, seen)
	mounts.think(self, all_inputs)
	escorts.think(self, all_inputs)
	servants.think(all_inputs)
	if admin:
		admin.think(self, all_inputs)
	var events := _queued.duplicate()
	_queued.clear()
	events.append_array(combat.step(all_inputs, seen_ticks))
	var disturbed: Dictionary[int, bool] = {}
	for event: CombatEvent in events:
		if event.type == Type.HIT or event.type == Type.BLOCKED:
			disturbed[event.target] = true
	servants.after_step(events)
	_tend_weapons(events)
	flying.step(self, events, _balance)
	_wear_down(events)
	experience.step(self, events)
	for id: int in players:
		var input: CombatInput = inputs.get(id)
		_interact(id, input.buttons if input else 0, disturbed.has(id), events)
		_rest(id)
		Potions.apply_effects(players[id], combat.fighters[id], combat.defs[id], combat.rules, _balance)
	for event: CombatEvent in events.duplicate():
		if event.type == Type.DIED and players.has(event.target):
			_die(event.target, event.source)
	creatures.after_step(events, people)
	herds.step(self)
	wildlife.step(self, events, people)
	_respawn_dead(events)
	nodes.step(combat.tick, people)
	_find_hidden()
	engines.step(self, all_inputs, events)
	buildings.step(self, events)
	fires.step(self, events)
	economy.step(self)
	workshops.step(self)
	society.step(self, events)
	custody.step(self, events)
	climate.advance()
	weathering.step(self)
	if combat.tick % Cartography.EVERY_TICKS == 0:
		for id: int in players:
			if not combat.fighters[id].is_down():
				maps.walk(players[id], combat.fighters[id].position)
	desk.step(self)
	tracks.step(self, events)
	danger.step(self)
	guides.after_step(self, events)
	crews.after_step(self, events)
	workers.after_step(self, events)
	soldiers.after_step(self, events)
	leases.step(self, events)
	folk.after_step(self, events)
	world_events.step(self, events)
	mounts.after_step(self, events)
	escorts.after_step(self, events)
	legends.step(self, events)
	grandmaster.step(self)
	parties.step(self)
	first_steps.step(self, events)
	story.step(self, events)
	rigs.step()
	camps.step(combat.fighters)
	scatter.step(objects, combat.tick)
	dungeons.step(self)
	if admin:
		admin.after_step(self, events)
	objects.clean(combat.tick, people)
	return events


## Oyuncunun isteği. item_id, istemcinin bag_index'te gördüğü eşyadır; tutmuyorsa istek eskimiştir.
func act(id: int, op: Op, bag_index: int = 0, item_id: int = ANY_ITEM, amount: int = 0, target: int = 0,
		text: String = "") -> bool:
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
		Op.SPARE:
			if combat.fighters[id].in_combat() or not player.inventory.wear_spare(bag_index):
				return false
			sync_gear(id)
			return true
		Op.PATH:
			return _choose(id, Vector2i(target, 0))
		Op.MASTERY:
			return _choose(id, Vector2i(player.growth.path, target))
		Op.SURPASS, Op.CRAFT_POINT:
			return _spend_point(player, id, target, op == Op.CRAFT_POINT)
		Op.FREE_SURPASS, Op.OATH:
			return _free_points(player, id, op == Op.OATH)
		Op.SAVE_LOADOUT:
			return _save_loadout(player, target)
		Op.USE_LOADOUT:
			return _use_loadout(id, target)
		Op.GAIT:
			return _set_gait(id, target)
		Op.PROFILE:
			profiles.forget(player.profile)
			player.is_profile_changed = true
			return true
		Op.WEAR_COSMETIC:
			return profiles.wear(self, id, target, amount)
		Op.LIVE_STORY:
			return story.act(self, id, target)
		Op.PARTY_ASK:
			return parties.ask(self, id, target)
		Op.PARTY_LEAVE:
			return parties.leave(self, id)
		Op.PARTY_DROP:
			return parties.dismiss(self, id, target)
		Op.SIGN:
			return rigs.put_sign(self, id)
		Op.HIRE_GUIDE, Op.SEND_OFF, Op.ASK_NEWS:
			return guides.act(self, id, op, target)
		Op.HIRE_CREW:
			return crews.hire(self, id)
		Op.HIRE_SOLDIER, Op.LEAD_SOLDIERS, Op.DISMISS_SOLDIER, Op.ORDER_SOLDIER:
			return soldiers.act(self, id, op, target)
		Op.RENT_HALL, Op.END_LEASE, Op.FORCE_HALL:
			return leases.act(self, id, op)
		Op.HIRE_WORKER, Op.SET_WORK, Op.PAY_WORKER, Op.DISMISS_WORKER:
			return workers.act(self, id, op, amount, target)
		Op.FOLK_GIFT, Op.FOLK_NEED, Op.FOLK_AID:
			return folk.act(self, id, op, bag_index)
		Op.EVENT_GIVE, Op.EVENT_PLEAD:
			return world_events.act(self, id, op, bag_index, amount)
		Op.RIDE, Op.STABLE_BUY, Op.STABLE_TAKE, Op.STABLE_LEAVE, Op.STABLE_CARE:
			return mounts.act(self, id, op, amount, target)
		Op.WAGON_IN, Op.WAGON_OUT, Op.SEND_WAGON:
			return wagons.act(self, id, op, target)
		Op.HIRE_ESCORT:
			return escorts.hire(self, id)
		Op.CARVE, Op.BIND_LEGEND:
			return legends.act(self, id, op, bag_index, amount, target)
		Op.MASTER_GEAR, Op.MASTER_BIND, Op.MASTER_FETCH:
			return grandmaster.act(self, id, op, bag_index, target)
		Op.STUDY, Op.LEARN, Op.DELIVER_WORK:
			return workshops.act(self, id, op, bag_index, target)
		Op.ENCHANT:
			return enchanting.enchant(self, id, target, amount)
		Op.SAW_CAMERA:
			first_steps.mark(player, FirstSteps.Step.CAMERA)
			return true
		Op.SOW, Op.REAP:
			return garden.act(self, id, op, amount, target)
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
			if not is_home(player) and combat.fighters[id].in_combat():
				return false
			domains.leave(id, self)
			player.tell(WorldPlayer.Note.DOMAIN_LEFT)
			return true
		Op.OPEN_DUNGEON, Op.ENTER_DUNGEON:
			return dungeons.act(self, id, op, bag_index)
	if op >= Op.DRAW_MAP and op <= Op.SET_ROUTE:
		return desk.act(self, id, op, bag_index, amount, target, text)
	if op == Op.DELIVER_ORDER:
		return item != null and society.notary.deliver(self, id, bag_index, target)
	if op >= Op.POST_JOB and op < Op.TRADE_ASK:
		return society.act(self, id, op, amount, target, text)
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
	var given := players[id].inventory.fill_with(starter_of(players[id]))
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
	if fishing.hold(self, id, pressed & Press.INTERACT != 0, is_disturbed):
		return
	if s.crew != 0:
		if pressed & Press.INTERACT:
			engines.leave(self, engines.all[s.crew])
		return
	var job := Interaction.new()
	if buttons & Press.FINISH:
		var engine := engines.near(s.position, reach, func(one: SiegeEngine) -> bool:
			return engines.can_mend(self, one, id) or (not one.is_sabotaged and not engines.is_owner(self, one, id)))
		job = Interaction.for_finish(s, combat.fighters, combat.defs, reach, not buildings.mendable(self, id).is_empty(), engine,
				engine != null and engines.is_owner(self, engine, id),
				not Fires.burning_ahead(s, buildings, engines, reach).is_empty(),
				Interaction.nearest_body(s, objects.all, reach))
	elif buttons & Press.RITUAL:
		job = Interaction.for_ritual(s, layout)
	elif player.preparing.x >= 0:
		job.kind = Interaction.Kind.PREPARE
		job.target = id
	elif buttons & Press.SEIZE:
		job = Interaction.for_seize(s, _scene)
	elif buttons & Press.INTERACT:
		_scene.stages = player.chart.stages
		_scene.prints = player.prints
		_scene.trace = story.trace_of(player.tale, climate.darkness(), s.position)
		_scene.opens = func(building: Building, piece: Piece) -> bool: return buildings.is_open_to(self, building, piece, id)
		_scene.owns = func(engine: SiegeEngine) -> bool: return engines.is_owner(self, engine, id)
		job = Interaction.for_interact(s, _scene)
	if job.kind in [Interaction.Kind.UNTIE, Interaction.Kind.DROP_BODY]:
		if pressed & Press.SEIZE:
			if job.kind == Interaction.Kind.UNTIE:
				custody.release(self, job.target)
			else:
				s.haul = 0
		job = Interaction.new()
	elif job.kind in [Interaction.Kind.LOOT, Interaction.Kind.BIND, Interaction.Kind.MAN, Interaction.Kind.FISH]:
		if pressed & Press.INTERACT:
			if job.kind == Interaction.Kind.MAN:
				engines.man(self, id, engines.all[job.target])
			elif job.kind == Interaction.Kind.LOOT:
				_loot(id, objects.all[job.target], events)
			elif job.kind == Interaction.Kind.FISH:
				if s.action == FighterState.Action.FREE:
					fishing.throw_line(self, id, job.target)
			else:
				player.bound = job.target
				player.is_changed = true
				events.append(CombatEvent.create(Type.BOUND, id, s.position))
		job = Interaction.new()
	elif job.kind in [Interaction.Kind.STATION, Interaction.Kind.CAMP, Interaction.Kind.STRUCTURE, Interaction.Kind.WORKER, Interaction.Kind.CARGO, Interaction.Kind.SOLDIER]:
		# İş yeri ve kamp iletiyle açılır (Op.OPEN).
		job = Interaction.new()
	if not _may_continue(id, job, is_disturbed):
		if job.kind == Interaction.Kind.PREPARE:
			player.preparing.x = -1
			player.tell(WorldPlayer.Note.PREPARE_STOPPED)
		job = Interaction.new()
	if job.kind != player.job.kind or job.target != player.job.target:
		s.channel_tick = 0
	player.job = job
	if job.kind == Interaction.Kind.NONE:
		s.channel_tick = 0
		s.channel_length = 0
		return
	if job.kind == Interaction.Kind.GATHER:
		var skill := experience.book.by_key("gathering")
		s.channel_length = roundi(nodes.gather_ticks(job.target, find_tool(id, nodes.tool_for(job.target)) >= 0)
				/ (1.0 + skill.haste * player.growth.effective_level(skill, experience.book)))
	else:
		s.channel_length = wildlife.skin_ticks(self, id) if job.kind == Interaction.Kind.SKIN else _job_ticks[job.kind]
	if job.kind == Interaction.Kind.TIE:
		s.channel_length = custody.tie_ticks(job.target, s.channel_length)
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
				Interaction.Kind.RITUAL, Interaction.Kind.BREAK, Interaction.Kind.CLEAR, Interaction.Kind.MEND, \
				Interaction.Kind.SEIZE, Interaction.Kind.MEND_ENGINE, Interaction.Kind.SABOTAGE, Interaction.Kind.RIG, \
				Interaction.Kind.DOUSE, Interaction.Kind.SKIN, Interaction.Kind.TIE, Interaction.Kind.CARRY, \
				Interaction.Kind.DELIVER, Interaction.Kind.INSPECT:
			return not is_disturbed and s.action == FighterState.Action.FREE and s.grounded \
					and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
		Interaction.Kind.SURVEY, Interaction.Kind.PREPARE, Interaction.Kind.TRACK, Interaction.Kind.TRACE:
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
		Interaction.Kind.TIE:
			custody.tie(self, id, job.target)
		Interaction.Kind.DELIVER:
			custody.deliver(self, id, job.target, events)
		Interaction.Kind.CARRY:
			custody.carry(self, id, job.target)
		Interaction.Kind.INSPECT:
			custody.inspect(self, id, objects.all[job.target])
		Interaction.Kind.SELF_HELP:
			if is_heavily_wounded(s):
				_treat(id, _find_bandage(id))
			events.append(combat.revive(id, id))
		Interaction.Kind.FINISH, Interaction.Kind.GIVE_UP:
			events.append(combat.kill(job.target, id))
		Interaction.Kind.GATHER:
			_gather(id, job.target, events)
		Interaction.Kind.SKIN:
			wildlife.skin(self, id, job.target)
		Interaction.Kind.RITUAL:
			_enter_domain(id, id)
		Interaction.Kind.TRACE:
			story.read_trace(self, id)
		Interaction.Kind.SURVEY:
			_survey(id, job.target)
		Interaction.Kind.PREPARE:
			take_up(id, players[id].preparing)
		Interaction.Kind.BREAK:
			buildings.break_lock(self, id)
		Interaction.Kind.CLEAR:
			buildings.clear_rubble(self, id)
		Interaction.Kind.MEND:
			buildings.mend(self, id)
		Interaction.Kind.SEIZE:
			engines.seize(self, id, engines.all[job.target])
		Interaction.Kind.MEND_ENGINE:
			engines.mend(self, id, engines.all[job.target])
		Interaction.Kind.RIG:
			rigs.take_down(self, id, rigs.all[job.target])
		Interaction.Kind.TRACK:
			tracks.read(self, id, job.target)
		Interaction.Kind.DOUSE:
			fires.douse(self, id)
		Interaction.Kind.SABOTAGE:
			engines.sabotage(self, id, engines.all[job.target])
		Interaction.Kind.FORCE:
			camps.all[job.target].is_forced = true
			society.justice.commit(self, Law.Crime.THEFT, id, camps.all[job.target].account)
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
	if is_home(players[other]) and domains.owners[players[other].room] == id:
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
	nodes.improve(item, players[id].growth.effective_level(experience.book.by_key("gathering"), experience.book))
	var event := CombatEvent.create(Type.GATHERED, id, layout.sites[site].position)
	event.item = item.def.id
	if give(id, item):
		var tool := nodes.tool_for(site)
		nodes.take(site, combat.tick)
		wear_tool(id, tool)
		_gather_extra(id, site)
		events.append(event)


## Gizli damar, ustası yaklaşınca belli olur (B12).
func _find_hidden() -> void:
	if combat.tick % CombatRules.TICK_RATE != 0:
		return
	var skill := experience.book.by_key("gathering")
	for id in players:
		if not combat.fighters[id].is_down():
			for site in nodes.notice(id, combat.fighters[id].position, players[id].growth.effective_level(skill, experience.book)):
				players[id].tell(WorldPlayer.Note.HIDDEN_FOUND, nodes.peek(site).def)


## Damarla birlikte çıkan taş; yer yoksa bırakılır, haber verilmez.
func _gather_extra(id: int, site: int) -> void:
	var path := "nodes.%s.extra" % layout.sites[site].kind
	if not _balance.has_value(path):
		return
	var extra := Item.create(ItemCatalog.shared(_balance).by_key(_balance.text(path)))
	var inventory := players[id].inventory
	if load_of(inventory) + extra.kg() / _capacity < 0.6 and inventory.take(extra, false):
		sync_gear(id)


func _loot(id: int, object: WorldObject, events: Array[CombatEvent]) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var event := CombatEvent.create(Type.PICKED_UP, id, object.position)
	event.item = object.items[0].def.id
	# 9.48: eli boş olan yerdeki silahı dövüşün ortasında da kapıp kullanır.
	var is_grabbed := object.items[0].def.slot == ItemDef.Slot.WEAPON and player.inventory.worn[ItemDef.Slot.WEAPON] == null
	if give(id, object.items[0], is_grabbed or not s.in_combat()):
		objects.take_from(object)
	else:
		event.type = Type.BAG_FULL
	events.append(event)


func _drop(id: int, bag_index: int, amount: int) -> bool:
	var s := combat.fighters[id]
	if is_home(players[id]):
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
	if item.def.teaches:
		return workshops.read_plan(self, id, bag_index)
	if item.def.pitches:
		return _pitch(id, bag_index)
	if item.def.engine:
		var note := engines.place(self, id, SiegeEngine.KEYS.find(item.def.engine) as SiegeEngine.Kind)
		players[id].tell(note, item.def)
		if note != WorldPlayer.Note.ENGINE_PART and note != WorldPlayer.Note.ENGINE_READY:
			return false
		players[id].inventory.remove_from_bag(bag_index, 1)
		sync_gear(id)
		return true
	if item.def.rig:
		var note := rigs.place(self, id, Rigs.KEYS.find(item.def.rig) as Rigs.Kind)
		players[id].tell(note, item.def)
		if note != WorldPlayer.Note.RIG_READY:
			return false
		players[id].inventory.remove_from_bag(bag_index, 1)
		sync_gear(id)
		return true
	if item.def.wards:
		if not engines.seal(self, id):
			return false
		players[id].inventory.remove_from_bag(bag_index, 1)
		sync_gear(id)
		return true
	if item.def.is_ammo():
		# Kullanmak, atılacak oku ya da cıvatayı seçer (9.32).
		s.ammo = item.def.id
		sync_gear(id)
		return true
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


## İz silme ve ters basma iz takımı ister, dövüşte yapılmaz (10.8).
func _set_gait(id: int, wanted: int) -> bool:
	var s := combat.fighters[id]
	if wanted < 0 or wanted >= Tracks.Gait.size() or s.in_combat():
		return false
	if wanted != Tracks.Gait.NORMAL and players[id].inventory.find_in_bag(func(item: Item) -> bool: return item.def.hides_trail) < 0:
		players[id].tell(WorldPlayer.Note.NEEDS_TRAIL_KIT)
		return false
	s.gait = wanted
	players[id].tell(WorldPlayer.Note.GAIT_SET, null, wanted)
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


func find_tool(id: int, tool: String) -> int:
	return -1 if tool.is_empty() else players[id].inventory.find_in_bag(func(item: Item) -> bool: return item.def.tool == tool)


## Kullanılan alet eskir; yoksa bir şey olmaz.
func wear_tool(id: int, tool: String) -> void:
	var place := find_tool(id, tool)
	if place < 0:
		return
	var bag := players[id].inventory.bag
	WearRules.wear(bag[place], _balance.num("condition.gather_wear"), _balance)
	if bag[place].durability <= 0.0:
		bag.remove_at(place)
	sync_gear(id)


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


## killer: öldüreni; kan kaybında -1, vazgeçende kendisi.
func _die(id: int, killer: int = -1) -> void:
	var s := combat.fighters[id]
	var lost := DeathRules.take_losses(players[id].inventory, risk.loss_at(s.position), random, economy.cover.bind(players[id]))
	for item in lost:
		players[id].tell(WorldPlayer.Note.LOST_ITEM, item.def, item.count)
	var body := objects.leave_corpse(lost, s.position, s.yaw, id, combat.tick)
	body.number = players[id].number
	body.wound_zone = Array(s.wounds).find(s.worst_wound()) if s.worst_wound() > 0.0 else -1
	body.manner = WorldObject.Manner.BLED if killer < 0 else (WorldObject.Manner.GAVE_UP if killer == id
			else WorldObject.Manner.FINISHED)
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
		player.inventory.fill_with(starter_of(player))
		sync_gear(id)
		var spawn := _free_spawn(player.bound)
		combat.reset_fighter(id, spawn.origin, spawn.basis.get_euler().y)
		player.room = -1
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
	_count_arrows(player, combat.fighters[id])
	if player.inventory.find_in_bag(func(item: Item) -> bool: return item.def.hides_trail) < 0:
		combat.fighters[id].gait = Tracks.Gait.NORMAL
	sync_growth(id)


## Sınıfın, mastery'nin ve becerilerin etkisini savaşçıya yazar.
func sync_growth(id: int) -> void:
	var growth := players[id].growth
	var s := combat.fighters[id]
	s.path = growth.path
	s.mastery = growth.mastery
	s.edges = growth.edges(experience.book, combat.rules.book, combat.defs[id].weapon)
	s.brawl = floori(growth.effective_level(experience.book.by_key("fists"), experience.book))
	players[id].is_growth_changed = true


## Ücretsiz takım; bazı sınıflar ek parça alır (B9 Ekipman kaybı).
func starter_of(player: WorldPlayer) -> Array[ItemDef]:
	var starter := _starter.duplicate()
	var path := combat.rules.book.path_of(player.growth.path)
	if path and path.starter:
		starter.append(ItemCatalog.shared(_balance).by_key(path.starter))
	return starter


## Zanaatkârlık puanlarının rastlantıya kattığı pay (B8, B12).
func craft_luck(id: int, trade: String) -> float:
	var skill := experience.book.by_key(trade)
	return players[id].growth.craft[skill.index] * experience.book.luck_per_point if skill else 0.0


## Sınıf ve mastery: şehirde ve kendi alanında hemen, arazide hazırlıkla, savaşta hiç (9.16). İlk seçim her yerde hemen.
func _choose(id: int, wanted: Vector2i) -> bool:
	var player := players[id]
	var s := combat.fighters[id]
	var book := combat.rules.book
	if s.in_combat() or s.action != FighterState.Action.FREE or book.path_of(wanted.x) == null \
			or wanted == Vector2i(player.growth.path, player.growth.mastery):
		return false
	if wanted.y != 0 and not player.growth.is_mastery_open(experience.book, wanted.y, book, wanted.x):
		player.tell(WorldPlayer.Note.MASTERY_CLOSED)
		return false
	if player.growth.path == 0 or is_in_town(s.position) or is_home(player):
		take_up(id, wanted)
		return true
	player.preparing = wanted
	player.tell(WorldPlayer.Note.PREPARING)
	return true


func _save_loadout(player: WorldPlayer, index: int) -> bool:
	if index < 0 or index >= Loadout.COUNT or player.growth.path == 0:
		return false
	player.growth.loadouts[index] = Loadout.of(player.growth, player.inventory)
	player.is_growth_changed = true
	player.tell(WorldPlayer.Note.LOADOUT_SAVED, null, index + 1)
	return true


## Silahlar savaş dışında hemen (9.13), sınıf ve mastery _choose kurallarıyla değişir (9.16).
func _use_loadout(id: int, index: int) -> bool:
	var player := players[id]
	var s := combat.fighters[id]
	if index < 0 or index >= Loadout.COUNT or player.growth.loadouts[index].path == 0 \
			or s.in_combat() or s.action != FighterState.Action.FREE:
		return false
	var chosen := player.growth.loadouts[index]
	if not chosen.arm(player.inventory):
		player.tell(WorldPlayer.Note.LOADOUT_MISSING)
	sync_gear(id)
	var wanted := Vector2i(chosen.path, chosen.mastery)
	return wanted == Vector2i(player.growth.path, player.growth.mastery) or _choose(id, wanted)


## Inner Domain'de mi; kapalı zindan ev sayılmaz.
func is_home(player: WorldPlayer) -> bool:
	return player.room >= 0 and player.room < layout.rooms.size()


func is_in_town(at: Vector3) -> bool:
	return climate.is_sheltered(layout, at)


func take_up(id: int, wanted: Vector2i) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var is_first := player.growth.path == 0
	var is_path := wanted.x != player.growth.path
	player.preparing.x = -1
	player.growth.path = wanted.x
	player.growth.mastery = wanted.y
	sync_growth(id)
	for slot: int in [AbilityBook.Slot.FIRST, AbilityBook.Slot.SECOND, AbilityBook.Slot.MASTERY]:
		var ability := combat.rules.book.in_slot(s, combat.defs[id], slot)
		# Değişim beklemeleri sıfırlamaz: yeni yetenek dolu bekleyişle gelir (9.14).
		if ability and not is_first and (is_path or slot == AbilityBook.Slot.MASTERY):
			s.cooldowns[slot] = maxi(s.cooldowns[slot], ability.cooldown)
	if is_first:
		player.inventory.fill_with(starter_of(player))
		sync_gear(id)
	player.tell(WorldPlayer.Note.PATH_SET if is_path else WorldPlayer.Note.MASTERY_SET, null, wanted.x if is_path else wanted.y)


## Aşım puanı yalnızca doğal sınıra varmış beceriye, zanaatkârlık puanı mesleğe verilir (B8).
func _spend_point(player: WorldPlayer, id: int, index: int, is_craft: bool) -> bool:
	var book := experience.book
	if index < 0 or index >= book.all.size() or is_craft and not book.all[index].is_trade:
		return false
	if (player.growth.free_craft(book, player.chart.xp) if is_craft else player.growth.free_surpass(book, player.chart.xp)) <= 0:
		player.tell(WorldPlayer.Note.NO_POINTS)
		return false
	if is_craft:
		player.growth.craft[index] += 1
	elif player.growth.level(book.all[index], book) < book.cap:
		player.tell(WorldPlayer.Note.NEEDS_CAP)
		return false
	else:
		player.growth.surpass[index] += 1
	sync_growth(id)
	return true


## Pahalı ritüel: nadir malzeme ve para karşılığı puanlar boşa çıkar (B8 Ustalık Yemini).
func _free_points(player: WorldPlayer, id: int, is_craft: bool) -> bool:
	var s := combat.fighters[id]
	var points := player.growth.craft if is_craft else player.growth.surpass
	var near_stone := is_home(player) or layout.bind_points.any(func(point: RegionLayout.BindPoint) -> bool:
		return point.position.distance_to(s.position) < _station_reach)
	if s.in_combat() or not near_stone:
		player.tell(WorldPlayer.Note.NEEDS_STONE)
		return false
	if points.count(0) == points.size():
		return false
	var offering := ItemCatalog.shared(_balance).by_key(_balance.text("offering.item"))
	var needed := int(_balance.num("offering.count"))
	if player.inventory.count_of(offering) < needed or player.money < int(_balance.num("offering.money")):
		player.tell(WorldPlayer.Note.NO_OFFERING, offering, needed)
		return false
	player.pay(int(_balance.num("offering.money")))
	player.inventory.consume(offering, needed)
	points.fill(0)
	if is_craft:
		player.growth.craft = points
	else:
		player.growth.surpass = points
	sync_gear(id)
	player.tell(WorldPlayer.Note.POINTS_FREED)
	return true


## Değişen silah seti, atılan ve saplanan oklar.
func _tend_weapons(events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.SWAPPED and players.has(event.source):
			players[event.source].inventory.swap_weapons()
			sync_gear(event.source)
	var catalog := ItemCatalog.shared(_balance)
	for spent in combat.spent_arrows:
		if players.has(spent.x):
			players[spent.x].inventory.consume(catalog.by_id(spent.y), 1)
			sync_gear(spent.x)
	combat.spent_arrows.clear()
	for landed in combat.landed_arrows:
		var at := landed.position
		at.y = layout.arena.ground_height(at + Vector3.UP * 0.3)
		objects.drop_arrow(catalog.by_id(landed.item), at, combat.tick)
	combat.landed_arrows.clear()


## Seçili ok bitince çantadaki ilk oka geçer; hiç yoksa ücretsiz kaba ok kalır.
func _count_arrows(player: WorldPlayer, s: FighterState) -> void:
	var catalog := ItemCatalog.shared(_balance)
	var chosen := catalog.by_id(s.ammo)
	# Elinde atış silahı yokken seçim oktur; tareti ok atar.
	var weapon := combat.defs[s.id]
	var kind := weapon.ammo if weapon.ammo else "arrow"
	if chosen == null or chosen.ammo != kind or player.inventory.count_of(chosen) == 0:
		var first := player.inventory.find_in_bag(func(item: Item) -> bool: return item.def.ammo == kind)
		chosen = player.inventory.bag[first].def if first >= 0 else null
	s.ammo = chosen.id if chosen else 0
	s.ammo_left = player.inventory.count_of(chosen) if chosen else 0


func _wear_down(events: Array[CombatEvent]) -> void:
	if not events.any(func(e: CombatEvent) -> bool: return WearRules.WEARING.has(e.type)):
		return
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


## Adımın içinde, savaşın dışında olan bir şey; sonraki adımın olaylarıyla gider.
func announce(event: CombatEvent) -> void:
	_queued.append(event)


func _queue(type: CombatEvent.Type, id: int, item: int) -> void:
	var event := CombatEvent.create(type, id, combat.fighters[id].position)
	event.item = item
	_queued.append(event)
