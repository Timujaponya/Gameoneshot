class_name Spell
extends RefCounted
## Eşyaya işlenen büyü (B10, B12). Rünün aksine savaşta tetiklenir ve kuşananın özünü harcar; tetiği bellidir, zar atılmaz.

var name := ""
## "melee", "head" ya da "torso".
var fits := ""
## Ağır vuruşta hedefe mi işler; değilse darbe yiyince kuşanana.
var on_heavy := false
var from_damage := 0.0
## Effects.Status.
var status := 0
var ticks := 0
var essence := 0.0
## [eşya anahtarı, adet].
var materials: Array = []


static func all(balance: Node) -> Array[Spell]:
	if not balance.cache.has("spells"):
		var found: Array[Spell] = []
		for row: Dictionary in balance.list("spells.kinds"):
			var one := Spell.new()
			one.name = row.name
			one.fits = row.fits
			one.on_heavy = row.on == "heavy"
			one.from_damage = row.get("from", 0.0)
			one.status = Effects.KEYS.find(row.status)
			one.ticks = CombatRules.to_ticks(row.seconds)
			one.essence = row.essence
			one.materials = row.materials
			found.append(one)
		balance.cache["spells"] = found
	return balance.cache["spells"]


## 1'den başlar; bilinmeyen numarada null.
static func by_number(balance: Node, number: int) -> Spell:
	return all(balance)[number - 1] if number > 0 and number <= all(balance).size() else null


func suits(def: ItemDef, balance: Node) -> bool:
	if fits == "melee":
		return def.slot == ItemDef.Slot.WEAPON and not balance.has_value("weapons.%s.shot" % def.weapon)
	return def.slot == ItemDef.SLOT_KEYS.find(fits)
