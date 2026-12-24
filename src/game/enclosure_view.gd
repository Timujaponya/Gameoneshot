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
## Damın eğimi ve en çok yükseltisi.
const PITCH := 0.72
const RISE := 3.0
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

var _arena: CombatArena
var _parts: Array[Part] = []
var _flames: Array[MeshInstance3D] = []
var _time := 0.0


## ground: mağaranın üstünü çevredeki toprakla aynı boyayan zemin.
func _init(layout: RegionLayout, what: Enclosure, ground: GroundView) -> void:
	shell = what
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
		part.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part.fade == 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _keep(kit: MeshKit, out: Vector3 = Vector3.ZERO, is_roof: bool = false) -> void:
	var part := Part.new()
	part.node = kit.build()
	part.out = out
	part.is_roof = is_roof
	add_child(part.node)
	_parts.append(part)


func _build_house() -> void:
	var solid := MeshKit.new()
	for box in shell.boxes:
		if box.look == "roof":
			continue
		if not box.is_overhead:
			_add_base(solid, box)
		_keep(_wall(box), _outward(box))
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
	var count := maxi(1, roundi(box.size.x / 1.1))
	# Taşların arasından ışık sızmasın.
	kit.box("mat_stone", Vector3(box.center.x, shell.level + BASE * 0.5 - 0.1, box.center.z), Vector3(box.size.x, BASE, box.size.z * 0.8), turn)
	for i in count:
		# Taşların eni ve boyu bir örnek değildir.
		var long := box.size.x / count
		var tall := BASE + 0.1 * sin(i * 2.6 + box.center.x)
		var deep := box.size.z + 0.14 + 0.06 * sin(i * 4.1 + box.center.z)
		var at := box.center + turn * Vector3((i + 0.5) * long - box.size.x * 0.5, 0, 0)
		at.y = shell.level + tall * 0.5 - 0.15
		kit.box("mat_stone", at, Vector3(long - 0.02, tall + 0.3, deep), turn)


## Duvarın taş dibinden yukarısı: sıva, dikme, kiriş ve yanan pencere. Kapı üstü de böyledir.
func _wall(box: CombatArena.Box) -> MeshKit:
	var kit := MeshKit.new()
	var turn := Basis(Vector3.UP, box.yaw)
	var low := maxf(box.bottom(), shell.level + BASE - 0.14)
	var tall := box.top() - low
	var middle := Vector3(box.center.x, low + tall * 0.5, box.center.z)
	var deep := box.size.z
	kit.box("mat_plaster", middle, Vector3(box.size.x, tall, deep * 0.72), turn)
	kit.box("mat_wood_dark", Vector3(middle.x, box.top() - 0.15, middle.z), Vector3(box.size.x + 0.04, 0.24, deep), turn)
	kit.box("mat_wood_dark", Vector3(middle.x, low + 0.09, middle.z), Vector3(box.size.x + 0.04, 0.18, deep), turn)
	if box.is_overhead:
		return kit
	var bays := maxi(1, roundi(box.size.x / 2.2))
	for i in bays + 1:
		kit.box("mat_wood", middle + turn * Vector3((float(i) / bays - 0.5) * (box.size.x - 0.2), 0, 0), Vector3(0.2, tall - 0.08, deep + 0.03), turn)
	for i in bays:
		var at := middle + turn * Vector3(((i + 0.5) / bays - 0.5) * (box.size.x - 0.2), 0, 0)
		if box.size.x / bays > 1.5 and i % 2 == 0 and _outward(box) != Vector3.ZERO:
			at.y = shell.level + clampf(shell.height * 0.48, 1.75, 2.4)
			kit.box("mat_wood", at, Vector3(0.86, 0.96, deep + 0.04), turn)
			kit.box("mat_pane", at, Vector3(0.62, 0.72, deep + 0.08), turn)
			kit.box("mat_wood_dark", at, Vector3(0.07, 0.8, deep + 0.12), turn)
			kit.box("mat_wood_dark", at, Vector3(0.7, 0.07, deep + 0.12), turn)
		elif box.size.x / bays > 1.1:
			# Çapraz payanda.
			var lean := atan2(tall - 0.4, box.size.x / bays) * (1.0 if i % 4 == 1 else -1.0)
			kit.box("mat_wood", at, Vector3(Vector2(box.size.x / bays, tall - 0.4).length() - 0.2, 0.15, deep * 0.9), turn * Basis(Vector3.BACK, lean))
	return kit


