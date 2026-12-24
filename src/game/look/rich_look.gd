class_name RichLook
extends Node3D
## Grafik denemesi: aynı bölge ve modeller, zengin ışık, sis, malzeme ve bitki örtüsüyle (B20). Yalnızca LookLab kurar;
## oyunun görünümü değişmez, kurallara dokunmaz. Karar verilirse parçaları RegionView ve DaySky'a taşınır.

const SURFACE := preload("res://src/game/look/surface.gdshader")
const GROUND := preload("res://src/game/look/ground.gdshader")
const GRASS := preload("res://src/game/look/grass.gdshader")
const SKY := preload("res://src/game/look/sky.gdshader")
const VEIL := preload("res://src/game/look/veil.gdshader")
const MOSS_DIRT := preload("res://assets/textures/tex_ground_moss_dirt_albedo.png")
const TORCH := preload("res://assets/models/prop_torch.glb")

## Malzeme adındaki söz -> [roughness, metallic, damar, kabartma, yosun]. İlk uyan geçer.
const KINDS: Dictionary[String, Array] = {
	"wood": [0.86, 0.0, 1.0, 1.0, 0.25], "bark": [0.95, 0.0, 1.0, 1.4, 0.5], "handle": [0.8, 0.0, 1.0, 0.6, 0.0],
	"roof": [0.8, 0.0, 0.6, 1.0, 0.75], "needles": [0.9, 0.0, 0.0, 0.6, 0.0], "stone": [0.88, 0.0, 0.0, 1.5, 0.7],
	"iron": [0.5, 0.7, 0.0, 0.5, 0.0], "steel": [0.35, 0.7, 0.0, 0.3, 0.0], "cloth": [0.95, 0.0, 0.5, 0.5, 0.0],
	"": [0.9, 0.0, 0.0, 0.7, 0.0],
}
## Karanlığa göre sıra: gündüz, akşam, gece. Güneşin geldiği yön, rengi ve gücü.
const SUN_FROM: Array[Vector3] = [Vector3(-0.55, 0.62, -0.5), Vector3(-0.62, 0.3, -0.72), Vector3(-0.5, 0.6, -0.62)]
const SUN_COLOR: Array[Color] = [Color(1.0, 0.93, 0.8), Color(1.0, 0.62, 0.36), Color(0.66, 0.76, 0.95)]
const SUN_ENERGY: Array[float] = [3.0, 3.2, 0.9]
const SKY_TOP: Array[Color] = [Color(0.36, 0.43, 0.5), Color(0.13, 0.18, 0.27), Color(0.035, 0.045, 0.065)]
const SKY_RIM: Array[Color] = [Color(0.6, 0.62, 0.6), Color(0.36, 0.33, 0.35), Color(0.1, 0.12, 0.15)]
const CLOUD: Array[Color] = [Color(0.5, 0.52, 0.54), Color(0.36, 0.29, 0.31), Color(0.06, 0.075, 0.105)]
const SKY_GLOW: Array[Color] = [Color(0.7, 0.66, 0.55), Color(1.0, 0.5, 0.22), Color(0.3, 0.38, 0.5)]
const AMBIENT: Array[Color] = [Color(0.52, 0.58, 0.64), Color(0.38, 0.47, 0.64), Color(0.36, 0.42, 0.5)]
const AMBIENT_ENERGY: Array[float] = [0.85, 1.25, 1.2]
const MIST: Array[Color] = [Color(0.62, 0.66, 0.68), Color(0.5, 0.54, 0.62), Color(0.45, 0.5, 0.56)]
const EXPOSURE: Array[float] = [1.0, 1.1, 1.35]

const PAINT_SIZE := 256
const TOWN := Vector3(-52, 0, 52)
const TOWN_REACH := 12.0
const ROAD: Array[Vector2] = [Vector2(-52, 52), Vector2(-34, 51), Vector2(-18, 38), Vector2(-4, 14), Vector2(12, -14), Vector2(48, -48)]
const CROWD_CHUNK := 28.0
const GRASS_CHUNK := 16.0
const GRASS_FAR := 58.0
## Metrekareye düşen ot kümesi.
const GRASS_DENSITY := 14.0
## Alandan çıkılamayan yamaçta duran ağaçlar: vadi boşluğa değil ormana bakar.
const BACKDROP_TREES := 620

