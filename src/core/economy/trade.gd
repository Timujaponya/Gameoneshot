class_name Trade
extends RefCounted
## İki oyuncunun takası (4.1-1). Önce iki taraf teklifini kilitler; ikisi de kilitliyken teklif değişmez, yalnızca
## onaylanır ya da bozulur. Kilit, görülen teklifin sürümünü taşır: son anda değişen teklif kilitlenmiş sayılmaz.

class Stake:
	var id := 0
	var items: Array[Item] = []
	## Teklif anındaki adetler; yığın sonradan değişirse takas bozulur.
	var counts: PackedInt32Array = []
	var money := 0
	var is_locked := false
	var is_confirmed := false


var sides: Array[Stake] = []
var revision := 1


static func between(a: int, b: int) -> Trade:
	var trade := Trade.new()
	for id: int in [a, b]:
		var side := Stake.new()
		side.id = id
		trade.sides.append(side)
	return trade


func side_of(id: int) -> Stake:
	return sides[0] if sides[0].id == id else sides[1]


func other_side(id: int) -> Stake:
	return sides[1] if sides[0].id == id else sides[0]


func is_locked() -> bool:
	return sides[0].is_locked and sides[1].is_locked


## İki taraf da kilitliyken false: son anda değişiklik yapılamaz.
func offer(id: int, item: Item) -> bool:
	var side := side_of(id)
	if is_locked() or side.items.has(item) or item.is_starter:
		return false
	side.items.append(item)
	side.counts.append(item.count)
	_changed()
	return true


func take_back(id: int, item: Item) -> bool:
	var side := side_of(id)
	var place := side.items.find(item)
	if is_locked() or place < 0:
		return false
	side.items.remove_at(place)
	side.counts.remove_at(place)
	_changed()
	return true


func set_money(id: int, amount: int) -> bool:
	if is_locked() or amount < 0:
		return false
	side_of(id).money = amount
	_changed()
	return true


func lock(id: int, seen_revision: int) -> bool:
	if seen_revision != revision or side_of(id).is_locked:
		return false
	side_of(id).is_locked = true
	return true


## İki taraf da onayladıysa true.
func confirm(id: int) -> bool:
	if not is_locked():
		return false
	side_of(id).is_confirmed = true
	return sides[0].is_confirmed and sides[1].is_confirmed


## Teklif edilenler hâlâ sahibinde ve aynı mı.
func is_sound(id: int, inventory: Inventory, money: int) -> bool:
	var side := side_of(id)
	for i in side.items.size():
		if not inventory.bag.has(side.items[i]) or side.items[i].count != side.counts[i]:
			return false
	return side.money <= money


func _changed() -> void:
	revision += 1
	for side in sides:
		side.is_locked = false
		side.is_confirmed = false
