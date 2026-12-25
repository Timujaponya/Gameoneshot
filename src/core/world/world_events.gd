class_name WorldEvents
extends RefCounted
## Dünya olayları (B18): ejderha, akın, kıtlık, ortak yapı. Sonucu beş yolun olaya göre ağırlıklı katkısı belirler;
## ödül kesesi sabittir ve katılımcıyla büyümez. Boss ganimeti bundan ayrı, kendi sabit havuzudur (B10).

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const FIRST_ID := 4300
const LAST_ID := 4399
const SECOND := 60
const BOARD: Array[String] = ["board"]
const KEYS: Array[String] = ["drake", "raid", "shortage", "tower"]
enum Kind { DRAKE, RAID, SHORTAGE, TOWER }
## RUMOR: akın toplanıyor, henüz yola çıkmadı.
enum Phase { RUMOR, ACTIVE }
enum Way { COMBAT, LOGISTICS, PRODUCTION, EXPLORATION, DIPLOMACY }
enum Tale { DRAKE_SLAIN, DRAKE_LEFT, RAID_BROKEN, TOWN_SACKED, SHORTAGE_ENDED, SHORTAGE_LOST, TOWER_RAISED, TOWER_LEFT, FOLK_DIED,
		## place: özün adı.
		LEGEND_FOUND, LEGEND_TAKEN, LEGEND_RETURNED }

## Yağmacının yerleşime zarar verdiği uzaklık, meydandan.
const SACK_RANGE := 13.0


class Foe:
	var id := 0
	var creature := ""
	var brain: CreatureBrain
	var body_left := 0
	## Yerleşimin yolunda vardığı nokta.
	var leg := 0


class Happening:
	var kind := Kind.RAID
	var phase := Phase.ACTIVE
	## Olayın yerleşimi; ejderhada en yakını.
	var town := ""
	var at := Vector3.ZERO
	var ends_tick := 0
	## İstenen malın değeri ve şimdiye dek getirilen.
	var needed := 0
	var done := 0
	var item := ""
	## Yağmacıların yerleşime verdiği zarar, 0-1.
	var loss := 0.0
	var foes_left := 0
	## Hesap -> Way sırasıyla ham katkı.
	var scores: Dictionary[String, PackedFloat32Array] = {}
	## Yerini bulanlar ve başka yerleşimden yardım isteyenler.
	var finders: Array[String] = []
	var pleaders: Array[String] = []


var now: Happening
var history: Chronicle
var foes: Dictionary[int, Foe] = {}
## Sıradaki olayın adımı.
var next_tick := 0
var calm_until := 0
## Ejderha yenilmezse ardından gelen akının yerleşimi.
var threatened := ""
## Sunucuyu açanın istediği ilk olay (Kind); yoksa -1.
var wanted := -1

var _balance: Node
var _layout: RegionLayout
var _random := RandomNumberGenerator.new()
var _towns: Dictionary[String, Vector3] = {}


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	_layout = layout
	_random.seed = random_seed + 17
	history = Chronicle.new(int(num("history")))
	for station in layout.stations:
		if station.kind == "board" and station.town:
			for place in layout.places:
				if place.name == station.town:
					_towns[station.town] = layout.way_into(station.town)[-1]
	next_tick = _gap()


func num(key: String) -> float:
	return _balance.num("events." + key)


func _ticks(key: String) -> int:
	return CombatRules.to_ticks(num(key))


func _gap() -> int:
	return roundi(_ticks("every_s") * _random.randf_range(0.7, 1.3))


## Yağmacılar yola çıktıysa sakinler evinden çıkmaz.
func is_town_in_danger(town: String) -> bool:
	return now != null and now.kind == Kind.RAID and now.town == town and now.phase == Phase.ACTIVE


func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for foe: Foe in foes.values():
		if foe.body_left == 0:
			found.append(world.combat.fighters[foe.id])
	return found


# ---- Akış

