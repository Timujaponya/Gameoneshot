class_name Item
extends RefCounted
## Dünyadaki tek bir eşya. Dayanıklılık 0..1; bütün modeli Aşama 4'te gelir (4.1-3).

var def: ItemDef
var durability := 1.0


static func create(item_def: ItemDef, durability_left: float = 1.0) -> Item:
	var item := Item.new()
	item.def = item_def
	item.durability = clampf(durability_left, 0.0, 1.0)
	return item
