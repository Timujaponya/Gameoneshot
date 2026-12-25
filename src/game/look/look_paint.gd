class_name LookPaint
extends RefCounted
## Modellerin yüzeyi (B20 Malzeme). Dünyaya konan her şey bir kez dress'ten geçer; zengin görünüm açıkken fırça izli
## malzemesini giyer, kapanınca kendi malzemesine döner. Kendi malzemesi elle verilmiş parçaya (alev, yanık) dokunmaz.

const SURFACE := preload("res://src/game/look/surface.gdshader")
const SURFACE_SWAY := preload("res://src/game/look/surface_sway.gdshader")
const SURFACE_MAPPED := preload("res://src/game/look/surface_mapped.gdshader")
const GROUND := preload("res://src/game/look/ground.gdshader")
const GROUND_MAPPED := preload("res://src/game/look/ground_mapped.gdshader")
const VEIL := preload("res://src/game/look/veil.gdshader")
const WATER := preload("res://src/game/look/water.gdshader")
## Akarsuyun hızı, m/sn; gölet durgundur.
const WATERS: Dictionary[String, float] = {"mat_water": 0.0, "mat_stream": 0.8}
const PAINT := preload("res://assets/textures/img_look_paint.res")
const PAINT_SOFT := preload("res://assets/textures/img_look_paint_soft.res")
const GROUP := &"look_part"
## Parçanın kendi hâli: [mesh, yüzey malzemeleri] ya da [malzeme].
const PLAIN := &"look_plain"

## Malzeme türünün gölgelendiriciye geçen sayıları (data/look/surfaces.json).
const TRAITS: Array[String] = ["rough", "metal", "streak", "relief", "moss"]
## Rüzgârda sallanan malzemeler.
const SWAYING: Array[String] = ["mat_needles", "mat_bark"]
## Işıyan malzeme, yeni ışık dengesinde aynı parlaklıkta görünsün diye.
const GLOW := 2.0

static var is_rich := false

static var _materials: Dictionary[Array, Material] = {}
## Kalabalıkların ortak ağları (RegionView.crowd_mesh) ve giyinmiş eşleri.
static var _dressed: Dictionary[Mesh, Mesh] = {}
static var _paint: ImageTexture
static var _paint_soft: ImageTexture


static func paint() -> ImageTexture:
	if _paint == null:
		_paint = ImageTexture.create_from_image(PAINT)
	return _paint


## is_rooted: yere oturan, bir daha kımıldamayan şey; dibi kirlenir. Ağaçta olmalıdır.
static func dress(root: Node, is_rooted: bool = false) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.material_override or part.is_in_group(GROUP):
			continue
		if is_rooted:
			var gap := 0.0 if _source_of(part).contains("house") else RegionView.SUNK
			part.set_instance_shader_parameter(&"ground_y", (part.global_transform * part.get_aabb()).position.y + gap)
		_enlist(part)
	for crowd: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		if not crowd.is_in_group(GROUP):
			_enlist(crowd)


## Arazinin zemini; malzemesi modelden değil biyom paylarından gelir.
static func dress_ground(part: MeshInstance3D) -> void:
	part.set_meta(&"look_ground", true)
	_enlist(part)


static func set_rich(tree: SceneTree, is_wanted: bool) -> void:
	if is_rich == is_wanted:
		return
	is_rich = is_wanted
	for part: GeometryInstance3D in tree.get_nodes_in_group(GROUP):
		if is_rich:
			_put_on(part)
		else:
			_take_off(part)


static func _enlist(part: GeometryInstance3D) -> void:
	part.add_to_group(GROUP)
	if is_rich:
		_put_on(part)


