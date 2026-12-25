class_name HomeView
extends Node3D
## Inner Domain'in görünümü (B7, V-117): boşlukta yüzen ada, basamağına göre avlu ya da saray. Yalnızca içinde bulunulan
## alan çizilir. Yer ve ölçü HomePlan'dan gelir.

const CRYSTALS := 12
const LIP := 0.45
const SLAB := 1.6
const DEPTH := 5.5
const VIOLET := Color(0.72, 0.7, 0.95)
const STATUE_SCALE := 1.35

var room := -1
var tier := -1
var path := -1

var _plan: HomePlan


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
	if tier == 0:
		ground.add_child(RegionView.DOMAIN_FLOOR.instantiate())
	else:
		ground.add_child(_island())
	_hang_crystals(ground)
	for box in layout.boxes_of(room):
		match box.look:
			"memory":
				_raise_wall(box)
			"statue":
				_raise_statue(box)
			"colonnade":
				_raise_pillar(box)
			_:
				region._build_box(box, self)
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
			region._add_light(middle + out + Vector3.UP * 4.0, VIOLET, 1.5, _plan.half * 1.1, self)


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
		ring.append(way * (far + 0.25 * sin(i * 2.7)))
	return ring


func _island() -> Node3D:
	var root := Node3D.new()
	var kit := MeshKit.new()
	var shore := _shore()
	kit.sheet("mat_slab_dark", shore, -0.06, Vector3.UP)
	# Kayanın altı üç kuşakta daralır.
	var shares: Array[float] = [1.0, 0.93, 0.62, 0.2]
	var depths: Array[float] = [-0.06, -0.9, -DEPTH * 0.6, -DEPTH]
	for i in shore.size():
		var next := (i + 1) % shore.size()
		for k in 3:
			var a := _under(shore[i], shares[k], depths[k], i, k)
			var b := _under(shore[next], shares[k], depths[k], next, k)
			var c := _under(shore[next], shares[k + 1], depths[k + 1], next, k + 1)
			var d := _under(shore[i], shares[k + 1], depths[k + 1], i, k + 1)
			var way := (shore[i] + shore[next]).normalized()
			kit.quad("mat_slab_dark", a, b, c, d, Vector3(way.x, -0.3, way.y))
	var many := ceili(_plan.half * 2.6 / SLAB)
	for i in many * many:
		var row := i / many
		var at := Vector2(i % many + 0.5 * (row % 2) - many * 0.5, row - many * 0.5) * SLAB
		if _is_free(at, shore):
			kit.box("mat_slab", Vector3(at.x, -0.07, at.y), Vector3(SLAB - 0.07, 0.14, SLAB - 0.07), Basis(Vector3.UP, 0.02 * sin(i * 3.1)))
	if not _plan.circle.is_empty():
		_lay_circle(kit)
	if not _plan.deck.is_empty():
		_lay_deck(kit)
	root.add_child(kit.build())
	return root


static func _under(at: Vector2, share: float, depth: float, i: int, k: int) -> Vector3:
	var rough := 1.0 + (0.09 * sin(i * 1.9 + k * 2.3) if k > 0 else 0.0)
	return Vector3(at.x * share * rough, depth * (1.0 + (0.12 * sin(i * 1.3) if k > 1 else 0.0)), at.y * share * rough)


## Döşeme taşı buraya konur mu: kıyıda kırık, çemberin ve terasın altında yoktur.
func _is_free(at: Vector2, shore: PackedVector2Array) -> bool:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		if not Geometry2D.is_point_in_polygon(at + corner * SLAB * 0.55, shore):
			return false
	if not _plan.circle.is_empty() and at.distance_to(Vector2(_plan.guests.x, _plan.guests.z)) < 3.3:
		return false
	return _plan.deck.is_empty() or not Geometry2D.is_point_in_polygon(at, _plan.deck)


## Konukların belirdiği iki halkalı taş çember; aradaki çizgi ışır.
func _lay_circle(kit: MeshKit) -> void:
	var middle := Vector2(_plan.guests.x, _plan.guests.z)
	for ring: Array in [[2.75, 22, 0.95, "mat_slab"], [1.55, 12, 0.95, "mat_slab"]]:
		for i in ring[1]:
			var angle: float = TAU * i / ring[1]
			var at: Vector2 = middle + Vector2.from_angle(angle) * float(ring[0])
			kit.box(ring[3], Vector3(at.x, -0.06, at.y), Vector3(ring[2], 0.14, TAU * ring[0] / ring[1] - 0.07), Basis(Vector3.UP, -angle))
	for i in 48:
		var at := middle + Vector2.from_angle(TAU * i / 48.0) * 2.15
		kit.box("mat_essence_line", Vector3(at.x, -0.045, at.y), Vector3(0.07, 0.1, 0.3), Basis(Vector3.UP, -TAU * i / 48.0))
	kit.box("mat_slab", Vector3(middle.x, -0.06, middle.y), Vector3(1.3, 0.14, 1.3), Basis(Vector3.UP, 0.6))