func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if foes.has(event.target):
			if event.type == Type.HIT and now:
				_credit(world, world.combat.lord_of(event.source), Way.COMBAT, event.damage * num("damage_points"))
			elif event.type == Type.DIED:
				_fall(world, foes[event.target])
	for foe: Foe in foes.values():
		if foe.body_left > 0:
			foe.body_left -= 1
			if foe.body_left == 0:
				_remove_foe(world, foe)
	if world.combat.tick % SECOND != 0:
		return
	if now == null:
		if world.combat.tick >= next_tick and not world.players.is_empty():
			start(world, _choose_kind(world) if wanted < 0 else wanted as Kind)
			wanted = -1
		return
	_watch(world)


func _choose_kind(world: GameWorld) -> Kind:
	if threatened:
		return Kind.RAID
	var chances: Array[float] = []
	for key in KEYS:
		chances.append(num(key + ".chance"))
	if world.combat.tick < calm_until:
		chances[Kind.RAID] = 0.0
	if not _layout.works.any(func(work: RegionLayout.Work) -> bool: return not work.is_raised):
		chances[Kind.TOWER] = 0.0
	if not _layout.has_every_zone():
		chances[Kind.DRAKE] = 0.0
	return _random.rand_weighted(PackedFloat32Array(chances)) as Kind


func start(world: GameWorld, kind: Kind, town: String = "") -> bool:
	if now or _towns.is_empty():
		return false
	var one := Happening.new()
	one.kind = kind
	one.town = town
	if town.is_empty():
		one.town = threatened if threatened else _towns.keys()[_random.randi_range(0, _towns.size() - 1)]
	if kind == Kind.TOWER:
		var open := _layout.works.filter(func(work: RegionLayout.Work) -> bool: return not work.is_raised and (town.is_empty() or work.town == town))
		if open.is_empty():
			return false
		one.town = open[_random.randi_range(0, open.size() - 1)].town
	one.at = _towns[one.town]
	one.ends_tick = world.combat.tick + _ticks(KEYS[kind] + ".life_s")
	one.needed = int(num(KEYS[kind] + ".needed"))
	now = one
	match kind:
		Kind.DRAKE:
			one.at = _wild_place(world)
			one.town = nearest_town(one.at)
			_spawn(world, "drake", one.at)
			for id in world.players:
				world.players[id].tell_place(Note.EVENT_DRAKE, _place_near(one.at), 0)
			world.folk.hear_event(world, "", kind, _layout.places[_place_near(one.at)].name, 0.8)
		Kind.RAID:
			threatened = ""
			one.phase = Phase.RUMOR
			var warning := num("raid.warn_s") * (num("raid.tower_warn") if has_tower(one.town) else 1.0)
			one.ends_tick = world.combat.tick + CombatRules.to_ticks(warning)
			one.at = _muster_place(one.town)
			for i in int(num("raid.count")):
				_spawn(world, _raider(i), one.at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / num("raid.count")) * 3.0)
			world.folk.warn_friends(world, one.town, ceili(warning / 60.0))
			world.folk.hear_event(world, one.town, kind, one.town, 0.9)
		Kind.SHORTAGE:
			var wants: Array = _balance.list("events.shortage.items")
			one.item = wants[_random.randi_range(0, wants.size() - 1)]
			world.folk.hear_event(world, one.town, kind, one.town, 1.0)
		Kind.TOWER:
			world.folk.hear_event(world, one.town, kind, one.town, 1.0)
	if kind != Kind.DRAKE:
		var notes: Array[Note] = [Note.EVENT_DRAKE, Note.EVENT_RAID, Note.EVENT_SHORTAGE, Note.EVENT_TOWER]
		_tell_town(world, one.town, notes[kind])
	world.economy.refresh_stalls(world, "board")
	return true


func has_tower(town: String) -> bool:
	return _layout.works.any(func(work: RegionLayout.Work) -> bool: return work.is_raised and work.town == town)


