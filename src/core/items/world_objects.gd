class_name WorldObjects
extends RefCounted
## Bölgedeki nesneler ve bütçesi: her türün ömrü ve sınırı vardır (4.1-2).

const KIND_KEYS: Array[String] = ["item", "corpse", "prop"]

const NEVER := 1 << 40

var all: Dictionary[int, WorldObject] = {}

var _next_id := 1
var _limits: PackedInt32Array = []
var _seen_range := 0.0
var _item_life := Vector2.ZERO
var _corpse_life := 0
var _random: RandomNumberGenerator


func _init(balance: Node, random: RandomNumberGenerator) -> void:
	_random = random
	for kind in KIND_KEYS:
		_limits.append(int(balance.num("world_objects.%s_limit" % kind)))
	_seen_range = balance.num("world_objects.seen_range")
	_item_life = balance.num_range("loot.despawn_s")
	_corpse_life = CombatRules.to_ticks(balance.num("world_objects.corpse_life_s"))


func drop_item(item: Item, at: Vector3, tick: int) -> WorldObject:
	var life := CombatRules.to_ticks(_random.randf_range(_item_life.x, _item_life.y))
	return _add(WorldObject.Kind.ITEM, [item], at, tick, life)


## Saplanan ok: aynı türden yakındaki yığına eklenir ki bütçeyi doldurmasın (4.1-2, 9.31).
func drop_arrow(def: ItemDef, at: Vector3, tick: int) -> void:
	for object: WorldObject in all.values():
		if object.kind == WorldObject.Kind.ITEM and object.items[0].def == def and object.items[0].count < def.stack \
				and object.position.distance_to(at) < 2.0:
			object.items[0].count += 1
			return
	drop_item(Item.create(def), at, tick)


func leave_corpse(items: Array[Item], at: Vector3, yaw: float, owner_id: int, tick: int) -> WorldObject:
	var corpse := _add(WorldObject.Kind.CORPSE, items, at, tick, _corpse_life)
	corpse.yaw = yaw
	corpse.owner_id = owner_id
	return corpse


## Yerdeki eşyanın en uzun ömrü, adım.
func longest_life() -> int:
	return CombatRules.to_ticks(_item_life.y)


## Alınana dek yerinde duran çevre nesnesi (9.50).
func stand(item: Item, at: Vector3) -> WorldObject:
	return _add(WorldObject.Kind.PROP, [item], at, 0, NEVER)


## Kayıttan dönen nesne.
func restore(kind: WorldObject.Kind, items: Array[Item], at: Vector3, yaw: float, tick: int, life: int) -> void:
	_add(kind, items, at, tick, life).yaw = yaw


## Nesneden sıradaki eşya. Boşalan yerdeki eşya kalkar, ceset ömrü dolana dek kalır.
func take_from(object: WorldObject) -> Item:
	if object.items.is_empty():
		return null
	var item: Item = object.items.pop_front()
	if object.kind != WorldObject.Kind.CORPSE:
		all.erase(object.id)
	return item


## Ömrü dolanı kaldırır, sınırı aşan türü kırpar. watchers: görebilecek oyuncular.
func clean(tick: int, watchers: Array[FighterState]) -> void:
	for id: int in all.keys():
		if all[id].expires_tick <= tick:
			all.erase(id)
	for kind in _limits.size():
		var same: Array[WorldObject] = []
		same.assign(all.values().filter(func(o: WorldObject) -> bool: return o.kind == kind))
		if same.size() <= _limits[kind]:
			continue
		# Önce kimsenin görmediği, sonra sahipsiz, sonra en eski.
		var ranked := same.map(func(o: WorldObject) -> Array:
			return [int(_is_seen(o, watchers)), int(o.owner_id != 0), o.born_tick, o.id])
		ranked.sort()
		for i in same.size() - _limits[kind]:
			all.erase(ranked[i][3])


func _is_seen(object: WorldObject, watchers: Array[FighterState]) -> bool:
	return watchers.any(func(s: FighterState) -> bool: return s.position.distance_to(object.position) < _seen_range)


func _add(kind: WorldObject.Kind, items: Array[Item], at: Vector3, tick: int, life: int) -> WorldObject:
	var object := WorldObject.new()
	object.id = _next_id
	# Numara ağda 16 bittir; sarınca hâlâ duran nesneyle çakışmasın.
	while true:
		_next_id = _next_id % 65535 + 1
		if not all.has(_next_id):
			break
	object.kind = kind
	object.items = items
	object.position = at
	object.born_tick = tick
	object.expires_tick = tick + life
	all[object.id] = object
	return object
