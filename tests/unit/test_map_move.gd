extends WorldCase
## Eski haritanın kaydı yeni haritada açılınca (docs/WORLD.md D.4): eşya kaybolmaz, herkes kendi yerleşiminde uyanır.

const OLD_BOUND := "Tozluhan"

var data: Dictionary


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	world = GameWorld.new(balance, RegionLayouts.build(RegionLayouts.Map.WORLD), "yellow", 1)
	for account: String in ["ada", "bora"]:
		world.add_player(world.players.size() + 1, account)
	var guild := world.society.hall.guilds.found("Kül", "ada", 0)
	guild.purse = 100
	data = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	data.players.ada.bound = 4
	data.players.bora.bound = "Külkapı"


func rows(key: String, amount: int) -> Array:
	return JSON.parse_string(JSON.stringify(ItemData.write_all([item_of(key, amount)] as Array[Item])))


func town_at(town: String) -> Array:
	for station in world.layout.stations:
		if station.town == town:
			return [station.position.x, station.position.y, station.position.z]
	return []


func open_new() -> void:
	world = GameWorld.new(balance, RegionLayouts.build(RegionLayouts.Map.ATLAS), "yellow", 1)
	WorldSave.apply(world, data, balance)


func amount(items: Array, key: String) -> int:
	return items.reduce(func(sum: int, one: Item) -> int: return sum + (one.count if one.def.key == key else 0), 0)


func parcels(account: String) -> Array:
	return world.away[account].parcels.map(func(one: WorldPlayer.Parcel) -> Item: return one.item)


func test_everyone_wakes_in_their_own_town() -> void:
	check_eq(world.layout.bind_points[4].name, OLD_BOUND, "eski sıra")
	open_new()
	check_eq(world.layout.bind_points[world.away.ada.bound].name, OLD_BOUND, "sırayla yazılmış bağ")
	check_eq(world.layout.bind_points[world.away.bora.bound].name, "Külkapı", "adıyla yazılmış bağ")
	check(world.away.ada.left_as == null, "eski yerinde kaldı")


func test_camp_goes_to_the_depot_or_the_terminal() -> void:
	for account: String in ["ada", "bora"]:
		data.camps.append({"account": account, "at": [0, 0, 0], "yaw": 0.0, "fuel": 0, "left": 10, "abandoned": false, "forced": false, "chest": rows("iron_ore", 7)})
	open_new()
	var depot: Inventory = world.away.ada.depots[OLD_BOUND]
	check_eq([amount(depot.bag, "iron_ore"), amount(depot.bag, "camp_kit")], [7, 1], "deposu olan yerleşim")
	check_eq([amount(parcels("bora"), "iron_ore"), amount(parcels("bora"), "camp_kit")], [7, 1], "deposu olmayan yerleşim")
	check(world.camps.all.is_empty(), "eski kamp duruyor")


func test_guild_building_returns_as_materials() -> void:
	var piece := {"kind": "chest", "stuff": "wood", "slot": [0, 0, 0, 0], "turn": 0, "durability": 0.5, "ceiling": 1.0, "patches": 0, "open": false,
			"forced": false, "chest": rows("iron_ore", 3)}
	var wall: Dictionary = piece.duplicate(true)
	wall.merge({"kind": "wall", "stuff": "stone", "durability": 1.0, "chest": []}, true)
	data.buildings.append({"id": 1, "guild": data.society.guilds.all[0].id, "at": [0, 0, 0], "yaw": 0.0, "funds": 40, "pieces": [piece, wall]})
	open_new()
	var depot: Inventory = world.away.ada.depots[OLD_BOUND]
	var found: Array = depot.bag + parcels("ada")
	check_eq(amount(found, "iron_ore"), 3, "sandıktaki")
	check_eq(amount(found, "stone"), int(balance.num("building.cost.wall")), "duvarın taşı")
	check_eq(amount(found, "wood"), ceili(balance.num("building.cost.chest") * 0.5), "yarı sağlam sandığın odunu")
	check_eq(world.society.hall.guilds.of("ada").purse, 140, "bakım parası")
	check(world.buildings.all.is_empty(), "yapı duruyor")


func test_loose_goods_wait_by_the_depot() -> void:
	data.objects = [{"kind": WorldObject.Kind.ITEM, "at": town_at(OLD_BOUND), "yaw": 0.0, "left": 5, "items": rows("iron_ore", 4)}]
	open_new()
	var object: WorldObject = world.objects.all.values()[0]
	var depot := world.layout.stations[world.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.town == OLD_BOUND and one.kind == "depot")]
	check(object.position.distance_to(depot.position) < 3.0 and amount(object.items, "iron_ore") == 4, "eşya deponun önünde değil")
	check(object.expires_tick > 60, "hemen yok olacak")


func test_engines_and_soldiers_wait_outside_the_gate() -> void:
	for i in 3:
		data.engines.append({"id": i + 1, "kind": "wagon", "account": "ada", "guild": 0, "at": town_at("Akçapınar"), "yaw": 0.0, "pitch": 0.0, "parts": 0,
				"sabotaged": false, "durability": 1.0, "ceiling": 1.0, "patches": 0, "reload": 0, "stable": "", "bed": rows("iron_ore", 5)})
	data.soldiers.append({"guild": data.society.guilds.all[0].id, "by": "ada", "following": false, "paid": 100, "at": town_at("Akçapınar"), "yaw": 0.0})
	open_new()
	var gate := world.layout.way_into("Akçapınar")[0]
	var spots: Array[Vector3] = []
	for engine: SiegeEngine in world.engines.all.values():
		check(engine.position.distance_to(gate) < 40.0, "araba kapıda değil")
		check(spots.all(func(at: Vector3) -> bool: return at.distance_to(engine.position) > 3.0), "arabalar üst üste")
		check_eq(amount(engine.bed.bag, "iron_ore"), 5, "arabanın yükü")
		spots.append(engine.position)
	check_eq([spots.size(), world.soldiers.all.size()], [3, 1], "araç ve asker")


func test_the_new_save_opens_again_unchanged() -> void:
	open_new()
	var first := WorldSave.write(world)
	check_eq(first.map, "atlas", "harita")
	data = JSON.parse_string(JSON.stringify(first, "", false, true))
	open_new()
	check_eq(JSON.stringify(WorldSave.write(world).players.ada), JSON.stringify(first.players.ada), "ikinci açılış")


func test_the_old_file_is_kept_aside() -> void:
	var store := WorldStore.new("user://test/tasima.kayit")
	WorldStore.erase(store.path)
	DirAccess.remove_absolute(store.path + ".eski")
	check(store.write(data) and store.keep_copy(".eski"), "eşi ayrılmadı")
	var size := FileAccess.get_file_as_bytes(store.path).size()
	data.players.ada.money = 77
	store.write(data)
	check(store.keep_copy(".eski"), "ikinci kez de başarılı sayılmalı")
	check_eq(FileAccess.get_file_as_bytes(store.path + ".eski").size(), size, "ilk eş değişti")