## Saniyede bir: yerini bulanlar, süre, yağma, ulaşılan hedef.
func _watch(world: GameWorld) -> void:
	if now.kind == Kind.DRAKE or now.kind == Kind.RAID:
		for id in world.players:
			var account := world.players[id].account
			if account and not now.finders.has(account) and now.phase == (Phase.RUMOR if now.kind == Kind.RAID else Phase.ACTIVE) \
					and world.combat.fighters[id].position.distance_to(now.at) < num("find_range"):
				now.finders.append(account)
				# İlk bulan haberi getirendir; sonrakiler azını alır.
				_credit(world, id, Way.EXPLORATION, num("find_points") / now.finders.size())
	var is_over := world.combat.tick >= now.ends_tick
	match now.kind:
		Kind.DRAKE:
			if now.foes_left == 0:
				finish(world, true)
			elif is_over:
				finish(world, false)
		Kind.RAID:
			if now.foes_left == 0:
				finish(world, true)
			elif now.phase == Phase.RUMOR:
				if is_over:
					now.phase = Phase.ACTIVE
					now.ends_tick = world.combat.tick + _ticks("raid.life_s")
					_tell_town(world, now.town, Note.EVENT_RAID_COMES)
					world.economy.refresh_stalls(world, "board")
			else:
				_march(world)
				if now.loss >= 1.0 or is_over:
					finish(world, now.loss < 1.0)
		_:
			if now.done >= now.needed:
				finish(world, true)
			elif is_over:
				finish(world, false)


## Çete yerleşimin kapısından meydana yürür. Meydandaki her yağmacı zarar verir; toplanan erzak zararı azaltır.
func _march(world: GameWorld) -> void:
	var way := _layout.way_into(now.town)
	var square := way[-1]
	var inside := 0
	for foe: Foe in foes.values():
		if foe.body_left > 0:
			continue
		var at := world.combat.fighters[foe.id].position
		while foe.leg < way.size() - 1 and at.distance_to(way[foe.leg]) < 6.0:
			foe.leg += 1
		if at.distance_to(square) < SACK_RANGE:
			foe.leg = way.size() - 1
			inside += 1
		foe.brain.home = way[foe.leg]
	now.loss += inside / num("raid.sack_s") * (1.0 - 0.5 * minf(1.0, float(now.done) / now.needed))


## Akın beklemeden yola çıkar; başka olayda ya da yoldayken false (Admin).
func hurry() -> bool:
	if now == null or now.kind != Kind.RAID or now.phase != Phase.RUMOR:
		return false
	now.ends_tick = 0
	return true


## Olay hiç olmamış gibi kalkar; ödül ve ceza yoktur (Admin).
func cancel(world: GameWorld) -> bool:
	if now == null:
		return false
	now = null
	next_tick = world.combat.tick + _gap()
	for foe: Foe in foes.values():
		_remove_foe(world, foe)
	world.economy.refresh_stalls(world, "board")
	return true


func finish(world: GameWorld, is_won: bool) -> void:
	var one := now
	now = null
	next_tick = world.combat.tick + _gap()
	var place := one.town
	var best := ""
	var best_score := 0.0
	for account in one.scores:
		if score_of(one, account) > best_score:
			best = account
			best_score = score_of(one, account)
	match one.kind:
		Kind.DRAKE:
			place = _layout.places[_place_near(one.at)].name
			if is_won:
				calm_until = world.combat.tick + _ticks("calm_s")
			else:
				threatened = one.town
				next_tick = world.combat.tick + _ticks("raid_after_s")
		Kind.RAID:
			if not is_won:
				_sack(world, one.town)
		Kind.SHORTAGE:
			if is_won:
				_stock(world, one)
			else:
				world.folk.lose_one(world, one.town)
		Kind.TOWER:
			if is_won:
				for i in _layout.works.size():
					if _layout.works[i].town == one.town and not _layout.works[i].is_raised:
						_raise(world, i)
	for id: int in foes.keys():
		if foes[id].body_left == 0:
			_remove_foe(world, foes[id])
	history.append_line(world.climate.days, one.kind * 2 + int(not is_won), _name_of(world, best) if is_won else "", place)
	if is_won:
		_reward(world, one)
	var is_big := one.kind == Kind.DRAKE
	for id in world.players:
		if is_big or world.combat.fighters[id].position.distance_to(_towns[one.town]) < num("news_range") or one.scores.has(world.players[id].account):
			world.players[id].tell(Note.EVENT_WON if is_won else Note.EVENT_LOST, null, one.kind)
	world.economy.refresh_stalls(world, "board")


