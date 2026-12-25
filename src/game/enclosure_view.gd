class_name EnclosureView
extends Node3D
## Girilen bir yapının ya da mağaranın görünümü (docs/WORLD.md D.3). Biçimi kuralların kutularından ve dış çizgisinden
## gelir: eğri duvar da yuvarlak dam da aynı yoldan çizilir. Üstten bakan kamerada içerisi görünsün diye dam ve kameraya
## bakan duvarların üstü kalkar; taş dip hep durur ki duvarın yeri belli olsun.

const CHEST := Vector3.UP * 1.1
const FADE_S := 0.22
## Duvarın kesilince kalan dibi.
const BASE := 0.9
const STUB := 1.1
const PLANK := 0.42
## Damın eğimi ve en çok yükseltisi; geniş yapıda eğim azalır, tepe düzleşmez.
const PITCH := 0.72
const RISE := 3.6
const EAVE := 0.3
## Dam yüzeyinin örnek aralığı; mahya bu incelikte oturur.
const GRAIN := 0.45
const FIRE := Color(1.0, 0.58, 0.3)
const LANTERN := Color(1.0, 0.7, 0.42)
const TORCH_GAP := 9.0
const TORCH := preload("res://assets/models/prop_torch.glb")

class Part:
	var node: GeometryInstance3D
	## Duvarın dışa bakan yönü; iki yanı da içeriyse sıfır.
	var out := Vector3.ZERO
	var is_roof := false
	## Ağzı çerçeveleyen kaya: oyuncu dışarıdayken kalkmaz ki giriş üstten de seçilsin.
	var is_frame := false
	## Kesilince yerinde kalan alçak kaya.
	var stub: MeshInstance3D
	var fade := 0.0

var shell: Enclosure
var style: HouseStyle

var _arena: CombatArena
var _parts: Array[Part] = []
var _pitch := PITCH
var _flames: Array[MeshInstance3D] = []
var _time := 0.0


## ground: mağaranın üstünü çevredeki toprakla aynı boyayan zemin.
func _init(layout: RegionLayout, what: Enclosure, ground: GroundView) -> void:
	shell = what
	style = HouseStyle.at(layout, Vector3(shell.bounds.get_center().x, 0, shell.bounds.get_center().y))
	_arena = layout.arena
	if shell.is_cave():
		_build_cave(layout, ground)
	else:
		_build_house()


func _ready() -> void:
	LookPaint.dress(self)


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		_flames[i].material_override = Blaze.frame_at(_time, i)


## body: oyuncunun yeri. is_above: kamera üstten bakıyor.
func show_from(camera: Vector3, body: Vector3, is_above: bool, delta: float) -> void:
	var is_inside := shell.contains(body)
	var is_screen := is_above and not is_inside and shell.is_blocked(camera, body + CHEST)
	var way := Vector3(camera.x - body.x, 0, camera.z - body.z).normalized()
	for part in _parts:
		var is_gone := (is_screen and not part.is_frame) or (is_above and is_inside and (part.is_roof or part.out == Vector3.ZERO or part.out.dot(way) > 0.1))
		var goal := 1.0 if is_gone else 0.0
		if part.fade == goal:
			continue
		part.fade = move_toward(part.fade, goal, delta / FADE_S)
		if part.stub:
			part.stub.visible = part.fade > 0.0
		part.node.transparency = part.fade if part.fade < 1.0 else 0.0
		# Kalkan parça gölgesini bırakır: içerisi üstten bakınca da kapalı yer gibi aydınlanır.
		if part.node.has_node(NodePath(MeshKit.SHADE)):
			part.node.layers = 0 if part.fade == 1.0 else 1
		else:
			part.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part.fade == 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _keep(kit: MeshKit, out: Vector3 = Vector3.ZERO, is_roof: bool = false) -> void:
	var part := Part.new()
	part.node = kit.build()
	part.out = out
	part.is_roof = is_roof
	add_child(part.node)
	_parts.append(part)


func _new_kit() -> MeshKit:
	var kit := MeshKit.new()
	kit.paints = style.paints
	return kit


func _build_house() -> void:
	var solid := _new_kit()
	for box in shell.boxes:
		if box.look == "roof":
			continue
		if not box.is_overhead:
			_add_base(solid, box)
		_keep(_wall(box), _outward(box))
		if style.is_snowy:
			# Duvarın iki yüzü tek ağdır: içeride pervaza ve kütüğe kar düşmesin.
			_parts[-1].node.set_instance_shader_parameter(&"roofed", 1.0)
	_add_floor(solid)
	for box in shell.furniture:
		match box.look:
			"wall":
				_add_base(solid, box)
				_keep(_wall(box))
			"counter":
				_add_counter(solid, box)
			"bed":
				_add_bed(solid, box)
			"shed":
				_add_shelf(solid, box)
			"hearth":
				_add_hearth(solid, box)
	var inner := solid.build()
	add_child(inner)
	inner.set_instance_shader_parameter(&"roofed", 1.0)
	_keep(_roof(), Vector3.ZERO, true)
	_hang_lanterns()


