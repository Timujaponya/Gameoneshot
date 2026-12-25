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
			people[world.players[id].account] = _write_player(world.players[id], tick, world)
	for account in world.away:
		people[account] = _write_player(world.away[account], tick, world)
	var objects: Array = []
	for object: WorldObject in world.objects.all.values():
		if object.kind == WorldObject.Kind.PROP:
			continue
		objects.append({"kind": object.kind, "at": _numbers(object.position), "yaw": object.yaw,
				"left": object.expires_tick - tick, "items": ItemData.write_all(object.items)})
	for flight in world.flying.flights:
		# Havadaki silah düşmüş sayılır.
		var at := flight.shot.position
		at.y = world.layout.arena.ground_height(at)
		objects.append({"kind": WorldObject.Kind.ITEM, "at": _numbers(at), "yaw": 0.0,
				"left": world.objects.longest_life(), "items": ItemData.write_all([flight.item] as Array[Item])})
	var creatures: Array = []
	for spot in world.creatures.spots:
		creatures.append(0 if spot.is_alive else maxi(1, spot.born_at - tick) if spot.born_at < Creatures.NEVER else 0)
	var merchants := {}
	for station in world.economy.merchants:
		merchants[world.layout.stations[station].town] = world.economy.merchants[station].to_data()
	return {
		"map": world.layout.key, "players": people, "objects": objects, "creatures": creatures,
		"herds": world.herds.to_data(), "wildlife": world.wildlife.to_data(),
		"nodes": world.nodes.to_data(tick), "day": world.climate.day, "days": world.climate.days, "weather": world.climate.weather_seed,
		"camps": world.camps.all.values().map(_write_tent),
		"merchants": merchants, "firsts": _write_firsts(world),
		"market": world.economy.market.to_data(tick), "society": world.society.to_data(tick), "buildings": world.buildings.to_data(),
		"engines": world.engines.to_data(world.wagons.stabled), "crews": world.crews.to_data(world), "rigs": world.rigs.to_data(), "lairs": world.dungeons.to_data(),
		"workers": world.workers.to_data(), "soldiers": world.soldiers.to_data(world), "leases": world.leases.to_data(world.layout), "folk": world.folk.to_data(tick), "events": world.world_events.to_data(tick),
		"mounts": world.mounts.to_data(world), "escorts": world.escorts.to_data(world),
		"legends": world.legends.to_data(tick), "grandmaster": world.grandmaster.to_data(tick),
		"workshops": world.workshops.to_data(tick),
	}


## Yeni kurulmuş, oyuncusuz dünyaya kaydı uygular. Kayıt başka bir haritadansa (sürüm 1 yalnızca vadiydi) oyuncular
## eşyaları, paraları ve ilanlarıyla gelir; yere bağlı olanlar (konum, ruh bağı, damarlar, yerdeki eşya) yeniden kurulur.
static func apply(world: GameWorld, data: Dictionary, balance: Node) -> void:
	LegendMark.pool = {}
	if MapMove.can_move(data.get("map", "vale"), world.layout):
		data = MapMove.moved(data, world, balance)
	_apply(world, data, balance)
	LegendMark.pool = null


## Sürüm 26'ya dek odalar haritanın sınırından 400 m ötedeydi; oradaki eşya odasıyla birlikte taşınır.
static func _moved(at: Vector3, world: GameWorld) -> Vector3:
	var half := world.layout.arena.half_extent
	return at + Vector3(CombatArena.ROOMS_AT - half - 400.0, 0, 0) if at.x > half + 200.0 and at.x < CombatArena.ROOMS_FROM else at