## Kalıcı yapı yükselir; istemciler aynısını kendi dünyasına diker.
func _raise(world: GameWorld, index: int) -> void:
	_layout.raise_work(index)
	for id in world.players:
		world.players[id].tell(Note.WORK_STANDS, null, index)


## Yeni bağlanana ayakta olan yapılar.
func tell_works(player: WorldPlayer) -> void:
	for i in _layout.works.size():
		if _layout.works[i].is_raised:
			player.tell(Note.WORK_STANDS, null, i)


## Yağmalanan yerleşimin tezgâhı boşalır; fiyatı stoktan kendiliğinden yükselir, zamanla düzelir.
func _sack(world: GameWorld, town: String) -> void:
	for station in world.economy.merchants:
		if _layout.stations[station].town == town:
			for good: Merchant.Good in world.economy.merchants[station].goods.values():
				good.stock = floori(good.stock * num("raid.left_stock"))
	world.economy.refresh_stalls(world, "merchant")


func _stock(world: GameWorld, one: Happening) -> void:
	for station in world.economy.merchants:
		if _layout.stations[station].town == one.town:
			for key: String in world.economy.merchants[station].goods:
				var good := world.economy.merchants[station].goods[key]
				good.stock = maxi(good.stock, good.target)
	world.economy.refresh_stalls(world, "merchant")


# ---- Katkı ve ödül

## Ham puan; ağırlık olayın türüne göredir.
func _credit(world: GameWorld, id: int, way: Way, points: float) -> void:
	if now == null or not world.players.has(id) or world.players[id].account.is_empty() or points <= 0.0:
		return
	var row: PackedFloat32Array = now.scores.get(world.players[id].account, PackedFloat32Array([0, 0, 0, 0, 0]))
	row[way] += points
	now.scores[world.players[id].account] = row


func score_of(one: Happening, account: String) -> float:
	var weights: Array = _balance.list("events.%s.weights" % KEYS[one.kind])
	var total := 0.0
	if one.scores.has(account):
		for way in Way.size():
			total += one.scores[account][way] * weights[way]
	return total


## Anlamlı katılım temel, yüksek katkı ek ödül alır; kese bölüşülür, kalabalık onu büyütmez.
func _reward(world: GameWorld, one: Happening) -> void:
	var purse := num(KEYS[one.kind] + ".purse")
	var joined := one.scores.keys().filter(func(account: String) -> bool: return score_of(one, account) >= num("base_at"))
	var leading := joined.filter(func(account: String) -> bool: return score_of(one, account) >= num("extra_at"))
	for account: String in joined:
		var sum := minf(num("base"), purse * 0.6 / joined.size())
		if leading.has(account):
			sum += minf(num("extra"), purse * 0.4 / leading.size())
		world.pay(account, roundi(sum), Note.EVENT_REWARD)
		world.folk.thank(one.town, account, world.climate.days)


func act(world: GameWorld, id: int, op: Op, bag_index: int, amount: int) -> bool:
	var player := world.players[id]
	var station := _layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), BOARD)
	if now == null or station < 0 or player.account.is_empty():
		return false
	var town := _layout.stations[station].town
	if op == Op.EVENT_PLEAD:
		# Başka bir yerleşimi yardıma razı etmek; herkes bir olayda bir kez.
		if town == now.town or now.needed == 0 or now.pleaders.has(player.account):
			return false
		now.pleaders.append(player.account)
		now.done = mini(now.needed, now.done + ceili(now.needed * num("plead_share")))
		_credit(world, id, Way.DIPLOMACY, num("plead_points"))
		player.tell(Note.EVENT_PLEDGED)
		world.economy.refresh_stalls(world, "board")
		return true
	var item := player.inventory.in_bag(bag_index)
	if town != now.town or item == null or amount <= 0 or amount > item.count or not accepts(item, now.kind, now.item, _balance):
		return false
	var worth := maxi(1, roundi(Worth.of(item, _balance)))
	var used := mini(amount, ceili((now.needed - now.done) / float(worth)))
	if used <= 0:
		return false
	player.inventory.remove_from_bag(bag_index, used)
	now.done = mini(now.needed, now.done + worth * used)
	_credit(world, id, Way.PRODUCTION if RecipeBook.shared(_balance).for_item(item.def.key) else Way.LOGISTICS, worth * used * num("value_points"))
	player.tell(Note.EVENT_GIVEN, item.def, roundi(100.0 * now.done / now.needed))
	world.sync_gear(id)
	world.economy.refresh_stalls(world, "board")
	return true