func _add_floor(kit: MeshKit) -> void:
	var way := 0.0
	var best := 0.0
	var ring := shell.rings[0]
	for i in ring.size():
		var edge := ring[(i + 1) % ring.size()] - ring[i]
		if edge.length() > best:
			best = edge.length()
			way = edge.angle()
	var name := "mat_stone" if shell.kind == "shop" else "mat_wood"
	kit.sheet("mat_wood_dark", ring, shell.level + 0.015, Vector3.UP)
	var strips := Enclosure.strips(shell.rings, way, PLANK)
	for i in strips.size():
		var strip := strips[i]
		# Tahtalar uç uca eklidir; ekler yan yana gelmez. Kenardaki tahta duvarın çizgisinde kesilir.
		var from := strip.position.x
		var cut := from + 1.2 + 2.1 * fposmod(i * 0.62, 1.0)
		while from < strip.end.x - 0.01:
			var to := minf(cut, strip.end.x)
			var plank: PackedVector2Array = []
			for corner: Vector2 in [Vector2(from, strip.position.y), Vector2(to, strip.position.y), Vector2(to, strip.end.y), Vector2(from, strip.end.y)]:
				var inset := Vector2(0.01 if corner.x == from else -0.01, 0.01 if corner.y == strip.position.y else -0.01)
				plank.append((corner + inset).rotated(way))
			for piece in Geometry2D.intersect_polygons(plank, ring):
				kit.sheet(name, piece, shell.level + 0.045, Vector3.UP)
			from = to
			cut = to + 2.7
	# Kapının önündeki eşik taşı.
	for door in shell.doors:
		kit.box("mat_stone", door.position, Vector3(door.width - 0.1, 0.12, 1.3), Basis(Vector3.UP, door.yaw))


## Dış çizgiden içeri doğru yükselen dam: hangi biçimde olursa olsun mahyası kendiliğinden ortada çıkar.
func _roof() -> MeshKit:
	var kit := MeshKit.new()
	var name := "mat_straw" if shell.kind == "house" else "mat_shingle"
	var eave := shell.ceiling() + 0.06
	for ring in Geometry2D.offset_polygon(shell.rings[0], Enclosure.EAVE + 0.35, Geometry2D.JOIN_MITER):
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
			tall.append(eave + EAVE + (0.0 if i < rim else minf(RISE, _gap(points[i], ring) * PITCH)))
		var corners := Geometry2D.triangulate_delaunay(points)
		for i in range(0, corners.size(), 3):
			var a := corners[i]
			var b := corners[i + 1]
			var c := corners[i + 2]
			# Kenar noktaları sıktır: hiçbir üçgen dış çizgiyi aşmaz, içbükey köşede ortasına bakmak yeter.
			if Geometry2D.is_point_in_polygon((points[a] + points[b] + points[c]) / 3.0, ring):
				kit.tri(name, Vector3(points[a].x, tall[a], points[a].y), Vector3(points[b].x, tall[b], points[b].y), Vector3(points[c].x, tall[c], points[c].y), Vector3.UP)
	if shell.has_hearth:
		kit.box("mat_stone", shell.hearth + Vector3.UP * (shell.height + 1.9), Vector3(1.0, 3.8, 1.0))
		kit.box("mat_stone", shell.hearth + Vector3.UP * (shell.height + 3.85), Vector3(1.25, 0.25, 1.25))
	return kit


static func _gap(at: Vector2, ring: PackedVector2Array) -> float:
	var best := INF
	for i in ring.size():
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])))
	return best


func _add_counter(kit: MeshKit, box: CombatArena.Box) -> void:
	var turn := Basis(Vector3.UP, box.yaw)
	var floor_at := Vector3(box.center.x, shell.level, box.center.z)
	var top := box.size.y
	kit.box("mat_wood", floor_at + Vector3.UP * (top - 0.06), Vector3(box.size.x + 0.12, 0.12, box.size.z + 0.12), turn)
	kit.box("mat_wood_dark", floor_at + Vector3.UP * (top * 0.5 - 0.06), Vector3(box.size.x - 0.14, top - 0.12, box.size.z - 0.14), turn)
	var is_long := box.size.x > box.size.z
	var long := maxf(box.size.x, box.size.z)
	for i in int(long / 1.1):
		# Kupa, testi, tabak.
		var along := ((i + 0.5) / int(long / 1.1) - 0.5) * long
		var at := turn * (Vector3(along, 0, 0.12 * sin(i * 3.0)) if is_long else Vector3(0.12 * sin(i * 3.0), 0, along))
		var size: Vector3 = [Vector3(0.13, 0.18, 0.13), Vector3(0.34, 0.05, 0.34), Vector3(0.2, 0.34, 0.2)][i % 3]
		kit.box(["mat_wood_dark", "mat_iron", "mat_cloth_pale"][i % 3], floor_at + at + Vector3.UP * (top + size.y * 0.5), size, Basis(Vector3.UP, i * 1.3))


