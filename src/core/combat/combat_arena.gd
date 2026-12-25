class_name CombatArena
extends RefCounted
## Savaşın geçtiği alan: zemin ve dönebilen kutu engeller. Fizik motoru yerine saf hesap
## kullanılır; sunucu, istemci tahmini ve testler aynı sonucu alır (TECH.md).

const STEP_HEIGHT := 0.3
const HALL_HALF := 17.0
## İlk odanın yeri ve odaların başladığı çizgi. Dünyanın büyüklüğünden bağımsızdır: harita büyüyünce kayıtlı yerler kaymaz.
const ROOMS_AT := 4000.0
const ROOMS_FROM := 3800.0

class Box:
	var center: Vector3
	var size: Vector3
	var yaw: float
	## Görünümün hangi modeli çizeceği ("stone", "tree", "wood"); kuralları etkilemez.
	var look := "stone"
	## Yapı parçasıysa Piece; dünyanın kendi engellerinde null.
	var owner: RefCounted
	## Girilen bir yerin duvarı ya da damı: içeriyi dışarıdan ayırır.
	var is_shell := false
	## Dam ya da kapı üstü: altından geçilir, gövdeyi yana itmez, başı durdurur.
	var is_overhead := false
	var cells: Array[Vector2i] = []

	func to_local(point: Vector3) -> Vector3:
		return (point - center).rotated(Vector3.UP, -yaw)

	func top() -> float:
		return center.y + size.y * 0.5

	func bottom() -> float:
		return center.y - size.y * 0.5


## Tırmanılabilen yüzeyler (10.10). Oyuncu yapısı, ev ve çit değildir.
const CLIMBABLE: Dictionary[String, bool] = {"rock": true, "ruin": true, "pillar": true, "cliff": true, "tower": true}
const ROPE_REACH := 1.3

var boxes: Array[Box] = []
## Asılı halatlar: dibi (x, y, z) ve yüksekliği.
var ropes: Dictionary[int, Vector4] = {}
## Alanın yarı kenarı; dışına çıkılamaz.
var half_extent := 30.0
## Alanın çok uzağındaki kapalı odaların ortaları (Inner Domain, sonra kapalı zindanlar); zeminleri düzdür.
var rooms: Array[Vector3] = []
## İlk kaç oda Inner Domain'dir; orada kimse zarar görmez (B7). Ötekiler HALL_HALF genişliğindedir.
var haven_count := 0
## Inner Domain odalarının yarı kenarı; sahibinin basamağına göre değişir (HomePlan).
var haven_half: PackedFloat32Array = []
## İçine girilen yerler: ev, han, mağara.
var enclosures: Array[Enclosure] = []
## Yoksa zemin düzdür.
var terrain: Terrain

## Kutular kaba ızgaraya yazılır; her adımda bütün alan taranmaz.
const CELL := 8.0
const CELL_MARGIN := 1.0
var _cells: Dictionary[Vector2i, Array] = {}
var _enclosed: Dictionary[Vector2i, Array] = {}


func add_box(center: Vector3, size: Vector3, yaw: float = 0.0, look: String = "stone") -> Box:
	var box := Box.new()
	box.center = center
	box.size = size
	box.yaw = yaw
	box.look = look
	boxes.append(box)
	_enter_cells(box)
	return box


func _enter_cells(box: Box) -> void:
	var center := box.center
	var size := box.size
	var yaw := box.yaw
	var half := Vector2(absf(cos(yaw)) * size.x + absf(sin(yaw)) * size.z,
			absf(sin(yaw)) * size.x + absf(cos(yaw)) * size.z) * 0.5 + Vector2.ONE * CELL_MARGIN
	var low := _cell(Vector3(center.x - half.x, 0, center.z - half.y))
	var high := _cell(Vector3(center.x + half.x, 0, center.z + half.y))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			_cells.get_or_add(Vector2i(x, z), []).append(box)
			box.cells.append(Vector2i(x, z))


func add_enclosure(shell: Enclosure) -> void:
	enclosures.append(shell)
	var low := _cell(Vector3(shell.bounds.position.x, 0, shell.bounds.position.y))
	var high := _cell(Vector3(shell.bounds.end.x, 0, shell.bounds.end.y))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			_enclosed.get_or_add(Vector2i(x, z), []).append(shell)


## Noktanın içinde olduğu kapalı yer; açıktaysa ve damın üstündeyse null.
func enclosure_at(point: Vector3) -> Enclosure:
	if enclosures.is_empty():
		return null
	for shell: Enclosure in _enclosed.get(_cell(point), []):
		if shell.contains(point):
			return shell
	return null


## Ayağı burada olanın başının üstündeki en alçak tavan; yoksa INF.
func ceiling(point: Vector3) -> float:
	var lowest := INF
	if enclosures.is_empty():
		return lowest
	for box: Box in _cells.get(_cell(point), []):
		if box.is_overhead and box.bottom() > point.y and box.bottom() < lowest:
			var local := box.to_local(point)
			if absf(local.x) <= box.size.x * 0.5 and absf(local.z) <= box.size.z * 0.5:
				lowest = box.bottom()
	return lowest


