class_name Wildlife
extends RefCounted
## Av hayvanları (B12 Toplama, B17 Kaynaklar). Yuvaları yoktur: bölgenin uygun bir yerinde belirir, avlanınca bir süre sonra
## başka yerde yenisi çıkar. Ürkek olan kaçar, yaban domuzu vurulunca döner, kurt saldırır. Ganimeti düşmez, leşi yüzülür.

const FIRST_ID := 3000
const LAST_ID := 3099
## Boşalan yere yeni sürü ararken saniyede denenen yer sayısı.
const TRIES := 32
const Type := CombatEvent.Type
const TOOL := "skinning"
const SECOND := 60
## Hayvanın dolaştığı ağaçlık ve otluk yerler.
const GROUNDS: Array[String] = ["timber", "herb"]
const LOOK_EVERY := 10


class Animal:
	var id := 0
	var kind := ""
	var zone := 0
	var home := Vector3.ZERO
	## Dövüşen türlerde.
	var brain: CreatureBrain
	var steering := Steering.new()
	var goal := Vector3.ZERO
	var graze := 0
	var flee := 0
	var flee_from := Vector3.ZERO
	## Vurulan domuzun öfkesi.
	var anger := 0
	var hits := 0
	var body_left := 0
	## Yakınında oyuncu yokken savaşçısı yoktur; canı ve yeri burada bekler.
	var is_awake := false
	var health := 0.0
	## Leşten çıkacaklar.
	var parts: Array[Item] = []


class Litter:
	var kind := ""
	var zone := 0
	var ready_tick := 0
	var last := Vector3.INF


var all: Dictionary[int, Animal] = {}

var _balance: Node
var _layout: RegionLayout
var _random := RandomNumberGenerator.new()
## "bölge tür" -> o türün yaşayabildiği yerler.
var _suited: Dictionary[String, Array] = {}
## Risk bölgesi -> [yer, biyom].
var _grounds: Dictionary[int, Array] = {}
var _waiting: Array[Litter] = []
## "bölge tür" -> son avların sayısı; zamanla unutulur (B18 av baskısı).
var _pressure: Dictionary[String, float] = {}


func _init(balance: Node, layout: RegionLayout, risk: RiskZones, random_seed: int) -> void:
	_balance = balance
	_layout = layout
	_random.seed = random_seed + 307
	for site in layout.sites:
		if GROUNDS.has(site.kind) and not _is_near_town(site.position):
			_grounds.get_or_add(risk.at(site.position), []).append([site.position, layout.biome_at(site.position)])
	for zone in _grounds:
		for kind in kinds(balance):
			for i in roundi(balance.num("wildlife.kinds.%s.count.%s" % [kind, RiskZones.KEYS[zone]]) * float(balance.list("openings.wildlife")[layout.stage])):
				var litter := Litter.new()
				litter.kind = kind
				litter.zone = zone
				_waiting.append(litter)


