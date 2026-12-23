class_name WorldSave
extends RefCounted
## GameWorld'ün kalıcı kısmı ile düz veri arasında çeviri (B1 Dünya modeli). Dünyanın tamamı tek parça yazılır:
## eşya ve para hiçbir zaman iki yerde birden ya da hiçbir yerde görünmez. Süreler kalan adım olarak saklanır.


static func write(world: GameWorld) -> Dictionary:
	var tick := world.combat.tick
	var people := {}
	for id in world.players:
		if world.players[id].account:
			world.remember_fighter(id)
			people[world.players[id].account] = _write_player(world.players[id], tick, world.layout)
	for account in world.away:
		people[account] = _write_player(world.away[account], tick, world.layout)
	var objects: Array = []
	for object: WorldObject in world.objects.all.values():
		objects.append({"kind": object.kind, "at": _numbers(object.position), "yaw": object.yaw,
				"left": object.expires_tick - tick, "items": ItemData.write_all(object.items)})
	var creatures: Array = []
	for spot in world.creatures.spots:
		creatures.append(0 if spot.is_alive else maxi(1, spot.born_at - tick))
	var merchants := {}
	for station in world.economy.merchants:
		merchants[world.layout.stations[station].town] = world.economy.merchants[station].to_data()
	return {
		"map": world.layout.key, "players": people, "objects": objects, "creatures": creatures,
		"nodes": world.nodes.to_data(tick), "day": world.climate.day, "days": world.climate.days,
		"camps": world.camps.all.values().map(_write_tent),
		"merchants": merchants, "firsts": _write_firsts(world),
		"market": world.economy.market.to_data(tick),
	}


## Yeni kurulmuş, oyuncusuz dünyaya kaydı uygular. Kayıt başka bir haritadansa (sürüm 1 yalnızca vadiydi) oyuncular
## eşyaları, paraları ve ilanlarıyla gelir; yere bağlı olanlar (konum, ruh bağı, damarlar, yerdeki eşya) yeniden kurulur.
static func apply(world: GameWorld, data: Dictionary, balance: Node) -> void:
	var tick := world.combat.tick
	var catalog := ItemCatalog.shared(balance)
	var is_same_map: bool = data.get("map", "vale") == world.layout.key
	for account: String in data.players:
		var player := _read_player(data.players[account], tick, catalog, world)
		player.account = account
		if not is_same_map:
			player.left_as = null
			player.bound = 0
			player.chart = _blank_chart(world, player.chart.xp)
		world.away[account] = player
	world.climate.day = data.get("day", world.climate.day)
	world.climate.days = int(data.get("days", 0))
	world.economy.market.apply_data(data.market, tick, catalog)
	for listing in world.economy.market.listings:
		listing.town = _town(listing.town, world)
	if not is_same_map:
		return
	for row: Dictionary in data.objects:
		var items: Array[Item] = []
		items.assign(ItemData.read_all(row.items, catalog).filter(func(item: Item) -> bool: return item != null))
		if not items.is_empty():
			# Sahibinin savaşçı numarası oturumla biter; ceset sahipsiz kalır.
			world.objects.restore(int(row.kind), items, _vector(row.at), row.yaw, tick, int(row.left))
	for i in mini(data.creatures.size(), world.creatures.spots.size()):
		if data.creatures[i] > 0:
			world.creatures.keep_dead(i, tick + int(data.creatures[i]))
	world.nodes.apply_data(data.nodes, tick)
	for i in world.layout.places.size():
		var row: Dictionary = data.get("firsts", {}).get(world.layout.places[i].name, {})
		if not row.is_empty():
			var first := Cartography.First.new()
			first.accounts.assign(row.by)
			first.day = int(row.day)
			world.maps.firsts[i] = first
	for row: Dictionary in data.get("camps", []):
		world.camps.add(_read_tent(row, world, catalog))
	var merchants: Dictionary = data.merchants if data.has("merchants") else {"Külkapı": data.merchant}
	for station in world.economy.merchants:
		var town := world.layout.stations[station].town
		if merchants.has(town):
			world.economy.merchants[station].apply_data(merchants[town])


static func _write_depots(player: WorldPlayer) -> Dictionary:
	var rows := {}
	for town in player.depots:
		rows[town] = ItemData.write_all(player.depots[town].bag)
	return rows


## Depo küçültüldüyse sığmayan eşya teslimata düşer; hiçbir şey kaybolmaz.
static func _fill_chest(chest: Inventory, rows: Array, player: WorldPlayer, tick: int, catalog: ItemCatalog, world: GameWorld) -> void:
	for item in ItemData.read_all(rows, catalog):
		if item == null:
			continue
		if chest.fits(item.def, item.cell):
			chest.bag.append(item)
		elif not chest.take(item, false):
			player.parcels.append(_parcel(item, _town("", world), tick))


static func _blank_chart(world: GameWorld, xp: int) -> Chart:
	var chart := world.maps.new_chart()
	chart.xp = xp
	return chart


## Yerler adlarıyla yazılır; harita değişince sıraları kayabilir.
static func _write_places(chart: Chart, layout: RegionLayout) -> Dictionary:
	var stages := {}
	for i in chart.stages.size():
		if chart.stages[i] > 0:
			stages[layout.places[i].name] = chart.stages[i]
	return stages


static func _write_firsts(world: GameWorld) -> Dictionary:
	var rows := {}
	for place in world.maps.firsts:
		rows[world.layout.places[place].name] = {"by": world.maps.firsts[place].accounts, "day": world.maps.firsts[place].day}
	return rows