## Kutunun içeriye bakmayan yanı; iki yanı da içeriyse (bölme) sıfır.
func _outward(box: CombatArena.Box) -> Vector3:
	var across := Vector3.BACK.rotated(Vector3.UP, box.yaw)
	var reach := box.size.z * 0.5 + 0.5
	var front := shell.covers(Vector2(box.center.x + across.x * reach, box.center.z + across.z * reach))
	var back := shell.covers(Vector2(box.center.x - across.x * reach, box.center.z - across.z * reach))
	if front == back:
		return Vector3.ZERO
	return -across if front else across


func _add_base(kit: MeshKit, box: CombatArena.Box) -> void:
	var turn := Basis(Vector3.UP, box.yaw)
	var foot := Vector3(box.center.x, shell.level, box.center.z)
	# Taşların arasından ışık sızmasın.
	kit.box("mat_stone_dark", foot + Vector3.UP * (BASE * 0.5 - 0.2), Vector3(box.size.x, BASE + 0.3, box.size.z - 0.12), turn)
	for side in 2:
		HouseParts.footing(kit, _face(box, side), box.size.x, BASE, _seed_of(box) + side)
	for end: float in [-0.5, 0.5]:
		kit.box("mat_stone", foot + turn * Vector3(end * box.size.x, BASE * 0.5 - 0.03, 0), Vector3(0.1, BASE, box.size.z - 0.08), turn)


## Duvarın bir yüzü, dibinde: side 0 kutunun +Z'si, 1 arkası.
func _face(box: CombatArena.Box, side: int) -> Transform3D:
	var turn := Basis(Vector3.UP, box.yaw + side * PI)
	return Transform3D(turn, Vector3(box.center.x, shell.level, box.center.z) + turn * Vector3(0, 0, box.size.z * 0.5 - 0.06))


static func _seed_of(box: CombatArena.Box) -> int:
	return absi(int(box.center.x * 13.0) * 31 + int(box.center.z * 17.0))


## Duvarın taş dibinden yukarısı: sıva ya da tahta, dikme, kiriş ve yanan pencere. Kapı üstü de böyledir.
func _wall(box: CombatArena.Box) -> MeshKit:
	var kit := _new_kit()
	var turn := Basis(Vector3.UP, box.yaw)
	var low := maxf(box.bottom(), shell.level + BASE - 0.14)
	var tall := box.top() - low
	var out := _outward(box)
	var is_plank := style.planks > 0.0 and shell.kind == "shop" and out != Vector3.ZERO
	# Damın altından ışık sızmasın diye biraz taşar.
	kit.box("mat_wood" if is_plank else style.skin, Vector3(box.center.x, low + tall * 0.5 + 0.04, box.center.z), Vector3(box.size.x, tall + 0.08, maxf(0.06, box.size.z - 0.34)), turn)
	if box.is_overhead:
		if style.gable:
			# Kapının üstündeki kütükler yandaki duvarın sıralarını sürdürür.
			var wall := shell.height - BASE + 0.14
			var log := wall / HouseParts.rows_of(wall, style.course) / 7.0
			for side in 2:
				for i in ceili(tall / log):
					HouseParts.put(kit, style.gable, _face(box, side), Vector3(0, box.top() - shell.level - (i + 0.5) * log, 0), Vector3(box.size.x * 0.5, log / 0.286, 1))
			return kit
		for side in 2:
			if tall > 1.4 or not style.beam:
				HouseParts.wall(kit, _face(box, side), box.size.x, low - shell.level, box.top() - shell.level, _seed_of(box) + side, style, false, "plain", [])
				continue
			for up: float in [low + 0.1, box.top() - 0.12]:
				HouseParts.beam(kit, _face(box, side), box.size.x, up - shell.level, _seed_of(box) + side)
		return kit
	var bays := HouseParts.bays_of(box.size.x)
	for side in 2:
		var is_outer := out != Vector3.ZERO and (turn.z if side == 0 else -turn.z).dot(out) > 0.0
		var windows: Array[int] = []
		if out != Vector3.ZERO:
			# Pencere iki yüzde aynı gözdedir; arka yüzün sırası terstir.
			var last := -2
			for i in bays:
				if i - last > 1 and _has_room(box.center + turn.x * ((i + 0.5) / bays - 0.5) * box.size.x):
					last = i
					windows.append(i if side == 0 else bays - 1 - i)
		HouseParts.wall(kit, _face(box, side), box.size.x, low - shell.level, box.top() - shell.level, _seed_of(box) + side, style, is_plank and is_outer,
				"lit" if is_outer else "plain", windows)
	_add_corner(kit, box, low, tall)
	return kit


## Pencere köşe dikmesine ya da kapı sövesine sıkışmasın.
func _has_room(at: Vector3) -> bool:
	var spot := Vector2(at.x, at.z)
	var ring := shell.rings[0]
	for i in ring.size():
		if absf((ring[i] - ring[i - 1]).angle_to(ring[(i + 1) % ring.size()] - ring[i])) > 0.45 and ring[i].distance_to(spot) < 1.6:
			return false
	return shell.doors.all(func(door: Enclosure.Door) -> bool: return Vector2(door.position.x, door.position.z).distance_to(spot) > door.width * 0.5 + 1.0)


