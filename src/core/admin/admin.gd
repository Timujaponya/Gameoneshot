class_name Admin
extends RefCounted
## Test dünyasının paneli: eşya, seviye, yer, hava, olay ve düşmanı istendiği gibi kurar. Yalnızca GameWorld.admin'i
## olan dünyada vardır; sıradan dünyada bu sınıf hiç kurulmaz. Yetkiyi yalnızca burası denetler.

const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const FIRST_ID := 4650
const LAST_ID := 4699
const MAX_MONEY := 100000000
const MAX_LEVEL := 100
const MAX_ITEMS := 200
const DUMMY := "dummy"
## Karşısındakinin kuşamını, sınıfını ve becerilerini taşıyan dövüşçü.
const RIVAL := "rival"
const RIVAL_GUILD := "Kara Sancak"
const RIVAL_ACCOUNT := "test:kara-sancak"
const OWN_GUILD := "Deneme Loncası"
const GUARD_DESK: Array[String] = ["guard"]

enum Order {
	## text: anahtar; tutarsa gönderen yetkili olur.
	UNLOCK,
	HEAL, MEND, GOD, FREE, DIE,
	## amount: para; amount: seviye; target: sınıf, amount: mastery.
	MONEY, LEVEL, PATH,
	## target: eşya türü, amount: adet | kalite << 16; text: takım; -.
	GIVE, KIT, CLEAR_BAG,
	## target: Mounts.KEYS.
	MOUNT, CHART,
	## target: Spot, amount: sıra ya da oyuncu; target: oyuncu.
	GO, BRING,
	## amount: dakika; target: Climate.Season; target: Climate.Kind + 1, 0 serbest.
	TIME, SEASON, WEATHER,
	## target: WorldEvents.Kind; -; amount: 1 kazanıldı, 0 kaybedildi; -.
	EVENT, EVENT_HURRY, EVENT_END, EVENT_CANCEL,
	## text: yaratık, DUMMY ya da RIVAL, amount: adet; -; -; -; -.
	SPAWN, CLEAR_FOES, STILL, WAKE_NESTS, FILL_DUNGEONS,
	GUILD, FORT, WANTED, PARDON,
	## target: oyuncu; -.
	TRUST, FIRST_STEPS,
	## amount: 1 bütün tarifler, 0 hepsini unut; amount: her yerleşimdeki atölye itibarı.
	RECIPES, RENOWN,
	## text: Wildlife türü, amount: adet; -: gizli kaynakları göster ve en yakınına git.
	ANIMAL, HIDDEN,
	## Bütün kozmetikler açılır (kayda girmez).
	COSMETICS,
	## target: 0 kendi loncanın, 1 rakip loncanın askeri (Soldiers).
	SOLDIER,
	## En yakın kiralık binayı kendi loncana tut; target 1 ise rakip lonca tutar.
	LEASE,
	## amount: 0 hikâyeyi başa al, 1 sıradaki adımı yaşanmış say (seçimse target'taki cevapla), 2 sıradaki kapalı mekâna in (Story).
	STORY,
	## En yakın sıradan yuva: 0 seyrelt, 1 kalabalıklaştır; 2 yakındaki iki yuva arasında göç başlat ve yanına git (Herds).
	HERD,
}
enum Spot { PLACE, STATION, LAIR, NEST, EVENT, PLAYER, POND }
enum Answer { NONE, DONE, REFUSED, WRONG_KEY, NOT_NOW, NO_ROOM, LIMIT, DROPPED }

class Foe:
	var id := 0
	var creature := ""
	var beast: CreatureBrain
	var fighter: DummyBrain
	var skills: SkillBrain
	var body_left := 0


## Yetkili hesaplar; sunucu kapanınca unutulur.
var trusted: Dictionary[String, bool] = {}
## Hasar almayanlar ve stamina, öz, bekleme harcamayanlar: oyuncu numarası -> true.
var gods: Dictionary[int, bool] = {}
var unbound: Dictionary[int, bool] = {}
## Yaratıklar yerinde durur.
var is_still := false
var foes: Dictionary[int, Foe] = {}
## Takvim ya da hava değişti; istemcilere yeniden gönderilmeli.
var is_sky_changed := false
## Haritası bir anda değişenler; bütünü yeniden gönderilmeli.
var charted: Dictionary[int, bool] = {}