func _add_bed(kit: MeshKit, box: CombatArena.Box) -> void:
	var turn := Basis(Vector3.UP, box.yaw)
	var at := Vector3(box.center.x, shell.level, box.center.z)
	var size := box.size
	var head := size.z * 0.5
	kit.box("mat_wood", at + Vector3.UP * 0.22, Vector3(size.x, 0.26, size.z), turn)
	kit.box("mat_wood_dark", at + turn * Vector3(0, 0.5, -head + 0.06), Vector3(size.x, 1.0, 0.12), turn)
	kit.box("mat_cloth_pale", at + Vector3.UP * 0.42, Vector3(size.x - 0.12, 0.18, size.z - 0.2), turn)
	kit.box("mat_cloth", at + turn * Vector3(0, 0.5, size.z * 0.14), Vector3(size.x - 0.04, 0.12, size.z * 0.62), turn)
	kit.box("mat_cloth_pale", at + turn * Vector3(0, 0.56, -head + 0.42), Vector3(size.x * 0.66, 0.14, 0.36), turn)


func _add_shelf(kit: MeshKit, box: CombatArena.Box) -> void:
	var turn := Basis(Vector3.UP, box.yaw)
	var at := Vector3(box.center.x, shell.level, box.center.z)
	var size := box.size
	var is_long := size.x > size.z
	var long := maxf(size.x, size.z)
	var deep := minf(size.x, size.z)
	var put := func(along: float, up: float, wide: float, tall: float, thick: float, name: String) -> void:
		kit.box(name, at + turn * (Vector3(along, up, 0) if is_long else Vector3(0, up, along)), Vector3(wide, tall, thick) if is_long else Vector3(thick, tall, wide), turn)
	for side: float in [-0.5, 0.5]:
		put.call(side * (long - 0.1), size.y * 0.5, 0.1, size.y, deep, "mat_wood_dark")
	for row in 4:
		var up := 0.12 + row * (size.y - 0.18) / 3.0
		put.call(0.0, up, long, 0.07, deep, "mat_wood")
		if row == 3:
			continue
		for i in int(long / 0.45):
			var along := ((i + 0.5) / int(long / 0.45) - 0.5) * (long - 0.3)
			if (i * 7 + row * 3) % 4 != 0:
				var tall := 0.2 + 0.05 * ((i * 5 + row) % 4)
				put.call(along, up + 0.035 + tall * 0.5, 0.24, tall, deep * 0.5, ["mat_cloth", "mat_cloth_pale", "mat_iron", "mat_wood_dark"][(i + row) % 4])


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
	kit.box("mat_stone", at + Vector3.UP * 0.16, Vector3(size.x + 0.1, 0.32, size.z + 0.1), turn)
	for side: float in [-1.0, 1.0]:
		kit.box("mat_stone", at + turn * Vector3(0, 0.62, side * (size.z * 0.5 - 0.12)), Vector3(size.x, 0.7, 0.26), turn)
	kit.box("mat_stone", at + turn * Vector3(-0.1, 1.06, 0), Vector3(size.x - 0.18, 0.24, size.z + 0.16), turn)
	kit.box("mat_stone", at + turn * Vector3(0.1 - deep, 0.62, 0), Vector3(0.2, 0.7, size.z - 0.2), turn)
	var fires := maxi(3, roundi((size.z - 0.5) / 0.4))
	for i in fires:
		var along := ((i + 0.5) / fires - 0.5) * (size.z - 0.6)
		kit.box("mat_wood_dark", at + turn * Vector3(0.05, 0.4, along), Vector3(size.x * 0.7, 0.13, 0.13), turn * Basis(Vector3.UP, sin(i * 2.0) * 0.4))
		_flames.append(_flame(at + turn * Vector3(deep * 0.45, 0.66, along)))
	kit.box("mat_ember", at + turn * Vector3(0.05, 0.345, 0), Vector3(size.x * 0.7, 0.05, size.z - 0.5), turn)
	_add_lamp(at + turn * Vector3(deep + 0.7, 0.9, 0), FIRE, 3.4, 11.0)
	# Baca tavana dek içeriden de görünür.
	var flue := MeshKit.new()
	flue.box("mat_stone", at + Vector3.UP * (1.18 + shell.height) * 0.5, Vector3(size.x * 0.72, shell.height - 1.18, minf(1.6, size.z * 0.6)), turn)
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
		var kit := MeshKit.new()
		kit.box("mat_iron", at + Vector3.UP * 0.45, Vector3(0.04, 0.6, 0.04))
		kit.box("mat_iron", at + Vector3.UP * 0.17, Vector3(0.3, 0.06, 0.3))
		kit.box("mat_glow", at, Vector3(0.18, 0.26, 0.18))
		kit.box("mat_iron", at + Vector3.DOWN * 0.16, Vector3(0.26, 0.05, 0.26))
		_keep(kit)
		_add_lamp(at + Vector3.DOWN * 0.3, LANTERN, 2.8, 11.0)