static func _write_tent(tent: Campsites.Tent) -> Dictionary:
	return {"account": tent.account, "at": _numbers(tent.position), "yaw": tent.yaw, "fuel": tent.fuel_ticks,
			"left": tent.left_ticks, "abandoned": tent.is_abandoned, "forced": tent.is_forced,
			"chest": ItemData.write_all(tent.chest.bag)}


static func _read_tent(row: Dictionary, world: GameWorld, catalog: ItemCatalog) -> Campsites.Tent:
	var tent := Campsites.Tent.new()
	tent.account = row.account
	tent.position = _vector(row.at)
	tent.yaw = row.yaw
	tent.fuel_ticks = int(row.fuel)
	tent.left_ticks = int(row.left)
	tent.is_abandoned = row.abandoned
	tent.is_forced = row.forced
	tent.chest = world.camps.empty_chest()
	for item in ItemData.read_all(row.chest, catalog):
		if item and tent.chest.fits(item.def, item.cell):
			tent.chest.bag.append(item)
	return tent


static func _write_player(player: WorldPlayer, tick: int, layout: RegionLayout) -> Dictionary:
	var ready := {}
	for category in player.potion_ready:
		ready[category] = player.potion_ready[category] - tick
	var data := {
		"worn": ItemData.write_all(player.inventory.worn), "bag": ItemData.write_all(player.inventory.bag),
		"money": player.money, "fund": player.fund, "bound": player.bound, "practice": player.practice,
		"tolerance": player.tolerance, "potion_ready": ready, "income_away": player.income_away,
		"parcels": player.parcels.map(func(p: WorldPlayer.Parcel) -> Dictionary:
			return {"item": ItemData.write(p.item), "town": p.town, "left": p.ready_tick - tick}),
		"vault": ItemData.write_all(player.vault.bag), "depots": _write_depots(player),
		"dead": player.is_dead_away, "xp": player.chart.xp,
		"known": Marshalls.raw_to_base64(player.chart.cells), "places": _write_places(player.chart, layout),
	}
	if player.left_as:
		var s := player.left_as
		data.state = {"at": _numbers(s.position), "yaw": s.yaw, "health": s.health, "stamina": s.stamina,
				"wounds": Array(s.wounds), "fatigue": s.fatigue_ticks, "chill": s.chill}
	return data


static func _read_player(data: Dictionary, tick: int, catalog: ItemCatalog, world: GameWorld) -> WorldPlayer:
	var player := WorldPlayer.new()
	player.inventory = world.new_inventory()
	player.inventory.worn = ItemData.read_all(data.worn, catalog)
	for item in ItemData.read_all(data.bag, catalog):
		# Çanta küçültüldüyse ya da eşya büyüdüyse yeniden yerleştirilir; sığmayan teslimata düşer.
		if item == null:
			continue
		if player.inventory.fits(item.def, item.cell):
			player.inventory.bag.append(item)
		elif not player.inventory.take(item, false):
			player.parcels.append(_parcel(item, _town("", world), tick))
	player.chart = _blank_chart(world, int(data.get("xp", 0)))
	var known := Marshalls.base64_to_raw(data.get("known", ""))
	if known.size() == player.chart.cells.size():
		player.chart.cells = known
	for i in world.layout.places.size():
		player.chart.stages[i] = int(data.get("places", {}).get(world.layout.places[i].name, 0))
	player.vault = world.new_chest("domain.vault")
	_fill_chest(player.vault, data.get("vault", []), player, tick, catalog, world)
	for town: String in data.get("depots", {}):
		player.depots[town] = world.new_chest("domain.depot")
		_fill_chest(player.depots[town], data.depots[town], player, tick, catalog, world)
	player.money = int(data.money)
	player.fund = int(data.fund)
	player.bound = clampi(int(data.bound), 0, world.layout.bind_points.size() - 1)
	player.income_away = int(data.income_away)
	for trade: String in data.practice:
		player.practice[trade] = int(data.practice[trade])
	for category: String in data.tolerance:
		player.tolerance[category] = data.tolerance[category]
	for category: String in data.potion_ready:
		player.potion_ready[category] = tick + int(data.potion_ready[category])
	for row: Dictionary in data.parcels:
		var item := ItemData.read(row.item, catalog)
		if item:
			player.parcels.append(_parcel(item, _town(row.get("town", ""), world), tick + int(row.left)))
	player.is_dead_away = data.dead
	if data.has("state"):
		var s := FighterState.new()
		s.position = _vector(data.state.at)
		s.yaw = data.state.yaw
		s.health = data.state.health
		s.stamina = data.state.stamina
		s.wounds = PackedFloat32Array(data.state.wounds)
		s.fatigue_ticks = int(data.state.fatigue)
		s.chill = data.state.get("chill", 0.0)
		player.left_as = s
	return player


## Kayıttaki yerleşimde terminal yoksa ilk terminalin yerleşimi.
static func _town(town: String, world: GameWorld) -> String:
	var terminal := world.layout.terminal_in(town)
	return world.layout.stations[terminal].town if terminal >= 0 else ""


static func _parcel(item: Item, town: String, ready_tick: int) -> WorldPlayer.Parcel:
	var parcel := WorldPlayer.Parcel.new()
	parcel.item = item
	parcel.town = town
	parcel.ready_tick = ready_tick
	return parcel


static func _numbers(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _vector(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])