## Olayın kabul ettiği mal; istemci çantayı aynı ölçüyle süzer.
static func accepts(item: Item, kind: int, wanted: String, balance: Node) -> bool:
	if item.is_starter or item.def.value <= 0 or item.has_legend():
		return false
	if kind == Kind.SHORTAGE:
		return item.def.key == wanted
	return kind != Kind.DRAKE and balance.list("events.%s.items" % KEYS[kind]).has(item.def.key)


# ---- Yaratıkları

## Akının i. kişisi: başta reisi, ardında karışık çete.
func _raider(i: int) -> String:
	return "raid_chief" if i == 0 else Creatures.member_of(_balance, "raider", i - 1)


func _spawn(world: GameWorld, creature: String, at: Vector3) -> void:
	var foe := Foe.new()
	foe.id = FIRST_ID
	while foes.has(foe.id):
		foe.id += 1
	foe.creature = creature
	at = _layout.arena.push_out(at, 0.6, 2.0)
	at.y = _layout.arena.base_height(at.x, at.z)
	foe.brain = CreatureBrain.new(_balance, creature, at, _random)
	foe.brain.hurries = true
	foes[foe.id] = foe
	now.foes_left += 1
	world.combat.add_fighter(foe.id, FighterDef.load_from(_balance, creature), at, _random.randf_range(-PI, PI))
	world.combat.fighters[foe.id].party = Creatures.PARTY
	var band: Array[CreatureBrain] = []
	for one: Foe in foes.values():
		band.append(one.brain)
	CreatureBrain.band(band)


func think(world: GameWorld, inputs: Dictionary[int, CombatInput], seen: Array[FighterState]) -> void:
	for foe: Foe in foes.values():
		if foe.body_left == 0:
			foe.brain.senses = world.senses
			inputs[foe.id] = foe.brain.think(world.combat.fighters[foe.id], world.combat.defs[foe.id], seen, _layout.arena)


func _fall(world: GameWorld, foe: Foe) -> void:
	if foe.body_left > 0:
		return
	foe.body_left = CombatRules.to_ticks(_balance.num("creatures.body_s"))
	world.creatures.spill(foe.creature, foe.id)
	if now:
		now.foes_left -= 1


func _remove_foe(world: GameWorld, foe: Foe) -> void:
	foes.erase(foe.id)
	world.combat.remove_fighter(foe.id)


# ---- Yerler

func nearest_town(at: Vector3) -> String:
	var best := ""
	for town in _towns:
		if best.is_empty() or _towns[town].distance_to(at) < _towns[best].distance_to(at):
			best = town
	return best


func _place_near(at: Vector3) -> int:
	var best := 0
	for i in _layout.places.size():
		if _layout.places[i].position.distance_to(at) < _layout.places[best].position.distance_to(at):
			best = i
	return best


## Kırmızı ya da siyah bölgede, yerleşimden ve yuvadan uzak açık bir yer.
func _wild_place(world: GameWorld) -> Vector3:
	var half := _layout.arena.half_extent - 25.0
	var best := Vector3.ZERO
	for i in 400:
		var at := Vector3(_random.randf_range(-half, half), 0, _random.randf_range(-half, half))
		at.y = _layout.arena.base_height(at.x, at.z)
		best = at
		if world.risk.at(at) >= 2 and _layout.arena.push_out(at, 5.0, 3.0).distance_to(at) < 0.01 and _layout.station_near(at, 40.0) < 0 \
				and not _layout.camps.any(func(camp: RegionLayout.Camp) -> bool: return camp.spots[0].distance_to(at) < 30.0):
			return at
	return best