## Mağara: duvarı kaya, damı çevredeki tepeyle aynı düzlükte bir kabuk.
func _build_cave(layout: RegionLayout, ground: GroundView) -> void:
	var middle := Vector3(shell.bounds.get_center().x, 0, shell.bounds.get_center().y)
	var mesh := RegionView.crowd_mesh("rock", layout.biome_at(middle))
	var torches: Array[Vector2] = []
	for i in shell.boxes.size():
		var box := shell.boxes[i]
		if box.is_overhead:
			continue
		var out := _outward(box)
		var turn := Basis(Vector3.UP, box.yaw + (PI if i % 2 == 0 else 0.0))
		var size := box.size * Vector3(1.18, 0.98, 1.25)
		var tall := _rock(mesh, Transform3D(turn.scaled_local(size), box.center + Vector3.UP * 0.1))
		tall.set_instance_shader_parameter(&"roofed", 1.0)
		var part := Part.new()
		part.node = tall
		part.out = out
		_parts.append(part)
		part.stub = _rock(mesh, Transform3D(turn.scaled_local(Vector3(size.x, STUB * 2.0, size.z * 0.9)), Vector3(box.center.x, shell.level + 0.1, box.center.z)))
		part.stub.visible = false
		part.stub.set_instance_shader_parameter(&"roofed", 1.0)
		var at := Vector2(box.center.x, box.center.z) - Vector2(out.x, out.z) * (box.size.z * 0.5 + 0.35)
		if out != Vector3.ZERO and shell.covers(at) and torches.all(func(other: Vector2) -> bool: return other.distance_to(at) > TORCH_GAP):
			torches.append(at)
			_add_torch(Vector3(at.x, shell.level + 1.9, at.y), out)
	_add_backing()
	_add_cap(mesh, ground)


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
func _add_cap(mesh: Mesh, ground: GroundView) -> void:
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
			_frame(mesh, door.position + side * lateral + across * (Enclosure.CAVE_EAVE - 1.0 + 0.5 * sin(k * 2.7)) + Vector3.UP * (shell.height + 0.55 + 0.3 * sin(k * 2.2)),
					Vector3(3.0 + 0.8 * sin(k * 1.3), 1.9 + 0.6 * sin(k * 3.1), 3.0), door.yaw + k * 0.9)
		_add_torch(door.position + side * (door.width * 0.5 - 0.5) + across * 2.0 + Vector3.UP * 2.0, side)
		for way: float in [-1.0, 1.0]:
			for k in 4:
				_frame(mesh, door.position + side * way * (door.width * 0.5 + 1.5 + 0.4 * sin(k * 2.9 + way)) + across * (k * 1.7 - 0.4) + Vector3.UP * (2.0 - k * 0.45),
						Vector3(3.2, 5.6 - k * 1.1, 3.0 + 0.4 * sin(k * 1.9)), door.yaw + k * 1.7 + way)


## Kapıdan dışarı bakan yön.
func _outside(door: Enclosure.Door) -> Vector3:
	var across := door.side().cross(Vector3.UP)
	var probe := door.position + across * 2.0
	return -across if shell.covers(Vector2(probe.x, probe.z)) else across


## Ağzı çerçeveleyen kaya; damla birlikte kalkar.
func _frame(mesh: Mesh, at: Vector3, size: Vector3, yaw: float) -> void:
	var part := Part.new()
	part.node = _rock(mesh, Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at))
	part.is_roof = true
	part.is_frame = true
	_parts.append(part)
