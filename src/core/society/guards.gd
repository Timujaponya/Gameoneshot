class_name Guards
extends RefCounted
## Yerleşim muhafızları (B14): gördüklerini ve duyduklarını bilir, işaretliyi kovalar, düşeni ya da teslim olanı yakalar.
## Oyuncularla aynı savaş kurallarına uyar; yalnızca peşinde olduğuna vurabilir (CombatWorld.sworn).

const FIRST_ID := 4000
const Type := CombatEvent.Type
const NOISES: Array[CombatEvent.Type] = [Type.HIT, Type.BLOCKED, Type.PARRIED, Type.BURST, Type.DOWNED]

class Guard:
	var id := 0
	var town := ""
	var kind := ""
	var post := Vector3.ZERO
	var brain: CreatureBrain
	var is_alive := false
	## Canlıyken savaşçısı var mı; yakınında oyuncu olmayanın yoktur (docs/WORLD.md D.2).
	var is_awake := false
	var hurt: Slumber
	## Görev yerine gelebilecek yuva yaratıkları.
	var beasts: Array[Creatures.Spot] = []
	var back_at := 0
	## Bir sese bakmaya gittiği süre.
	var curious_until := 0
	## Kiralık binanın muhafızı (B15): iş yeri; yerleşiminkilerde -1. Yalnızca bina kiradayken görevdedir.
	var house := -1
	var is_hired := true
	## Kilidi zorlayanlar -> kinin bittiği adım.
	var grudges: Dictionary[int, int] = {}


var all: Array[Guard] = []

var _balance: Node
## Kendi akışı: muhafızların gezinmesi ganimet ve doğuş zarlarını kaydırmaz.
var _random := RandomNumberGenerator.new()
var _sight := 0.0
var _hearing := 0.0
var _leash := 0.0
var _respawn := 0
var _curious := 0
var _beast_range := 0.0


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed
	_sight = balance.num("guards.sight")
	_hearing = balance.num("guards.hearing")
	_leash = balance.num("creatures.guard.leash")
	_beast_range = balance.num("guards.beast_range")
	_respawn = CombatRules.to_ticks(balance.num("guards.respawn_s"))
	_curious = CombatRules.to_ticks(balance.num("guards.curious_s"))
	for post in layout.posts:
		var guard := Guard.new()
		guard.id = FIRST_ID + all.size()
		guard.town = post.town
		guard.kind = "holy_guard" if post.is_holy else "guard"
		guard.post = post.position
		all.append(guard)
	for i in layout.stations.size():
		if layout.stations[i].kind == "lease":
			all.append(_house_guard(layout, i))


## Binanın muhafızı sandığın yanında, kapıya dönük durur.
func _house_guard(layout: RegionLayout, station: int) -> Guard:
	var one := layout.stations[station]
	var guard := Guard.new()
	guard.id = FIRST_ID + all.size()
	guard.town = one.town
	guard.kind = "house_guard"
	guard.house = station
	guard.is_hired = false
	guard.post = layout.arena.push_out(one.position + one.facing * 1.4 + one.facing.cross(Vector3.UP) * 1.6, BodyZones.RADIUS, BodyZones.HEIGHT)
	return guard


func of_house(station: int) -> Guard:
	for guard in all:
		if guard.house == station:
			return guard
	return null


func hire(world: GameWorld, station: int) -> void:
	var guard := of_house(station)
	guard.is_hired = true
	guard.back_at = world.combat.tick


func dismiss(world: GameWorld, station: int) -> void:
	var guard := of_house(station)
	guard.is_hired = false
	guard.is_alive = false
	guard.is_awake = false
	guard.hurt = null
	guard.grudges.clear()
	world.combat.sworn.erase(guard.id)
	if world.combat.fighters.has(guard.id):
		world.combat.remove_fighter(guard.id)


## Bina muhafızı kilidi zorlayana, aranmasını beklemeden karşı çıkar.
func resist(world: GameWorld, station: int, id: int) -> void:
	of_house(station).grudges[id] = world.combat.tick + CombatRules.to_ticks(_balance.num("lease.grudge_s"))


func by_id(id: int) -> Guard:
	return all[id - FIRST_ID] if id >= FIRST_ID and id < FIRST_ID + all.size() else null


## Yalanı anlayabilen muhafızı olan yerleşim mi (B14 kutsal muhafız).
func is_holy(town: String) -> bool:
	return all.any(func(guard: Guard) -> bool: return guard.town == town and guard.kind == "holy_guard" and guard.is_alive)


