class_name Inventory
extends RefCounted
## Bir oyuncunun kuşandıkları ve ızgara çantası (B19). Yığınlar, yer arama ve ağırlık burada hesaplanır (9.17).
## Birden çok adımlı değişiklik copy() üzerinde denenir, tutarsa become() ile alınır; yarım kalan iş olmaz.

const SLOTS := 6
## Savaşta değiştirilebilen yedek silahın yeri (9.13).
const SPARE := 5

## ItemDef.Slot sırasıyla, sonda yedek silah; boş yuva null.
var worn: Array[Item] = []
var bag: Array[Item] = []
var grid := Vector2i.ZERO
## Heybe ve araba kasasının taşıyabildiği; 0 sınırsız (B17).
var limit_kg := 0.0


func _init(bag_grid: Vector2i) -> void:
	grid = bag_grid
	worn.resize(SLOTS)


## Alınan eşya boş yuvaya kuşanılır, yoksa çantaya girer. Yer yoksa hiçbir şey değişmez ve false döner.
func take(item: Item, may_wear: bool = true) -> bool:
	if may_wear and item.def.is_wearable() and worn[item.def.slot] == null:
		worn[item.def.slot] = item
		return true
	var left := item.count
	var stacks: Array[Item] = []
	for one in bag:
		if one.stacks_with(item) and one.count < one.def.stack:
			stacks.append(one)
			left -= one.def.stack - one.count
	var at := Vector2i.ZERO
	if left > 0:
		at = free_cell(item.def)
		if at.x < 0:
			return false
	left = item.count
	for one in stacks:
		var moved := mini(left, one.def.stack - one.count)
		one.count += moved
		left -= moved
		if left == 0:
			return true
	item.count = left
	item.cell = at
	bag.append(item)
	return true


## Bu türden bir eşyanın sığacağı ilk kare; yoksa (-1, -1).
func free_cell(def: ItemDef) -> Vector2i:
	for y in grid.y:
		for x in grid.x:
			if fits(def, Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func fits(def: ItemDef, at: Vector2i, ignored: Item = null) -> bool:
	var place := Rect2i(at, def.grid)
	if not Rect2i(Vector2i.ZERO, grid).encloses(place):
		return false
	return not bag.any(func(one: Item) -> bool: return one != ignored and Rect2i(one.cell, one.def.grid).intersects(place))


## Çantadaki eşyayı başka kareye taşır; aynı malzemenin üstüne bırakılırsa birleştirir.
func move(index: int, at: Vector2i) -> bool:
	var item := in_bag(index)
	if item == null:
		return false
	for one in bag:
		if one != item and one.stacks_with(item) and Rect2i(one.cell, one.def.grid).has_point(at):
			var moved := mini(item.count, one.def.stack - one.count)
			if moved == 0:
				return false
			one.count += moved
			item.count -= moved
			if item.count == 0:
				bag.erase(item)
			return true
	if not fits(item.def, at, item):
		return false
	item.cell = at
	return true


## Çantadaki eşyayı kuşanır; yuvadaki çantaya geçer. Eskisine yer kalmıyorsa false.
func wear(index: int) -> bool:
	var item := in_bag(index)
	if item == null or not item.def.is_wearable():
		return false
	var old := worn[item.def.slot]
	bag.remove_at(index)
	if old:
		old.cell = item.cell if fits(old.def, item.cell) else free_cell(old.def)
		if old.cell.x < 0:
			bag.insert(index, item)
			return false
		bag.insert(index, old)
	worn[item.def.slot] = item
	return true


## Çantadaki silahı yedek yerine koyar; oradaki çantaya geçer.
func wear_spare(index: int) -> bool:
	var item := in_bag(index)
	if item == null or item.def.slot != ItemDef.Slot.WEAPON:
		return false
	swap_weapons()
	var is_worn := wear(index)
	swap_weapons()
	return is_worn


func swap_weapons() -> void:
	var held := worn[ItemDef.Slot.WEAPON]
	worn[ItemDef.Slot.WEAPON] = worn[SPARE]
	worn[SPARE] = held


func take_off(slot: int) -> bool:
	if slot < 0 or slot >= SLOTS or worn[slot] == null:
		return false
	var at := free_cell(worn[slot].def)
	if at.x < 0:
		return false
	worn[slot].cell = at
	bag.append(worn[slot])
	worn[slot] = null
	return true


func in_bag(index: int) -> Item:
	return bag[index] if index >= 0 and index < bag.size() else null


## amount 0 ya da yığının tamamıysa eşyanın kendisi, yoksa ayrılan parça döner.
func remove_from_bag(index: int, amount: int = 0) -> Item:
	var item := in_bag(index)
	if item == null or amount < 0 or amount > item.count:
		return null
	if amount == 0 or amount == item.count:
		return bag.pop_at(index)
	item.count -= amount
	var part := item.copy()
	part.count = amount
	return part


func find_in_bag(condition: Callable) -> int:
	for i in bag.size():
		if condition.call(bag[i]):
			return i
	return -1


func count_of(def: ItemDef) -> int:
	var total := 0
	for item in bag:
		if item.def == def:
			total += item.count
	return total


## Malzemeyi harcar, harcananların kalite toplamını döndürür; yetmiyorsa -1 ve hiçbir şey harcanmaz.
func consume(def: ItemDef, amount: int, best_first: bool = false) -> int:
	if count_of(def) < amount:
		return -1
	var stacks := bag.filter(func(item: Item) -> bool: return item.def == def)
	stacks.sort_custom(func(a: Item, b: Item) -> bool: return a.quality > b.quality if best_first else a.quality < b.quality)
	var quality := 0
	for item: Item in stacks:
		var used := mini(amount, item.count)
		quality += item.quality * used
		item.count -= used
		amount -= used
		if item.count == 0:
			bag.erase(item)
	return quality


func kg() -> float:
	var total := 0.0
	for item in worn + bag:
		if item:
			total += item.kg()
	return total


## Kuşanılanların Item.code değerleri, FighterState.gear biçiminde.
func gear(damaged_below: float) -> PackedInt32Array:
	var codes: PackedInt32Array = []
	for item in worn:
		codes.append(item.code(damaged_below) if item else 0)
	return codes


## Boş kalan yuvalara ücretsiz başlangıç eşyası koyar (B9 Ekipman kaybı). Kaç parça konduğunu döndürür.
func fill_with(starter: Array[ItemDef]) -> int:
	var given := 0
	var taken: Array[int] = []
	for def in starter:
		# Listedeki ikinci silah yedek yerine geçer.
		var slot := Inventory.SPARE if taken.has(def.slot) else int(def.slot)
		taken.append(def.slot)
		if worn[slot] == null:
			worn[slot] = Item.create(def)
			worn[slot].is_starter = true
			given += 1
	return given


func copy() -> Inventory:
	var other := Inventory.new(grid)
	for slot in SLOTS:
		other.worn[slot] = worn[slot].copy() if worn[slot] else null
	for item in bag:
		other.bag.append(item.copy())
	return other


func become(other: Inventory) -> void:
	worn = other.worn
	bag = other.bag