static func _apply(world: GameWorld, data: Dictionary, balance: Node) -> void:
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
			player.ink = MapInk.new()
		world.away[account] = player
	_number_people(world)
	if data.has("society"):
		world.society.apply_data(data.society, tick)
	world.climate.day = data.get("day", world.climate.day)
	world.climate.days = int(data.get("days", 0))
	world.climate.weather_seed = int(data.get("weather", world.climate.weather_seed))
	world.economy.market.apply_data(data.market, tick, catalog)
	for listing in world.economy.market.listings:
		listing.town = _town(listing.town, world)
	world.legends.apply_data(data.get("legends", []), tick)
	world.grandmaster.apply_data(data.get("grandmaster", []), tick, catalog)
	if not is_same_map:
		world.workers.apply_data(data.get("workers", []), world, false)
		world.mounts.apply_data(data.get("mounts", []), world, false)
		return
	for row: Dictionary in data.objects:
		var items: Array[Item] = []
		items.assign(ItemData.read_all(row.items, catalog).filter(func(item: Item) -> bool: return item != null))
		if not items.is_empty():
			# Sahibinin savaşçı numarası oturumla biter; ceset sahipsiz kalır.
			world.objects.restore(int(row.kind), items, world.dungeons.outside_of(_moved(_vector(row.at), world)), row.yaw, tick, int(row.left))
	for i in mini(data.creatures.size(), world.creatures.spots.size()):
		# Kapalı zindan kayda girmez; yeniden açılmayı bekler.
		if data.creatures[i] > 0 and world.creatures.spots[i].born_at < Creatures.NEVER:
			world.creatures.keep_dead(i, tick + int(data.creatures[i]))
	world.herds.apply_data(data.get("herds", {}))
	world.wildlife.apply_data(data.get("wildlife", {}))
	world.dungeons.apply_data(data.get("lairs", {}))
	if data.has("nodes"):
		world.nodes.apply_data(data.nodes, tick)
	world.workshops.apply_data(data.get("workshops", []), tick)
	for i in world.layout.places.size():
		var row: Dictionary = data.get("firsts", {}).get(world.layout.places[i].name, {})
		if not row.is_empty():
			var first := Cartography.First.new()
			first.accounts.assign(row.by)
			first.day = int(row.day)
			world.maps.firsts[i] = first
	world.buildings.apply_data(data.get("buildings", []), world)
	world.engines.apply_data(data.get("engines", []), world.wagons)
	world.crews.apply_data(data.get("crews", []), world)
	world.rigs.apply_data(data.get("rigs", []))
	world.workers.apply_data(data.get("workers", []), world, true)
	world.soldiers.apply_data(data.get("soldiers", []), world)
	world.leases.apply_data(data.get("leases", []), world, catalog)
	world.folk.apply_data(data.get("folk", []), tick)
	world.world_events.apply_data(data.get("events", {}), world)
	world.mounts.apply_data(data.get("mounts", []), world, true)
	world.escorts.apply_data(data.get("escorts", []), world)
	for row: Dictionary in data.get("camps", []):
		world.camps.add(_read_tent(row, world, catalog))
	var merchants: Dictionary = data.merchants if data.has("merchants") else {"Külkapı": data.merchant}
	for station in world.economy.merchants:
		var town := world.layout.stations[station].town
		if merchants.has(town):
			world.economy.merchants[station].apply_data(merchants[town])


## Aşama 7'den önceki kayıtta kalıcı numara yoktur.
static func _number_people(world: GameWorld) -> void:
	var last := 0
	for player: WorldPlayer in world.away.values():
		last = maxi(last, player.number)
	for player: WorldPlayer in world.away.values():
		if player.number == 0:
			last += 1
			player.number = last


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


## Beceriler, sınıf ve mastery adlarıyla yazılır; denge dosyasındaki sıraları değişebilir.
static func _write_growth(growth: Growth, world: GameWorld) -> Dictionary:
	var rows := {}
	for skill in world.experience.book.all:
		if growth.xp[skill.index] > 0.0 or growth.craft[skill.index] > 0:
			rows[skill.key] = [growth.xp[skill.index], growth.surpass[skill.index], growth.craft[skill.index], growth.milestones[skill.index]]
	var path := world.combat.rules.book.path_of(growth.path)
	var mastery := world.combat.rules.book.mastery_of(growth.mastery)
	return {"path": path.key if path else "", "mastery": mastery.key if mastery else "", "general": growth.general,
			"companion": growth.companion, "skills": rows,
			"loadouts": growth.loadouts.map(func(one: Loadout) -> Array: return _write_loadout(one, world))}


