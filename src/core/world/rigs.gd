class_name Rigs
extends RefCounted
## Halat ve taşınır köprü (10.10), baktığın yönü gösteren işaret taşı (10.17). Sınırlı süre durur, herkes kullanır, herkes
## söker. Arazi değişmez.

const Note := WorldPlayer.Note
enum Kind { ROPE, BRIDGE, SIGN }
const KEYS: Array[String] = ["rope", "bridge", "sign"]

class Rig:
	var id := 0
	var kind := Kind.ROPE
	## Halatın yerdeki ucu ya da köprünün başı.
	var position := Vector3.ZERO
	var yaw := 0.0
	## Halatın yüksekliği, köprünün uzunluğu.
	var length := 0.0
	var left := 0
	## Kuranın kalıcı numarası.
	var owner := 0
	var box: CombatArena.Box

	func forward() -> Vector3:
		return Vector3.FORWARD.rotated(Vector3.UP, yaw)

	## Köprünün iki başından ya da halatın dibinden sökülür.
	func is_near(at: Vector3, reach: float) -> bool:
		return position.distance_to(at) < reach or (kind == Kind.BRIDGE and (position + forward() * length).distance_to(at) < reach)


var all: Dictionary[int, Rig] = {}

var _balance: Node
var _arena: CombatArena
var _next_id := 1
var _life := 0
var _per_player := 0
var _signs := 0
var _rope := 0.0
var _bridge := Vector3.ZERO
var _level := 0.0
var _gap := 0.0
var _building_gap := 0.0


func _init(balance: Node, arena: CombatArena) -> void:
	_balance = balance
	_arena = arena
	_life = CombatRules.to_ticks(balance.num("rigs.life_s"))
	_per_player = int(balance.num("rigs.per_player"))
	_signs = int(balance.num("rigs.signs"))
	_rope = balance.num("rigs.rope_length")
	var size: Array = balance.list("rigs.bridge_size")
	_bridge = Vector3(size[0], size[1], size[2])
	_level = balance.num("rigs.bridge_level")
	_gap = balance.num("rigs.bridge_gap")
	_building_gap = balance.num("rigs.building_gap")


func step() -> void:
	for rig: Rig in all.values():
		rig.left -= 1
		if rig.left <= 0:
			remove(rig)


func place(world: GameWorld, id: int, kind: Kind) -> Note:
	var s := world.combat.fighters[id]
	if s.in_combat() or s.action != FighterState.Action.FREE or not s.grounded or world.players[id].room >= 0:
		return Note.RIG_BAD_GROUND
	var number := world.players[id].number
	if all.values().filter(func(one: Rig) -> bool: return one.owner == number and one.kind != Kind.SIGN).size() >= _per_player:
		return Note.RIG_LIMIT
	var rig := _rope_at(s, world.combat.rules) if kind == Kind.ROPE else _bridge_at(world, s)
	if rig == null:
		return Note.RIG_BAD_GROUND
	rig.owner = number
	rig.left = _life
	add(rig)
	return Note.RIG_READY


## Yerden toplanan taşlarla yapılır, eşya istemez. İzi gören herkes okur; yönü yalan da olabilir.
func put_sign(world: GameWorld, id: int) -> bool:
	var s := world.combat.fighters[id]
	var number := world.players[id].number
	if s.in_combat() or s.action != FighterState.Action.FREE or not s.grounded or world.players[id].room >= 0 \
			or world.is_in_town(s.position) or near(s.position + s.forward() * 0.8, 1.0):
		return false
	var mine := all.values().filter(func(one: Rig) -> bool: return one.owner == number and one.kind == Kind.SIGN)
	if mine.size() >= _signs:
		remove(mine[0])
	var rig := Rig.new()
	rig.kind = Kind.SIGN
	rig.yaw = s.yaw
	rig.position = s.position + s.forward() * 0.8
	rig.position.y = _arena.ground_height(rig.position + Vector3.UP * 0.5)
	rig.owner = number
	rig.left = _life
	add(rig)
	return true


