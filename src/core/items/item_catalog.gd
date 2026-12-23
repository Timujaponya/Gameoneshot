class_name ItemCatalog
extends RefCounted
## items.json içindeki bütün eşya türleri. Sunucu ve istemci aynı dosyadan aynı numaraları çıkarır.

var _defs: Array[ItemDef] = [null]
var _ids: Dictionary[String, int] = {}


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
		if balance.has_value(path + "heals_wound"):
			def.heals_wound = balance.num(path + "heals_wound")
		_defs.append(def)
		_ids[key] = def.id


## Bilinmeyen numarada null: ağdan gelen numaraya güvenilmez.
func by_id(id: int) -> ItemDef:
	return _defs[id] if id > 0 and id < _defs.size() else null


func by_key(key: String) -> ItemDef:
	if not _ids.has(key):
		push_error("Bilinmeyen eşya: %s" % key)
		return null
	return _defs[_ids[key]]


func size() -> int:
	return _defs.size() - 1