static func _put_on(part: GeometryInstance3D) -> void:
	if part.has_meta(PLAIN):
		return
	if part.has_meta(&"look_ground"):
		part.set_meta(PLAIN, [part.material_override])
		part.material_override = ground()
	elif part is MultiMeshInstance3D:
		var many := (part as MultiMeshInstance3D).multimesh
		part.set_meta(PLAIN, [many.mesh])
		many.mesh = dressed(many.mesh)
	else:
		var one := part as MeshInstance3D
		var source := _source_of(one)
		var own: Array[Material] = []
		var made: Array[Material] = []
		for i in one.mesh.get_surface_count():
			own.append(one.get_surface_override_material(i))
			made.append(surface(one.get_active_material(i), source))
		part.set_meta(PLAIN, [one.mesh, own])
		one.mesh = ModelIslands.marked(one.mesh)
		for i in made.size():
			one.set_surface_override_material(i, made[i])


static func _take_off(part: GeometryInstance3D) -> void:
	if not part.has_meta(PLAIN):
		return
	var own: Array = part.get_meta(PLAIN)
	part.remove_meta(PLAIN)
	if part.has_meta(&"look_ground"):
		part.material_override = own[0]
	elif part is MultiMeshInstance3D:
		(part as MultiMeshInstance3D).multimesh.mesh = own[0]
	else:
		var one := part as MeshInstance3D
		one.mesh = own[0]
		for i in (own[1] as Array).size():
			one.set_surface_override_material(i, own[1][i])


static func dressed(mesh: Mesh) -> Mesh:
	if _dressed.has(mesh):
		return _dressed[mesh]
	var made: ArrayMesh = ModelIslands.marked(mesh).duplicate()
	for i in made.get_surface_count():
		made.surface_set_material(i, surface(mesh.surface_get_material(i), ""))
	_dressed[mesh] = made
	return made


## Düz malzemenin fırça izli eşi. Işıksız, saydam ya da dokulu malzeme kendisi kalır.
static func surface(material: Material, source: String) -> Material:
	var old := material as StandardMaterial3D
	if old == null:
		return material
	if old.resource_name == "mat_veil":
		return _veil(old.albedo_color)
	if WATERS.has(old.resource_name):
		return _water(WATERS[old.resource_name])
	if old.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or old.albedo_texture:
		return old
	if old.emission_enabled:
		return ModelPaint.painted(old, old.albedo_color, old.emission_energy_multiplier * GLOW)
	# Çitin kazıkları birbirine kaynaşıktır; damar yine de dikey iner.
	var is_fence := source.contains("palisade")
	var key := [old.resource_name, old.albedo_color, is_fence]
	if _materials.has(key):
		return _materials[key]
	var kind := kind_of(old.resource_name)
	var made := ShaderMaterial.new()
	_materials[key] = made
	made.resource_name = old.resource_name
	made.shader = SURFACE_SWAY if old.resource_name in SWAYING else SURFACE
	if kind.has("maps") and made.shader == SURFACE:
		lay_maps(made, kind)
	made.set_shader_parameter("tone", old.albedo_color)
	made.set_shader_parameter("paint", paint())
	for name in TRAITS:
		made.set_shader_parameter(name, kind[name])
	made.set_shader_parameter("patchy", 0.15 if old.resource_name.contains("adobe") else 1.0)
	made.set_shader_parameter("cling", 0.0 if old.resource_name.contains("log") else 1.0)
	if is_fence:
		made.set_shader_parameter("axis", 0.5)
	if old.resource_name == "mat_needles":
		made.set_shader_parameter("leaf", 0.6)
	return made


## Malzeme adının türü: adında geçen ilk söz.
static func kind_of(name: String) -> Dictionary:
	var kinds := LookBook.section("surfaces", "kinds")
	for word: String in kinds:
		if name.contains(word):
			return kinds[word]
	return kinds[""]