var environment := Environment.new()

var _region := RegionView.new()
var _paint: ImageTexture
## Savaşçıların rengini hafifçe kıran açık tonlu eşi.
var _paint_soft: ImageTexture
var _sky := ShaderMaterial.new()
var _materials: Dictionary[Array, ShaderMaterial] = {}
## Titreyen ışık -> asıl gücü.
var _fires: Dictionary[OmniLight3D, float] = {}
var _layout: RegionLayout
var _time := 0.0
var _rest: Dictionary[StringName, Variant] = {}


func build(layout: RegionLayout) -> void:
	_layout = layout
	_paint = _make_paint()
	_set_up_air()
	add_child(_region)
	_region.build(layout)
	for part: MeshInstance3D in _region.find_children("*", "MeshInstance3D", true, false):
		_dress(part)
	for crowd: MultiMeshInstance3D in _region.find_children("*", "MultiMeshInstance3D", true, false):
		crowd.multimesh.mesh = _dressed(crowd.multimesh.mesh, "")
	for lamp: OmniLight3D in _region.find_children("*", "OmniLight3D", true, false):
		_tune(lamp)
	_light_forge()
	_hang_torches()
	_plant_backdrop()
	_scatter_pebbles()
	_grow_grass()


func apply_settings() -> void:
	environment.adjustment_brightness = Settings.current.brightness


func light(sun: DirectionalLight3D, dark: float) -> void:
	_soften(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if _rest.is_empty():
		for field: StringName in [&"transform", &"light_angular_distance", &"directional_shadow_max_distance", &"light_volumetric_fog_energy", &"shadow_blur"]:
			_rest[field] = sun.get(field)
	var from := _at(SUN_FROM, dark) as Vector3
	sun.transform = Transform3D(Basis.looking_at(-from.normalized()), sun.position)
	sun.light_color = _at(SUN_COLOR, dark)
	sun.light_energy = _at(SUN_ENERGY, dark)
	sun.light_angular_distance = 0.35
	sun.shadow_blur = 1.0
	sun.directional_shadow_max_distance = 70.0
	sun.light_volumetric_fog_energy = lerpf(0.9, 1.3, 1.0 - absf(dark * 2.0 - 1.0))
	for pair: Array in [[&"top", SKY_TOP], [&"rim", SKY_RIM], [&"cloud", CLOUD], [&"glow", SKY_GLOW]]:
		_sky.set_shader_parameter(pair[0], _at(pair[1], dark))
	environment.ambient_light_color = _at(AMBIENT, dark)
	environment.ambient_light_energy = _at(AMBIENT_ENERGY, dark)
	environment.tonemap_exposure = _at(EXPOSURE, dark)
	environment.fog_light_color = (_at(SKY_RIM, dark) as Color).lerp(_at(SKY_TOP, dark), 0.35)
	environment.volumetric_fog_albedo = _at(MIST, dark)


## Güneşi oyunun bugünkü ayarına döndürür.
func dull(sun: DirectionalLight3D) -> void:
	_soften(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	for field in _rest:
		sun.set(field, _rest[field])


## Az örnekli yumuşak gölgenin kenarı noktalı görünür.
static func _soften(quality: RenderingServer.ShadowQuality) -> void:
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(quality)


## Savaşçılar iki görünümde ortaktır: malzemelerine yalnızca zengin görünümde fırça izi ve kenar ışığı eklenir.
func touch_up(fighter: Node3D, is_rich: bool) -> void:
	for part: MeshInstance3D in fighter.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i) as StandardMaterial3D
			if material == null or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			material.detail_enabled = is_rich
			material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			material.detail_albedo = _paint_soft
			material.uv1_triplanar = is_rich
			material.uv1_scale = Vector3.ONE * 1.3
			material.rim_enabled = is_rich
			material.rim = 0.2
			material.rim_tint = 0.6


func _process(delta: float) -> void:
	_time += delta
	for lamp in _fires:
		var seed := lamp.position.x * 3.7
		lamp.light_energy = _fires[lamp] * (1.0 + 0.1 * sin(_time * 9.0 + seed) + 0.07 * sin(_time * 21.0 + seed * 2.0))


## Üç saat arasında ara değer.
static func _at(values: Array, dark: float) -> Variant:
	return lerp(values[0], values[1], dark * 2.0) if dark < 0.5 else lerp(values[1], values[2], dark * 2.0 - 1.0)


## Bütün yüzeylerin ortak fırça dokusu: r iri boya lekesi, g yumuşak bulut, b ince iz.
func _make_paint() -> ImageTexture:
	var layers: Array[Image] = []
	for entry: Array in [[FastNoiseLite.TYPE_CELLULAR, 0.011, 2], [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0035, 4], [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.015, 3]]:
		var noise := FastNoiseLite.new()
		noise.seed = 77 + layers.size()
		noise.noise_type = entry[0]
		noise.frequency = entry[1]
		noise.fractal_octaves = entry[2]
		noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 36.0
		# Büyük üretilip kayan noktayla küçültülür: 8 bitin basamakları kabartmada çizgi çizerdi.
		var layer := noise.get_seamless_image(PAINT_SIZE * 4, PAINT_SIZE * 4)
		layer.convert(Image.FORMAT_RF)
		layer.shrink_x2()
		layer.shrink_x2()
		layers.append(layer)
	var image := Image.create_empty(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGBH)
	var soft := Image.create_empty(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGB8)
	for y in PAINT_SIZE:
		for x in PAINT_SIZE:
			var one := Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r, layers[2].get_pixel(x, y).r)
			image.set_pixel(x, y, one)
			var shade := 0.6 + (one.r + one.g * 2.0 + one.b) * 0.1
			soft.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	soft.generate_mipmaps()
	_paint_soft = ImageTexture.create_from_image(soft)
	return ImageTexture.create_from_image(image)


