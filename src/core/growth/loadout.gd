class_name Loadout
extends RefCounted
## Kayıtlı dizilim (9.16): sınıf, mastery ve iki silah. Yalnızca neyin seçildiğini tutar; eşya ve gelişim
## sahibinde kalır, uygulanınca bütün olağan kurallar işler.

const COUNT := 3

## 0 ise boş yer.
var path := 0
var mastery := 0
## ItemCatalog numaraları; 0 o yere dokunmaz.
var weapon := 0
var spare := 0


static func of(growth: Growth, inventory: Inventory) -> Loadout:
	var one := Loadout.new()
	one.path = growth.path
	one.mastery = growth.mastery
	var held := inventory.worn[ItemDef.Slot.WEAPON]
	var kept := inventory.worn[Inventory.SPARE]
	one.weapon = held.def.id if held else 0
	one.spare = kept.def.id if kept else 0
	return one


## Silahları yerlerine koyar; hepsi bulunduysa true. Çantada olmayan silah atlanır, eldeki yerinde kalır.
func arm(inventory: Inventory) -> bool:
	if _id_at(inventory, ItemDef.Slot.WEAPON) != weapon and weapon != 0 and _id_at(inventory, Inventory.SPARE) == weapon \
			or _id_at(inventory, Inventory.SPARE) != spare and spare != 0 and _id_at(inventory, ItemDef.Slot.WEAPON) == spare:
		inventory.swap_weapons()
	var is_whole := true
	if weapon != 0 and _id_at(inventory, ItemDef.Slot.WEAPON) != weapon:
		is_whole = inventory.wear(_best(inventory, weapon))
	if spare != 0 and _id_at(inventory, Inventory.SPARE) != spare:
		is_whole = inventory.wear_spare(_best(inventory, spare)) and is_whole
	return is_whole


static func _id_at(inventory: Inventory, slot: int) -> int:
	return inventory.worn[slot].def.id if inventory.worn[slot] else 0


## Aynı türden en sağlamı; yoksa -1.
static func _best(inventory: Inventory, id: int) -> int:
	var best := -1
	for i in inventory.bag.size():
		if inventory.bag[i].def.id == id and (best < 0 or inventory.bag[i].durability > inventory.bag[best].durability):
			best = i
	return best
