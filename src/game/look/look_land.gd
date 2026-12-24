class_name LookLand
extends RefCounted
## Zengin görünümün arazi haritaları: biyom payı, yükseklik ve basılmış yerler. Gölgelendiriciler bunları
## land.gdshaderinc ile okur. Pişmiş zeminde yollar ve su yatağı hazır gelir (GroundGrid.wear).

## Basılmışlık, kenarından bu kadar içeride ya da dışarıda doyar (metre).
const DEPTH := 6.0
const TOWN_REACH := 12.0

var side := 0
var edge := 0.0
## Nokta başına bir metre.
var wear: PackedByteArray = []

var _textures: Array[ImageTexture] = []
var _is_stale := false


static func plan(layout: RegionLayout) -> LookLand:
	var made := LookLand.new()
	made.edge = layout.arena.half_extent + RegionView.RIM
	made.side = int(made.edge * 2.0)
	if layout.ground:
		var whole := int(layout.ground.edge * 2.0)
		var skip := int(layout.ground.edge - made.edge)
		for z in made.side:
			var from := (z + skip) * whole + skip
			made.wear.append_array(layout.ground.wear.slice(from, from + made.side))
	else:
		made.wear.resize(made.side * made.side)
	for point in layout.bind_points:
		var is_town := layout.stations.any(func(one: RegionLayout.Station) -> bool: return one.town == point.name)
		made.tread(point.position, TOWN_REACH if is_town else 4.0)
	for station in layout.stations:
		made.tread(station.position + station.facing * 0.8, 2.6)
	for camp in layout.camps:
		made.tread(camp.spots[0], 2.2)
	for place in layout.places:
		if place.is_lookout:
			made.tread(place.position, 5.0)
	for work in layout.works:
		made.tread(work.position, 2.6)
	for pond in layout.ponds:
		made.tread(pond.position, pond.radius - 0.4)
	for box in layout.arena.boxes:
		if not box.is_overhead and not box.look in ["tree", "rock", "border"]:
			made.tread(box.center, minf(5.0, Vector2(box.size.x, box.size.z).length() * 0.5 + 0.3))
	for field in layout.fields:
		made.tread(field.position, minf(field.size.x, field.size.y) * 0.5)
	for shell in layout.arena.enclosures:
		made._pave(shell)
	return made


## Döşemede ve mağara zemininde ot bitmez.
func _pave(shell: Enclosure) -> void:
	_is_stale = true
	var area := shell.bounds.grow(1.0)
	for z in range(floori(area.position.y), ceili(area.end.y)):
		for x in range(floori(area.position.x), ceili(area.end.x)):
			var at := Vector2(x + 0.5, z + 0.5)
			var is_near := [Vector2.ZERO, Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 0.8), Vector2(0, -0.8)].any(func(step: Vector2) -> bool: return shell.covers(at + step))
			if is_near:
				wear[int(z + edge) * side + int(x + edge)] = 255


## Dairenin içinde ot bitmez, toprak görünür.
func tread(at: Vector3, radius: float) -> void:
	_is_stale = true
	var middle := Vector2(at.x + edge - 0.5, at.z + edge - 0.5)
	var reach := radius + DEPTH
	for z in range(maxi(0, ceili(middle.y - reach)), mini(side - 1, floori(middle.y + reach)) + 1):
		for x in range(maxi(0, ceili(middle.x - reach)), mini(side - 1, floori(middle.x + reach)) + 1):
			var worn := roundi((clampf(radius - middle.distance_to(Vector2(x, z)), -DEPTH, DEPTH) + DEPTH) / (DEPTH * 2.0) * 255.0)
			var i := z * side + x
			if worn > wear[i]:
				wear[i] = worn


func worn_at(at: Vector3) -> float:
	var x := roundi(at.x + edge - 0.5)
	var z := roundi(at.z + edge - 0.5)
	return wear[z * side + x] / 255.0 * DEPTH * 2.0 - DEPTH if x >= 0 and z >= 0 and x < side and z < side else -DEPTH


## Haritaları gölgelendiricilere verir.
func spread(region: RegionView) -> void:
	_textures = [ImageTexture.create_from_image(region.share_image()), ImageTexture.create_from_image(region.height_image()),
			ImageTexture.create_from_image(_wear_image())]
	var names: Array[StringName] = [&"look_land", &"look_height", &"look_wear"]
	for i in names.size():
		RenderingServer.global_shader_parameter_set(names[i], _textures[i].get_rid())
	RenderingServer.global_shader_parameter_set(&"look_edge", edge)


## Oyun sırasında basılan yer (yapı, çadır) görünsün. Kare başına en çok bir kez yollanır.
func refresh() -> void:
	if _is_stale and not _textures.is_empty():
		_textures[2].update(_wear_image())
	_is_stale = false


func fold() -> void:
	if not _textures.is_empty():
		RenderingServer.global_shader_parameter_set(&"look_edge", 0.0)


func _wear_image() -> Image:
	return Image.create_from_data(side, side, false, Image.FORMAT_R8, wear)