static func _write_loadout(one: Loadout, world: GameWorld) -> Array:
	var book := world.combat.rules.book
	var path := book.path_of(one.path)
	var mastery := book.mastery_of(one.mastery)
	var row: Array = [path.key if path else "", mastery.key if mastery else ""]
	for id: int in [one.weapon, one.spare]:
		var def := world.experience.catalog.by_id(id)
		row.append(def.key if def else "")
	return row


static func _path_id(key: String, book: AbilityBook) -> int:
	return maxi(0, book.paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == key))


static func _mastery_id(key: String, book: AbilityBook) -> int:
	return maxi(0, book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool: return m != null and m.key == key))


static func _read_growth(data: Dictionary, world: GameWorld) -> Growth:
	var book := world.combat.rules.book
	var growth := Growth.new(world.experience.book)
	growth.path = _path_id(data.get("path", ""), book)
	growth.mastery = _mastery_id(data.get("mastery", ""), book)
	growth.general = data.get("general", 0.0)
	growth.companion = data.get("companion", 0.0)
	for key: String in data.get("skills", {}):
		var skill := world.experience.book.by_key(key)
		if skill:
			growth.xp[skill.index] = data.skills[key][0]
			growth.surpass[skill.index] = int(data.skills[key][1])
			growth.craft[skill.index] = int(data.skills[key][2])
			# Sürüm 9 ve öncesinde dönüm noktası yoktu; hak edilen ödül sonraki üretimde verilir.
			growth.milestones[skill.index] = int(data.skills[key][3]) if data.skills[key].size() > 3 else 0
	var rows: Array = data.get("loadouts", [])
	for i in mini(rows.size(), Loadout.COUNT):
		var one := growth.loadouts[i]
		one.path = _path_id(rows[i][0], book)
		one.mastery = _mastery_id(rows[i][1], book)
		var catalog := world.experience.catalog
		one.weapon = catalog.by_key(rows[i][2]).id if catalog.has_key(rows[i][2]) else 0
		one.spare = catalog.by_key(rows[i][3]).id if catalog.has_key(rows[i][3]) else 0
	return growth


static func _write_player(player: WorldPlayer, tick: int, world: GameWorld) -> Dictionary:
	var ready := {}
	for category in player.potion_ready:
		ready[category] = player.potion_ready[category] - tick
	var data := {
		"worn": ItemData.write_all(player.inventory.worn), "bag": ItemData.write_all(player.inventory.bag),
		"number": player.number, "money": player.money, "fund": player.fund, "bound": world.layout.bind_points[player.bound].name, "practice": player.practice,
		"tolerance": player.tolerance, "potion_ready": ready, "income_away": player.income_away,
		"parcels": player.parcels.map(func(p: WorldPlayer.Parcel) -> Dictionary:
			return {"item": ItemData.write(p.item), "town": p.town, "left": p.ready_tick - tick}),
		"vault": ItemData.write_all(player.vault.bag), "depots": _write_depots(player), "plots": Garden.to_data(player.plots, tick),
		"dead": player.is_dead_away, "steps": player.steps, "story": world.story.to_data(player.tale), "home": player.home_tier, "xp": player.chart.xp,
		"growth": _write_growth(player.growth, world), "lore": player.lore.to_data(),
		"chart": Marshalls.raw_to_base64(player.chart.cells.compress(FileAccess.COMPRESSION_DEFLATE)), "cells": player.chart.cells.size(), "places": _write_places(player.chart, world.layout), "ink": player.ink.to_data(),
	}
	if player.sheet:
		data.name = player.sheet.name
		data.look = Array(player.sheet.look)
		data.cosmetics = range(Profiles.KINDS.size()).map(func(kind: int) -> String:
			return Profiles.worn(world.profiles.balance, kind, player.sheet.worn[kind]).get("id", ""))
	if player.profile:
		data.profile = player.profile
	if player.motto:
		data.motto = [player.motto, player.motto_state]
	if player.left_as:
		var s := player.left_as
		data.state = {"at": _numbers(s.position), "yaw": s.yaw, "health": s.health, "stamina": s.stamina,
				"essence": s.essence, "cooldowns": Array(s.cooldowns),
				"wounds": Array(s.wounds), "fatigue": s.fatigue_ticks, "chill": s.chill, "heat": s.heat}
	return data


