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
			people[world.players[id].account] = _write_player(world.players[id], tick)
	for account in world.away:
		people[account] = _write_player(world.away[account], tick)
	var objects: Array = []
	for object: WorldObject in world.objects.all.values():
		objects.append({"kind": object.kind, "at": _numbers(object.position), "yaw": object.yaw,
				"left": object.expires_tick - tick, "items": ItemData.write_all(object.items)})
	var creatures: Array = []
	for spot in world.creatures.spots:
		creatures.append(0 if spot.is_alive else maxi(1, spot.born_at - tick))
	return {
		"players": people, "objects": objects, "creatures": creatures,
		"nodes": world.nodes.to_data(tick),
		"merchant": world.economy.merchant.to_data(),
		"market": world.economy.market.to_data(tick),
	}


## Yeni kurulmuş, oyuncusuz dünyaya kaydı uygular.
static func apply(world: GameWorld, data: Dictionary, balance: Node) -> void:
	var tick := world.combat.tick
	var catalog := ItemCatalog.shared(balance)
	for account: String in data.players:
		var player := _read_player(data.players[account], tick, catalog, world)
		player.account = account
		world.away[account] = player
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
	world.economy.merchant.apply_data(data.merchant)
	world.economy.market.apply_data(data.market, tick, catalog)


static func _write_player(player: WorldPlayer, tick: int) -> Dictionary:
	var ready := {}
	for category in player.potion_ready:
		ready[category] = player.potion_ready[category] - tick
	var data := {
		"worn": ItemData.write_all(player.inventory.worn), "bag": ItemData.write_all(player.inventory.bag),
		"money": player.money, "fund": player.fund, "bound": player.bound, "practice": player.practice,
		"tolerance": player.tolerance, "potion_ready": ready, "income_away": player.income_away,
		"parcels": player.parcels.map(func(p: WorldPlayer.Parcel) -> Dictionary:
			return {"item": ItemData.write(p.item), "left": p.ready_tick - tick}),
		"dead": player.is_dead_away,
	}
	if player.left_as:
		var s := player.left_as
		data.state = {"at": _numbers(s.position), "yaw": s.yaw, "health": s.health, "stamina": s.stamina,
				"wounds": Array(s.wounds), "fatigue": s.fatigue_ticks}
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
			player.parcels.append(_parcel(item, tick))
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
			player.parcels.append(_parcel(item, tick + int(row.left)))
	player.is_dead_away = data.dead
	if data.has("state"):
		var s := FighterState.new()
		s.position = _vector(data.state.at)
		s.yaw = data.state.yaw
		s.health = data.state.health
		s.stamina = data.state.stamina
		s.wounds = PackedFloat32Array(data.state.wounds)
		s.fatigue_ticks = int(data.state.fatigue)
		player.left_as = s
	return player


static func _parcel(item: Item, ready_tick: int) -> WorldPlayer.Parcel:
	var parcel := WorldPlayer.Parcel.new()
	parcel.item = item
	parcel.ready_tick = ready_tick
	return parcel


static func _numbers(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _vector(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])