func _set_up_air() -> void:
	_sky.shader = SKY
	_sky.set_shader_parameter("paint", _paint)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.4
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.14
	environment.adjustment_saturation = 1.02
	environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 2.6
	environment.ssao_light_affect = 0.15
	environment.ssil_enabled = true
	environment.ssil_intensity = 0.8
	environment.ssr_enabled = true
	environment.ssr_max_steps = 48
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Uzak sis bugünkü görüş uzaklığını korur; sis rakibi saklamaz (B20 Okunabilirlik).
	environment.fog_enabled = true
	environment.fog_density = 0.0075
	environment.fog_sun_scatter = 0.25
	environment.fog_sky_affect = 0.15
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.004
	environment.volumetric_fog_anisotropy = 0.55
	environment.volumetric_fog_length = 80.0
	environment.volumetric_fog_ambient_inject = 0.35
	# Yere yakın, seyrek ve dalgalı pus.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	var cloud := NoiseTexture3D.new()
	cloud.width = 64
	cloud.height = 32
	cloud.depth = 64
	cloud.seamless = true
	cloud.noise = noise
	var haze := FogMaterial.new()
	haze.density = 0.009
	haze.height_falloff = 0.9
	haze.edge_fade = 0.2
	haze.density_texture = cloud
	var low := FogVolume.new()
	low.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	low.size = Vector3(200, 9, 200)
	low.position.y = 3.0
	low.material = haze
	add_child(low)


func _dress(part: MeshInstance3D) -> void:
	var paint := part.material_override as ShaderMaterial
	if paint:
		if paint.shader.code == RegionView.GROUND_SHADER:
			part.material_override = _ground_material()
		return
	var source := part.owner.scene_file_path if part.owner else ""
	var plain := part.mesh
	var overrides: Array[Material] = []
	for i in plain.get_surface_count():
		overrides.append(part.get_active_material(i))
	if part.material_override:
		return
	part.mesh = ModelIslands.marked(plain)
	var bounds := part.global_transform * part.get_aabb()
	part.set_instance_shader_parameter(&"ground_y", bounds.position.y + (RegionView.SUNK if not source.contains("house") else 0.0))
	for i in overrides.size():
		part.set_surface_override_material(i, _surface_for(overrides[i], source))