static func is_one(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


static func kinds(balance: Node) -> PackedStringArray:
	return balance.keys("wildlife.kinds")


func num(key: String) -> float:
	return _balance.num("wildlife." + key)


func _of(kind: String, key: String) -> float:
	return num("kinds.%s.%s" % [kind, key])


func _is_near_town(at: Vector3) -> bool:
	return _layout.bind_points.any(func(point: RegionLayout.BindPoint) -> bool: return point.position.distance_to(at) < num("town_gap"))


## Türün bu biyomda bu mevsim bulunma payı, 0..1 (B18 göç).
func share_in(world: GameWorld, kind: String, at: Vector3) -> float:
	var path := "wildlife.kinds.%s.roam.%s" % [kind, _layout.biome_at(at)]
	return world.climate.seasonal(_balance.list(path)) if _balance.has_value(path) else 1.0


## Mevsimi geçen yerdeki bir hayvan, bakan yokken türünün sevdiği yere geçer.
func _roam_on(world: GameWorld) -> void:
	var resting := all.values().filter(func(one: Animal) -> bool: return not one.is_awake and one.body_left == 0 and one.zone >= 0)
	if resting.is_empty():
		return
	var one: Animal = resting[_random.randi_range(0, resting.size() - 1)]
	if one.health < FighterDef.load_from(_balance, one.kind).health or _random.randf() < share_in(world, one.kind, one.home):
		return
	_remove(world, one)
	var litter := Litter.new()
	litter.kind = one.kind
	litter.zone = one.zone
	litter.last = one.home
	_waiting.append(litter)


## Çok avlanan türün yenisi geç belirir.
func slowness(zone: int, kind: String) -> float:
	return minf(num("pressure.most"), 1.0 + num("pressure.slows") * _pressure.get("%d %s" % [zone, kind], 0.0))


func to_data() -> Dictionary:
	return _pressure.duplicate()


func apply_data(rows: Dictionary) -> void:
	for key: String in rows:
		_pressure[key] = maxf(0.0, rows[key])


# ---- Belirme

func step(world: GameWorld, events: Array[CombatEvent], people: Array[FighterState]) -> void:
	for event in events:
		var one: Animal = all.get(event.target)
		if one == null or one.body_left > 0:
			continue
		if event.type == Type.HIT:
			one.hits += 1
			_startle(one, event.position, 2.0)
		elif event.type == Type.DIED:
			_fall(world, one)
	for one: Animal in all.values():
		if one.body_left > 0:
			one.body_left -= 1
			if one.body_left == 0:
				_remove(world, one)
	if world.combat.tick % CombatRules.to_ticks(num("roam_every_s")) == 0:
		_roam_on(world)
	if world.combat.tick % SECOND == 1:
		for key: String in _pressure.keys():
			_pressure[key] -= 1.0 / num("pressure.forget_s")
			if _pressure[key] <= 0.0:
				_pressure.erase(key)
		for litter: Litter in _waiting.duplicate():
			if litter.ready_tick <= world.combat.tick and _settle(world, litter, people):
				_waiting.erase(litter)


func _settle(world: GameWorld, litter: Litter, people: Array[FighterState]) -> bool:
	var key := "%d %s" % [litter.zone, litter.kind]
	if not _suited.has(key):
		var biomes: Array = _balance.list("wildlife.kinds.%s.biomes" % litter.kind)
		_suited[key] = _grounds[litter.zone].filter(func(row: Array) -> bool: return biomes.has(row[1])).map(func(row: Array) -> Vector3: return row[0])
	var grounds: Array = _suited[key]
	var absence := num("absence")
	# Rastgele birkaç yer denenir; hiçbiri uymazsa sonraki saniye yine bakılır. Hepsini saymak kalabalıkta adımı geciktiriyordu.
	for i in mini(TRIES, grounds.size()):
		var at: Vector3 = grounds[_random.randi_range(0, grounds.size() - 1)]
		if litter.last.distance_to(at) > absence and _random.randf() <= share_in(world, litter.kind, at) \
				and not all.values().any(func(other: Animal) -> bool: return other.home.distance_to(at) < 6.0) \
				and not people.any(func(s: FighterState) -> bool: return s.position.distance_to(at) < absence):
			return _add(world, litter.kind, at, litter.zone) != null
	return false


## Hayvanı hemen görünür koyar; yer kalmadıysa null. zone -1 ise ölünce yerine yenisi gelmez (Admin).
func place(world: GameWorld, kind: String, at: Vector3, zone: int = -1) -> Animal:
	var one := _add(world, kind, at, zone)
	if one:
		_wake(world, one)
	return one


func _add(world: GameWorld, kind: String, at: Vector3, zone: int) -> Animal:
	var one := Animal.new()
	one.id = FIRST_ID
	while all.has(one.id):
		one.id += 1
	if one.id > LAST_ID:
		return null
	at = world.layout.arena.push_out(at, 0.6, 1.8)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	one.kind = kind
	one.zone = zone
	one.home = at
	one.goal = at
	if _balance.text("wildlife.kinds.%s.temper" % kind) != "timid":
		one.brain = CreatureBrain.new(_balance, kind, at, _random)
	one.health = FighterDef.load_from(_balance, kind).health
	all[one.id] = one
	return one


func _wake(world: GameWorld, one: Animal) -> void:
	one.is_awake = true
	var s := world.combat.add_fighter(one.id, FighterDef.load_from(_balance, one.kind), one.home, _random.randf_range(-PI, PI))
	s.party = Creatures.PARTY
	s.health = one.health


func _sleep(world: GameWorld, one: Animal) -> void:
	var s := world.combat.fighters[one.id]
	one.is_awake = false
	one.health = s.health
	if one.brain == null:
		one.home = s.position
	one.flee = 0
	one.anger = 0
	world.combat.remove_fighter(one.id)


## Yalnızca oyuncuya yakın olanlar savaşçı olarak yaşar; boş kırlar sunucuyu yormaz.
func _tend_sleep(world: GameWorld, people: Array[FighterState]) -> void:
	for one: Animal in all.values():
		if one.body_left > 0:
			continue
		var at := world.combat.fighters[one.id].position if one.is_awake else one.home
		var reach := num("awake_range") * (1.25 if one.is_awake else 1.0)
		var is_near := people.any(func(s: FighterState) -> bool: return s.position.distance_to(at) < reach)
		if is_near and not one.is_awake:
			_wake(world, one)
		elif not is_near and one.is_awake:
			_sleep(world, one)


func _remove(world: GameWorld, one: Animal) -> void:
	all.erase(one.id)
	if one.is_awake:
		world.combat.remove_fighter(one.id)


# ---- Davranış

func think(world: GameWorld, inputs: Dictionary[int, CombatInput], people: Array[FighterState]) -> void:
	if world.combat.tick % (SECOND / 2) == 0:
		_tend_sleep(world, people)
	for one: Animal in all.values():
		if one.body_left > 0 or not one.is_awake:
			continue
		var me := world.combat.fighters[one.id]
		one.anger = maxi(0, one.anger - 1)
		if one.brain and (one.anger > 0 or _balance.text("wildlife.kinds.%s.temper" % one.kind) == "fierce"):
			one.brain.senses = world.senses
			inputs[one.id] = one.brain.think(me, world.combat.defs[one.id], people, world.layout.arena)
			continue
		inputs[one.id] = _roam(world, one, me, people)


func _roam(world: GameWorld, one: Animal, me: FighterState, people: Array[FighterState]) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	if one.brain == null and (world.combat.tick + one.id) % LOOK_EVERY == 0:
		for s in people:
			if not s.is_down() and world.senses.notices(me, s, _of(one.kind, "notice")):
				_startle(one, s.position, 1.0)
				break
	if one.flee > 0:
		one.flee -= 1
		one.home = me.position
		one.goal = me.position
		one.steering.walk(input, me, _way_out(me.position, one.flee_from), 0.5, 1.0, world.layout.arena)
		input.buttons = CombatInput.Press.SPRINT
		return input
	one.graze -= 1
	if one.graze <= 0:
		one.graze = _random.randi_range(4, 12) * SECOND
		var out := Vector3.FORWARD.rotated(Vector3.UP, _random.randf_range(0.0, TAU)) * _random.randf_range(2.0, num("wander"))
		one.goal = _inside(one.home + out)
	one.steering.walk(input, me, one.goal, 0.8, 0.35, world.layout.arena)
	return input


func _startle(one: Animal, from: Vector3, factor: float) -> void:
	one.flee_from = from
	if one.brain:
		one.anger = CombatRules.to_ticks(20.0)
	else:
		one.flee = CombatRules.to_ticks(num("flee_s") * factor)


## Tehlikenin tersine; haritanın kıyısında yana döner, köşede sıkışmaz.
func _way_out(at: Vector3, from: Vector3) -> Vector3:
	var away := at - from
	away.y = 0.0
	away = away.normalized() if not away.is_zero_approx() else Vector3.FORWARD
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var goal := at + away.rotated(Vector3.UP, turn) * 10.0
		if goal.distance_to(_inside(goal)) < 0.1:
			return goal
	return Vector3.ZERO


func _inside(at: Vector3) -> Vector3:
	var limit := _layout.arena.half_extent - 4.0
	return Vector3(clampf(at.x, -limit, limit), at.y, clampf(at.z, -limit, limit))


# ---- Leş

## Leşten çıkacaklar ölürken belli olur; temiz devrilenin postu iyidir (B12 kalite).
func _fall(world: GameWorld, one: Animal) -> void:
	one.body_left = CombatRules.to_ticks(num("body_s"))
	var catalog := ItemCatalog.shared(_balance)
	for i in int(_of(one.kind, "hide")):
		var hide := Item.create(catalog.by_key("hide"))
		hide.quality = int(one.hits <= int(num("clean_hits")))
		one.parts.append(hide)
	for i in int(_of(one.kind, "meat")):
		one.parts.append(Item.create(catalog.by_key("meat")))
	if _random.randf() < _of(one.kind, "heart"):
		one.parts.push_front(Item.create(catalog.by_key("beast_heart")))
	if one.zone < 0:
		return
	var litter := Litter.new()
	litter.kind = one.kind
	litter.zone = one.zone
	litter.last = world.combat.fighters[one.id].position
	var key := "%d %s" % [one.zone, one.kind]
	_pressure[key] = _pressure.get(key, 0.0) + 1.0
	var window: Vector2 = _balance.num_range("wildlife.kinds.%s.regrow_s" % one.kind)
	litter.ready_tick = world.combat.tick + CombatRules.to_ticks(_random.randf_range(window.x, window.y) * world.climate.factor("respawn") * slowness(one.zone, one.kind))
	_waiting.append(litter)


func skin_ticks(world: GameWorld, id: int) -> int:
	var skill := world.experience.book.by_key("hunting")
	var level := world.players[id].growth.effective_level(skill, world.experience.book)
	return CombatRules.to_ticks(num("skin_s") * (num("knife") if world.find_tool(id, TOOL) >= 0 else 1.0) / (1.0 + skill.haste * level))


## Her seferinde bir parça; kimin öldürdüğüne bakılmaz, leş açık dünyada herkesindir (B10, B12).
func skin(world: GameWorld, id: int, animal: int) -> void:
	var one: Animal = all.get(animal)
	if one == null or one.parts.is_empty():
		return
	var part := one.parts[0]
	var skill := world.experience.book.by_key("hunting")
	if part.def.stack > 1 and part.def.key != "beast_heart" \
			and _random.randf() < num("extra_per_level") * world.players[id].growth.effective_level(skill, world.experience.book):
		part = part.copy()
		part.count += 1
	if not world.give(id, part):
		return
	one.parts.pop_front()
	world.wear_tool(id, TOOL)
	world.experience.skinned(world, id)
	var event := CombatEvent.create(Type.PICKED_UP, id, world.combat.fighters[animal].position)
	event.item = part.def.id
	world.announce(event)
	if one.parts.is_empty():
		_remove(world, one)