func remove_box(box: Box) -> void:
	boxes.erase(box)
	_leave_cells(box)


func _leave_cells(box: Box) -> void:
	for cell in box.cells:
		_cells[cell].erase(box)
	box.cells.clear()


## Yürüyen kuşatma aracının kutusu (9.61).
func move_box(box: Box, center: Vector3, yaw: float) -> void:
	_leave_cells(box)
	box.center = center
	box.yaw = yaw
	_enter_cells(box)


## Pencereye değebilecek engeller, boxes sırasıyla değil.
func boxes_in(window: Rect2) -> Array[Box]:
	if window.size.x >= half_extent * 2.0:
		return boxes
	var found: Dictionary[Box, bool] = {}
	var low := _cell(Vector3(window.position.x, 0, window.position.y))
	var high := _cell(Vector3(window.end.x, 0, window.end.y))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for box: Box in _cells.get(Vector2i(x, z), []):
				found[box] = true
	return found.keys()


## Bu kutu, sahibi except olmayan bir engelle kesişiyor ya da alanın dışına taşıyor mu.
func is_taken(center: Vector3, size: Vector3, yaw: float, except: RefCounted) -> bool:
	var reach := Vector2(size.x, size.z).length() * 0.5
	if maxf(absf(center.x), absf(center.z)) + reach > half_extent:
		return true
	var low := _cell(center - Vector3(reach, 0, reach))
	var high := _cell(center + Vector3(reach, 0, reach))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for box: Box in _cells.get(Vector2i(x, z), []):
				if box.owner != null and box.owner == except or box.top() <= center.y - size.y * 0.5 or box.bottom() >= center.y + size.y * 0.5:
					continue
				if _is_crossed(center, size, yaw, box):
					return true
	return false


## İki dönük dikdörtgen üstten bakınca kesişiyor mu: dört kenar yönünün hiçbiri ayırmıyorsa kesişir.
static func _is_crossed(center: Vector3, size: Vector3, yaw: float, box: Box) -> bool:
	var gap := box.center - center
	var mine: Array[Vector3] = [Vector3.RIGHT.rotated(Vector3.UP, yaw) * size.x * 0.5, Vector3.BACK.rotated(Vector3.UP, yaw) * size.z * 0.5]
	var other: Array[Vector3] = [Vector3.RIGHT.rotated(Vector3.UP, box.yaw) * box.size.x * 0.5, Vector3.BACK.rotated(Vector3.UP, box.yaw) * box.size.z * 0.5]
	for side: Vector3 in mine + other:
		var axis := side.normalized()
		if absf(gap.dot(axis)) >= absf(mine[0].dot(axis)) + absf(mine[1].dot(axis)) + absf(other[0].dot(axis)) + absf(other[1].dot(axis)):
			return false
	return true


## Baktığı yönde, ayakla baş arasında duran en yüksek yüzey; yoksa null.
func wall_ahead(point: Vector3, forward: Vector3, reach: float) -> Box:
	var probe := point + forward * reach
	var best: Box = null
	for box: Box in _cells.get(_cell(probe), []):
		var local := box.to_local(probe)
		if absf(local.x) <= box.size.x * 0.5 and absf(local.z) <= box.size.z * 0.5 \
				and box.top() > point.y + STEP_HEIGHT and box.bottom() < point.y + 1.0 and (best == null or box.top() > best.top()):
			best = box
	return best


## Bu yüzeyde, yanında ve tepeye ulaşan bir halat var mı.
func has_rope(point: Vector3, top: float) -> bool:
	for rope: Vector4 in ropes.values():
		if Vector2(rope.x - point.x, rope.z - point.z).length() < ROPE_REACH and point.y > rope.y - 1.0 and rope.y + rope.w > top - 0.6:
			return true
	return false


## Tutunup çıkılabilir mi: kısa yüzey elle, uzunu halatla (10.10).
func may_climb(wall: Box, point: Vector3, free_height: float) -> bool:
	return CLIMBABLE.has(wall.look) and (wall.top() - base_height(point.x, point.z) <= free_height or has_rope(point, wall.top()))


## Noktanın içinde ya da en çok margin kadar uzağında olduğu en yakın kutu; yoksa null.
func box_at(point: Vector3, margin: float) -> Box:
	var best: Box = null
	for box: Box in _cells.get(_cell(point), []):
		var local := box.to_local(point)
		var distance := local.distance_to(local.clamp(box.size * -0.5, box.size * 0.5))
		if distance <= margin:
			margin = distance
			best = box
	return best


## Arazinin üstüne oturan kutu; sunk kadarı toprağa gömülür.
func add_on_ground(x: float, z: float, size: Vector3, yaw: float = 0.0, look: String = "stone", sunk: float = 0.4) -> Box:
	return add_box(Vector3(x, base_height(x, z) + size.y * 0.5 - sunk, z), size, yaw, look)