## Seyir terası: tahta döşeme, planın kıyısında biter.
func _lay_deck(kit: MeshKit) -> void:
	var frame := Rect2(_plan.deck[0], Vector2.ZERO)
	for point in _plan.deck:
		frame = frame.expand(point)
	var rows := ceili(frame.size.y / 0.42)
	for i in rows:
		var z := frame.position.y + (i + 0.5) * 0.42
		var left := INF
		var right := -INF
		for k in _plan.deck.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(-60, z), Vector2(60, z), _plan.deck[k], _plan.deck[(k + 1) % _plan.deck.size()])
			if hit != null:
				left = minf(left, (hit as Vector2).x)
				right = maxf(right, (hit as Vector2).x)
		if right > left:
			kit.box("mat_wood", Vector3((left + right) * 0.5 + 0.08 * sin(i * 2.9), -0.02, z), Vector3(right - left, 0.1, 0.38))


func _hang_crystals(ground: Node3D) -> void:
	for i in CRYSTALS + tier * 4:
		var angle := TAU * i / (CRYSTALS + tier * 4)
		var shard: Node3D = RegionView.DOMAIN_CRYSTAL.instantiate()
		shard.position = Vector3(cos(angle), 0, sin(angle)) * (_plan.half * 1.55 + 1.2 * sin(i * 2.9) * tier) + Vector3.UP * (0.4 + sin(i * 1.7))
		shard.rotation = Vector3(0.2 * sin(i), angle, 0.2 * cos(i))
		shard.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(i * 2.1)) + 0.35 * tier)
		ModelPaint.light_up(shard, "mat_glow", 1.2)
		ground.add_child(shard)


func _holder(box: CombatArena.Box) -> Node3D:
	var holder := Node3D.new()
	holder.position = Vector3(box.center.x, box.bottom(), box.center.z)
	holder.rotation.y = box.yaw
	add_child(holder)
	return holder


## Anı Duvarı: taş levha, içine kazılmış ve hafif ışıyan satırlar.
func _raise_wall(box: CombatArena.Box) -> void:
	var kit := MeshKit.new()
	var size := box.size
	kit.box("mat_slab_dark", Vector3(0, 0.2, 0), Vector3(size.x + 0.3, 0.4, size.z + 0.3))
	var count := roundi(size.x / 1.5)
	for i in count:
		var wide := size.x / count
		var tall := size.y - 0.25 * absf(sin(i * 1.7))
		var x := (i + 0.5) * wide - size.x * 0.5
		kit.box("mat_slab", Vector3(x, tall * 0.5, 0), Vector3(wide - 0.06, tall, size.z - 0.1))
		for k in 6:
			var long := (wide - 0.5) * (0.55 + 0.45 * absf(sin(i * 3.3 + k * 1.9)))
			kit.box("mat_essence_line", Vector3(x - (wide - 0.5 - long) * 0.5, tall - 0.5 - k * 0.27, size.z * 0.5 - 0.045), Vector3(long, 0.05, 0.03))
	_holder(box).add_child(kit.build())


## Özün heykeli: kaidesinde sahibinin taştan gövdesi, göğsünde sınıfının ışığı.
func _raise_statue(box: CombatArena.Box) -> void:
	var holder := _holder(box)
	var kit := MeshKit.new()
	kit.box("mat_slab_dark", Vector3(0, 0.25, 0), Vector3(box.size.x, 0.5, box.size.z))
	kit.box("mat_essence_line", Vector3(0, 0.52, 0), Vector3(box.size.x * 0.84, 0.05, box.size.z * 0.84))
	kit.box("mat_slab_dark", Vector3(0, 0.66, 0), Vector3(box.size.x * 0.78, 0.32, box.size.z * 0.78))
	holder.add_child(kit.build())
	var figure: Node3D = RegionView.PERSON.instantiate()
	figure.position.y = 0.8
	# Modelin önü -Z'dir; heykel odanın ortasına bakar.
	figure.rotation.y = atan2(_plan.statue.x, _plan.statue.z) - box.yaw
	figure.scale = Vector3.ONE * STATUE_SCALE
	ModelPaint.cover(figure, MeshKit.material("mat_slab"))
	holder.add_child(figure)
	var spark := EssenceSpark.of_path(path, 0.45)
	spark.position = Vector3(0, 0.8 + 1.8 * STATUE_SCALE + 0.55 - EssenceSpark.HEIGHT, 0)
	holder.add_child(spark)


func _raise_pillar(box: CombatArena.Box) -> void:
	var kit := MeshKit.new()
	var wide := box.size.x
	# Gövde başlığın içinde biter; aynı düzlemde bitseler üstü titrerdi.
	var tall := box.size.y - 0.1
	kit.box("mat_slab_dark", Vector3(0, 0.15, 0), Vector3(wide, 0.3, wide))
	kit.box("mat_slab", Vector3(0, tall * 0.5, 0), Vector3(wide * 0.66, tall, wide * 0.66))
	kit.box("mat_slab", Vector3(0, tall * 0.5, 0), Vector3(wide * 0.66, tall, wide * 0.66), Basis(Vector3.UP, PI * 0.25))
	kit.box("mat_essence_line", Vector3(0, box.size.y - 0.55, 0), Vector3(wide * 0.97, 0.12, wide * 0.97))
	kit.box("mat_slab_dark", Vector3(0, box.size.y - 0.15, 0), Vector3(wide, 0.3, wide))
	_holder(box).add_child(kit.build())
