class_name EconomyCase
extends WorldCase
## Bir arada duran bütün iş yerleri ve birkaç kaynak yeri olan küçük kasaba. İki oyuncu da ortasındadır.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const TOWN := Vector3(0, 0, 30)
const MINE := Vector3(40, 0, 40)


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	# Buradaki üretim testleri usta ellerdedir; öğrenmeyi test_lore sınar.
	for id: int in [A, B]:
		world.players[id].lore.learn_all(RecipeBook.shared(balance))
		for station in world.layout.stations:
			world.players[id].lore.renown[station.town] = 100.0
	place(A, TOWN)
	place(B, TOWN + Vector3(0, 0, -1.4))
	world.sync_gear(A)
	world.sync_gear(B)


func furnish(layout: RegionLayout) -> void:
	for kind: String in ["forge", "bench", "cauldron", "merchant", "terminal"]:
		layout.add_station(kind, kind, TOWN)
	for i in 12:
		layout.add_site("iron", MINE.x + i * 4.0, MINE.z)


func player(id: int) -> WorldPlayer:
	return world.players[id]


func act(id: int, op: GameWorld.Op, index: int = 0, amount: int = 0, target: int = 0) -> bool:
	return world.act(id, op, index, GameWorld.ANY_ITEM, amount, target)


func recipe(key: String) -> int:
	return RecipeBook.shared(balance).for_item(key).id


func amount_of(id: int, key: String) -> int:
	return player(id).inventory.count_of(ItemCatalog.shared(balance).by_key(key))


func was_told(id: int, note: WorldPlayer.Note) -> bool:
	return player(id).messages.any(func(m: WorldPlayer.Message) -> bool: return m.note == note)


## Dünyadaki bütün para: oyuncular, fonlar, tüccar.
func all_money() -> int:
	var total := world.economy.merchants[3].budget
	for one: WorldPlayer in world.players.values() + world.away.values():
		total += one.money + one.fund
	return total


## Dünyadaki bütün eşyalar: anahtar -> adet. Tüccar stoğu sayılmaz.
func all_items() -> Dictionary:
	var total := {}
	var items: Array[Item] = []
	for one: WorldPlayer in world.players.values() + world.away.values():
		items.append_array(one.inventory.worn)
		items.append_array(one.inventory.bag)
		for parcel in one.parcels:
			items.append(parcel.item)
	for listing in world.economy.market.listings:
		items.append(listing.item)
	for object: WorldObject in world.objects.all.values():
		# Çevrede duran dal ve kaya kimsenin eşyası değildir (9.50).
		if object.kind != WorldObject.Kind.PROP:
			items.append_array(object.items)
	for one in items:
		if one:
			total[one.def.key] = total.get(one.def.key, 0) + one.count
	return total