## Kancalı halat önündeki tırmanılabilir yüzeyin tepesine takılır.
func _rope_at(s: FighterState, rules: CombatRules) -> Rig:
	var wall := _arena.wall_ahead(s.position, s.forward(), BodyZones.RADIUS + 1.5)
	if wall == null or not CombatArena.CLIMBABLE.has(wall.look) or wall.top() - s.position.y > _rope \
			or _arena.has_rope(s.position, wall.top()):
		return null
	var rig := Rig.new()
	rig.kind = Kind.ROPE
	rig.yaw = s.yaw
	rig.position = s.position
	# Yüzeyin dibine kadar yaklaşır.
	for i in 30:
		if _arena.wall_ahead(rig.position, s.forward(), BodyZones.RADIUS + 0.05):
			break
		rig.position += s.forward() * 0.05
	rig.position.y = _arena.ground_height(rig.position)
	rig.length = wall.top() - rig.position.y
	return rig if rig.length > rules.climb_least else null


## Köprü iki yaka arasındaki gerçek bir boşluğa, yakalar aşağı yukarı aynı yükseklikteyse kurulur.
func _bridge_at(world: GameWorld, s: FighterState) -> Rig:
	var start := s.position + s.forward() * 0.3
	var end := start + s.forward() * _bridge.z
	var far := _arena.ground_height(end + Vector3.UP * _level)
	if maxf(absf(end.x), absf(end.z)) > _arena.half_extent or absf(far - s.position.y) > _level:
		return null
	var deepest := INF
	for i in range(1, 12):
		var at := start.lerp(end, i / 12.0)
		deepest = minf(deepest, _arena.ground_height(at + Vector3.UP * _level))
	var top := maxf(far, s.position.y)
	if top - deepest < _gap or world.is_in_town(s.position) or world.buildings.nearest(start, _building_gap) \
			or world.buildings.nearest(end, _building_gap):
		return null
	var up := Vector3.UP * (top - s.position.y + 1.0)
	if _arena.first_hit(start + up, end + up, true) != null:
		return null
	var rig := Rig.new()
	rig.kind = Kind.BRIDGE
	rig.yaw = s.yaw
	rig.position = Vector3(start.x, top, start.z)
	rig.length = _bridge.z
	return rig


func add(rig: Rig) -> void:
	if rig.id == 0:
		rig.id = _next_id
	_next_id = maxi(_next_id, rig.id + 1)
	all[rig.id] = rig
	if rig.kind == Kind.ROPE:
		_arena.ropes[rig.id] = Vector4(rig.position.x, rig.position.y, rig.position.z, rig.length)
	elif rig.kind == Kind.BRIDGE:
		var center := rig.position + rig.forward() * rig.length * 0.5 + Vector3.UP * (0.06 - _bridge.y * 0.5)
		rig.box = _arena.add_box(center, Vector3(_bridge.x, _bridge.y, rig.length + 0.6), rig.yaw, "bridge")


func remove(rig: Rig) -> void:
	all.erase(rig.id)
	_arena.ropes.erase(rig.id)
	if rig.box:
		_arena.remove_box(rig.box)


func near(at: Vector3, reach: float) -> Rig:
	for rig: Rig in all.values():
		if rig.is_near(at, reach):
			return rig
	return null


## Söken alır; çantasında yer yoksa yerinde kalır.
func take_down(world: GameWorld, id: int, rig: Rig) -> bool:
	if rig.kind != Kind.SIGN and not world.give(id, Item.create(ItemCatalog.shared(_balance).by_key(KEYS[rig.kind]))):
		return false
	remove(rig)
	return true


## İstemci: sunucunun bildirdiklerini kurar, bildirmediklerini kaldırır.
func accept(incoming: Array[Rig]) -> void:
	var seen: Dictionary[int, bool] = {}
	for rig in incoming:
		seen[rig.id] = true
		if not all.has(rig.id):
			add(rig)
	for id: int in all.keys():
		if not seen.has(id):
			remove(all[id])


func to_data() -> Array:
	return all.values().map(func(one: Rig) -> Dictionary:
		return {"id": one.id, "kind": KEYS[one.kind], "at": [one.position.x, one.position.y, one.position.z], "yaw": one.yaw,
				"length": one.length, "left": one.left, "owner": one.owner})


func apply_data(rows: Array) -> void:
	for row: Dictionary in rows:
		var rig := Rig.new()
		rig.id = int(row.id)
		rig.kind = KEYS.find(row.kind) as Kind
		rig.position = Vector3(row.at[0], row.at[1], row.at[2])
		rig.yaw = row.yaw
		rig.length = row.length
		rig.left = int(row.left)
		rig.owner = int(row.owner)
		add(rig)
