class_name HomeView
extends Node3D
## Inner Domain'in görünümü (B7, V-117): boşlukta yüzen ada, basamağına göre avlu ya da saray. Yalnızca içinde bulunulan
## alan çizilir. Yer ve ölçü HomePlan'dan gelir.

const CRYSTALS := 12
const ROCKS := 9
const MOTES := 70
const LIP := 0.45
const SLAB := 1.6
## Kıyı parçasının yaklaşık eni ve kıyı bu açıdan çok dönünce köşeye konan ek parçanın eşiği.
const EDGE := 2.1
const EDGE_TURN := 0.3
const BOARD := 0.42
const GUEST_REACH := 3.1
const ECHO_REACH := 1.8
## İki sütunun arası bundan genişse kiriş yıkılmıştır, yalnızca kütükleri kalmıştır.
const SPAN := 5.5
const BROKEN := 1.5
const BEAM_HIGH := 0.65
## Görüş çizgisi kirişe bundan yakın geçiyorsa oyuncu arkasında kalır.
const BEAM_CLEAR := 1.0
const VIOLET := Color(0.72, 0.7, 0.95)
const PAVERS: Array[String] = ["prop_domain_paver_a", "prop_domain_paver_b", "prop_domain_paver_c"]
const EDGES: Array[String] = ["prop_isle_edge_a", "prop_isle_edge_b", "prop_isle_edge_c"]
const WALLS: Array[String] = ["prop_memory_wall_a", "prop_memory_wall_b", "prop_memory_wall_c", "prop_memory_wall_d", "prop_memory_wall_e"]
const STATUE := "res://assets/models/prop_essence_statue%s.glb"
const ACCENT_GLOW := 0.5

class Beam:
	var node: MeshInstance3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var fade := 0.0


var room := -1
var tier := -1
var path := -1

var _plan: HomePlan
var _beams: Array[Beam] = []


## region iş yerlerinin modelini ve tabelasını kurar.
func _init(region: RegionView, layout: RegionLayout, new_room: int, new_path: int) -> void:
	room = new_room
	tier = layout.haven_tiers[room]
	path = new_path
	_plan = HomePlan.of(tier)
	var middle := layout.rooms[room]
	var ground := Node3D.new()
	ground.position = middle
	add_child(ground)
	var shore := _shore()
	ground.add_child(_island(shore))
	_hang_crystals(ground, shore)
	var raised := MeshKit.new()
	var pillars: Array[CombatArena.Box] = []
	for box in layout.boxes_of(room):
		match box.look:
			"memory":
				_raise_wall(raised, box)
			"statue":
				_raise_statue(box)
			"colonnade":
				raised.stamp("prop_domain_pillar", _frame(box, box.size / Vector3(0.8, 3.6, 0.8)))
				pillars.append(box)
			_:
				region._build_box(box, self)
	_span(pillars, middle)
	if not raised.is_empty():
		add_child(raised.build())
	for station in layout.stations:
		if station.room == room and station.lair < 0 and station.position.y > -1.0:
			region._add_sign(station, self)
			if station.kind == "echo":
				var spark := EssenceSpark.of_path(path)
				spark.position = station.position
				add_child(spark)
	region._add_light(middle + Vector3.UP * 4.5, VIOLET, 2.2, 16.0, self)
	if tier > 0:
		for i in 4:
			var out := Vector3(1, 0, 1).rotated(Vector3.UP, TAU * i / 4.0) * _plan.half * 0.55
			region._add_light(middle + out + Vector3.UP * 4.0, VIOLET, 1.2 + 0.5 * tier, _plan.half * 1.1, self)


## Adanın kıyısı: yürünen kareyi hep örter, planın girintili çıkıntılı kıyısını izler.
func _shore() -> PackedVector2Array:
	var ring: PackedVector2Array = []
	for i in 72:
		var way := Vector2.from_angle(TAU * i / 72.0)
		var square := (_plan.half + LIP) / maxf(absf(way.x), absf(way.y))
		var far := square
		for k in _plan.rim.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, way * 60.0, _plan.rim[k], _plan.rim[(k + 1) % _plan.rim.size()])
			if hit != null:
				far = maxf(square, (hit as Vector2).length() + 0.5)
		# Tam sayılı dalgalar halkanın başında ek yeri bırakmaz: uzun girinti, üç burun, ince pürüz.
		var turn := TAU * i / 72.0
		far += 0.5 + 0.5 * sin(turn * 6.0) + 1.7 * pow(maxf(0.0, sin(turn * 3.0 + 1.0)), 6.0) + 0.25 * sin(turn * 31.0)
		ring.append(way * far)
	return ring