func _dressed(mesh: Mesh, source: String) -> Mesh:
	var made := ModelIslands.marked(mesh)
	for i in made.get_surface_count():
		made.surface_set_material(i, _surface_for(mesh.surface_get_material(i), source))
	return made


## Işıyan ve ışıksız malzeme kendisi kalır.
func _surface_for(material: Material, source: String) -> Material:
	var old := material as StandardMaterial3D
	if old == null:
		return material
	if old.resource_name == "mat_veil":
		var veil := ShaderMaterial.new()
		veil.shader = VEIL
		veil.set_shader_parameter("tone", old.albedo_color)
		veil.set_shader_parameter("paint", _paint)
		return veil
	if old.emission_enabled or old.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return ModelPaint.painted(old, old.albedo_color, 3.2) if old.emission_enabled else old
	# Çitin kazıkları birbirine kaynaşıktır; damar yine de dikey iner.
	var is_fence := source.contains("palisade")
	var key := [old.resource_name, old.albedo_color, is_fence]
	if _materials.has(key):
		return _materials[key]
	var kind: Array = KINDS[""]
	for word in KINDS:
		if old.resource_name.contains(word):
			kind = KINDS[word]
			break
	var made := ShaderMaterial.new()
	_materials[key] = made
	made.shader = SURFACE
	made.set_shader_parameter("tone", old.albedo_color)
	made.set_shader_parameter("paint", _paint)
	var names: Array[String] = ["rough", "metal", "streak", "relief", "moss"]
	for i in names.size():
		made.set_shader_parameter(names[i], kind[i])
	if is_fence:
		made.set_shader_parameter("axis", 0.5)
	if old.resource_name == "mat_needles":
		made.set_shader_parameter("leaf", 0.6)
	if old.resource_name in ["mat_needles", "mat_bark"]:
		made.set_shader_parameter("sway", 0.09)
	return made


func _ground_material() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = GROUND
	made.set_shader_parameter("map", MOSS_DIRT)
	made.set_shader_parameter("map_tone", RegionView.GROUNDS["forest"][1])
	made.set_shader_parameter("paint", _paint)
	made.set_shader_parameter("town", Vector3(TOWN.x, TOWN.z, TOWN_REACH))
	made.set_shader_parameter("road", PackedVector2Array(ROAD))
	return made


## Işıkların yarıçapı aynıdır; gölge, sıcaklık ve titreme eklenir.
func _tune(lamp: OmniLight3D) -> void:
	var is_fire := lamp.light_color.r > 0.9 and lamp.light_color.b < 0.5
	lamp.light_energy *= 1.9 if is_fire else 1.4
	lamp.light_size = 0.12
	lamp.light_volumetric_fog_energy = 0.6
	lamp.shadow_enabled = true
	lamp.distance_fade_shadow = 32.0
	lamp.distance_fade_length = 12.0
	if is_fire:
		lamp.light_color = Color(1.0, 0.64, 0.34)
		_fires[lamp] = lamp.light_energy


func _light_forge() -> void:
	for station in _layout.stations:
		if station.room >= 0:
			continue
		if station.kind == "forge":
			_add_embers(station.position + Vector3(0, 1.0, 0), 46, 0.35)
			_add_smoke(station.position + Vector3(0, 2.0, 0), Color(0.12, 0.12, 0.13, 0.2))
		elif station.kind == "cauldron":
			_add_smoke(station.position + Vector3(0, 1.2, 0), Color(0.3, 0.38, 0.27, 0.14))