static func _read_player(data: Dictionary, tick: int, catalog: ItemCatalog, world: GameWorld) -> WorldPlayer:
	var player := WorldPlayer.new()
	player.inventory = world.new_inventory()
	player.inventory.worn = ItemData.read_all(data.worn, catalog)
	player.inventory.worn.resize(Inventory.SLOTS)
	player.growth = _read_growth(data.get("growth", {}), world)
	player.lore = Lore.from_data(data.get("lore", {}))
	for item in ItemData.read_all(data.bag, catalog):
		# Çanta küçültüldüyse ya da eşya büyüdüyse yeniden yerleştirilir; sığmayan teslimata düşer.
		if item == null:
			continue
		if player.inventory.fits(item.def, item.cell):
			player.inventory.bag.append(item)
		elif not player.inventory.take(item, false):
			player.parcels.append(_parcel(item, _town("", world), tick))
	player.chart = _blank_chart(world, int(data.get("xp", 0)))
	if data.has("known"):
		# Sürüm 26'ya dek sıkıştırılmadan yazılırdı.
		var known := Marshalls.base64_to_raw(data.known)
		if known.size() == player.chart.cells.size():
			player.chart.cells = known
	elif int(data.get("cells", 0)) == player.chart.cells.size():
		player.chart.cells = Marshalls.base64_to_raw(data.chart).decompress(player.chart.cells.size(), FileAccess.COMPRESSION_DEFLATE)
	for i in world.layout.places.size():
		player.chart.stages[i] = int(data.get("places", {}).get(world.layout.places[i].name, 0))
	player.ink = MapInk.from_data(data.get("ink", {}))
	player.vault = world.new_chest("domain.vault")
	player.plots = world.garden.read(data.get("plots", []), tick)
	_fill_chest(player.vault, data.get("vault", []), player, tick, catalog, world)
	for town: String in data.get("depots", {}):
		player.depots[town] = world.new_chest("domain.depot")
		_fill_chest(player.depots[town], data.depots[town], player, tick, catalog, world)
	player.number = int(data.get("number", 0))
	if data.has("name"):
		# Sürüm 10 ve öncesinde ad yoktu; sahibi dönünce seçer.
		player.sheet = CharacterSheet.new()
		player.sheet.name = data.name
		for i in mini(data.look.size(), player.sheet.look.size()):
			player.sheet.look[i] = int(data.look[i])
		var cosmetics: Array = data.get("cosmetics", [])
		for kind in mini(cosmetics.size(), Profiles.KINDS.size()):
			player.sheet.worn[kind] = Profiles.number_of(world.profiles.balance, kind, cosmetics[kind])
	player.profile = data.get("profile", "")
	if data.has("motto"):
		player.motto = data.motto[0]
		player.motto_state = int(data.motto[1]) as WorldPlayer.Motto
	# Sürüm 24 ve öncesinin oyuncusu yeni değildir.
	player.steps = int(data.get("steps", FirstSteps.ALL))
	player.tale = world.story.from_data(data.get("story", {}))
	player.home_tier = int(data.get("home", 0))
	player.money = int(data.money)
	player.fund = int(data.fund)
	# Sürüm 29'a dek sırasıyla yazılırdı; harita büyüyünce sıra kayar.
	if data.bound is String:
		player.bound = maxi(0, world.layout.bind_points.find_custom(func(one: RegionLayout.BindPoint) -> bool: return one.name == data.bound))
	else:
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
		s.essence = data.state.get("essence", 0.0)
		if data.state.has("cooldowns"):
			s.cooldowns = PackedInt32Array(data.state.cooldowns)
		s.wounds = PackedFloat32Array(data.state.wounds)
		s.fatigue_ticks = int(data.state.fatigue)
		s.chill = data.state.get("chill", 0.0)
		s.heat = data.state.get("heat", 0.0)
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