func _island(shore: PackedVector2Array) -> Node3D:
	var kit := MeshKit.new()
	kit.sheet("mat_slab_dark", shore, -0.06, Vector3.UP)
	_lay_shore(kit, shore)
	kit.stamp("prop_isle_core", Transform3D(Basis.from_scale(Vector3(_plan.half * 0.1, 1.0 + 0.38 * tier, _plan.half * 0.1)), Vector3.ZERO))
	var many := ceili(_plan.half * 3.2 / SLAB)
	for i in many * many:
		var row := i / many
		var at := Vector2(i % many + 0.5 * (row % 2) - many * 0.5, row + 0.5 - many * 0.5) * SLAB
		if _is_free(at, shore):
			_pave(kit, at, 1.0, i * 7 + row * 5)
			continue
		# Kıyıda taş sığmıyorsa boşluğu küçükleri doldurur.
		for k in 4:
			var part := at + Vector2(k % 2 - 0.5, k / 2 - 0.5) * SLAB * 0.5
			if _is_free(part, shore, 0.5):
				_pave(kit, part, 0.5, i * 3 + k)
	kit.stamp("prop_echo_circle", Transform3D(Basis.IDENTITY, HomePlan.ECHO))
	if not _plan.circle.is_empty():
		kit.stamp("prop_guest_circle", Transform3D(Basis.IDENTITY, _plan.guests))
	if not _plan.deck.is_empty():
		# Tahtaların arasından alttaki açık taş görünmesin.
		kit.sheet("mat_slab_dark", _plan.deck, 0.005, Vector3.UP)
		_lay_deck(kit)
	_scatter(kit, shore)
	var node := kit.build()
	# Zeminin altında gölge düşecek yer yoktur; her lamba bütün adayı boşuna çizerdi.
	node.get_node(NodePath(MeshKit.SHADE)).free()
	return node


## Kıyı boyunca kaya basamakları; keskin dönüşte iki parçanın arası bir ek parçayla kapanır.
func _lay_shore(kit: MeshKit, shore: PackedVector2Array) -> void:
	var line := shore.duplicate()
	line.append(shore[0])
	var length := 0.0
	for i in shore.size():
		length += line[i].distance_to(line[i + 1])
	var count := roundi(length / EDGE)
	var step := length / count
	var stops: PackedVector2Array = []
	var walked := 0.0
	for i in shore.size():
		var span := line[i].distance_to(line[i + 1])
		while stops.size() < count and stops.size() * step <= walked + span:
			stops.append(line[i].lerp(line[i + 1], (stops.size() * step - walked) / span))
		walked += span
	for i in count:
		var from := stops[i]
		var to := stops[(i + 1) % count]
		var along := (to - from).normalized()
		var before := (from - stops[i - 1]).normalized()
		_lay_edge(kit, (from + to) * 0.5, along, from.distance_to(to) * 0.5, i)
		if absf(before.angle_to(along)) > EDGE_TURN:
			_lay_edge(kit, from, (before + along).normalized(), 0.55, i + 1)


func _lay_edge(kit: MeshKit, at: Vector2, along: Vector2, stretch: float, i: int) -> void:
	# Kıyı açıyla birlikte döner; dışı along'un sağıdır.
	var out := Vector3(along.y, 0, -along.x)
	var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out) * Basis.from_scale(Vector3(stretch, 1.0 + 0.12 * sin(i * 2.3), 1.0))
	kit.stamp(EDGES[i * 5 % 7 % EDGES.size()], Transform3D(turn, Vector3(at.x, -0.01 * (i % 3), at.y)))


func _pave(kit: MeshKit, at: Vector2, share: float, pick: int) -> void:
	var turn := Basis(Vector3.UP, (pick / 3 % 4) * PI * 0.5) * Basis.from_scale(Vector3(share, 1.0, share))
	kit.stamp(PAVERS[pick % PAVERS.size()], Transform3D(turn, Vector3(at.x, 0, at.y)))


## Döşeme taşı buraya konur mu: kıyıda kırık, çemberin ve terasın altında yoktur.
func _is_free(at: Vector2, shore: PackedVector2Array, share: float = 1.0) -> bool:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		if not Geometry2D.is_point_in_polygon(at + corner * SLAB * 0.3 * share, shore):
			return false
	# Çemberin altında bütünüyle kalan taş görünmez.
	if at.length() < ECHO_REACH - SLAB * 0.75:
		return false
	if not _plan.circle.is_empty() and at.distance_to(Vector2(_plan.guests.x, _plan.guests.z)) < GUEST_REACH - SLAB * 0.75:
		return false
	return _plan.deck.is_empty() or not Geometry2D.is_point_in_polygon(at, _plan.deck)