## Duvarın sağ ucu yapının köşesindeyse iki duvarın birleştiği yeri kalın bir dikme kapatır.
func _add_corner(kit: MeshKit, box: CombatArena.Box, low: float, tall: float) -> void:
	var end := box.center + Vector3.RIGHT.rotated(Vector3.UP, box.yaw) * box.size.x * 0.5
	var ring := shell.rings[0]
	for i in ring.size():
		var before := (ring[i] - ring[i - 1]).normalized()
		var after := (ring[(i + 1) % ring.size()] - ring[i]).normalized()
		if ring[i].distance_to(Vector2(end.x, end.z)) > 0.8 or absf(before.angle_to(after)) < 0.45:
			continue
		var way := (after - before).normalized()
		if not Geometry2D.is_point_in_polygon(ring[i] + way * 0.05, ring):
			way = -way
		var at := ring[i] + way * box.size.z * 0.6
		if style.corner:
			HouseParts.corner(kit, style, Transform3D(Basis(Vector3.UP, box.yaw), Vector3(at.x, low, at.y)), Vector3.ZERO, 0.0, tall, 1.5)
			continue
		kit.stamp("prop_city_post", Transform3D(Basis(Vector3.UP, box.yaw).scaled_local(Vector3(3.3, tall * 0.5, 3.4)), Vector3(at.x, low, at.y)))


func _add_floor(kit: MeshKit) -> void:
	var way := 0.0
	var best := 0.0
	var ring := shell.rings[0]
	for i in ring.size():
		var edge := ring[(i + 1) % ring.size()] - ring[i]
		if edge.length() > best:
			best = edge.length()
			way = edge.angle()
	var name := "mat_stone" if shell.kind == "shop" or style.is_flat else "mat_wood"
	# Kerpiç yapının zemini kesme taştır, ötekilerinki tahta.
	kit.sheet("mat_stone_dark" if style.is_flat else "mat_wood_dark", ring, shell.level + 0.015, Vector3.UP)
	var wide := 0.68 if style.is_flat else PLANK
	var long := 0.8 if style.is_flat else 2.7
	var strips := Enclosure.strips(shell.rings, way, wide)
	for i in strips.size():
		var strip := strips[i]
		# Tahtalar uç uca eklidir; ekler yan yana gelmez. Kenardaki tahta duvarın çizgisinde kesilir.
		var from := strip.position.x
		var cut := from + long * (0.45 + 0.78 * fposmod(i * 0.62, 1.0))
		while from < strip.end.x - 0.01:
			var to := minf(cut, strip.end.x)
			var plank: PackedVector2Array = []
			for corner: Vector2 in [Vector2(from, strip.position.y), Vector2(to, strip.position.y), Vector2(to, strip.end.y), Vector2(from, strip.end.y)]:
				var inset := Vector2(0.01 if corner.x < (from + to) * 0.5 else -0.01, 0.01 if corner.y < strip.get_center().y else -0.01)
				plank.append((corner + inset).rotated(way))
			for piece in Geometry2D.intersect_polygons(plank, ring):
				kit.sheet(name, piece, shell.level + 0.045, Vector3.UP)
			from = to
			cut = to + long
	# Kapının önündeki eşik taşı.
	for door in shell.doors:
		kit.box("mat_stone", door.position, Vector3(door.width - 0.1, 0.12, 1.3), Basis(Vector3.UP, door.yaw))
		var jambs := _new_kit()
		for side: float in [0.0, PI]:
			var jamb := Basis(Vector3.UP, door.yaw + side)
			jambs.stamp(style.jamb, Transform3D(jamb.scaled_local(Vector3(1.0, Enclosure.DOOR_HEIGHT * 0.5, 1.45)), door.position - jamb.x * door.width * 0.5))
		_keep(jambs, _outside(door))


