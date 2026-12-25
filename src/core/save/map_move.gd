class_name MapMove
extends RefCounted
## Eski haritada (dünya, vadi) yazılmış kaydı yeni haritaya taşır (docs/WORLD.md D.4). Kaydın düz verisi üzerinde çalışır;
## sonuç, yeni haritada yazılmış gibi okunur. Hiçbir eşya kaybolmaz: kampın içi ve kiti sahibinin deposuna, lonca yapısı
## malzeme ve sandıklarıyla liderine, yerdeki eşya kendi yerleşiminin deposunun önüne gider. Yerleşimler adlarıyla eşleşir;
## herkes bağlı olduğu yerleşimde uyanır.

const MAPS: Dictionary[String, RegionLayouts.Map] = {"world": RegionLayouts.Map.WORLD, "vale": RegionLayouts.Map.VALE}
## Eski yerleşimin karşılığı yoksa.
const HOME := "Akçapınar"
## Yolun kasaba dışındaki başında duranların aralığı.
const GAP := 5.0

var _data: Dictionary
var _world: GameWorld
var _balance: Node
var _old: RegionLayout
var _new: RegionLayout
## Kapının önünde yer tutanlar, yerleşim -> adet.
var _parked: Dictionary[String, int] = {}
## Deponun önüne bırakılanlar.
var _dropped: Dictionary[String, int] = {}


static func can_move(from: String, layout: RegionLayout) -> bool:
	return layout.stage > 0 and MAPS.has(from)


## data'ya dokunmaz.
static func moved(data: Dictionary, world: GameWorld, balance: Node) -> Dictionary:
	var move := MapMove.new()
	move._data = data.duplicate(true)
	move._world = world
	move._balance = balance
	move._old = RegionLayouts.build(MAPS[data.get("map", "vale")])
	move._new = world.layout
	move._run()
	return move._data


func _run() -> void:
	for account: String in _data.players:
		var row: Dictionary = _data.players[account]
		row.bound = _bond_of(row.bound)
		# Yeri, haritası ve çizdikleri eski dünyanındır; bulduğu yerlerin adı ve haritacılığı kalır.
		for part: String in ["state", "chart", "known", "ink"]:
			row.erase(part)
	for row: Dictionary in _data.get("camps", []):
		var items: Array = row.chest.duplicate()
		items.append(ItemData.write(Item.create(_catalog().by_key("camp_kit"))))
		_return_to(row.account, items, row.at)
	for row: Dictionary in _data.get("rigs", []):
		if row.kind != "sign":
			_return_to(_account_of(int(row.owner)), [ItemData.write(Item.create(_catalog().by_key(row.kind)))], row.at)
	for row: Dictionary in _data.get("buildings", []):
		_take_down(row)
	for row: Dictionary in _data.objects:
		row.at = _by_the_depot(_town_near(row.at))
		row.left = maxi(int(row.left), _world.objects.longest_life())
	for part: String in ["engines", "crews", "escorts", "soldiers"]:
		for row: Dictionary in _data.get(part, []):
			if row.get("stable", "") == "":
				var spot := _by_the_gate(_town_near(row.at))
				row.at = [spot.x, spot.y, spot.z]
	for row: Dictionary in _data.get("mounts", []):
		if int(row.state) == Mounts.State.STANDING:
			row.state = Mounts.State.STABLED
			row.town = _town_near(row.at)
	_data.map = _new.key
	_data.camps = []
	_data.rigs = []
	_data.buildings = []
	_data.creatures = []
	_data.erase("herds")
	_data.erase("wildlife")
	_data.erase("nodes")
	# Süren olay eski yerindeydi; geçmişi ve sonraki olayın zamanı kalır.
	if _data.has("events"):
		_data.events.erase("now")


func _catalog() -> ItemCatalog:
	return ItemCatalog.shared(_balance)


## Eski sıra numarası -> yeni haritadaki ruh bağı.
func _bond_of(old: Variant) -> String:
	var name: String = old if old is String else _old.bind_points[clampi(int(old), 0, _old.bind_points.size() - 1)].name
	return name if _new.bind_points.any(func(point: RegionLayout.BindPoint) -> bool: return point.name == name) else HOME


func _account_of(number: int) -> String:
	for account: String in _data.players:
		if int(_data.players[account].get("number", 0)) == number and number != 0:
			return account
	return ""