## Seyir terası: tahta döşeme, planın kıyısında kuşakla biter.
func _lay_deck(kit: MeshKit) -> void:
	var frame := Rect2(_plan.deck[0], Vector2.ZERO)
	for point in _plan.deck:
		frame = frame.expand(point)
	for i in ceili(frame.size.y / BOARD):
		var z := frame.position.y + (i + 0.5) * BOARD
		var left := INF
		var right := -INF
		for k in _plan.deck.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(-60, z), Vector2(60, z), _plan.deck[k], _plan.deck[(k + 1) % _plan.deck.size()])
			if hit != null:
				left = minf(left, (hit as Vector2).x)
				right = maxf(right, (hit as Vector2).x)
		if right <= left:
			continue
		# Ekler sıradan sıraya kayar.
		var joints: Array[float] = [left]
		var next := left + 1.1 + 0.55 * (i * 2 % 3)
		while next < right - 0.7:
			joints.append(next)
			next += 2.2
		joints.append(right)
		for k in joints.size() - 1:
			kit.stamp("prop_domain_deck", Transform3D(Basis.from_scale(Vector3((joints[k + 1] - joints[k]) * 0.5, 1, 1)),
					Vector3((joints[k] + joints[k + 1]) * 0.5, 0.004 * sin(i * 2.9 + k), z)))
	for k in _plan.deck.size():
		var from := _plan.deck[k]
		var way := _plan.deck[(k + 1) % _plan.deck.size()] - from
		var at := from + way * 0.5
		var turn := Basis(Vector3.UP, -way.angle())
		kit.stamp("prop_domain_deck_edge", Transform3D(turn * Basis.from_scale(Vector3(way.length(), 1, 1)), Vector3(at.x, -0.03, at.y)))
		if absf(way.angle_to(from - _plan.deck[k - 1])) > EDGE_TURN:
			kit.stamp("prop_domain_deck_edge", Transform3D(turn * Basis.from_scale(Vector3(0.46, 1, 1)), Vector3(from.x, -0.024, from.y)))


## Boşlukta adadan kopmuş kayalar ve ışık kırıntıları: karanlığın derinliği bunlardan okunur. Yürünen yerin üstüne çıkmazlar.
func _scatter(kit: MeshKit, shore: PackedVector2Array) -> void:
	for i in ROCKS + tier * 4:
		var angle := i * 2.4
		var far := _reach(shore, angle) + 3.2 + 1.7 * (i % 5)
		var turn := Basis.from_euler(Vector3(0.16 * sin(i * 1.7), i * 1.9, 0.16 * cos(i * 2.3))) * Basis.from_scale(Vector3.ONE * (0.6 + 0.55 * (i * 3 % 5) * 0.6))
		kit.stamp("prop_isle_rock", Transform3D(turn, Vector3(cos(angle) * far, -1.2 - 1.3 * (i * 2 % 7), sin(angle) * far)))
	for i in MOTES:
		var angle := i * 2.4
		var far := _reach(shore, angle) + 1.6 + 0.9 * (i * 7 % 19)
		var at := Vector3(cos(angle) * far, -9.0 + 0.75 * (i * 5 % 13), sin(angle) * far)
		kit.box("mat_essence_line", at, Vector3.ONE * (0.035 + 0.02 * (i % 3)), Basis.from_euler(Vector3(i, i * 1.3, 0.6)))


func _reach(shore: PackedVector2Array, angle: float) -> float:
	return shore[roundi(fposmod(angle, TAU) / TAU * shore.size()) % shore.size()].length()


func _hang_crystals(ground: Node3D, shore: PackedVector2Array) -> void:
	for i in CRYSTALS + tier * 4:
		var angle := TAU * i / (CRYSTALS + tier * 4) + 0.14 * sin(i * 4.3)
		var shard: Node3D = RegionView.DOMAIN_CRYSTAL.instantiate()
		shard.position = Vector3(cos(angle), 0, sin(angle)) * (_reach(shore, angle) + 3.4 + 1.2 * sin(i * 2.9)) + Vector3.UP * (-0.4 + 2.0 * sin(i * 1.7))
		shard.rotation = Vector3(0.2 * sin(i), angle + i * 2.4, 0.2 * cos(i))
		shard.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(i * 2.1)) + 0.35 * tier)
		ModelPaint.light_up(shard, "mat_glow", 0.8)
		ground.add_child(shard)


