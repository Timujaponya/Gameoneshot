class_name Roads
extends RefCounted
## Engellerin çevresinden dolanan yol: rehberler (10.16) ve kendi giden arabalar (B17) kullanır. Yapılar değiştiği için
## her seferinde yeniden kurulur.

const CELL := 2.0
## Yuvaların yakını yürünebilir ama kaçınılır.
const NEST_WEIGHT := 8.0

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


## Yol bulunamazsa boş.
static func path(world: GameWorld, from: Vector3, to: Vector3, wish: Wish) -> PackedVector2Array:
	var layout := world.layout
	var half := layout.arena.half_extent
	var side := floori(half * 2.0 / CELL)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, side, side)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(CELL * 0.5 - half, CELL * 0.5 - half)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var cell_of := func(x: float, z: float) -> Vector2i:
		return Vector2i(clampi(floori((x + half) / CELL), 0, side - 1), clampi(floori((z + half) / CELL), 0, side - 1))
	if not wish.zones.is_empty():
		for y in side:
			for x in side:
				var at := grid.get_point_position(Vector2i(x, y))
				if wish.zones[world.risk.at(Vector3(at.x, 0, at.y))] <= 0.0:
					grid.set_point_solid(Vector2i(x, y))
	if wish.climb > 0.0:
		_shut_slopes(grid, layout.arena, side, wish.climb)
	for camp in layout.camps:
		_paint(grid, cell_of, camp.spots[0], wish.nest_gap, func(id: Vector2i) -> void: grid.set_point_weight_scale(id, NEST_WEIGHT))
	for box in layout.arena.boxes:
		if box.top() - layout.arena.base_height(box.center.x, box.center.z) < 0.4 or (wish.except != null and box.owner == wish.except):
			continue
		var reach := Vector2(box.size.x, box.size.z).length() * 0.5 + wish.margin
		_paint(grid, cell_of, box.center, reach, func(id: Vector2i) -> void:
			var at := grid.get_point_position(id) - Vector2(box.center.x, box.center.z)
			var inside := Vector3(at.x, 0, at.y).rotated(Vector3.UP, -box.yaw)
			if absf(inside.x) < box.size.x * 0.5 + wish.margin - 0.05 and absf(inside.z) < box.size.z * 0.5 + wish.margin - 0.05:
				grid.set_point_solid(id))
	var start := _open_cell(grid, cell_of.call(from.x, from.z))
	var goal := _open_cell(grid, cell_of.call(to.x, to.z))
	if start.x < 0 or goal.x < 0:
		return []
	return grid.get_point_path(start, goal)


static func _shut_slopes(grid: AStarGrid2D, arena: CombatArena, side: int, climb: float) -> void:
	var heights: PackedFloat32Array = []
	heights.resize(side * side)
	for y in side:
		for x in side:
			var at := grid.get_point_position(Vector2i(x, y))
			heights[y * side + x] = arena.base_height(at.x, at.y)
	for y in range(1, side - 1):
		for x in range(1, side - 1):
			var i := y * side + x
			if maxf(absf(heights[i - 1] - heights[i + 1]), absf(heights[i - side] - heights[i + side])) > climb:
				grid.set_point_solid(Vector2i(x, y))


static func _paint(grid: AStarGrid2D, cell_of: Callable, center: Vector3, reach: float, brush: Callable) -> void:
	var low: Vector2i = cell_of.call(center.x - reach, center.z - reach)
	var high: Vector2i = cell_of.call(center.x + reach, center.z + reach)
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if grid.get_point_position(Vector2i(x, y)).distance_to(Vector2(center.x, center.z)) <= reach:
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
