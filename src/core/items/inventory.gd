class_name Inventory
extends RefCounted
## Bir oyuncunun kuşandıkları ve çantası. Izgara ve ağırlık Aşama 4'te gelir (9.17, B19).

const SLOTS := 5

## ItemDef.Slot sırasıyla; boş yuva null.
var worn: Array[Item] = []
var bag: Array[Item] = []
var bag_size := 0


func _init(size: int) -> void:
	bag_size = size
	worn.resize(SLOTS)


func is_full() -> bool:
	return bag.size() >= bag_size


## Alınan eşya boş yuvaya kuşanılır, yoksa çantaya girer. Yer yoksa false.
func take(item: Item, may_wear: bool = true) -> bool:
	if may_wear and item.def.is_wearable() and worn[item.def.slot] == null:
		worn[item.def.slot] = item
		return true
	if is_full():
		return false
	bag.append(item)
	return true


## Çantadaki eşyayı kuşanır; yuvadaki onun yerine çantaya geçer.
func wear(bag_index: int) -> bool:
	var item := in_bag(bag_index)
	if item == null or not item.def.is_wearable():
		return false
	var old := worn[item.def.slot]
	worn[item.def.slot] = item
	if old:
		bag[bag_index] = old
	else:
		bag.remove_at(bag_index)
	return true


func in_bag(index: int) -> Item:
	return bag[index] if index >= 0 and index < bag.size() else null


func remove_from_bag(index: int) -> Item:
	return bag.pop_at(index) if in_bag(index) else null


func find_in_bag(condition: Callable) -> int:
	for i in bag.size():
		if condition.call(bag[i]):
			return i
	return -1


## Kuşanılan eşya numaraları, FighterState.gear biçiminde.
func gear() -> PackedInt32Array:
	var ids: PackedInt32Array = []
	for item in worn:
		ids.append(item.def.id if item else 0)
	return ids


## Boş kalan yuvalara ücretsiz başlangıç eşyası koyar (B9 Ekipman kaybı).
func fill_with(starter: Array[ItemDef]) -> void:
	for def in starter:
		if worn[def.slot] == null:
			worn[def.slot] = Item.create(def)