## Bu yerleşimlerin muhafızlarından bakıldığında görünenler; her yerleşim bir kez.
func towns_seeing(world: GameWorld, s: FighterState) -> Array[String]:
	var towns: Array[String] = []
	for guard in all:
		if guard.is_awake and not towns.has(guard.town) and guard.post.distance_to(s.position) < _leash + _sight * 2.0 \
				and world.senses.notices(world.combat.fighters[guard.id], s, _sight):
			towns.append(guard.town)
	return towns


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	var combat := world.combat
	# Yerleşim -> aradıkları; bu adımda ilk soran muhafız için okunur.
	var lists: Dictionary[String, Dictionary] = {}
	for guard in all:
		if not guard.is_hired:
			continue
		if not guard.is_alive and combat.tick >= guard.back_at:
			_take_post(world, guard)
		if guard.is_alive and combat.tick % Creatures.TEND_EVERY == 0:
			_tend_sleep(world, guard)
		if not guard.is_awake:
			continue
		var me := combat.fighters[guard.id]
		if not _is_acting(world, guard, me):
			continue
		var foes: Array[FighterState] = []
		var allowed: Dictionary = {}
		var caught: FighterState = null
		if not lists.has(guard.town):
			lists[guard.town] = world.society.justice.law.wanted_in(guard.town)
		var wanted := lists[guard.town]
		for id in world.players:
			var s := combat.fighters[id]
			if s.position.distance_to(guard.post) > _leash:
				continue
			var is_wanted: bool = wanted.has(world.players[id].account) and not combat.held.has(id)
			var is_foe: bool = guard.grudges.get(id, 0) > combat.tick and not combat.held.has(id)
			if not (is_wanted or is_foe):
				continue
			if s.is_down() or s.mark & FighterState.Mark.SURRENDERED:
				if is_wanted and not s.is_dead() and (caught == null or me.position.distance_to(s.position) < me.position.distance_to(caught.position)):
					caught = s
			elif not combat.is_hidden(s):
				foes.append(s)
				allowed[id] = true
		for spot in guard.beasts:
			if spot.is_awake and combat.fighters[spot.id].position.distance_to(guard.post) < _beast_range:
				foes.append(combat.fighters[spot.id])
				allowed[spot.id] = true
		for s in world.world_events.states(world):
			if s.position.distance_to(guard.post) < _beast_range * 1.5:
				foes.append(s)
				allowed[s.id] = true
		combat.sworn[guard.id] = allowed
		if caught:
			guard.brain.home = caught.position
		elif combat.tick >= guard.curious_until:
			guard.brain.home = guard.post
		guard.brain.senses = world.senses
		# Yakalayacağı biri dururken başkasını kovalamaz.
		if caught and foes.is_empty():
			var input := CombatInput.new()
			input.aim_yaw = me.yaw
			guard.brain.steering.walk(input, me, caught.position, 1.2, 1.0, combat.arena)
			inputs[guard.id] = input
		else:
			inputs[guard.id] = guard.brain.think(me, combat.defs[guard.id], foes, combat.arena)


## Yakındaki dövüş sesi muhafızı oraya çeker; ölen muhafızın yerine bir süre sonra yenisi gelir.
func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		var fallen := by_id(event.target) if event.type == Type.DIED else null
		if fallen:
			fallen.is_alive = false
			fallen.is_awake = false
			fallen.back_at = world.combat.tick + _respawn
			world.combat.sworn.erase(fallen.id)
		if not NOISES.has(event.type) or by_id(event.source) != null:
			continue
		for guard in all:
			if guard.is_awake and guard.post.distance_to(event.position) < _leash \
					and world.combat.fighters[guard.id].position.distance_to(event.position) < _hearing:
				guard.curious_until = world.combat.tick + _curious
				guard.brain.home = event.position


## Yardım çağrısını duyan muhafızlar oraya bakar (B18 yardım çağırma).
func call_to(world: GameWorld, town: String, at: Vector3) -> void:
	for guard in all:
		if guard.is_awake and guard.town == town and guard.post.distance_to(at) < _leash:
			guard.curious_until = world.combat.tick + _curious
			guard.brain.home = at


## Muhafızın kolunun yetiştiği, yakalanabilecek savaşçılar: (savaşçı, muhafız).
func arrests(world: GameWorld) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var helpless: Array[int] = []
	for id in world.players:
		var s := world.combat.fighters[id]
		if s.is_down() and not s.is_dead() or s.mark & FighterState.Mark.SURRENDERED:
			helpless.append(id)
	if helpless.is_empty():
		return found
	for guard in all:
		if not guard.is_awake:
			continue
		for id in helpless:
			if world.combat.fighters[id].position.distance_to(world.combat.fighters[guard.id].position) < world.reach \
					and world.society.justice.is_wanted(world, guard.town, id):
				found.append(Vector2i(id, guard.id))
	return found


func _is_acting(world: GameWorld, guard: Guard, me: FighterState) -> bool:
	return guard.brain.is_away(me) or _nearest(world, guard.post) < _leash + _sight


func _nearest(world: GameWorld, at: Vector3) -> float:
	var nearest := INF
	for id in world.players:
		nearest = minf(nearest, world.combat.fighters[id].position.distance_to(at))
	return nearest


## Suç görebileceği uzaklıkta (towns_seeing) oyuncu varsa ayaktadır.
func _tend_sleep(world: GameWorld, guard: Guard) -> void:
	var reach := _leash + _sight * 2.0
	if not guard.is_awake:
		if _nearest(world, guard.post) < reach:
			_wake(world, guard)
		return
	var me := world.combat.fighters[guard.id]
	if not me.is_down() and not me.in_combat() and _nearest(world, guard.post) > reach * Creatures.SLEEP_FACTOR \
			and _nearest(world, me.position) > reach:
		guard.is_awake = false
		guard.hurt = Slumber.begin(world.combat, guard.id)


func _take_post(world: GameWorld, guard: Guard) -> void:
	if world.combat.fighters.has(guard.id):
		world.combat.remove_fighter(guard.id)
	guard.is_alive = true
	guard.hurt = null


func _wake(world: GameWorld, guard: Guard) -> void:
	guard.is_awake = true
	guard.brain = CreatureBrain.new(_balance, "guard", guard.post, _random)
	guard.brain.hurries = true
	world.combat.add_fighter(guard.id, FighterDef.load_from(_balance, guard.kind), guard.post, _random.randf_range(-PI, PI))
	world.combat.sworn[guard.id] = {}
	if guard.hurt:
		guard.hurt.end(world.combat, guard.id)
		guard.hurt = null
	guard.beasts = world.creatures.spots.filter(func(spot: Creatures.Spot) -> bool: return spot.home.distance_to(guard.post) < _leash * 2.0)