## Dış çizgiden içeri doğru yükselen dam: hangi biçimde olursa olsun mahyası kendiliğinden ortada çıkar.
func _roof() -> MeshKit:
	var kit := _new_kit()
	if style.is_flat:
		_lay_flat_roof(kit)
		return kit
	var name: String = style.roofs[-1 if shell.kind == "house" else 0]
	var eave := shell.ceiling() + 0.06
	for ring in Geometry2D.offset_polygon(shell.rings[0], Enclosure.EAVE + 0.35, Geometry2D.JOIN_MITER):
		_pitch = minf(PITCH, RISE / _depth(ring))
		kit.sheet("mat_wood_dark", ring, eave, Vector3.DOWN)
		var points: PackedVector2Array = []
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var count := maxi(1, ceili(a.distance_to(b) / 0.45))
			for k in count:
				points.append(a.lerp(b, float(k) / count))
			var out := (b - a).orthogonal().normalized()
			if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.05, ring):
				out = -out
			kit.quad("mat_wood_dark", Vector3(a.x, eave, a.y), Vector3(b.x, eave, b.y), Vector3(b.x, eave + EAVE, b.y), Vector3(a.x, eave + EAVE, a.y), Vector3(out.x, 0, out.y))
		var rim := points.size()
		var bounds := Rect2(ring[0], Vector2.ZERO)
		for point in ring:
			bounds = bounds.expand(point)
		for i in ceili(bounds.size.x / GRAIN):
			for j in ceili(bounds.size.y / GRAIN):
				var at := bounds.position + Vector2(i + 0.5 * (j % 2), j) * GRAIN
				if Geometry2D.is_point_in_polygon(at, ring) and _gap(at, ring) > 0.3:
					points.append(at)
		var tall: PackedFloat32Array = []
		for i in points.size():
			tall.append(eave + EAVE - 0.07 + (0.0 if i < rim else _gap(points[i], ring) * _pitch))
		var corners := Geometry2D.triangulate_delaunay(points)
		for i in range(0, corners.size(), 3):
			var a := corners[i]
			var b := corners[i + 1]
			var c := corners[i + 2]
			# Kenar noktaları sıktır: hiçbir üçgen dış çizgiyi aşmaz, içbükey köşede ortasına bakmak yeter.
			if Geometry2D.is_point_in_polygon((points[a] + points[b] + points[c]) / 3.0, ring):
				kit.tri("mat_" + name, Vector3(points[a].x, tall[a], points[a].y), Vector3(points[b].x, tall[b], points[b].y), Vector3(points[c].x, tall[c], points[c].y), Vector3.UP)
		_lay_courses(kit, "prop_city_roof_" + name, ring, eave + EAVE)
	if shell.has_hearth:
		kit.stamp("prop_city_chimney", Transform3D(Basis.from_scale(Vector3(1.3, 1.9, 1.3)), shell.hearth + Vector3.UP * (shell.height - 0.1)))
	return kit


## Kerpiç yapının düz damı: dış çizgide korkuluk, büyük salonun ortasında kubbe, köşelerde damda yaşayanların eşyası.
func _lay_flat_roof(kit: MeshKit) -> void:
	var top := shell.ceiling() + 0.1
	var ring := shell.rings[0]
	kit.sheet("mat_wood_dark", ring, top - 0.08, Vector3.DOWN)
	kit.sheet("mat_adobe_dark", ring, top, Vector3.UP)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var out := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.05, ring):
			out = -out
		var middle := (a + b) * 0.5 - out * 0.16
		var way := Vector3(out.x, 0, out.y)
		HouseParts.parapet(kit, Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), Vector3(middle.x, top, middle.y)), a.distance_to(b), i * 13 + int(absf(a.x)))
	var spots := _roof_spots(ring)
	if spots.is_empty():
		return
	var room := _gap(spots[0], ring)
	var first := 0
	if shell.kind != "house" and room > 2.6:
		var wide := minf(1.5, (room - 0.8) / 1.6)
		kit.stamp("prop_city_dome", Transform3D(Basis.from_scale(Vector3.ONE * wide), Vector3(spots[0].x, top, spots[0].y)))
		first = 1
	for i in range(first, mini(spots.size(), 5)):
		kit.stamp("prop_city_rooftop_" + ["a", "c", "b"][(i + int(absf(ring[0].x))) % 3], Transform3D(Basis(Vector3.UP, i * 1.9), Vector3(spots[i].x, top + 0.01, spots[i].y)))
	if shell.has_hearth:
		kit.stamp("prop_city_windcatcher", Transform3D(Basis.from_scale(Vector3(1.2, 1.0, 1.2)), Vector3(shell.hearth.x, top, shell.hearth.z)))


## Damda eşya konacak yerler: ilki en geniş yerin ortası, ötekiler kenardan ve birbirinden uzak.
func _roof_spots(ring: PackedVector2Array) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var free: Array[Vector2] = []
	for x in int(shell.bounds.size.x):
		for y in int(shell.bounds.size.y):
			var at := shell.bounds.position + Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(at, ring) and _gap(at, ring) > 1.7:
				free.append(at)
	if shell.has_hearth:
		free = free.filter(func(at: Vector2) -> bool: return at.distance_to(Vector2(shell.hearth.x, shell.hearth.z)) > 2.4)
	free.sort_custom(func(a: Vector2, b: Vector2) -> bool: return _gap(a, ring) > _gap(b, ring))
	for at in free:
		if found.all(func(one: Vector2) -> bool: return one.distance_to(at) > 4.2):
			found.append(at)
	return found


