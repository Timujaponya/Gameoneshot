class_name Roads
extends RefCounted
## Engellerin çevresinden dolanan yol: rehberler (10.16) ve kendi giden arabalar (B17) kullanır. Yapılar değiştiği için
## her seferinde yeniden bulunur. Yol ağı olan haritada uzun yol ağdan, uçlar ve kapanan yerler ızgaradan geçer.

const CELL := 2.0
## Yuvaların yakını yürünebilir ama kaçınılır.
const NEST_WEIGHT := 8.0
## Uçları bundan yakın yol, ağa çıkmadan aranır, m.
const NEAR := 100.0
## Ağa bundan uzaktan çıkılmaz, m.
const DOOR_REACH := 160.0
const MAX_DOORS := 3
## Aranan pencerenin uçlardan taşan payı, m.
const WINDOW := 32.0
## Yol boyunca verilen noktaların arası, m.
const STRIDE := 4.0
## Kapanan yolun yerine bu kadar kez başka yol denenir.
const TRIES := 6

class Wish:
	## Yolcunun yanlarda istediği boşluk, m.
	var margin := 0.6
	## Kareler arasında çıkabildiği en büyük fark, m; 0 sınırsız.
	var climb := 0.0
	var nest_gap := 0.0
	## Risk bölgesi -> girilir mi; boşsa hepsi açık.
	var zones: Array = []
	## Yolun bilmezden geldiği engellerin sahibi: arabanın kendisi.
	var except: RefCounted

	func is_open(risk: RiskZones, at: Vector2) -> bool:
		return zones.is_empty() or zones[risk.at(Vector3(at.x, 0, at.y))] > 0.0


## Yolun arandığı yer. Sunucu dünyasından, deneme botu istemcinin bildiklerinden kurar.
class Land:
	var layout: RegionLayout
	var risk: RiskZones

	func _init(of_layout: RegionLayout, of_risk: RiskZones) -> void:
		layout = of_layout
		risk = of_risk


## Yol bulunamazsa boş.
static func path(world: GameWorld, from: Vector3, to: Vector3, wish: Wish) -> PackedVector2Array:
	return find(Land.new(world.layout, world.risk), from, to, wish)


static func find(land: Land, from: Vector3, to: Vector3, wish: Wish) -> PackedVector2Array:
	var start := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	var half := land.layout.arena.half_extent
	if land.layout.roads == null:
		return _search(land, start, goal, wish, Rect2(-half, -half, half * 2.0, half * 2.0))
	if start.distance_to(goal) < NEAR:
		var near := _between(land, start, goal, wish)
		if not near.is_empty():
			return near
	return _by_road(land, start, goal, wish)


static func _by_road(land: Land, start: Vector2, goal: Vector2, wish: Wish) -> PackedVector2Array:
	var net := land.layout.roads
	var graph := net.graph(land, wish)
	var shut: PackedInt32Array = []
	var found := _through_doors(land, graph, start, goal, wish, shut)
	# Ağ saklanır; yapı yarın yıkılabilir.
	for id in shut:
		graph.set_point_disabled(id, false)
	return found


## Dolanılamayan yer shut'a yazılıp ağdan çıkarılır ve başka yol denenir.
static func _through_doors(land: Land, graph: AStar2D, start: Vector2, goal: Vector2, wish: Wish, shut: PackedInt32Array) -> PackedVector2Array:
	var net := land.layout.roads
	var ways_in: Dictionary[int, PackedVector2Array] = {}
	var ways_out: Dictionary[int, PackedVector2Array] = {}
	var tries := 0
	for door in net.doors(graph, start, DOOR_REACH).slice(0, MAX_DOORS):
		for exit in net.doors(graph, goal, DOOR_REACH).slice(0, MAX_DOORS):
			while tries < TRIES:
				var ids := graph.get_id_path(door, exit)
				if ids.is_empty():
					break
				if not ways_in.has(door):
					ways_in[door] = _between(land, start, net.points[door], wish)
				if not ways_out.has(exit):
					ways_out[exit] = _between(land, net.points[exit], goal, wish)
				if ways_in[door].is_empty() or ways_out[exit].is_empty():
					break
				tries += 1
				var bad: PackedInt32Array = []
				var road := _mend(land, graph, ids, wish, bad)
				if bad.is_empty():
					return ways_in[door] + road + ways_out[exit]
				for id in bad:
					graph.set_point_disabled(id)
				shut.append_array(bad)
	return []


## bad: dolanılamayan yerin noktaları.
static func _mend(land: Land, graph: AStar2D, ids: PackedInt64Array, wish: Wish, bad: PackedInt32Array) -> PackedVector2Array:
	var line: PackedVector2Array = []
	for i in ids.size():
		var at := graph.get_point_position(ids[i])
		if i > 0:
			var before := graph.get_point_position(ids[i - 1])
			var parts := ceili(before.distance_to(at) / STRIDE)
			for part in range(1, parts):
				line.append(before.lerp(at, float(part) / parts))
		line.append(at)
	var made: PackedVector2Array = []
	var i := 0
	while i < line.size():
		if _is_clear(land, line, i, wish):
			made.append(line[i])
			i += 1
			continue
		while i < line.size() and not _is_clear(land, line, i, wish):
			i += 1
		# Kapanan yer yolun ucundaysa ucun kendisine en yakın boş kareye varılır.
		var a := made[-1] if not made.is_empty() else line[0]
		var b := line[mini(i, line.size() - 1)]
		var round_it := _between(land, a, b, wish)
		if round_it.is_empty():
			for id in ids:
				if graph.get_point_position(id).distance_to((a + b) * 0.5) <= a.distance_to(b) * 0.5 + STRIDE:
					bad.append(id)
			return []
		made.append_array(round_it)
	return made