## Çete kapının dışında, yolun geldiği yönde toplanır.
func _muster_place(town: String) -> Vector3:
	var way := _layout.way_into(town)
	var out := (way[0] - way[mini(1, way.size() - 1)]).slide(Vector3.UP).normalized()
	var far := maxf(way[-1].distance_to(way[0]) + 25.0, num("raid.muster_range")) - way[-1].distance_to(way[0])
	var best := _towns[town]
	for i in 60:
		var at := way[0] + out.rotated(Vector3.UP, _random.randf_range(-0.6, 0.6)) * far
		at.y = _layout.arena.base_height(at.x, at.z)
		best = at
		if _layout.arena.push_out(at, 3.0, 2.0).distance_to(at) < 0.01:
			return at
	return best


func _tell_town(world: GameWorld, town: String, note: Note) -> void:
	var place := maxi(0, _layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == town))
	for id in world.players:
		if world.combat.fighters[id].position.distance_to(_towns[town]) < num("news_range"):
			world.players[id].tell_place(note, place, 0)


static func _name_of(world: GameWorld, account: String) -> String:
	var player := world.find_account(account) if account else null
	return player.sheet.name if player and player.sheet else ""


# ---- Pano ve kayıt

func view(world: GameWorld, player: WorldPlayer, town: String) -> Dictionary:
	var shown := {"history": history.lines.map(func(line: Chronicle.Line) -> Array: return [line.day, line.tale, line.who, line.place])}
	if now:
		shown.now = {"kind": now.kind, "phase": now.phase, "town": now.town, "here": now.town == town, "left": ceili((now.ends_tick - world.combat.tick) * CombatRules.DT),
				"done": now.done, "needed": now.needed, "item": now.item, "loss": now.loss, "foes": now.foes_left,
				"place": _layout.places[_place_near(now.at)].name if now.kind == Kind.DRAKE else now.town,
				"mine": score_of(now, player.account), "base_at": num("base_at"), "extra_at": num("extra_at"),
				"pleaded": now.pleaders.has(player.account)}
	return shown


func to_data(tick: int) -> Dictionary:
	var data := {"history": history.to_data(), "next": next_tick - tick, "calm": maxi(0, calm_until - tick), "threatened": threatened,
			"raised": _layout.works.filter(func(work: RegionLayout.Work) -> bool: return work.is_raised).map(func(work: RegionLayout.Work) -> String: return work.town)}
	if now:
		var scores := {}
		for account in now.scores:
			scores[account] = Array(now.scores[account])
		data.now = {"kind": KEYS[now.kind], "phase": now.phase, "town": now.town, "at": [now.at.x, now.at.y, now.at.z], "left": now.ends_tick - tick,
				"needed": now.needed, "done": now.done, "item": now.item, "loss": now.loss, "foes": now.foes_left, "scores": scores,
				"finders": now.finders, "pleaders": now.pleaders}
	return data


func apply_data(data: Dictionary, world: GameWorld) -> void:
	var tick := world.combat.tick
	if data.is_empty():
		return
	history.apply_data(data.history)
	next_tick = tick + int(data.next)
	calm_until = tick + int(data.calm)
	threatened = data.threatened if _towns.has(data.threatened) else ""
	for i in _layout.works.size():
		if data.raised.has(_layout.works[i].town):
			_layout.raise_work(i)
	var row: Dictionary = data.get("now", {})
	if row.is_empty() or not _towns.has(row.town) or not KEYS.has(row.kind):
		return
	now = Happening.new()
	now.kind = KEYS.find(row.kind) as Kind
	now.phase = int(row.phase) as Phase
	now.town = row.town
	now.at = Vector3(row.at[0], row.at[1], row.at[2])
	now.ends_tick = tick + int(row.left)
	now.needed = int(row.needed)
	now.done = int(row.done)
	now.item = row.item
	now.loss = row.loss
	for account: String in row.scores:
		now.scores[account] = PackedFloat32Array(row.scores[account])
	now.finders.assign(row.finders)
	now.pleaders.assign(row.pleaders)
	# Kalanlar toplandıkları yerden yeniden başlar.
	for i in int(row.foes):
		_spawn(world, "drake" if now.kind == Kind.DRAKE else _raider(i),
				now.at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / maxf(1.0, row.foes)) * 3.0)