static func _frame(box: CombatArena.Box, share := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, box.yaw) * Basis.from_scale(share), Vector3(box.center.x, box.bottom(), box.center.z))


## Anı Duvarı: yan yana levhalar; yazısı kutunun +Z yüzündedir.
func _raise_wall(kit: MeshKit, box: CombatArena.Box) -> void:
	var count := roundi(box.size.x / 1.5)
	var wide := box.size.x / count
	for i in count:
		var at := Transform3D(Basis.from_scale(Vector3(wide / 1.5, box.size.y / 3.0, box.size.z / 0.6)), Vector3((i + 0.5) * wide - box.size.x * 0.5, 0, 0))
		kit.stamp(WALLS[i % WALLS.size()], _frame(box) * at)


## Revakın kirişleri: her yandaki sütunlar sırayla bağlanır.
func _span(pillars: Array[CombatArena.Box], middle: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var row: Array[CombatArena.Box] = pillars.filter(func(box: CombatArena.Box) -> bool: return (box.center.x - middle.x) * side > 0.0)
		row.sort_custom(func(a: CombatArena.Box, b: CombatArena.Box) -> bool: return a.center.z < b.center.z)
		for i in row.size() - 1:
			var from := _frame(row[i]).origin + Vector3.UP * row[i].size.y
			var to := _frame(row[i + 1]).origin + Vector3.UP * row[i + 1].size.y
			var way := to - from
			var turn := Basis(Vector3.UP, atan2(-way.z, way.x))
			if way.length() <= SPAN:
				_keep_beam("prop_domain_lintel", from, to, Transform3D(turn * Basis.from_scale(Vector3(way.length() / 4.0, 1, 1)), (from + to) * 0.5))
			else:
				var stub := way.normalized() * BROKEN
				_keep_beam("prop_domain_lintel_broken", from, from + stub, Transform3D(turn, from))
				_keep_beam("prop_domain_lintel_broken", to - stub, to, Transform3D(turn * Basis(Vector3.UP, PI), to))


func _keep_beam(part: String, from: Vector3, to: Vector3, at: Transform3D) -> void:
	var kit := MeshKit.new()
	kit.stamp(part, at)
	var beam := Beam.new()
	beam.node = kit.build()
	beam.from = from
	beam.to = to
	add_child(beam.node)
	_beams.append(beam)


## Kamera ile oyuncunun arasına giren kiriş çekilir, gölgesi kalır.
func show_from(camera: Vector3, body: Vector3, delta: float) -> void:
	var chest := body + EnclosureView.CHEST
	for beam in _beams:
		var goal := 1.0 if _is_between(beam, camera, chest) else 0.0
		if beam.fade == goal:
			continue
		beam.fade = move_toward(beam.fade, goal, delta / EnclosureView.FADE_S)
		beam.node.transparency = beam.fade if beam.fade < 1.0 else 0.0
		beam.node.layers = 0 if beam.fade == 1.0 else 1


static func _is_between(beam: Beam, camera: Vector3, chest: Vector3) -> bool:
	var middle := beam.from.y + BEAM_HIGH * 0.5
	if camera.y <= middle or chest.y >= middle:
		return false
	var at := camera.lerp(chest, (camera.y - middle) / (camera.y - chest.y))
	var near := Geometry3D.get_closest_point_to_segment(at, beam.from + Vector3.UP * BEAM_HIGH * 0.5, beam.to + Vector3.UP * BEAM_HIGH * 0.5)
	return near.distance_to(at) < BEAM_CLEAR


## Özün heykeli: sahibinin sınıfını taşıyan taş gövde. Işıyan yerleri sınıfın rengindedir.
func _raise_statue(box: CombatArena.Box) -> void:
	var key := AbilityBook.shared(Balance).paths[path].key if path > 0 else ""
	var statue: Node3D = (load(STATUE % ("_" + key if key else "")) as PackedScene).instantiate()
	statue.transform = _frame(box)
	# Modelin önü -Z'dir; heykel odanın ortasına bakar.
	statue.rotation.y = atan2(_plan.statue.x, _plan.statue.z)
	var color := EssenceSpark.color_of(path)
	ModelPaint.paint(statue, EssenceSpark.ACCENT, color.darkened(0.25), ACCENT_GLOW)
	add_child(statue)
	var light := OmniLight3D.new()
	light.position = Vector3(0.6, 3.3, -1.9)
	light.light_color = color.lerp(Color.WHITE, 0.45)
	light.light_energy = 1.8
	light.omni_range = 5.0
	light.add_to_group(RichLook.LAMP_GROUP)
	statue.add_child(light)