## Noktada ve ondan sonrakine giderken engel var mı.
static func _is_clear(land: Land, line: PackedVector2Array, i: int, wish: Wish) -> bool:
	var arena := land.layout.arena
	var next := line[mini(i + 1, line.size() - 1)]
	var way := next - line[i]
	var middle := (line[i] + next) * 0.5
	var ground := arena.base_height(middle.x, middle.y)
	return not arena.is_taken(Vector3(middle.x, ground + 1.4, middle.y), Vector3(wish.margin * 2.0, 2.0, line[i].distance_to(next) + wish.margin * 2.0),
			atan2(way.x, way.y), wish.except)


static func _between(land: Land, a: Vector2, b: Vector2, wish: Wish) -> PackedVector2Array:
	return _search(land, a, b, wish, Rect2(a, Vector2.ZERO).expand(b).grow(WINDOW))


static func _search(land: Land, from: Vector2, to: Vector2, wish: Wish, window: Rect2) -> PackedVector2Array:
	var arena := land.layout.arena
	var half := arena.half_extent
	var side := floori(half * 2.0 / CELL)
	var cell_of := func(at: Vector2) -> Vector2i:
		return Vector2i(((at + Vector2(half, half)) / CELL).floor()).clampi(0, side - 1)
	var grid := AStarGrid2D.new()
	var low: Vector2i = cell_of.call(window.position)
	grid.region = Rect2i(low, cell_of.call(window.end) - low + Vector2i.ONE)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(CELL * 0.5 - half, CELL * 0.5 - half)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var area := grid.region
	if not wish.zones.is_empty():
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				if not wish.is_open(land.risk, grid.get_point_position(Vector2i(x, y))):
					grid.set_point_solid(Vector2i(x, y))
	if wish.climb > 0.0:
		_shut_slopes(grid, arena, wish.climb)
	for camp in land.layout.camps:
		_paint(grid, cell_of, camp.spots[0], wish.nest_gap, func(id: Vector2i) -> void: grid.set_point_weight_scale(id, NEST_WEIGHT))
	for box in arena.boxes_in(window.grow(wish.margin)):
		if box.is_overhead or box.top() - arena.base_height(box.center.x, box.center.z) < 0.4 or (wish.except != null and box.owner == wish.except):
			continue
		var reach := Vector2(box.size.x, box.size.z).length() * 0.5 + wish.margin
		_paint(grid, cell_of, box.center, reach, func(id: Vector2i) -> void:
			var at := grid.get_point_position(id) - Vector2(box.center.x, box.center.z)
			var inside := Vector3(at.x, 0, at.y).rotated(Vector3.UP, -box.yaw)
			if absf(inside.x) < box.size.x * 0.5 + wish.margin - 0.05 and absf(inside.z) < box.size.z * 0.5 + wish.margin - 0.05:
				grid.set_point_solid(id))
	var start := _open_cell(grid, cell_of.call(from))
	var goal := _open_cell(grid, cell_of.call(to))
	if start.x < 0 or goal.x < 0:
		return []
	return grid.get_point_path(start, goal)


static func _shut_slopes(grid: AStarGrid2D, arena: CombatArena, climb: float) -> void:
	var area := grid.region
	var side := area.size.x
	var heights: PackedFloat32Array = []
	heights.resize(area.get_area())
	for y in area.size.y:
		for x in side:
			var at := grid.get_point_position(area.position + Vector2i(x, y))
			heights[y * side + x] = arena.base_height(at.x, at.y)
	for y in range(1, area.size.y - 1):
		for x in range(1, side - 1):
			var i := y * side + x
			if maxf(absf(heights[i - 1] - heights[i + 1]), absf(heights[i - side] - heights[i + side])) > climb:
				grid.set_point_solid(area.position + Vector2i(x, y))


static func _paint(grid: AStarGrid2D, cell_of: Callable, center: Vector3, reach: float, brush: Callable) -> void:
	var at := Vector2(center.x, center.z)
	var low: Vector2i = cell_of.call(at - Vector2(reach, reach))
	var area := Rect2i(low, cell_of.call(at + Vector2(reach, reach)) - low + Vector2i.ONE).intersection(grid.region)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if grid.get_point_position(Vector2i(x, y)).distance_to(at) <= reach:
				brush.call(Vector2i(x, y))


## En yakın boş kare; 8 kare içinde yoksa x -1.
static func _open_cell(grid: AStarGrid2D, near: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for y in range(-8, 9):
		for x in range(-8, 9):
			var id := near + Vector2i(x, y)
			if grid.is_in_boundsv(id) and not grid.is_point_solid(id) \
					and (best.x < 0 or (id - near).length_squared() < (best - near).length_squared()):
				best = id
	return best
