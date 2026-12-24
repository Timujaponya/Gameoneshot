class_name ItemCatalog
extends RefCounted
## items.json içindeki bütün eşya türleri. Sunucu ve istemci aynı dosyadan aynı numaraları çıkarır.

var _defs: Array[ItemDef] = [null]
var _ids: Dictionary[String, int] = {}


## Oyuncular arasında el değiştirebilen türler, ad sırasıyla.
func tradable() -> Array[ItemDef]:
	var found := _defs.filter(func(def: ItemDef) -> bool: return def != null and def.value > 0)
	found.sort_custom(func(a: ItemDef, b: ItemDef) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


static func shared(balance: Node) -> ItemCatalog:
	if not balance.cache.has("items"):
		balance.cache["items"] = ItemCatalog.new(balance)
	return balance.cache["items"]


func _init(balance: Node) -> void:
	for key in balance.keys("items"):
		var path := "items.%s." % key
		var def := ItemDef.new()
		def.id = _defs.size()
		def.key = key
		def.name = balance.text(path + "name")
		if balance.has_value(path + "slot"):
			def.slot = ItemDef.SLOT_KEYS.find(balance.text(path + "slot")) as ItemDef.Slot
			if def.slot == ItemDef.Slot.NONE:
				push_error("Bilinmeyen kuşanma yuvası: %s" % key)
		if def.slot == ItemDef.Slot.WEAPON:
			def.weapon = balance.text(path + "weapon")
			def.damage_factor = balance.num(path + "damage_factor")
		elif def.is_wearable():
			def.armor = balance.num(path + "armor")
			def.material = balance.text(path + "material")
			def.weight = balance.num(path + "weight")
		for field: String in ["heals_wound", "toughness", "kg", "warmth"]:
			if balance.has_value(path + field):
				def.set(field, balance.num(path + field))
		for field: String in ["tool", "potion", "station", "ammo", "rig", "teaches"]:
			if balance.has_value(path + field):
				def.set(field, balance.text(path + field))
		def.value = int(balance.num(path + "value"))
		var grid: Array = balance.list(path + "grid")
		def.grid = Vector2i(grid[0], grid[1])
		if balance.has_value(path + "stack"):
			def.stack = int(balance.num(path + "stack"))
		def.repairs = balance.has_value(path + "repairs")
		def.engine = balance.text(path + "engine") if balance.has_value(path + "engine") else ""
		def.wards = balance.has_value(path + "wards")
		def.pitches = balance.has_value(path + "pitches")
		def.is_parchment = balance.has_value(path + "parchment")
		def.hides_trail = balance.has_value(path + "hides_trail")
		def.opens_dungeon = balance.has_value(path + "opens_dungeon")
		def.is_legend = balance.has_value(path + "is_legend")
		def.is_compass = balance.has_value(path + "compass")
		_defs.append(def)
		_ids[key] = def.id


## Bilinmeyen numarada null: ağdan gelen numaraya güvenilmez.
func by_id(id: int) -> ItemDef:
	return _defs[id] if id > 0 and id < _defs.size() else null


func has_key(key: String) -> bool:
	return _ids.has(key)


func by_key(key: String) -> ItemDef:
	if not _ids.has(key):
		push_error("Bilinmeyen eşya: %s" % key)
		return null
	return _defs[_ids[key]]


func size() -> int:
	return _defs.size() - 1
