class_name Enclosure
extends RefCounted
## İçine girilen yer (docs/WORLD.md D.3): ev, han, mağara. Dış çizgisi serbest çokgendir; duvarı ve damı arenanın
## kutularıdır, kapısı duvardaki boşluktur. İçerisi soğuk, yağmur ve bakış kurallarında ayrı sayılır.

## Damı bu genişlikte şeritler örter, m; eğri kenar bu inceliğe yuvarlanır.
const STRIP := 1.5
const ROOF := 0.4
## Yapının damı duvarların dış yüzüne, mağaranınki çevredeki tümseğe kadar uzar.
const EAVE := 0.5
const CAVE_EAVE := 4.8
const DOOR_HEIGHT := 2.6
const LINTEL := 0.5
## Duvarın toprağa gömülen payı.
const SUNK := 0.4
const CAVE := "cave"

class Door:
	var position := Vector3.ZERO
	var width := 0.0
	## Yerel X ekseni kapı boyuncadır.
	var yaw := 0.0

	func side() -> Vector3:
		return Vector3.RIGHT.rotated(Vector3.UP, yaw)


## "house", "shop", "inn", "hall", "cave".
var kind := ""
var name := ""
## Dış çizgi ve delikler (x, z); içi, tek sayıda çizgiyle kuşatılan yerdir.
var rings: Array[PackedVector2Array] = []
var bounds := Rect2()
## Zeminin yüksekliği ve tavanın ona uzaklığı.
var level := 0.0
var height := 0.0
var doors: Array[Door] = []
## Yanan ocak; has_hearth değilse yoktur.
var has_hearth := false
var hearth := Vector3.ZERO
## Kabuk: duvar, lento ve dam. İçerideki eşya boxes'ta değildir.
var boxes: Array[CombatArena.Box] = []
var furniture: Array[CombatArena.Box] = []
## boxes sırasıyla alt yüksekliği, kendi eksenindeki hacmi, ortası ve o eksene dönüşü. Kabuk kıpırdamaz; kapıda dövüşen
## kalabalıkta saniyede on binlerce kez sorulur.
var _undersides: PackedFloat32Array = []
var _volumes: Array[AABB] = []
var _middles: PackedVector3Array = []
var _turns: PackedFloat64Array = []


func is_cave() -> bool:
	return kind == CAVE


func ceiling() -> float:
	return level + height


func contains(at: Vector3) -> bool:
	return at.y > level - 1.0 and at.y < level + height + ROOF * 0.5 and covers(Vector2(at.x, at.z))


func covers(at: Vector2) -> bool:
	if not bounds.has_point(at):
		return false
	var is_in := false
	for ring in rings:
		is_in = is_in != Geometry2D.is_point_in_polygon(at, ring)
	return is_in


## Doğru parçası bir kapının boşluğundan geçiyor mu. Çizgi kapıya paralelse geçmez.
func is_through_door(from: Vector3, to: Vector3) -> bool:
	for door in doors:
		var along := door.side()
		var across := along.cross(Vector3.UP)
		var a := (from - door.position).dot(across)
		var b := (to - door.position).dot(across)
		if a * b > 0.0 or a == b:
			continue
		var at := from.lerp(to, a / (a - b))
		if absf((at - door.position).dot(along)) <= door.width * 0.5 and at.y > level - 1.0 and at.y < level + height:
			return true
	return false


## Bir kapının boşluğu bu çizgiye, yandan en çok slack kadar uzak mı. Ucuz ön eleme; geçip geçmediğini söylemez.
func is_door_near(from: Vector3, to: Vector3, slack: float) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for door in doors:
		var at := Vector2(door.position.x, door.position.z)
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= door.width * 0.5 + slack:
			return true
	return false


## Kabuk bu çizgiyi kesiyor mu; eşya ve dışarıdaki engeller sayılmaz.
func is_blocked(from: Vector3, to: Vector3) -> bool:
	var top := maxf(from.y, to.y)
	for i in boxes.size():
		# Damın onlarca şeridi, altından geçen bakışa değmez.
		if _undersides[i] <= top and _volumes[i].intersects_segment((from - _middles[i]).rotated(Vector3.UP, _turns[i]),
				(to - _middles[i]).rotated(Vector3.UP, _turns[i])) != null:
			return true
	return false