## Türün hazır dokusu: deseni ve kabartısı dokudan, rengi own_color kadar dokudan, gerisi malzemeden gelir.
static func lay_maps(made: ShaderMaterial, kind: Dictionary) -> void:
	var albedo := LookBook.texture(kind["maps"], "albedo")
	if albedo == null:
		push_error("Yüzey dokusu yok: %s_albedo" % kind["maps"])
		return
	made.shader = SURFACE_MAPPED
	made.set_shader_parameter("map_albedo", albedo)
	made.set_shader_parameter("map_mean", LookBook.mean(albedo))
	made.set_shader_parameter("map_size", kind.get("size", 2.0))
	made.set_shader_parameter("own_color", kind.get("own_color", 0.0))
	made.set_shader_parameter("map_normal", LookBook.texture(kind["maps"], "normal"))
	var rough := LookBook.texture(kind["maps"], "rough")
	made.set_shader_parameter("map_rough", rough)
	made.set_shader_parameter("has_rough", rough != null)


## Biyomların zemin dokuları ve ortalama renkleri, RegionView.BIOMES sırasıyla.
static func ground_maps() -> Array[Texture2D]:
	var maps: Array[Texture2D] = []
	for one: Dictionary in LookBook.section("surfaces", "grounds").values():
		maps.append(LookBook.texture(one["map"], "albedo"))
	return maps


static func ground_tones() -> PackedColorArray:
	var tones: PackedColorArray = []
	var maps := ground_maps()
	for one: Dictionary in LookBook.section("surfaces", "grounds").values():
		var tone: Array = one.get("tone", [])
		tones.append(LookBook.mean(maps[tones.size()]) if tone.is_empty() else Color(tone[0], tone[1], tone[2]))
	return tones


static func ground() -> ShaderMaterial:
	var key := ["ground"]
	if not _materials.has(key):
		var made := ShaderMaterial.new()
		made.shader = GROUND
		made.set_shader_parameter("maps", ground_maps())
		made.set_shader_parameter("tones", ground_tones())
		var bumps: Array[Texture2D] = []
		for one: Dictionary in LookBook.section("surfaces", "grounds").values():
			bumps.append(LookBook.texture(one["map"], "normal"))
		if bumps.any(func(one: Texture2D) -> bool: return one != null):
			made.shader = GROUND_MAPPED
			var flat := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
			flat.fill(Color(0.5, 0.5, 1.0))
			for i in bumps.size():
				if bumps[i] == null:
					bumps[i] = ImageTexture.create_from_image(flat)
			made.set_shader_parameter("bumps", bumps)
		made.set_shader_parameter("paint", paint())
		_materials[key] = made
	return _materials[key]


static func _water(flow: float) -> ShaderMaterial:
	var key := ["water", flow]
	if not _materials.has(key):
		var made := ShaderMaterial.new()
		made.shader = WATER
		made.set_shader_parameter("flow", flow)
		made.set_shader_parameter("paint", paint())
		_materials[key] = made
	return _materials[key]


static func _veil(tone: Color) -> ShaderMaterial:
	var key := ["veil", tone]
	if not _materials.has(key):
		var made := ShaderMaterial.new()
		made.shader = VEIL
		made.set_shader_parameter("tone", Color(tone, 1.0))
		made.set_shader_parameter("paint", paint())
		_materials[key] = made
	return _materials[key]


## Savaşçının malzemesi vuruş ve yarayla renk değiştirir, bu yüzden yerinde kalır; üstüne fırça izi ve kenar ışığı eklenir.
static func touch_up(fighter: Node3D) -> void:
	if _paint_soft == null:
		if not is_rich:
			return
		_paint_soft = ImageTexture.create_from_image(PAINT_SOFT)
	for part: MeshInstance3D in fighter.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i) as StandardMaterial3D
			if material == null or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			# Dokulu modelin kendi açılımı vardır; fırça izi yalnızca düz renkliye eklenir.
			if material.albedo_texture == null:
				material.detail_enabled = is_rich
				material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				material.detail_albedo = _paint_soft
				material.uv1_triplanar = is_rich
				material.uv1_scale = Vector3.ONE * (1.3 if is_rich else 1.0)
			material.rim_enabled = is_rich
			material.rim = 0.2
			material.rim_tint = 0.6


static func _source_of(part: Node) -> String:
	return part.owner.scene_file_path if part.owner else ""
