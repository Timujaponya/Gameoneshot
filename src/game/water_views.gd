class_name WaterViews
extends Node3D
## Göletlerin (B12 balıkçılık) ve akarsuyun yüzü. Yatak arazinin çukurudur; gölet düz bir disk, akarsu yatağı izleyen
## bir şerittir. Sade görünümde kıyısı açık, ortası koyu boyanır; zenginde LookPaint su gölgelendiricisini giydirir.

const DEEP := Color(0.1, 0.19, 0.22, 0.97)
const SHALLOW := Color(0.28, 0.37, 0.34, 0.6)
## Diskin kıyıdan ortaya halkaları: yarıçap payı ve derinliği.
const RINGS: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.88, 0.45), Vector2(0.68, 1.0), Vector2(0.0, 1.0)]
const SIDES := 40
## Şeridin enine noktaları: genişliğin payı ve derinliği.
const LANES: Array[Vector2] = [Vector2(-0.62, 0.0), Vector2(-0.25, 0.8), Vector2(0.0, 1.0), Vector2(0.25, 0.8), Vector2(0.62, 0.0)]
const RIPPLE := preload("res://src/game/ripple.gdshader")

static var _surfaces: Dictionary[String, StandardMaterial3D] = {}
static var _ripples: Dictionary[String, PlaneMesh] = {}


func build(ponds: Array[RegionLayout.Pond], streams: Array[RegionLayout.Stream]) -> void:
	for stream in streams:
		_run(stream)
	for pond in ponds:
		_fill(pond)


func _fill(pond: RegionLayout.Pond) -> void:
	var tool := _begin()
	for ring in RINGS:
		for i in SIDES + 1:
			tool.set_color(SHALLOW.lerp(DEEP, ring.y))
			tool.add_vertex(Vector3(cos(TAU * i / SIDES), 0, -sin(TAU * i / SIDES)) * pond.radius * ring.x)
	_weave(tool, RINGS.size(), SIDES + 1, true)
	_show(tool, "mat_water").position = pond.position


## Şeridin kenarı kıyının içine girer; suyun görünen kenarını arazi çizer.
func _run(stream: RegionLayout.Stream) -> void:
	var tool := _begin()
	var walked := 0.0
	for i in stream.points.size():
		var way := stream.points[mini(i + 1, stream.points.size() - 1)] - stream.points[maxi(i - 1, 0)]
		var out := Vector3(-way.z, 0, way.x).normalized() * stream.width
		if i > 0:
			walked += stream.points[i].distance_to(stream.points[i - 1])
		for lane in LANES:
			tool.set_color(SHALLOW.lerp(DEEP, lane.y))
			tool.set_uv(Vector2(lane.x * stream.width, walked))
			tool.add_vertex(stream.points[i] + out * lane.x)
	_weave(tool, stream.points.size(), LANES.size())
	_show(tool, "mat_stream")


static func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1, 0, 0, 1))
	return tool


## Sıra sıra dizilmiş noktaları üstten görünen üçgenlerle örer. ends_in_point: son sıra tek noktadır.
static func _weave(tool: SurfaceTool, rows: int, across: int, ends_in_point: bool = false) -> void:
	for i in rows - 1:
		for k in across - 1:
			var at := i * across + k
			for index: int in [at, at + across, at + 1]:
				tool.add_index(index)
			if ends_in_point and i == rows - 2:
				continue
			for index: int in [at + 1, at + across, at + across + 1]:
				tool.add_index(index)


func _show(tool: SurfaceTool, surface: String) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = tool.commit()
	(view.mesh as ArrayMesh).surface_set_material(0, _surface(surface))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view


static func _surface(name: String) -> StandardMaterial3D:
	if _surfaces.has(name):
		return _surfaces[name]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var waves := NoiseTexture2D.new()
	waves.noise = noise
	waves.as_normal_map = true
	waves.seamless = true
	waves.bump_strength = 2.0
	var material := StandardMaterial3D.new()
	_surfaces[name] = material
	material.resource_name = name
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.25
	material.metallic_specular = 0.4
	material.normal_enabled = true
	material.normal_texture = waves
	material.normal_scale = 0.35
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.25
	return material


## Balığın olduğu yer: suda açılan halkalar ve altında dönen balıklar.
static func ripple(is_rich: bool) -> MeshInstance3D:
	return _rings("rich" if is_rich else "plain", 1.7 if is_rich else 1.3, 4 if is_rich else 2, false)


## Balığın çektiği şamandıranın çevresi; vuruş uzaktan da seçilsin (B2 Okunabilirlik).
static func bite() -> MeshInstance3D:
	return _rings("bite", 1.0, 0, true)


static func _rings(name: String, half_size: float, fish: int, is_bite: bool) -> MeshInstance3D:
	if not _ripples.has(name):
		var material := ShaderMaterial.new()
		material.shader = RIPPLE
		material.set_shader_parameter("half_size", half_size)
		material.set_shader_parameter("fish", fish)
		material.set_shader_parameter("is_bite", is_bite)
		# Suyun kendisi de saydamdır; halka hep onun üstüne çizilir.
		material.render_priority = 2 if is_bite else 1
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * half_size * 2.0
		plane.material = material
		_ripples[name] = plane
	var view := MeshInstance3D.new()
	view.mesh = _ripples[name]
	view.position.y = 0.02
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view
