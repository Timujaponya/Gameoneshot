class_name WearRules
extends RefCounted
## Tek dayanıklılık modeli: aşınma, üç durum, onarım tavanı (4.1-3, 9.37-9.39, 9.57).

const Type := CombatEvent.Type
## Aşındıran olaylar.
const WEARING: Array[Type] = [Type.HIT, Type.BLOCKED, Type.PARRIED, Type.HIT_WALL]


## Savaş olaylarının iki tarafın takımını aşındırması. inventories: savaşçı numarası -> envanter.
## Durumu ya da görünen dayanıklılığı değişen savaşçıların numaralarını döndürür.
static func apply(events: Array[CombatEvent], inventories: Dictionary[int, Inventory], balance: Node) -> Array[int]:
	var changed: Array[int] = []
	var book := AbilityBook.shared(balance)
	for event in events:
		var weapon_wear := 0.0
		var ability := book.by_id(event.ability) if event.ability != CombatEvent.ARROW else null
		match event.type:
			Type.HIT:
				weapon_wear = balance.num("condition.hit_wear")
				_wear(event.target, ItemDef.Slot.HEAD + event.zone, event.damage * balance.num("condition.armor_wear_per_damage"),
						inventories, balance, changed)
			Type.BLOCKED:
				weapon_wear = balance.num("condition.blocked_wear")
				_wear(event.target, ItemDef.Slot.WEAPON, balance.num("condition.guard_wear"), inventories, balance, changed)
			Type.PARRIED:
				_wear(event.target, ItemDef.Slot.WEAPON, balance.num("condition.guard_wear"), inventories, balance, changed)
			Type.HIT_WALL:
				weapon_wear = balance.num("condition.wall_wear")
		# Büyü, mızrak ve tuzak silahı aşındırmaz.
		if weapon_wear > 0.0 and not event.ability in [CombatEvent.SIEGE, CombatEvent.BRAWL, CombatEvent.THROW] and (ability == null or ability.with_weapon):
			_wear(event.source, ItemDef.Slot.WEAPON, weapon_wear, inventories, balance, changed)
	return changed


static func wear(item: Item, points: float, balance: Node) -> void:
	if item.def.wears_out():
		var toughness: float = item.def.toughness * (1.0 + balance.num("quality.toughness") * item.quality)
		item.durability = maxf(0.0, item.durability - points / toughness)


## Ustanın tam onarımı: tavana kadar yeniler ama tavanı düşürür; tavan geri gelmez (B10).
static func can_repair(item: Item, balance: Node) -> bool:
	var after: float = item.ceiling - balance.num("condition.ceiling_loss")
	return item.def.wears_out() and after >= balance.num("condition.ceiling_min") and item.durability < after


static func repair(item: Item, balance: Node) -> void:
	item.ceiling -= balance.num("condition.ceiling_loss")
	item.durability = item.ceiling


## Tavan düştükçe pahalılaşır (B10, B11 Para giderleri). worth: eşyanın yeni hâlinin değeri.
static func repair_price(item: Item, worth: float, balance: Node) -> int:
	if item.is_starter:
		return 0
	var missing := item.ceiling - item.durability
	return maxi(1, ceili(worth * balance.num("condition.repair_cost") * missing / (item.ceiling * item.ceiling)))


## Arazide acil onarım: her yenisi daha az verir, tavanı daha çok düşürür (9.57).
static func can_patch(item: Item, balance: Node) -> bool:
	return item.def.wears_out() and _patched_ceiling(item, balance) >= balance.num("condition.ceiling_min") \
			and item.durability < _patched_ceiling(item, balance)


static func patch(item: Item, balance: Node) -> void:
	var gain: float = balance.num("condition.patch_gain") * pow(balance.num("condition.patch_decay"), item.patches)
	item.ceiling = _patched_ceiling(item, balance)
	item.durability = minf(item.ceiling, item.durability + gain)
	item.patches += 1


static func _patched_ceiling(item: Item, balance: Node) -> float:
	return item.ceiling - balance.num("condition.patch_ceiling_loss") * (1.0 + balance.num("condition.patch_growth") * item.patches)


static func _wear(id: int, slot: int, points: float, inventories: Dictionary[int, Inventory], balance: Node,
		changed: Array[int]) -> void:
	if not inventories.has(id) or inventories[id].worn[slot] == null:
		return
	wear(inventories[id].worn[slot], points, balance)
	if not changed.has(id):
		changed.append(id)
