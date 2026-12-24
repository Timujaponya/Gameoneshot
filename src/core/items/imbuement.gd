class_name Imbuement
extends RefCounted
## Eşyaya işlenen rünün ya da bağlanan efsanevi özün verdikleri (B10). Yan yana iki aynı rün iki kat etmez.

var name := ""
## "weapon", "melee" ya da "armor".
var fits := ""
var damage := 0.0
var poise_damage := 0.0
var stamina_cost := 0.0
var armor := 0.0
var weight := 0.0
var poise := 0.0
var stamina := 0.0
var warmth := 0.0


static func runes(balance: Node) -> Array[Imbuement]:
	return _all(balance, "runes.kinds")


static func legends(balance: Node) -> Array[Imbuement]:
	return _all(balance, "legends.kinds")


## 1'den başlar; bilinmeyen numarada null.
static func rune(balance: Node, number: int) -> Imbuement:
	return _at(runes(balance), number)


static func legend(balance: Node, number: int) -> Imbuement:
	return _at(legends(balance), number)


static func _at(all: Array[Imbuement], number: int) -> Imbuement:
	return all[number - 1] if number > 0 and number <= all.size() else null


static func _all(balance: Node, path: String) -> Array[Imbuement]:
	var key := "imbuements " + path
	if not balance.cache.has(key):
		var found: Array[Imbuement] = []
		for row: Dictionary in balance.list(path):
			var one := Imbuement.new()
			for field: String in row:
				one.set(field, row[field])
			found.append(one)
		balance.cache[key] = found
	return balance.cache[key]


func suits(def: ItemDef, balance: Node) -> bool:
	if fits == "armor":
		return def.is_wearable() and def.slot != ItemDef.Slot.WEAPON
	return def.slot == ItemDef.Slot.WEAPON and (fits == "weapon" or not balance.has_value("weapons.%s.shot" % def.weapon))


## Kuşanılanların kodlarındaki etkiler: [yuva, Imbuement, payı]. Efsanevi öz rünün yerini alır, aynı rün bir kez sayılır.
static func worn(gear: Array, balance: Node) -> Array[Array]:
	var found: Array[Array] = []
	var seen: Array[int] = []
	for slot in mini(gear.size(), Inventory.SPARE):
		var code: int = gear[slot]
		if Item.stage_in(code) > 0:
			found.append([slot, legend(balance, Item.legend_in(code)), float(balance.list("legends.stages")[Item.stage_in(code) - 1])])
		elif Item.rune_in(code) > 0 and not seen.has(Item.rune_in(code)):
			seen.append(Item.rune_in(code))
			found.append([slot, rune(balance, Item.rune_in(code)), 1.0])
	return found


static func sum(gear: Array, field: StringName, balance: Node) -> float:
	var total := 0.0
	for row in worn(gear, balance):
		total += row[1].get(field) * row[2]
	return total


## Koddaki numaralar biliniyor mu; ağdan gelene güvenilmez.
static func is_known(code: int, balance: Node) -> bool:
	return (Item.rune_in(code) == 0 or rune(balance, Item.rune_in(code)) != null) \
			and (Item.spell_in(code) == 0 or Spell.by_number(balance, Item.spell_in(code)) != null) \
			and (Item.stage_in(code) == 0 or legend(balance, Item.legend_in(code)) != null)