## Kabuğu arenaya koyar. walls: {at (x, z), size (en, kalınlık), yaw}; rings, level, height ve doors önceden doludur.
func raise(arena: CombatArena, walls: Array[Dictionary]) -> void:
	bounds = Rect2(rings[0][0], Vector2.ZERO)
	for ring in rings:
		for point in ring:
			bounds = bounds.expand(point)
	var look := CAVE if is_cave() else "wall"
	for wall in walls:
		var at: Vector2 = wall.at
		var size: Vector2 = wall.size
		_add(arena, Vector3(at.x, level + (height - SUNK) * 0.5, at.y), Vector3(size.x, height + SUNK, size.y), wall.yaw, look, false)
	if not is_cave():
		for door in doors:
			_add(arena, door.position + Vector3.UP * (DOOR_HEIGHT + height) * 0.5, Vector3(door.width, height - DOOR_HEIGHT, LINTEL), door.yaw, look, true)
	var way := _long_way()
	for strip in strips(roofed(), way, STRIP):
		var middle := strip.get_center().rotated(way)
		_add(arena, Vector3(middle.x, level + height + ROOF * 0.5, middle.y), Vector3(strip.size.x, ROOF, strip.size.y), -way, "roof", true)
	arena.add_enclosure(self)


func _add(arena: CombatArena, center: Vector3, size: Vector3, yaw: float, look: String, is_overhead: bool) -> void:
	var box := arena.add_box(center, size, yaw, look)
	box.is_shell = true
	box.is_overhead = is_overhead
	boxes.append(box)
	_undersides.append(box.bottom() - 0.01)
	_volumes.append(AABB(size * -0.5, size))
	_middles.append(center)
	_turns.append(-yaw)


## Damın örttüğü çizgiler: dış çizgi saçak kadar genişler, delik o kadar daralır.
func roofed() -> Array[PackedVector2Array]:
	var made: Array[PackedVector2Array] = []
	var reach := CAVE_EAVE if is_cave() else EAVE
	for i in rings.size():
		made.append_array(Geometry2D.offset_polygon(rings[i], reach if i == 0 else -reach, Geometry2D.JOIN_ROUND))
	return made


func _long_way() -> float:
	var best := Vector2.RIGHT
	var ring := rings[0]
	for i in ring.size():
		var edge := ring[(i + 1) % ring.size()] - ring[i]
		if edge.length_squared() > best.length_squared():
			best = edge
	return 0.0 if is_cave() else best.angle()


## Çizgilerin içini, angle yönünde uzanan şeritlerle örter; Rect2'ler o yöne döndürülmüş düzlemdedir. Şerit, kendi
## enindeki en geniş yere kadar uzanır: dam hiçbir yerde açık kalmaz, kenarda en çok birkaç karış taşar.
static func strips(lines: Array[PackedVector2Array], angle: float, width: float) -> Array[Rect2]:
	var turned: Array[PackedVector2Array] = []
	var low := INF
	var high := -INF
	for line in lines:
		var flat: PackedVector2Array = []
		for point in line:
			flat.append(point.rotated(-angle))
			low = minf(low, flat[-1].y)
			high = maxf(high, flat[-1].y)
		turned.append(flat)
	var made: Array[Rect2] = []
	if low >= high:
		return made
	var count := ceili((high - low) / width)
	var step := (high - low) / count
	for i in count:
		var from := low + i * step
		var cuts: PackedFloat32Array = [from + 0.001, from + step * 0.5, from + step - 0.001]
		for line in turned:
			for point in line:
				if point.y > from and point.y < from + step:
					cuts.append(point.y - 0.001)
					cuts.append(point.y + 0.001)
		var spans: Array[Vector2] = []
		for cut in cuts:
			spans.append_array(_spans(turned, cut))
		spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var joined: Array[Vector2] = []
		for span in spans:
			if joined.is_empty() or span.x > joined[-1].y:
				joined.append(span)
			else:
				joined[-1].y = maxf(joined[-1].y, span.y)
		for span in joined:
			made.append(Rect2(span.x, from, span.y - span.x, step))
	return made


## y yüksekliğindeki yatay çizginin içeride kalan parçaları.
static func _spans(lines: Array[PackedVector2Array], y: float) -> Array[Vector2]:
	var hits: PackedFloat32Array = []
	for line in lines:
		for i in line.size():
			var a := line[i]
			var b := line[(i + 1) % line.size()]
			if (a.y > y) != (b.y > y):
				hits.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
	hits.sort()
	var made: Array[Vector2] = []
	for i in range(0, hits.size() - 1, 2):
		made.append(Vector2(hits[i], hits[i + 1]))
	return made
