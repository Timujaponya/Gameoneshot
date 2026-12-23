class_name Navigation
extends RefCounted
## Karakterin yerini ne kadar bildiği (10.3) ve bilinen güvenli yollardan rota önerisi (10.4). İstemci de aynı hesabı kullanır.

const LOST := -1.0
const NORTH: Array[String] = ["kuzey", "kuzeydoğu", "doğu", "güneydoğu", "güney", "güneybatı", "batı", "kuzeybatı"]

var _known_range := 0.0
var _blur := 0.0
var _compass := 1.0
var _focus := 1.0
var _skill := 0.0
var _dark := 0.0
var _skilled := 0
var _nest_range := 0.0
var _safe_zones := 0


func _init(balance: Node) -> void:
	_known_range = balance.num("navigation.known_range")
	_blur = balance.num("navigation.blur")
	_compass = balance.num("navigation.compass")
	_focus = balance.num("navigation.focus")
	_skill = balance.num("navigation.per_level")
	_dark = balance.num("navigation.dark")
	_skilled = int(balance.num("navigation.skilled"))
	_nest_range = balance.num("navigation.nest_range")
	_safe_zones = int(balance.num("navigation.safe_zones"))


## Haritadaki yerin yanılma payı, metre: bilinen yerde 0, vahşi doğada yaklaşık, karanlıkta pusulasız LOST.
func error_at(at: Vector3, stages: PackedByteArray, layout: RegionLayout, level: int, has_compass: bool, is_focusing: bool,
		darkness: float) -> float:
	for i in stages.size():
		if stages[i] >= Chart.Stage.REACHED and _flat(layout.places[i].position).distance_to(_flat(at)) < _known_range:
			return 0.0
	if darkness > _dark and not has_compass and not is_focusing and level < _skilled:
		return LOST
	return _blur * (1.0 - _skill * level) * (_compass if has_compass else 1.0) * (_focus if is_focusing else 1.0)


## Yaklaşık yerin gösterildiği nokta: gerçek yer bu noktadan en çok error kadar uzaktadır.
static func rough(at: Vector3, error: float) -> Vector2:
	# Karenin yarı köşegeni error olsun.
	var step := error * sqrt(2.0)
	return _flat(at).snappedf(step) if step > 0.0 else _flat(at)


static func heading(from: Vector2, to: Vector2) -> String:
	var way := to - from
	return NORTH[posmod(roundi(atan2(way.x, -way.y) / (TAU / 8.0)), 8)]


## Yürünmüş karelerden, bilinen yuvalara ve yasasız bölgelere uğramadan giden yol. Bilinen güvenli yol yoksa boş (10.4).
func suggest(from: Vector3, to: Vector3, chart: Chart, side: int, layout: RegionLayout, risk: RiskZones) -> PackedVector2Array:
	var cell := layout.arena.half_extent * 2.0 / side
	var half := layout.arena.half_extent
	var cell_of := func(at: Vector3) -> Vector2i:
		return Vector2i(clampi(floori((at.x + half) / cell), 0, side - 1), clampi(floori((at.z + half) / cell), 0, side - 1))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, side, side)
	grid.cell_size = Vector2(cell, cell)
	grid.offset = Vector2(cell * 0.5 - half, cell * 0.5 - half)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var nests: Array[Vector2] = []
	for camp in layout.camps:
		var nest := _flat(camp.spots[0])
		if range(layout.places.size()).any(func(i: int) -> bool:
				return chart.stages[i] >= Chart.Stage.REACHED and _flat(layout.places[i].position).distance_to(nest) < 12.0):
			nests.append(nest)
	for i in chart.cells.size():
		var id := Vector2i(i % side, i / side)
		var at := grid.get_point_position(id)
		if chart.cells[i] != Chart.Cell.WALKED or risk.at(Vector3(at.x, 0, at.y)) >= _safe_zones \
				or nests.any(func(nest: Vector2) -> bool: return nest.distance_to(at) < _nest_range):
			grid.set_point_solid(id)
	var start: Vector2i = cell_of.call(from)
	var goal: Vector2i = cell_of.call(to)
	if grid.is_point_solid(start) or grid.is_point_solid(goal):
		return []
	var path := grid.get_point_path(start, goal)
	if path.is_empty():
		return []
	path[-1] = _flat(to)
	return simplified(path, MapInk.MAX_ROUTE, cell * 0.6)


## Yoldan en çok tolerance kadar sapan daha az nokta; sığmıyorsa tolerans büyür.
static func simplified(path: PackedVector2Array, limit: int, tolerance: float) -> PackedVector2Array:
	var found := path
	while true:
		found = _thin(path, tolerance)
		if found.size() <= limit:
			return found
		tolerance *= 1.5
	return found


static func _thin(path: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	if path.size() < 3:
		return path
	var worst := 0
	var most := 0.0
	for i in range(1, path.size() - 1):
		var away := path[i].distance_to(Geometry2D.get_closest_point_to_segment(path[i], path[0], path[-1]))
		if away > most:
			most = away
			worst = i
	if most <= tolerance:
		return [path[0], path[-1]]
	var first := _thin(path.slice(0, worst + 1), tolerance)
	first.append_array(_thin(path.slice(worst), tolerance).slice(1))
	return first


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