## Damın sıraları: dış çizgi adım adım içeri çekilir, her kenarına bir sıra kiremit ya da saz basılır. Karşı yüzle buluşulan
## yerde sıra kısalır, üstüne mahya kapağı oturur.
func _lay_courses(kit: MeshKit, name: String, ring: PackedVector2Array, low: float) -> void:
	var deepest := _depth(ring) + 0.08
	var step := HouseParts.COURSE / Vector2(1.0, _pitch).length()
	step = deepest / maxi(1, roundi(deepest / step))
	_lay_hips(kit, name.replace("roof", "ridge"), ring, low)
	for k in 40:
		var from := k * step
		# Sıranın ortasındaki çizgi: köşedeki artık da açık da kapağın altında kalacak kadar küçüktür.
		var lines := Geometry2D.offset_polygon(ring, -from - step * 0.5, Geometry2D.JOIN_MITER)
		if lines.is_empty():
			return
		for line in lines:
			for i in line.size():
				var a := line[i]
				var b := line[(i + 1) % line.size()]
				var count := maxi(1, roundi(a.distance_to(b) / HouseParts.BAY))
				var inward := (b - a).orthogonal().normalized()
				if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + inward * 0.03, line):
					inward = -inward
				for n in count:
					var at := a.lerp(b, (n + 0.5) / count)
					var wide := a.distance_to(b) / count
					at -= inward * step * 0.5
					if wide < 0.25 or not Geometry2D.is_point_in_polygon(at + inward * 0.05, ring):
						continue
					# Mahyayı aşan sıra, iki yüzün buluştuğu yerde biter.
					var reach := minf(step, (from + step + _gap(at + inward * step, ring)) * 0.5 - from)
					if reach < 0.12:
						continue
					var foot := Vector3(at.x, low + from * _pitch, at.y)
					var top := Vector3(at.x + inward.x * reach, low + (from + reach) * _pitch, at.y + inward.y * reach)
					var since := kit.mark()
					HouseParts.slope(kit, name, top, foot, Vector3(b.x - a.x, 0, b.y - a.y), wide + 0.04, k * 31 + i * 7 + n,
							style.is_snowy and k == 0)
					# Köşedeki ve mahyadaki sıra damın gerçek yüzeyine oturur, komşu yüzün içinden çıkmaz.
					var rate := (top.y - foot.y) / reach
					var is_plain := [-0.5, 0.5].all(func(side: float) -> bool: return _gap(at + (b - a).normalized() * wide * side + inward * reach, ring) > from + reach - 0.04)
					if not is_plain:
						kit.bend(since, func(point: Vector3) -> Vector3:
							var spot := Vector2(point.x, point.z)
							var plane := foot.y + (spot - at).dot(inward) * rate
							return Vector3(point.x, minf(point.y, point.y - plane + low + _gap(spot, ring) * _pitch), point.z))
					if _is_crest(at + inward * (reach + 0.15), inward, ring):
						var side := Vector3(b.x - a.x, 0, b.y - a.y).normalized() * (wide * 0.5 + 0.05)
						HouseParts.ridge(kit, name.replace("roof", "ridge"), top - side + Vector3.UP * 0.08, top + side + Vector3.UP * 0.08)


## Çizginin en iç noktasının kenara uzaklığı.
func _depth(ring: PackedVector2Array) -> float:
	var deepest := 0.5
	for x in int(shell.bounds.size.x * 2.0):
		for y in int(shell.bounds.size.y * 2.0):
			var at := shell.bounds.position + Vector2(x, y) * 0.5
			if Geometry2D.is_point_in_polygon(at, ring):
				deepest = maxf(deepest, _gap(at, ring))
	return deepest


## Karşı yüze mi geçildi: en yakın kenar ters yöne bakıyor.
static func _is_crest(at: Vector2, inward: Vector2, ring: PackedVector2Array) -> bool:
	var best := INF
	var way := Vector2.ZERO
	for i in ring.size():
		var spot := Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])
		if at.distance_to(spot) < best:
			best = at.distance_to(spot)
			way = at - spot
	return way.normalized().dot(inward) < -0.5


## Dışa dönük köşelerden mahyaya çıkan kapaklar.
func _lay_hips(kit: MeshKit, name: String, ring: PackedVector2Array, low: float) -> void:
	for i in ring.size():
		var before := (ring[i] - ring[i - 1]).normalized()
		var after := (ring[(i + 1) % ring.size()] - ring[i]).normalized()
		var way := (after - before).normalized()
		var spread := absf(before.angle_to(after))
		if spread < 0.45 or not Geometry2D.is_point_in_polygon(ring[i] + way * 0.05, ring):
			continue
		# Köşenin açıortayında uzaklık bu oranda büyür; oran bozulunca başka bir yüzle buluşulmuştur.
		var rate := cos(spread * 0.5)
		var far := 0.0
		while far < 12.0 and _gap(ring[i] + way * (far + 0.2), ring) > (far + 0.2) * rate - 0.03:
			far += 0.2
		if far > 0.4:
			var from := Vector3(ring[i].x, low + 0.08, ring[i].y)
			HouseParts.ridge(kit, name, from, from + Vector3(way.x * far, far * rate * _pitch, way.y * far))


static func _gap(at: Vector2, ring: PackedVector2Array) -> float:
	var best := INF
	for i in ring.size():
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])))
	return best


func _add_counter(kit: MeshKit, box: CombatArena.Box) -> void:
	var frame := Transform3D(Basis(Vector3.UP, box.yaw), Vector3(box.center.x, shell.level, box.center.z))
	var size := box.size
	if size.y < 1.0:
		HouseParts.put(kit, "prop_city_table", frame, Vector3.ZERO, Vector3(size.x / 1.8, size.y / 0.9, size.z / 1.8))
		return
	if size.z > size.x:
		frame.basis = frame.basis * Basis(Vector3.UP, PI * 0.5)
		size = Vector3(size.z, size.y, size.x)
	var count := maxi(1, roundi(size.x))
	for i in count:
		var x := ((i + 0.5) / count - 0.5) * size.x
		HouseParts.put(kit, "prop_city_bar", frame, Vector3(x, 0, 0), Vector3(size.x / count, size.y / 1.2, size.z))
		if i % 2 == 0:
			HouseParts.put(kit, "prop_city_wares", frame, Vector3(x, size.y, 0), Vector3.ONE, Basis(Vector3.UP, i * 1.6))