## Eski haritada buraya en yakın, yeni haritada terminali de olan yerleşim.
func _town_near(at: Array) -> String:
	var town := HOME
	var nearest := INF
	for station in _old.stations:
		var away := Vector2(at[0], at[2]).distance_to(Vector2(station.position.x, station.position.z))
		if station.kind == "terminal" and away < nearest and _station(station.town, "terminal") >= 0:
			nearest = away
			town = station.town
	return town


func _station(town: String, kind: String) -> int:
	return _new.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.town == town and one.kind == kind)


## Sahibi bağlı olduğu yerleşimde bulur: deposu varsa orada, yoksa terminalinde. Sahibi bilinmeyen, deponun önüne bırakılır.
func _return_to(account: String, items: Array, at: Array) -> void:
	items = items.filter(func(row: Variant) -> bool: return row != null)
	if items.is_empty():
		return
	if not _data.players.has(account):
		_data.objects.append({"kind": WorldObject.Kind.CORPSE if items.size() > 1 else WorldObject.Kind.ITEM, "at": at, "yaw": 0.0, "left": 0, "items": items})
		return
	var player: Dictionary = _data.players[account]
	if _station(player.bound, "depot") >= 0:
		if not player.has("depots"):
			player.depots = {}
		if not player.depots.has(player.bound):
			player.depots[player.bound] = []
		player.depots[player.bound].append_array(items)
	else:
		for item: Dictionary in items:
			player.parcels.append({"item": item, "town": player.bound, "left": 0})


## Yapı sökülür: parçalar sağlamlığı kadar malzeme, sandıklar içindekiyle lideredir; bakım parası loncanın kasasına döner.
func _take_down(row: Dictionary) -> void:
	var found: Array = _data.society.get("guilds", {}).get("all", []).filter(func(one: Dictionary) -> bool: return int(one.id) == int(row.guild))
	var leader := ""
	if not found.is_empty():
		found[0].purse = int(found[0].purse) + int(row.funds)
		for account: String in found[0].members:
			if int(found[0].members[account]) == Guilds.Rank.LEADER:
				leader = account
	var stuffs: Dictionary[String, float] = {}
	var items: Array = []
	for piece: Dictionary in row.pieces:
		if not Piece.KEYS.has(piece.kind) or not Piece.STUFFS.has(piece.stuff):
			continue
		var key: String = Buildings.MATERIALS[Piece.STUFFS.find(piece.stuff)]
		var cost := _balance.num("building.cost." + piece.kind) as float
		stuffs[key] = stuffs.get(key, 0.0) + cost * clampf(piece.durability, 0.0, 1.0)
		items.append_array(piece.get("chest", []))
	for key in stuffs:
		var def := _catalog().by_key(key)
		var left := ceili(stuffs[key])
		while left > 0:
			items.append(ItemData.write(Item.create(def, 1.0, mini(left, def.stack))))
			left -= def.stack
	_return_to(leader, items, row.at)


## Yerleşimin deposunun, yoksa terminalinin önünde boş bir yer.
func _by_the_depot(town: String) -> Array:
	var depot := _station(town, "depot")
	var station := _new.stations[depot if depot >= 0 else _station(town, "terminal")]
	var i: int = _dropped.get(town, 0)
	_dropped[town] = i + 1
	var at := station.position + station.facing * 1.3 + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * 0.35 * sqrt(i)
	at = _new.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = _new.arena.ground_height(at + Vector3.UP * 0.5)
	return [at.x, at.y, at.z]


## Kapının dışında, yola yan yana dizilir.
func _by_the_gate(town: String) -> Vector3:
	var way := _new.way_into(town)
	var out := (way[0] - way[mini(1, way.size() - 1)]).normalized()
	var i: int = _parked.get(town, 0)
	while true:
		var at := way[0] + out * (GAP + GAP * (i / 4)) + out.cross(Vector3.UP) * GAP * (i % 4 - 1.5)
		i += 1
		at.y = _new.arena.base_height(at.x, at.z)
		if i > 200 or not _new.arena.is_taken(at + Vector3.UP * 1.6, Vector3(3.2, 2.4, 3.2), 0.0, null):
			_parked[town] = i
			return at
	return way[0]