## Çitin iç yüzündeki meşaleler; her ikinci parçada bir.
func _hang_torches() -> void:
	for i: int in [1, 4, 6, 9, 11, 12]:
		var angle := deg_to_rad(20.0 + i * 24.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		var at := TOWN + out * 14.72
		at.y = _layout.arena.base_height(at.x, at.z) + 1.75
		var torch: Node3D = TORCH.instantiate()
		torch.position = at
		torch.rotation.y = atan2(out.x, out.z)
		add_child(torch)
		ModelPaint.light_up(torch, "mat_glow", 1.6)
		for part: MeshInstance3D in torch.find_children("*", "MeshInstance3D", true, false):
			_dress(part)
		var lamp := OmniLight3D.new()
		lamp.position = at - out * 0.55 + Vector3.UP * 0.6
		lamp.light_color = Color(1.0, 0.6, 0.3)
		lamp.light_energy = 1.6
		lamp.omni_range = 9.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		add_child(lamp)
		_tune(lamp)
		_add_embers(at - out * 0.25 + Vector3.UP * 0.55, 10, 0.08)


func _add_embers(at: Vector3, amount: int, reach: float) -> void:
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * 0.022
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(5.0, 1.7, 0.4)
	speck.material = paint
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	flow.emission_sphere_radius = reach
	flow.direction = Vector3.UP
	flow.spread = 22.0
	flow.initial_velocity_min = 0.4
	flow.initial_velocity_max = 1.3
	flow.gravity = Vector3(0.15, 0.25, 0.05)
	flow.turbulence_enabled = true
	flow.turbulence_noise_strength = 0.6
	flow.scale_curve = _curve(1.0, 0.0)
	_add_particles(at, speck, flow, amount, 2.6)


func _add_smoke(at: Vector3, color: Color) -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 1.3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_texture = Blaze.PUFF
	paint.albedo_color = color
	paint.vertex_color_use_as_albedo = true
	paint.proximity_fade_enabled = true
	puff.material = paint
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3(0.25, 1, 0.1)
	flow.spread = 8.0
	flow.initial_velocity_min = 0.5
	flow.initial_velocity_max = 0.8
	flow.gravity = Vector3(0.08, 0.02, 0.03)
	flow.angle_max = 360.0
	flow.scale_curve = _curve(0.35, 1.8)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	flow.color_ramp = ramp
	_add_particles(at, puff, flow, 14, 5.0)


func _add_particles(at: Vector3, mesh: Mesh, flow: ParticleProcessMaterial, amount: int, life: float) -> void:
	var what := GPUParticles3D.new()
	what.draw_pass_1 = mesh
	what.process_material = flow
	what.amount = amount
	what.lifetime = life
	what.preprocess = life
	what.position = at
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	what.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	add_child(what)


static func _curve(from: float, to: float) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 2.0
	curve.add_point(Vector2(0, from))
	curve.add_point(Vector2(1, to))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


func _plant_backdrop() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var half := _layout.arena.half_extent
	var places: Array[Transform3D] = []
	while places.size() < BACKDROP_TREES:
		var x := dice.randf_range(-half - 22.0, half + 22.0)
		var z := dice.randf_range(-half - 22.0, half + 22.0)
		var outside := maxf(absf(x), absf(z)) - half
		if outside < 2.0:
			continue
		var tall := dice.randf_range(0.95, 1.7)
		var at := Vector3(x, _layout.arena.terrain.height(x, z) + outside * 1.1 - 0.3 + RegionView.TREE_HEIGHT * 0.5 * tall, z)
		places.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * tall), at))
	_add_crowd(_dressed(RegionView._crowd_mesh("tree", "forest"), ""), places, 0.0)


func _scatter_pebbles() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 21
	var half := _layout.arena.half_extent
	var places: Array[Transform3D] = []
	for i in 2600:
		var at := Vector3(dice.randf_range(-half, half), 0, dice.randf_range(-half, half))
		at.y = _layout.arena.base_height(at.x, at.z)
		var size := 0.05 + 0.17 * dice.randf() ** 3.0
		places.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, size * 0.6, size * 0.8)), at))
	_add_crowd(_dressed(RegionView._crowd_mesh("rock", "forest"), ""), places, 34.0)