func _add_bed(kit: MeshKit, box: CombatArena.Box) -> void:
	kit.stamp("prop_city_bed", Transform3D(Basis(Vector3.UP, box.yaw).scaled_local(Vector3(box.size.x / 1.2, 1.0, box.size.z / 2.2)),
			Vector3(box.center.x, shell.level, box.center.z)))


func _add_shelf(kit: MeshKit, box: CombatArena.Box) -> void:
	var frame := Transform3D(Basis(Vector3.UP, box.yaw), Vector3(box.center.x, shell.level, box.center.z))
	var size := box.size
	if size.z > size.x:
		frame.basis = frame.basis * Basis(Vector3.UP, PI * 0.5)
		size = Vector3(size.z, size.y, size.x)
	var count := maxi(1, roundi(size.x / 2.0))
	for i in count:
		HouseParts.put(kit, "prop_city_shelf", frame, Vector3(((i + 0.5) / count - 0.5) * size.x, 0, 0), Vector3(size.x / count / 2.0, size.y / 2.0, size.z / 0.9),
				Basis(Vector3.UP, PI * (i % 2)))


func _add_hearth(kit: MeshKit, box: CombatArena.Box) -> void:
	# Yerel X derinlik, Z ağzın enidir; ağız uzun yüzde, odanın geniş yanına bakar.
	var turn := Basis(Vector3.UP, box.yaw)
	var size := box.size
	if size.x > size.z:
		turn = Basis(Vector3.UP, box.yaw + PI * 0.5)
		size = Vector3(size.z, size.y, size.x)
	var at := Vector3(box.center.x, shell.level, box.center.z)
	if _room_ahead(at, -turn.x) > _room_ahead(at, turn.x):
		turn = turn.rotated(Vector3.UP, PI)
	var deep := size.x * 0.5
	kit.stamp("prop_city_hearth", Transform3D(turn.scaled_local(Vector3(size.x, 1.15, size.z * 0.5)), at))
	var fires := maxi(3, roundi((size.z - 0.5) / 0.4))
	for i in fires:
		_flames.append(_flame(at + turn * Vector3(deep * 0.45, 0.62, ((i + 0.5) / fires - 0.5) * (size.z - 0.6))))
	_add_lamp(at + turn * Vector3(deep + 0.7, 0.9, 0), FIRE, 3.4, 11.0)
	# Baca tavana dek içeriden de görünür.
	var flue := _new_kit()
	HouseParts.shaft(flue, Transform3D(turn, at + Vector3.UP * 1.2), Vector3(size.x * 0.72, shell.height - 1.2, minf(1.6, size.z * 0.6)), 0)
	_keep(flue)


func _room_ahead(from: Vector3, way: Vector3) -> float:
	var reach := 0.0
	while reach < 40.0 and shell.covers(Vector2(from.x + way.x * reach, from.z + way.z * reach)):
		reach += 0.5
	return reach


func _flame(at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.46, 0.6)
	part.mesh = mesh
	part.position = at
	part.material_override = Blaze.frame_at(0.0, _flames.size())
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _add_lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 50.0
	lamp.add_to_group(RichLook.LAMP_GROUP)
	add_child(lamp)


## Duvarlardan ve birbirinden en uzak yerlere asılır; geniş yapıda çoğalır.
func _hang_lanterns() -> void:
	var spots: Array[Vector2] = []
	var taken: Array[Vector2] = []
	if shell.has_hearth:
		taken.append(Vector2(shell.hearth.x, shell.hearth.z))
	for i in int(shell.bounds.size.x):
		for j in int(shell.bounds.size.y):
			var at := shell.bounds.position + Vector2(i + 0.5, j + 0.5)
			if shell.covers(at) and _gap(at, shell.rings[0]) > 1.4:
				spots.append(at)
	for i in clampi(roundi(shell.bounds.get_area() / 70.0), 1, 6):
		var best := Vector2.INF
		var most := 4.0
		for spot in spots:
			var room := _gap(spot, shell.rings[0])
			for other in taken:
				room = minf(room + 3.0, spot.distance_to(other))
			if room > most or (best == Vector2.INF and taken.is_empty()):
				most = room
				best = spot
		if best == Vector2.INF:
			return
		taken.append(best)
		var at := Vector3(best.x, shell.ceiling() - 0.75, best.y)
		var kit := _new_kit()
		kit.stamp("prop_city_lantern", Transform3D(Basis.IDENTITY, at))
		_keep(kit)
		_add_lamp(at + Vector3.DOWN * 0.3, LANTERN, 2.8, 11.0)