var _key := ""
var _balance: Node
var _random := RandomNumberGenerator.new()
## Bir sonraki adımın olaylarına eklenecekler.
var _events: Array[CombatEvent] = []


## key: sunucuyu açanın istemcisine süreç içinde verilen, her açılışta yeniden üretilen anahtar.
func _init(balance: Node, key: String) -> void:
	_balance = balance
	_key = key


static func new_key() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func is_trusted(world: GameWorld, id: int) -> bool:
	return world.players.has(id) and trusted.has(world.players[id].account)


func act(world: GameWorld, id: int, order: Order, amount: int = 0, target: int = 0, text: String = "") -> Answer:
	if not world.players.has(id) or world.players[id].account.is_empty():
		return Answer.REFUSED
	if order == Order.UNLOCK:
		if _key.is_empty() or text.sha256_text() != _key.sha256_text():
			return Answer.WRONG_KEY
		trusted[world.players[id].account] = true
		_prepare(world, id)
		return Answer.DONE
	if not is_trusted(world, id):
		return Answer.REFUSED
	return _do(world, id, order, amount, target, text)


func _do(world: GameWorld, id: int, order: Order, amount: int, target: int, text: String) -> Answer:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	match order:
		Order.HEAL:
			return _heal(world, id)
		Order.MEND:
			for item: Item in player.inventory.worn + player.inventory.bag:
				if item and item.def.wears_out():
					item.durability = 1.0
					item.ceiling = 1.0
			world.sync_gear(id)
		Order.GOD:
			_toggle(gods, id)
			if gods.has(id):
				world.combat.undying[id] = true
			else:
				world.combat.undying.erase(id)
		Order.FREE:
			_toggle(unbound, id)
		Order.DIE:
			if gods.has(id) or s.is_down():
				return Answer.NOT_NOW
			_events.append_array(world.combat.apply_sustained_damage(id, s.health + 1.0))
		Order.MONEY:
			player.money = clampi(player.money + amount, 0, MAX_MONEY)
			player.is_changed = true
		Order.LEVEL:
			_set_level(world, id, clampi(amount, 0, MAX_LEVEL))
		Order.COSMETICS:
			player.has_every_cosmetic = true
			player.is_profile_changed = true
			return Answer.DONE
		Order.PATH:
			return _set_path(world, id, target, amount)
		Order.GIVE:
			var def := ItemCatalog.shared(_balance).by_id(target)
			return _give(world, id, def, clampi(amount & 0xffff, 1, MAX_ITEMS), amount >> 16 & 3) if def else Answer.NOT_NOW
		Order.KIT:
			return _give_kit(world, id, text)
		Order.CLEAR_BAG:
			if world.economy.trade_of(id):
				return Answer.NOT_NOW
			# Efsanevi öz dünyada tektir; silinen eşyadaki doğaya döner.
			for item in player.inventory.bag:
				if item.has_legend():
					world.legends.release(world, item.legend, LegendMark.Deed.IDLE)
			player.inventory.bag.clear()
			world.sync_gear(id)
		Order.MOUNT:
			return Answer.DONE if world.mounts.grant(world, id, target) else Answer.LIMIT
		Order.CHART:
			player.chart.cells.fill(Chart.Cell.WALKED)
			for place in player.chart.stages.size():
				player.chart.stages[place] = maxi(player.chart.stages[place], Chart.Stage.RESEARCHED)
			charted[id] = true
		Order.GO:
			return _go(world, id, target, amount)
		Order.BRING:
			if target == id or not world.players.has(target):
				return Answer.NOT_NOW
			return _move(world, target, s.position + s.forward() * 2.0)
		Order.TIME:
			world.climate.day = posmod(amount, 24 * 60) / (24.0 * 60.0)
			is_sky_changed = true
		Order.SEASON:
			if target >= Climate.SEASONS.size():
				return Answer.NOT_NOW
			world.climate.set_season(target as Climate.Season)
			is_sky_changed = true
		Order.WEATHER:
			world.climate.hold(target - 1)
			is_sky_changed = true
		Order.EVENT:
			if target >= WorldEvents.KEYS.size():
				return Answer.NOT_NOW
			world.world_events.cancel(world)
			return Answer.DONE if world.world_events.start(world, target as WorldEvents.Kind, world.world_events.nearest_town(s.position)) \
					else Answer.NOT_NOW
		Order.EVENT_HURRY:
			return Answer.DONE if world.world_events.hurry() else Answer.NOT_NOW
		Order.EVENT_END:
			if world.world_events.now == null:
				return Answer.NOT_NOW
			world.world_events.finish(world, amount == 1)
		Order.EVENT_CANCEL:
			return Answer.DONE if world.world_events.cancel(world) else Answer.NOT_NOW
		Order.SPAWN:
			return _spawn(world, id, text, amount)
		Order.CLEAR_FOES:
			for foe: Foe in foes.values():
				_remove(world, foe)
		Order.STILL:
			is_still = not is_still
		Order.WAKE_NESTS:
			world.creatures.wake_all()
		Order.FILL_DUNGEONS:
			world.dungeons.energy.fill(1.0)
		Order.GUILD:
			return _own_guild(world, player)
		Order.SOLDIER:
			return _soldier(world, id, target == 1)
		Order.LEASE:
			return _lease(world, id, target == 1)
		Order.FORT:
			return _face_fort(world, id)
		Order.WANTED:
			return _accuse(world, id)
		Order.PARDON:
			_pardon(world, id)
		Order.TRUST:
			if target == id or not world.players.has(target) or world.players[target].account.is_empty():
				return Answer.NOT_NOW
			_toggle(trusted, world.players[target].account)
		Order.STORY:
			if amount == 0:
				world.story.restart(player)
			elif not (world.story.go_inside(world, id) if amount == 2 else world.story.skip(world, id, target)):
				return Answer.NOT_NOW
		Order.FIRST_STEPS:
			player.steps = 0
			player.is_growth_changed = true
		Order.RECIPES:
			player.lore.known.clear()
			player.lore.studied.clear()
			if amount == 1:
				player.lore.learn_all(RecipeBook.shared(_balance))
			player.is_growth_changed = true
			player.is_stall_changed = true
		Order.RENOWN:
			for station in world.layout.stations:
				player.lore.renown[station.town] = clampf(amount, 0.0, 100.0)
			player.is_stall_changed = true
		Order.ANIMAL:
			return _call_animals(world, id, text, amount)
		Order.HERD:
			return _move_herd(world, id, amount)
		Order.HIDDEN:
			return _show_hidden(world, id)
		_:
			return Answer.NOT_NOW
	return Answer.DONE