## Parça parça kurulur ki kameranın arkasında kalan ve far metreden uzağı çizilmesin; bunlar gölge düşürmez.
func _add_crowd(mesh: Mesh, places: Array[Transform3D], far: float) -> void:
	var cells: Dictionary[Vector2i, Array] = {}
	for place in places:
		cells.get_or_add(Vector2i(floori(place.origin.x / CROWD_CHUNK), floori(place.origin.z / CROWD_CHUNK)), []).append(place)
	for cell in cells:
		var center := Vector3(cell.x + 0.5, 0, cell.y + 0.5) * CROWD_CHUNK
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = cells[cell].size()
		for i in many.instance_count:
			many.set_instance_transform(i, (cells[cell][i] as Transform3D).translated(-center))
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.position = center
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = far
		add_child(view)


## Yolda ve yapının içinde ot bitmez.
func _grow_grass() -> void:
	var tuft := _tuft()
	var paint := ShaderMaterial.new()
	paint.shader = GRASS
	paint.set_shader_parameter("paint", _paint)
	tuft.surface_set_material(0, paint)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var patch := FastNoiseLite.new()
	patch.seed = 3
	patch.frequency = 0.06
	var arena := _layout.arena
	var half := arena.half_extent + 8.0
	var across := ceili(half * 2.0 / GRASS_CHUNK)
	for ix in across:
		for iz in across:
			var corner := Vector3(ix * GRASS_CHUNK - half, 0, iz * GRASS_CHUNK - half)
			var rows := PackedFloat32Array()
			for i in int(GRASS_CHUNK * GRASS_CHUNK * GRASS_DENSITY):
				var x := corner.x + dice.randf() * GRASS_CHUNK
				var z := corner.z + dice.randf() * GRASS_CHUNK
				var worn := _trodden(Vector2(x, z))
				var lush := patch.get_noise_2d(x, z)
				if worn > -1.0 + dice.randf() * 1.6 + lush * 2.0 or lush < dice.randf() * 0.7 - 0.45:
					continue
				var y := arena.terrain.height(x, z) + maxf(0.0, maxf(absf(x), absf(z)) - arena.half_extent) * 1.1
				var size := dice.randf_range(0.6, 1.15) * (1.0 + lush * 0.6)
				var turn := dice.randf() * TAU
				var c := cos(turn) * size
				var s := sin(turn) * size
				rows.append_array([c, 0.0, s, x - corner.x, 0.0, size, 0.0, y, -s, 0.0, c, z - corner.z, dice.randf(), 0.0, 0.0, 0.0])
			if rows.is_empty():
				continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.mesh = tuft
			many.instance_count = rows.size() / 16
			many.buffer = rows
			var view := MultiMeshInstance3D.new()
			view.multimesh = many
			view.position = corner
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			view.visibility_range_end = GRASS_FAR
			view.visibility_range_end_margin = 8.0
			view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(view)


## Zemin çiziminin (ground.gdshader) çamur sayısı: artı, basılmış yer.
static func _trodden(at: Vector2) -> float:
	var worn := TOWN_REACH - at.distance_to(Vector2(TOWN.x, TOWN.z))
	for i in ROAD.size() - 1:
		worn = maxf(worn, 2.3 - at.distance_to(Geometry2D.get_closest_point_to_segment(at, ROAD[i], ROAD[i + 1])))
	return worn


## Dokuz eğik yapraklı ot kümesi; en uzunu 0,34 m.
static func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var turn := i * 2.4
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := out.cross(Vector3.UP) * (0.009 + 0.003 * (i % 3))
		var root := out * (0.02 + 0.02 * (i % 4))
		var tall := 0.16 + 0.06 * (i % 4)
		var middle := root + out * 0.05 + Vector3.UP * tall * 0.6
		var tip := root + out * (0.13 + 0.03 * (i % 3)) + Vector3.UP * tall
		for corner: Array in [[root - side, 0.0], [root + side, 0.0], [middle + side * 0.8, 0.6], [root - side, 0.0], [middle + side * 0.8, 0.6],
				[middle - side * 0.8, 0.6], [middle - side * 0.8, 0.6], [middle + side * 0.8, 0.6], [tip, 1.0]]:
			tool.set_normal((out + Vector3.UP * 0.5).normalized())
			tool.set_uv(Vector2(0, corner[1]))
			tool.add_vertex(corner[0])
	return tool.commit()