## Mağara: duvarı kaya, damı çevredeki tepeyle aynı düzlükte bir kabuk.
func _build_cave(layout: RegionLayout, ground: GroundView) -> void:
	var middle := Vector3(shell.bounds.get_center().x, 0, shell.bounds.get_center().y)
	var rocks: Array[Mesh] = []
	for i in RegionView.CAVE_ROCKS.size():
		rocks.append(RegionView.crowd_mesh(str(i), layout.biome_at(middle)))
	var torches: Array[Vector2] = []
	for i in shell.boxes.size():
		var box := shell.boxes[i]
		if box.is_overhead:
			continue
		var out := _outward(box)
		# Uzun duvara birkaç kaya yan yana; tek kaya kütük gibi uzardı.
		var count := maxi(1, roundi(box.size.x / 3.6))
		for k in count:
			var mesh := rocks[(i + k) % rocks.size()]
			var turn := Basis(Vector3.UP, box.yaw + (PI if (i + k) % 2 == 0 else 0.0))
			var size := Vector3(box.size.x / count * 1.22, box.size.y * (0.98 + 0.05 * sin(i * 2.1 + k * 1.7)), box.size.z * (1.25 + 0.08 * sin(i + k * 2.9)))
			var spot := box.center + Basis(Vector3.UP, box.yaw).x * (((k + 0.5) / count - 0.5) * box.size.x)
			var tall := _rock(mesh, Transform3D(turn.scaled_local(size), spot + Vector3.UP * 0.1))
			tall.set_instance_shader_parameter(&"roofed", 1.0)
			var part := Part.new()
			part.node = tall
			part.out = out
			_parts.append(part)
			part.stub = _rock(mesh, Transform3D(turn.scaled_local(Vector3(size.x, STUB * 2.0, size.z * 0.9)), Vector3(spot.x, shell.level + 0.1, spot.z)))
			part.stub.visible = false
			part.stub.set_instance_shader_parameter(&"roofed", 1.0)
		var at := Vector2(box.center.x, box.center.z) - Vector2(out.x, out.z) * (box.size.z * 0.5 + 0.35)
		if out != Vector3.ZERO and shell.covers(at) and torches.all(func(other: Vector2) -> bool: return other.distance_to(at) > TORCH_GAP):
			torches.append(at)
			_add_torch(Vector3(at.x, shell.level + 1.9, at.y), out)
	_add_backing()
	_add_cap(rocks, ground)


## Kayaların ardındaki kesintisiz taş yüz: aralarından boşluk görünmez.
func _add_backing() -> void:
	for ring in shell.rings:
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var middle := (a + b) * 0.5
			if shell.doors.any(func(door: Enclosure.Door) -> bool: return Vector2(door.position.x, door.position.z).distance_to(middle) < door.width * 0.5 - 0.5):
				continue
			var out := (b - a).orthogonal().normalized()
			if shell.covers(middle + out * 0.1):
				out = -out
			var kit := MeshKit.new()
			var along := (b - a).normalized() * 0.7
			var count := maxi(1, roundi(a.distance_to(b) / 1.6))
			for k in count:
				var from := (a - along).lerp(b + along, float(k) / count) + out * (1.1 + 0.25 * sin(k * 2.3 + i))
				var to := (a - along).lerp(b + along, float(k + 1) / count) + out * (1.1 + 0.25 * sin(k * 2.3 + 2.3 + i))
				var low := shell.level - 0.4
				var high := shell.ceiling() + 0.25
				kit.quad("mat_stone", Vector3(from.x, low, from.y), Vector3(to.x, low, to.y), Vector3(to.x, high, to.y), Vector3(from.x, high, from.y), Vector3(-out.x, 0, -out.y))
			_keep(kit, Vector3(out.x, 0, out.y))