func base_height(x: float, z: float) -> float:
	return terrain.height(x, z) if terrain and not is_in_room(Vector3(x, 0, z)) else 0.0


func is_in_room(point: Vector3) -> bool:
	return not rooms.is_empty() and point.x > ROOMS_FROM


## Inner Domain'de mi: tek tam güvenli alan (B7).
func is_haven(point: Vector3) -> bool:
	return is_in_room(point) and room_at(point) < haven_count


func room_at(point: Vector3) -> int:
	if not is_in_room(point):
		return -1
	var best := 0
	for i in rooms.size():
		if rooms[i].distance_squared_to(point) < rooms[best].distance_squared_to(point):
			best = i
	return best


## Verilen noktada, ayakların basabileceği en yüksek zemin.
func ground_height(point: Vector3) -> float:
	var height := base_height(point.x, point.z)
	for box: Box in _cells.get(_cell(point), []):
		var local := box.to_local(point)
		if absf(local.x) <= box.size.x * 0.5 and absf(local.z) <= box.size.z * 0.5 \
				and box.top() <= point.y + STEP_HEIGHT:
			height = maxf(height, box.top())
	return height


## Basamak çıkarken ayağın değdiği yükseklik: gövdenin dokunduğu, çıkılabilecek en yüksek yüzey. Ortası daha basamağa
## varmamış gövdeyi bir sonraki basamak geri itmesin diye engeller buna göre sınanır.
func foothold(point: Vector3, radius: float) -> float:
	var height := point.y
	for box: Box in _cells.get(_cell(point), []):
		if box.top() <= height or box.top() > point.y + STEP_HEIGHT:
			continue
		var local := box.to_local(point)
		var half := box.size * 0.5
		if Vector2(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.z) - half.z)).length() < radius:
			height = box.top()
	return height


## Dikey silindiri engellerin ve sınırın dışına iter.
func push_out(point: Vector3, radius: float, height: float) -> Vector3:
	for box: Box in _cells.get(_cell(point), []):
		if box.is_overhead or box.top() <= point.y + STEP_HEIGHT or box.bottom() >= point.y + height:
			continue
		var local := box.to_local(point)
		var half := Vector2(box.size.x, box.size.z) * 0.5
		var flat := Vector2(local.x, local.z)
		var nearest := flat.clamp(-half, half)
		var offset := flat - nearest
		if offset.length_squared() >= radius * radius:
			continue
		if offset.is_zero_approx():
			# Merkez kutunun içinde: en yakın kenardan çıkar.
			var depth := half - flat.abs()
			if depth.x < depth.y:
				flat.x = (half.x + radius) * (1.0 if flat.x >= 0.0 else -1.0)
			else:
				flat.y = (half.y + radius) * (1.0 if flat.y >= 0.0 else -1.0)
		else:
			flat = nearest + offset.normalized() * radius
		var moved := Vector3(flat.x, local.y, flat.y).rotated(Vector3.UP, box.yaw) + box.center
		point = Vector3(moved.x, point.y, moved.z)
	var room := room_at(point)
	if room >= 0:
		var inside := (haven_half[room] if room < haven_count else HALL_HALF) - radius
		return Vector3(clampf(point.x, rooms[room].x - inside, rooms[room].x + inside), point.y,
				clampf(point.z, rooms[room].z - inside, rooms[room].z + inside))
	var limit := half_extent - radius
	return Vector3(clampf(point.x, -limit, limit), point.y, clampf(point.z, -limit, limit))


## Doğru parçasının engellere ilk değdiği nokta; değmiyorsa null.
## with_terrain: tepeler de sayılsın mı (görüş ve kamera için).
func first_hit(from: Vector3, to: Vector3, with_terrain: bool = false) -> Variant:
	var best: Variant = _terrain_hit(from, to) if with_terrain and terrain else null
	for box: Box in _boxes_along(from, to):
		var bounds := AABB(-box.size * 0.5, box.size)
		var local_from := box.to_local(from)
		var hit: Variant = local_from if bounds.has_point(local_from) \
				else bounds.intersects_segment(local_from, box.to_local(to))
		if hit == null:
			continue
		var point: Vector3 = (hit as Vector3).rotated(Vector3.UP, box.yaw) + box.center
		if best == null or from.distance_squared_to(point) < from.distance_squared_to(best):
			best = point
	return best


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func _boxes_along(from: Vector3, to: Vector3) -> Array:
	var a := _cell(from)
	var b := _cell(to)
	if a == b:
		return _cells.get(a, [])
	var found: Array = []
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for z in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			for box: Box in _cells.get(Vector2i(x, z), []):
				if not found.has(box):
					found.append(box)
	return found


func _terrain_hit(from: Vector3, to: Vector3) -> Variant:
	var steps := ceili(from.distance_to(to))
	for i in range(1, steps + 1):
		var point := from.lerp(to, float(i) / steps)
		if point.y < terrain.height(point.x, point.z):
			return point
	return null