static func _toggle(marks: Dictionary, key: Variant) -> void:
	if not marks.erase(key):
		marks[key] = true


## Panelin gösterdiği durum.
func view(world: GameWorld, id: int, answer: Answer = Answer.NONE) -> Dictionary:
	var shown := {"answer": answer, "trusted": is_trusted(world, id)}
	if not shown.trusted:
		return shown
	shown.merge({"god": gods.has(id), "free": unbound.has(id), "still": is_still, "foes": foes.size(), "held": world.climate.held,
			"players": world.players.keys().map(func(one: int) -> Array: return [one, is_trusted(world, one)])})
	var event := world.world_events.now
	if event:
		shown.event = {"kind": event.kind, "phase": event.phase, "town": event.town,
				"left": maxi(0, ceili((event.ends_tick - world.combat.tick) * CombatRules.DT))}
	return shown


# ---- Oyuncu

## Test hesabı hazır gelir. Daha önce oynadıysa dokunulmaz.
func _prepare(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	if player.growth.path != 0 or player.growth.general > 0.0:
		return
	player.money = int(_balance.num("admin.money"))
	# Hazır hesap yeni gelen değildir; ilk adımlar panelden baştan başlatılır.
	player.steps = FirstSteps.ALL
	_set_level(world, id, int(_balance.num("admin.level")))
	_give_kit(world, id, "ready")


func _heal(world: GameWorld, id: int) -> Answer:
	var s := world.combat.fighters[id]
	if s.is_dead():
		return Answer.NOT_NOW
	if s.is_down():
		_events.append(world.combat.revive(id, id))
	s.wounds.fill(0.0)
	s.fatigue_ticks = 0
	s.chill = 0.0
	s.heat = 0.0
	s.effects = Effects.none()
	s.health = world.combat.defs[id].health
	_refresh(world, id)
	return Answer.DONE


func _refresh(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	s.stamina = world.combat.defs[id].stamina
	s.essence = world.combat.defs[id].essence
	s.exhausted = false
	s.cooldowns.fill(0)
	world.players[id].potion_ready.clear()


func _set_level(world: GameWorld, id: int, level: int) -> void:
	var player := world.players[id]
	var growth := player.growth
	var book := world.experience.book
	growth.general = maxf(0.0, book.general_xp_for(level) - player.chart.xp)
	growth.companion = book.xp_for(mini(level, book.cap))
	growth.xp.fill(book.xp_for(mini(level, book.cap)))
	# Harcanmış puan, artık verilmeyen seviyeden kalmasın.
	growth.surpass.fill(0)
	growth.craft.fill(0)
	if growth.mastery != 0 and not growth.is_mastery_open(book, growth.mastery, world.combat.rules.book):
		growth.mastery = 0
	world.sync_growth(id)


func _set_path(world: GameWorld, id: int, path: int, mastery: int) -> Answer:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	var book := world.combat.rules.book
	if book.path_of(path) == null or s.is_down():
		return Answer.NOT_NOW
	if mastery != 0 and not player.growth.is_mastery_open(world.experience.book, mastery, book, path):
		return Answer.NOT_NOW
	world.take_up(id, Vector2i(path, mastery))
	s.cooldowns.fill(0)
	return Answer.DONE


## Çantaya sığmayan ayağının dibine düşer.
func _give(world: GameWorld, id: int, def: ItemDef, count: int, quality: int) -> Answer:
	var player := world.players[id]
	if def.key == "map" or world.combat.fighters[id].is_down() or world.economy.trade_of(id):
		return Answer.NOT_NOW
	if def.is_legend:
		for kind in range(1, world.legends.all.size() + 1):
			var essence := world.legends.bring_out(kind)
			if essence:
				return _hand_over(world, player, id, essence)
		return Answer.LIMIT
	var answer := Answer.DONE
	while count > 0:
		var item := Item.create(def, 1.0, mini(count, def.stack))
		item.quality = quality
		count -= item.count
		if _hand_over(world, player, id, item) == Answer.DROPPED:
			answer = Answer.DROPPED
	return answer


func _hand_over(world: GameWorld, player: WorldPlayer, id: int, item: Item) -> Answer:
	var answer := Answer.DONE
	if world.load_of(player.inventory) + item.kg() / _balance.num("bag.capacity_kg") > 1.0 or not player.inventory.take(item, false):
		var at := world.combat.fighters[id].position + Vector3.FORWARD.rotated(Vector3.UP, _random.randf_range(0.0, TAU)) * 1.2
		at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
		world.objects.drop_item(item, at, world.combat.tick)
		answer = Answer.DROPPED
	world.sync_gear(id)
	return answer


func _give_kit(world: GameWorld, id: int, kit: String) -> Answer:
	if not _balance.keys("admin.kits").has(kit):
		return Answer.NOT_NOW
	var answer := Answer.DONE
	for row: Array in _balance.list("admin.kits.%s.items" % kit):
		var given := _give(world, id, ItemCatalog.shared(_balance).by_key(row[0]), int(row[1]), int(_balance.num("admin.kits.%s.quality" % kit)))
		if given != Answer.DONE:
			answer = given
	return answer


# ---- Yer

const FORT_VIEW := 14.0


## Düzlük uzakta bulunduysa oyuncu kapının önüne alınır.
func _face_fort(world: GameWorld, id: int) -> Answer:
	var s := world.combat.fighters[id]
	if s.is_down() or world.combat.held.has(id):
		return Answer.NOT_NOW
	var fort := world.buildings.raise_fort(world, id, _rival_guild(world).id)
	if fort == null:
		return Answer.NO_ROOM
	var away := s.position - fort.origin
	away.y = 0.0
	if away.length() <= FORT_VIEW:
		return Answer.DONE
	s.yaw = atan2(away.x, away.z)
	return _move(world, id, fort.origin + away.normalized() * FORT_VIEW)


func _go(world: GameWorld, id: int, spot: int, index: int) -> Answer:
	var layout := world.layout
	match spot:
		Spot.PLACE:
			if index < layout.places.size():
				return _move(world, id, layout.places[index].position)
		Spot.STATION:
			if index < layout.stations.size() and layout.stations[index].room < 0:
				return _move(world, id, layout.stations[index].position + layout.stations[index].facing * 1.6)
		Spot.LAIR:
			if index < layout.lairs.size() and not layout.lairs[index].is_tale:
				var lair := layout.lairs[index]
				return _move(world, id, lair.position + (lair.facing * 2.0 if lair.is_closed() else Vector3.BACK * lair.radius))
		Spot.NEST:
			if index < layout.camps.size():
				return _move(world, id, layout.camps[index].spots[0] + Vector3.BACK * 12.0)
		Spot.EVENT:
			if world.world_events.now:
				return _move(world, id, world.world_events.now.at + Vector3.BACK * 14.0)
		Spot.POND:
			if index < layout.ponds.size():
				return _move(world, id, _fishing_shore(world, layout.ponds[index]))
		Spot.PLAYER:
			if index != id and world.players.has(index):
				return _move(world, id, world.combat.fighters[index].position + Vector3.BACK * 2.0)
	return Answer.NOT_NOW


## Olta atılabilen bir kıyı; göletin balığı tükendiyse güney kıyısı.
func _fishing_shore(world: GameWorld, pond: RegionLayout.Pond) -> Vector3:
	var out := Vector3.BACK
	for site in world.nodes.active:
		var spot := world.layout.sites[site]
		if spot.kind == ResourceNodes.FISH and spot.position.distance_to(pond.position) < pond.radius:
			out = pond.position.direction_to(spot.position)
			break
	return pond.position + out * (pond.radius - 0.6)


## Odadaki oyuncu önce odadan çıkar; nezarettekini yerleşim bırakmaz.
func _move(world: GameWorld, id: int, at: Vector3) -> Answer:
	var s := world.combat.fighters[id]
	if s.is_down() or world.combat.held.has(id) or world.layout.arena.is_in_room(at):
		return Answer.NOT_NOW
	if s.crew != 0:
		world.engines.leave(world, world.engines.all[s.crew])
	world.domains.leave(id, world)
	var arena := world.layout.arena
	var limit := arena.half_extent - 1.0
	at = Vector3(clampf(at.x, -limit, limit), 0, clampf(at.z, -limit, limit))
	at.y = arena.base_height(at.x, at.z)
	if s.action != FighterState.Action.FREE:
		s.start(FighterState.Action.FREE, 0)
	Domains.place(world, id, at, s.yaw)
	s.position.y = arena.ground_height(s.position + Vector3.UP * 0.5)
	return Answer.DONE


# ---- Düşman

## Çağrılan hayvan önünde, az uzakta belirir; ölünce yerine yenisi gelmez.
func _call_animals(world: GameWorld, id: int, kind: String, amount: int) -> Answer:
	var s := world.combat.fighters[id]
	if not Wildlife.kinds(_balance).has(kind) or world.players[id].room >= 0:
		return Answer.NOT_NOW
	for i in clampi(amount, 1, 10):
		if world.wildlife.place(world, kind, s.position + s.forward().rotated(Vector3.UP, 0.25 * (i - amount * 0.5)) * 14.0) == null:
			return Answer.LIMIT
	return Answer.DONE


func _move_herd(world: GameWorld, id: int, amount: int) -> Answer:
	var at := world.combat.fighters[id].position
	var herd := world.herds.nearest(at)
	if herd == null or world.players[id].room >= 0:
		return Answer.NOT_NOW
	if amount < 2:
		world.herds.force(herd, _balance.num("herds.crowd") if amount == 1 else 0.0)
		return Answer.DONE
	if world.combat.fighters[id].is_down() or world.combat.held.has(id):
		return Answer.NOT_NOW
	var spot := world.herds.force_trek(world, at)
	return _move(world, id, spot.home + Vector3.BACK * 25.0) if spot else Answer.NOT_NOW


func _show_hidden(world: GameWorld, id: int) -> Answer:
	var nearest := Vector3.INF
	for site in world.nodes.active:
		if world.nodes.active[site].level > 0:
			world.nodes.active[site].finders[id] = true
			var at := world.layout.sites[site].position
			if at.distance_to(world.combat.fighters[id].position) < nearest.distance_to(world.combat.fighters[id].position):
				nearest = at
	return _move(world, id, nearest + Vector3.BACK * 1.2) if nearest.is_finite() else Answer.NOT_NOW


static func creatures(balance: Node) -> PackedStringArray:
	var found: PackedStringArray = []
	for key in balance.keys("creatures"):
		if balance.has_value("creatures.%s.pool" % key):
			found.append(key)
	return found


func _spawn(world: GameWorld, id: int, creature: String, count: int) -> Answer:
	if not creature in [DUMMY, RIVAL] and not creatures(_balance).has(creature):
		return Answer.NOT_NOW
	var s := world.combat.fighters[id]
	for i in clampi(count, 1, 10):
		if foes.size() >= int(_balance.num("admin.max_foes")):
			return Answer.LIMIT
		var foe := Foe.new()
		foe.id = FIRST_ID
		while foes.has(foe.id):
			foe.id += 1
		foe.creature = creature
		# Kukla dibinde, ötekiler hazırlanacak kadar uzakta.
		var ahead := s.forward() * (3.0 if creature == DUMMY else 9.0) + s.forward().cross(Vector3.UP) * (i - (count - 1) * 0.5) * 2.0
		var at := world.layout.arena.push_out(s.position + ahead, 0.6, 2.0)
		at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
		var def := world.combat.defs[id] if creature == RIVAL else FighterDef.load_from(_balance, creature)
		var body := world.combat.add_fighter(foe.id, def, at, s.yaw + PI)
		if creature == RIVAL:
			foe.fighter = DummyBrain.new(_balance, at)
			foe.skills = SkillBrain.new(_balance)
			body.path = s.path
			body.mastery = s.mastery
			body.edges = s.edges.duplicate()
			body.brawl = s.brawl
		elif creature == DUMMY:
			foe.fighter = DummyBrain.new(_balance, at)
			foe.fighter.set_mode(DummyBrain.Mode.STILL)
			world.combat.undying[foe.id] = true
		else:
			foe.beast = CreatureBrain.new(_balance, creature, at, _random)
			body.party = Creatures.PARTY
		foes[foe.id] = foe
	# Aynı türden getirilenler bir sürüdür.
	var band: Array[CreatureBrain] = []
	for foe: Foe in foes.values():
		if foe.beast and foe.creature == creature:
			band.append(foe.beast)
	CreatureBrain.band(band)
	return Answer.DONE


func _remove(world: GameWorld, foe: Foe) -> void:
	foes.erase(foe.id)
	world.combat.remove_fighter(foe.id)


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	var people: Array[FighterState] = []
	for id in world.players:
		if not world.combat.fighters[id].is_down() and not world.combat.is_hidden(world.combat.fighters[id]):
			people.append(world.combat.fighters[id])
	for foe: Foe in foes.values():
		if foe.body_left > 0:
			continue
		var me := world.combat.fighters[foe.id]
		if foe.beast:
			foe.beast.senses = world.senses
			inputs[foe.id] = foe.beast.think(me, world.combat.defs[foe.id], people, world.layout.arena)
			continue
		var target: FighterState = null
		for s in people:
			if target == null or s.position.distance_to(me.position) < target.position.distance_to(me.position):
				target = s
		if target:
			if foe.creature == RIVAL:
				# Nereye gidilse peşinden gelir.
				foe.fighter.home = target.position
			inputs[foe.id] = foe.fighter.think(me, target)
			if foe.skills:
				foe.skills.add_to(inputs[foe.id], me, world.combat.defs[foe.id], target, world.combat.rules)
	if is_still:
		for id: int in inputs.keys():
			if world.combat.fighters[id].party == Creatures.PARTY or foes.has(id):
				inputs.erase(id)


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.DIED and foes.has(event.target) and foes[event.target].body_left == 0:
			var foe := foes[event.target]
			foe.body_left = CombatRules.to_ticks(_balance.num("creatures.body_s"))
			if foe.beast:
				world.creatures.spill(foe.creature, foe.id)
	for foe: Foe in foes.values():
		if foe.body_left > 0:
			foe.body_left -= 1
			if foe.body_left == 0:
				_remove(world, foe)
	for id: int in gods.keys():
		if world.players.has(id):
			world.combat.fighters[id].wounds.fill(0.0)
		else:
			gods.erase(id)
	for id: int in unbound.keys():
		if not world.players.has(id):
			unbound.erase(id)
		elif not world.combat.fighters[id].is_down():
			_refresh(world, id)
	events.append_array(_events)
	_events.clear()


# ---- Toplum

## Kâtibe uğramadan lonca; zaten loncası varsa kasasını doldurur.
func _own_guild(world: GameWorld, player: WorldPlayer) -> Answer:
	var guilds := world.society.hall.guilds
	var guild := guilds.of(player.account)
	if guild == null:
		var name := OWN_GUILD
		var number := 2
		while not guilds.is_name_free(name):
			name = "%s %d" % [OWN_GUILD, number]
			number += 1
		guild = guilds.found(name, player.account, world.combat.tick)
		player.tell(Note.GUILD_FOUNDED)
	guild.purse += int(_balance.num("admin.money"))
	world.economy.refresh_stalls(world, "registry")
	return Answer.DONE


## Kale onundur; lideri hiç bağlanmayan bir hesaptır.
func _rival_guild(world: GameWorld) -> Guilds.Guild:
	var guilds := world.society.hall.guilds
	var guild := guilds.by_name(RIVAL_GUILD)
	return guild if guild else guilds.found(RIVAL_GUILD, RIVAL_ACCOUNT, world.combat.tick)


## Ücretsiz asker: kendi loncanınki peşine takılır, rakibinki önünde nöbete durur. Maaşı kasadan sürer.
func _soldier(world: GameWorld, id: int, is_rival: bool) -> Answer:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	if s.is_down() or world.combat.held.has(id) or player.room >= 0:
		return Answer.NOT_NOW
	var guild: Guilds.Guild = _rival_guild(world) if is_rival else world.society.hall.guilds.of(player.account)
	if guild == null:
		_own_guild(world, player)
		guild = world.society.hall.guilds.of(player.account)
	if world.soldiers.of(guild.id).size() >= int(_balance.num("soldiers.per_guild")):
		return Answer.LIMIT
	guild.purse += int(_balance.num("soldiers.wage")) * 3
	var away := 6.0 if is_rival else 1.5
	var one := world.soldiers.enlist(world, guild.id, RIVAL_ACCOUNT if is_rival else player.account, s.position + s.forward() * away, s.yaw + (PI if is_rival else 0.0))
	one.is_following = not is_rival
	world.economy.refresh_stalls(world, "registry")
	return Answer.DONE


## En yakın boş kiralık bina, depozitosu ve iki günlük kirası ödenmiş olarak.
func _lease(world: GameWorld, id: int, is_rival: bool) -> Answer:
	var player := world.players[id]
	if world.leases.all.is_empty():
		return Answer.NOT_NOW
	var guild: Guilds.Guild = _rival_guild(world) if is_rival else world.society.hall.guilds.of(player.account)
	if guild == null:
		_own_guild(world, player)
		guild = world.society.hall.guilds.of(player.account)
	return Answer.DONE if world.leases.grant(world, guild, world.combat.fighters[id].position) else Answer.LIMIT


## En yakın yerleşim onu görülmüş bir cinayetten arar.
func _accuse(world: GameWorld, id: int) -> Answer:
	var station := world.layout.station_near(world.combat.fighters[id].position, INF, GUARD_DESK)
	if station < 0:
		return Answer.NOT_NOW
	world.society.justice.law.witness(world.layout.stations[station].town, Law.Crime.MURDER, world.players[id].account, "",
			world.layout.place_name_at(world.combat.fighters[id].position), world.climate.days, world.combat.tick)
	world.players[id].tell(Note.WANTED)
	world.economy.refresh_stalls(world, "guard")
	return Answer.DONE


func _pardon(world: GameWorld, id: int) -> void:
	var account := world.players[id].account
	var law := world.society.justice.law
	law.cases.assign(law.cases.filter(func(one: Law.Case) -> bool: return one.accused != account))
	for town in law.exiles:
		law.exiles[town].erase(account)
	if law.sentences.has(account):
		world.society.justice.release(world, account)
	world.economy.refresh_stalls(world, "guard")