func _rock(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = at
	add_child(part)
	return part


func _add_torch(at: Vector3, out: Vector3) -> void:
	var torch: Node3D = TORCH.instantiate()
	torch.position = at
	torch.rotation.y = atan2(out.x, out.z)
	add_child(torch)
	ModelPaint.light_up(torch, "mat_glow", 2.0)
	_add_lamp(at - out * 0.6 + Vector3.UP * 0.5, FIRE, 4.5, 15.0)


## Mağaranın üstü: yürünen damın hizasında, kenarı tepeye gömülen toprak örtü; altında pürüzlü kaya tavan.
func _add_cap(rocks: Array[Mesh], ground: GroundView) -> void:
	var kit := MeshKit.new()
	var step := 1.4
	# Kenarı, tam yüksekliğe varmış tepenin altına girer; ağızda ise dam nerede bitiyorsa orada biter.
	var rings: Array[PackedVector2Array] = []
	for k in shell.rings.size():
		rings.append_array(Geometry2D.offset_polygon(shell.rings[k], Enclosure.CAVE_EAVE + 1.6 if k == 0 else -Enclosure.CAVE_EAVE - 1.6, Geometry2D.JOIN_ROUND))
	var top := shell.ceiling() + Enclosure.ROOF
	var area := shell.bounds.grow(Enclosure.CAVE_EAVE + 1.6 + step)
	var nx := ceili(area.size.x / step)
	var nz := ceili(area.size.y / step)
	var is_in := func(i: int, j: int) -> bool:
		var at := area.position + Vector2(i + 0.5, j + 0.5) * step
		var inside := false
		for ring in rings:
			inside = inside != Geometry2D.is_point_in_polygon(at, ring)
		return inside and shell.doors.all(func(door: Enclosure.Door) -> bool:
			var gap := (Vector3(at.x, 0, at.y) - door.position).dot(_outside(door))
			return gap < Enclosure.CAVE_EAVE - 0.4 or gap > 12.0)
	# Dışa komşu köşe aşağı iner: örtünün basamaklı kenarı toprağın altında kalır.
	var over := func(i: int, j: int) -> float:
		var is_edge := false
		for step_back: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
			is_edge = is_edge or not is_in.call(i - step_back.x, j - step_back.y)
		return top - (0.7 if is_edge else 0.0)
	var skin: PackedVector3Array = []
	var corner := func(i: int, j: int, up: float, rough: float) -> Vector3:
		var bump := sin(i * 12.99 + j * 78.23) * 43758.55
		bump = (bump - floorf(bump) - 0.5) * rough
		return Vector3(area.position.x + i * step, up + bump, area.position.y + j * step)
	for i in nx:
		for j in nz:
			if not is_in.call(i, j):
				continue
			var up: Array[Vector3] = [corner.call(i, j, over.call(i, j), 0.16), corner.call(i + 1, j, over.call(i + 1, j), 0.16),
					corner.call(i + 1, j + 1, over.call(i + 1, j + 1), 0.16), corner.call(i, j + 1, over.call(i, j + 1), 0.16)]
			var low: Array[Vector3] = [corner.call(i, j, shell.ceiling() + 0.1, 0.9), corner.call(i + 1, j, shell.ceiling() + 0.1, 0.9),
					corner.call(i + 1, j + 1, shell.ceiling() + 0.1, 0.9), corner.call(i, j + 1, shell.ceiling() + 0.1, 0.9)]
			skin.append_array([up[0], up[1], up[2], up[0], up[2], up[3]])
			kit.quad("mat_stone", low[0], low[1], low[2], low[3], Vector3.DOWN)
			for side in 4:
				var way: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][side]
				if not is_in.call(i + way.x, j + way.y):
					kit.quad("mat_stone", up[side], up[(side + 1) % 4], low[(side + 1) % 4], low[side], Vector3(way.x, 0, way.y))
	_keep(kit, Vector3.ZERO, true)
	var part := Part.new()
	part.node = ground.skin(skin)
	part.is_roof = true
	add_child(part.node)
	part.node.set_instance_shader_parameter(&"covered", 1.0)
	LookPaint.dress_ground(part.node)
	_parts.append(part)
	# Ağzın üstünü ve yanlarını kaya bloklar çerçeveler.
	for door in shell.doors:
		var side := door.side()
		var across := _outside(door)
		for k in 7:
			var lateral := (k - 3) * door.width * 0.2
			_frame(rocks[k % rocks.size()], door.position + side * lateral + across * (Enclosure.CAVE_EAVE - 1.0 + 0.5 * sin(k * 2.7)) + Vector3.UP * (shell.height + 0.55 + 0.3 * sin(k * 2.2)),
					Vector3(3.0 + 0.8 * sin(k * 1.3), 1.9 + 0.6 * sin(k * 3.1), 3.0), door.yaw + k * 0.9, absi(k - 3) == 3)
		_add_torch(door.position + side * (door.width * 0.5 - 0.5) + across * 2.0 + Vector3.UP * 2.0, side)
		for way: float in [-1.0, 1.0]:
			for k in 4:
				_frame(rocks[(k + 1) % rocks.size()], door.position + side * way * (door.width * 0.5 + 1.5 + 0.4 * sin(k * 2.9 + way)) + across * (k * 1.7 - 0.4) + Vector3.UP * (2.0 - k * 0.45),
						Vector3(3.2, 5.6 - k * 1.1, 3.0 + 0.4 * sin(k * 1.9)), door.yaw + k * 1.7 + way, true)


## Kapıdan dışarı bakan yön.
func _outside(door: Enclosure.Door) -> Vector3:
	var across := door.side().cross(Vector3.UP)
	var probe := door.position + across * 2.0
	return -across if shell.covers(Vector2(probe.x, probe.z)) else across


## Ağzı çerçeveleyen kaya; damla birlikte kalkar.
func _frame(mesh: Mesh, at: Vector3, size: Vector3, yaw: float, is_standing: bool = false) -> void:
	var part := Part.new()
	var tilt := Basis(Vector3.UP, yaw)
	if is_standing:
		# Yamaç aşağı inse de dibi toprağın içinde kalır.
		var foot := minf(at.y - size.y * 0.5, _arena.base_height(at.x, at.z) - 0.7)
		var top := at.y + size.y * 0.5
		at.y = (foot + top) * 0.5
		size.y = top - foot
	else:
		tilt = tilt * Basis(Vector3.BACK, 0.3 * sin(yaw * 3.0)) * Basis(Vector3.RIGHT, 0.25 * cos(yaw * 2.0))
	part.node = _rock(mesh, Transform3D(tilt.scaled_local(size), at))
	part.is_roof = true
	part.is_frame = true
	_parts.append(part)
