class_name RegionView
extends Node3D
## Bölgenin görünümü: arazi, ağaç, kaya, yapı, ruh taşı. Yer ve ölçü kurallardan gelir.

const STEP := 2.0
## Sınırın dışında görünen yamacın eni.
const RIM := 24.0
const ROCK := preload("res://assets/models/prop_rock.glb")
## Biyomun ağacı; hepsinin boyu ve pivotu aynıdır.
const TREES: Dictionary[String, PackedScene] = {
	"forest": preload("res://assets/models/prop_tree_dead.glb"),
	"swamp": preload("res://assets/models/prop_tree_swamp.glb"),
	"steppe": preload("res://assets/models/prop_tree_steppe.glb"),
	"mountain": preload("res://assets/models/prop_tree_snow.glb"),
	"volcanic": preload("res://assets/models/prop_tree_burnt.glb"),
}
const TREE_HEIGHT := 6.5
const PERSON := preload("res://assets/models/chr_wanderer.glb")
## Biyomun zemin dokusu ve dokunun ortalama rengi. İlki varsayılandır, ötekiler köşe payıyla karışır.
const GROUNDS: Dictionary[String, Array] = {
	"forest": [preload("res://assets/textures/tex_ground_moss_dirt_albedo.png"), Color(0.267, 0.224, 0.188)],
	"swamp": [preload("res://assets/textures/tex_ground_swamp_albedo.png"), Color(0.222, 0.239, 0.173)],
	"steppe": [preload("res://assets/textures/tex_ground_steppe_albedo.png"), Color(0.335, 0.281, 0.205)],
	"mountain": [preload("res://assets/textures/tex_ground_snow_albedo.png"), Color(0.374, 0.403, 0.422)],
	"volcanic": [preload("res://assets/textures/tex_ground_volcanic_albedo.png"), Color(0.229, 0.206, 0.202)],
}
const GROUND_SHADER := """shader_type spatial;
render_mode specular_disabled;
uniform sampler2D maps[5] : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tones[5] : source_color;
varying vec4 share;
void vertex() { share = CUSTOM0; }
void fragment() {
	float parts[5] = float[](max(0.0, 1.0 - dot(share, vec4(1.0))), share.r, share.g, share.b, share.a);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec3 grain = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		if (parts[i] > 0.004) { grain += parts[i] * textureGrad(maps[i], UV, dx, dy).rgb / tones[i]; }
	}
	vec3 dark = COLOR.rgb;
	ALBEDO = mix(dark / 12.92, pow((dark + 0.055) / 1.055, vec3(2.4)), step(0.04045, dark)) * grain;
	ROUGHNESS = 0.95;
}"""
const BLEND: Array[Vector2] = [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]
const GROUND_SIZE := 4.0
## Pivotu çarpışma kutusunun merkezinde olan modeller ve hangi kutu ölçüsü için yapıldıkları.
const MODELS: Dictionary[String, Array] = {
	"house": [preload("res://assets/models/prop_house_vale.glb"), Vector3(5, 3.4, 4)],
	"wood": [preload("res://assets/models/prop_palisade.glb"), Vector3(0.4, 2.4, 6.0)],
	"pillar": [preload("res://assets/models/prop_ruin_pillar.glb"), Vector3(1.3, 4.5, 1.3)],
	"ruin": [preload("res://assets/models/prop_ruin_wall.glb"), Vector3(0.9, 3.0, 5.2)],
	"slab": [preload("res://assets/models/prop_dungeon_floor.glb"), Vector3(4.0, 0.24, 4.0)],
	"bind": [preload("res://assets/models/prop_soulstone.glb"), Vector3(0.8, 2.6, 0.8)],
	"forge": [preload("res://assets/models/prop_forge.glb"), Vector3(1.5, 1.4, 1.0)],
	"bench": [preload("res://assets/models/prop_bench.glb"), Vector3(1.8, 1.35, 0.9)],
	"cauldron": [preload("res://assets/models/prop_cauldron.glb"), Vector3(1.0, 1.3, 1.0)],
	"merchant": [preload("res://assets/models/prop_stall.glb"), Vector3(2.4, 1.4, 0.9)],
	"terminal": [preload("res://assets/models/prop_terminal.glb"), Vector3(1.0, 2.8, 0.6)],
	"gate": [preload("res://assets/models/prop_essence_gate.glb"), Vector3(1.8, 3.2, 0.5)],
	"door": [preload("res://assets/models/prop_domain_door.glb"), Vector3(1.8, 3.2, 0.5)],
	"rift": [preload("res://assets/models/prop_rift.glb"), Vector3(2.2, 3.6, 0.6)],
	"vault": [preload("res://assets/models/prop_vault.glb"), Vector3(1.6, 1.5, 1.0)],
	"depot": [preload("res://assets/models/prop_depot.glb"), Vector3(1.3, 1.5, 0.9)],
	"board": [preload("res://assets/models/prop_board.glb"), Vector3(2.0, 2.2, 0.4)],
	"guard": [preload("res://assets/models/prop_guard_desk.glb"), Vector3(1.8, 1.2, 0.8)],
	"registry": [preload("res://assets/models/prop_registry_desk.glb"), Vector3(1.6, 1.1, 0.8)],
	"guide": [preload("res://assets/models/prop_guide_post.glb"), Vector3(0.9, 1.5, 0.5)],
	"garden": [preload("res://assets/models/prop_garden_bed.glb"), Vector3(3.4, 0.5, 1.4)],
	"grandmaster": [preload("res://assets/models/prop_grand_anvil.glb"), Vector3(1.6, 1.1, 1.0)],
	"stable": [preload("res://assets/models/prop_stable.glb"), Vector3(4.0, 2.8, 1.6)],
	"border": [preload("res://assets/models/prop_border_post.glb"), Vector3(0.45, 3.0, 0.45)],
	"tower": [preload("res://assets/models/prop_tower.glb"), Vector3(4.5, 9.0, 4.5)],
	"cliff": [preload("res://assets/models/prop_cliff.glb"), Vector3(9.0, 8.4, 9.0)],
	"ice_cliff": [preload("res://assets/models/prop_ice_cliff.glb"), Vector3(9.0, 8.4, 9.0)],
}
const WATCHTOWER := preload("res://assets/models/prop_watchtower.glb")
const CARVED_STONE := preload("res://assets/models/prop_carved_stone.glb")
const DUNGEON_WALL := preload("res://assets/models/prop_dungeon_wall.glb")
const DUNGEON_WALL_SIZE := Vector3(4.0, 4.4, 1.0)
const DUNGEON_FLOOR := preload("res://assets/models/prop_dungeon_floor.glb")
const TORCH := preload("res://assets/models/prop_torch.glb")
## Zindanın meşaleleri: planın ortasına göre duvardaki yeri ve yönü (RegionLayouts._build_warren).
const TORCHES: Array[Array] = [
	[Vector3(-10, 2.4, 5.5), PI], [Vector3(6, 2.4, 5.5), PI], [Vector3(8, 2.4, -15.5), PI], [Vector3(-9, 2.4, -15.5), PI],
	[Vector3(15.5, 2.4, -2), PI * 0.5], [Vector3(-6, 2.4, 15.5), 0.0],
]
const DOMAIN_FLOOR := preload("res://assets/models/prop_domain_floor.glb")
const DOMAIN_CRYSTAL := preload("res://assets/models/prop_domain_crystal.glb")
## Yataktaki bitkinin filiz ve olgun hâli.
const CROPS: Dictionary[String, Array] = {
	"herb": [preload("res://assets/models/prop_herb_sprout.glb"), preload("res://assets/models/prop_herb.glb")],
	"barley": [preload("res://assets/models/prop_barley_sprout.glb"), preload("res://assets/models/prop_barley_ripe.glb")],
}
## İş yeri modelinin önü -Z'dir, kutunun meydana bakan yüzü +Z; kutunun altı da bu kadar gömülüdür.
const WORKPLACES: Array[String] = ["forge", "bench", "cauldron", "merchant", "terminal", "gate", "door", "rift", "vault", "depot", "board", "guard",
	"registry", "guide", "garden", "grandmaster", "stable"]
const SUNK := 0.4
## Işık saçan modeller: [kutu merkezinden yükseklik, renk, güç, erim].
const LIGHTS: Dictionary[String, Array] = {
	"bind": [1.8, Color(0.5, 0.75, 0.95), 1.6, 9.0], "forge": [1.2, Color(1.0, 0.55, 0.25), 2.6, 8.0],
	"cauldron": [0.9, Color(0.5, 0.8, 0.35), 1.3, 5.0], "merchant": [1.0, Color(1.0, 0.7, 0.4), 1.6, 7.0],
	"terminal": [1.0, Color(0.65, 0.5, 0.95), 1.8, 7.0],
	"gate": [0.5, Color(0.6, 0.55, 0.95), 1.8, 7.0], "door": [0.5, Color(0.6, 0.65, 0.95), 1.8, 7.0], "rift": [0.5, Color(0.4, 0.9, 0.65), 1.8, 7.0],
	"vault": [1.0, Color(0.95, 0.75, 0.45), 1.2, 6.0], "depot": [1.0, Color(0.95, 0.75, 0.45), 1.2, 6.0],
	"board": [1.2, Color(1.0, 0.75, 0.45), 1.4, 6.0], "guide": [1.2, Color(1.0, 0.75, 0.45), 1.2, 6.0],
	"guard": [1.4, Color(0.75, 0.8, 1.0), 1.5, 7.0], "registry": [1.2, Color(1.0, 0.75, 0.45), 1.2, 6.0],
	"garden": [1.4, Color(0.8, 0.9, 0.6), 1.2, 6.0], "grandmaster": [0.9, Color(1.0, 0.5, 0.25), 2.4, 8.0],
	"stable": [1.4, Color(1.0, 0.75, 0.45), 1.4, 8.0], "tower": [6.0, Color(1.0, 0.65, 0.35), 3.0, 18.0],
}

const COLORS: Dictionary[String, Color] = {"stone": Color(0.25, 0.26, 0.26), "wood": Color(0.2, 0.15, 0.11)}

## Ağaç ve kayalar bu genişlikte parçalar hâlinde topluca çizilir; uzak parça hiç çizilmez.
const CHUNK := 48.0
const FAR := 130.0
## Biyomun zemin, ağaç gövdesi, taç ve kaya rengi (B20 Palet: soğuk gölge, yosun, kömür, pas; kar yalnız dağda).
const BIOMES: Dictionary[String, Array] = {
	"forest": [Color(0.18, 0.2, 0.15), Color(0.14, 0.11, 0.09), Color(0.1, 0.14, 0.11), Color(1, 1, 1)],
	"swamp": [Color(0.13, 0.16, 0.12), Color(0.12, 0.12, 0.09), Color(0.14, 0.17, 0.09), Color(0.75, 0.85, 0.7)],
	"steppe": [Color(0.31, 0.26, 0.17), Color(0.2, 0.15, 0.1), Color(0.24, 0.2, 0.1), Color(1.2, 1.05, 0.85)],
	"mountain": [Color(0.42, 0.46, 0.5), Color(0.13, 0.12, 0.12), Color(0.42, 0.48, 0.53), Color(1.1, 1.2, 1.35)],
	"volcanic": [Color(0.17, 0.145, 0.14), Color(0.07, 0.06, 0.06), Color(0.16, 0.08, 0.06), Color(0.5, 0.42, 0.42)],
}
const ZONE_COLORS := Hud.RISK_COLORS

## Arazinin kuşbakışı resmi, nokta başına STEP metre; kenarı map_across metredir.
var map_image: Image
var map_across := 0.0
## Zengin görünümün arazi haritaları (LookLand): zemin payları ve ağın yükseklikleri, nokta başına STEP metre.
var share_image: Image
var height_image: Image

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _layout: RegionLayout
var _drawn_works: Dictionary[int, bool] = {}
## Oda sırası -> yatağındaki bitkilerin kökü.
var _beds: Dictionary[int, Node3D] = {}
## [parça karesi, "rock" ya da "tree", biyom] -> dönüşümler.
var _crowds: Dictionary[Array, Array] = {}
## Zeminin hesabı; bitip ağa dökülünce -1.
var _ground_task := -1
var _ground_tool: SurfaceTool
var _is_abandoned := false


## is_waiting false ise zemin arka planda hesaplanır; is_ready() doğru dönene dek görünüm gizlidir.
func build(layout: RegionLayout, is_waiting: bool = true) -> void:
	_layout = layout
	if layout.arena.terrain:
		visible = false
		_ground_task = WorkerThreadPool.add_task(_shape_terrain.bind(layout), true, "zemin")
		if is_waiting:
			_lay_terrain()
	for box in layout.arena.boxes:
		if box.look == "watchtower":
			continue
		if box.look == "tree" or box.look == "rock":
			_add_to_crowd(box)
		else:
			_build_box(box)
	_plant_crowds()
	for room in layout.rooms:
		_build_room(room)
	for lair in layout.lairs:
		_build_lair(lair)
	var water := WaterViews.new()
	water.build(layout.ponds)
	add_child(water)
	show_works()
	for station in layout.stations:
		_add_sign(station)
	for place in layout.places:
		if place.has_secret:
			# Yarı gömülü oyma taş; ipucu olmadan dikkat çekmez.
			_place(CARVED_STONE, place.secret, 0.7)
	for camp in layout.camps:
		if camp.creature.ends_with("ghoul"):
			_build_nest(layout.arena, camp)
		else:
			_add_light(camp.spots[0] + Vector3.UP * 4.0, Color(0.75, 0.25, 0.16), 2.4, 16.0)
	LookPaint.dress(self, true)


## Arka plandaki hesap bittiyse zemini yerine koyar. Kurulum sürüyorsa false.
func is_ready() -> bool:
	if _ground_task >= 0 and WorkerThreadPool.is_task_completed(_ground_task):
		_lay_terrain()
	return _ground_task < 0


func _exit_tree() -> void:
	if _ground_task >= 0:
		_is_abandoned = true
		WorkerThreadPool.wait_for_task_completion(_ground_task)
		_ground_task = -1


## Dünya olayıyla yükselen ortak yapılar; her biri bir kez çizilir.
func show_works() -> void:
	for i in _layout.works.size():
		var work := _layout.works[i]
		if not work.is_raised or _drawn_works.has(i):
			continue
		_drawn_works[i] = true
		var ground := Vector3(work.position.x, _layout.arena.base_height(work.position.x, work.position.z), work.position.z)
		LookPaint.dress(_place(WATCHTOWER, ground, work.yaw), true)
		_add_light(ground + Vector3.UP * (RegionLayout.WORK_SIZE.y - 1.0), Color(1.0, 0.65, 0.35), 3.0, 20.0)


func _build_box(box: CombatArena.Box) -> void:
	var holder := Node3D.new()
	holder.position = box.center
	holder.rotation.y = box.yaw
	add_child(holder)
	if MODELS.has(box.look):
		var model: Node3D = (MODELS[box.look][0] as PackedScene).instantiate()
		model.scale = box.size / (MODELS[box.look][1] as Vector3)
		holder.add_child(model)
		ModelPaint.light_up(model, "mat_glow", 1.6)
		if box.look in WORKPLACES:
			model.rotation.y = PI
			model.position.y = SUNK
		match box.look:
			"merchant", "grandmaster":
				_add_merchant(holder, -box.size.y * 0.5 + SUNK, box.look == "grandmaster")
			"gate", "door", "rift":
				_veil(model)
			"border":
				_add_gems(holder, box.center)
			"garden":
				_add_crops(holder)
			"slab":
				# Döşemenin başlangıç noktası üst yüzündedir.
				model.position.y = box.size.y * 0.5
		if LIGHTS.has(box.look):
			var light: Array = LIGHTS[box.look]
			_add_light(box.center + Vector3.UP * float(light[0]), light[1], light[2], light[3])
	elif box.look == "dungeon":
		_build_dungeon_wall(holder, box.size)
	else:
		_add(holder, _box(box.size), Vector3.ZERO, COLORS.get(box.look, COLORS["stone"]))


## Uzun duvar yan yana parçalardan kurulur; parça uzunluğu en çok yarı yarıya esner.
func _build_dungeon_wall(holder: Node3D, size: Vector3) -> void:
	var is_deep := size.z > size.x
	var long := maxf(size.x, size.z)
	var count := maxi(1, roundi(long / DUNGEON_WALL_SIZE.x))
	for i in count:
		var part: Node3D = DUNGEON_WALL.instantiate()
		part.scale = Vector3(long / count, size.y, minf(size.x, size.z)) / DUNGEON_WALL_SIZE
		var along := long * ((i + 0.5) / count - 0.5)
		part.position = Vector3(0, 0, along) if is_deep else Vector3(along, 0, 0)
		part.rotation.y = PI * 0.5 if is_deep else 0.0
		holder.add_child(part)


## Kapının içindeki perde yarı saydamdır.
static func _veil(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var shared: StandardMaterial3D = part.mesh.surface_get_material(i)
			if shared.resource_name == "mat_veil":
				var veil: StandardMaterial3D = shared.duplicate()
				veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				veil.albedo_color.a = 0.55
				part.set_surface_override_material(i, veil)


## Direğin köşelerindeki taşlar, baktıkları yandaki bölgenin rengindedir.
func _add_gems(holder: Node3D, at: Vector3) -> void:
	for side: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]:
		var gem := _add(holder, _box(Vector3(0.14, 0.5, 0.14)), side * 0.15 + Vector3(0, 0.75, 0), Color.WHITE)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = ZONE_COLORS[RiskZones.slice_at(_layout.slices, at + side * 2.0)]
		gem.material_override = glow


## Yatağın başındaki sahibi ne ekili olduğunu görünce bitkiler ona göre çizilir (B7).
func _add_crops(holder: Node3D) -> void:
	var bed := Node3D.new()
	bed.position.y = 0.68
	holder.add_child(bed)
	_beds[_layout.arena.room_at(holder.position)] = bed


## plots: Garden.view'daki [bitki, kalan saniye ya da -1] satırları.
func show_garden(room: int, plots: Array) -> void:
	if not _beds.has(room):
		return
	for old in _beds[room].get_children():
		old.queue_free()
	for i in plots.size():
		var left := int(plots[i][1])
		if left < 0:
			continue
		var crop := ItemCatalog.shared(Balance).by_id(int(plots[i][0]))
		for k in 9:
			var plant: Node3D = (CROPS[crop.key][1 if left == 0 else 0] as PackedScene).instantiate()
			plant.position = Vector3(-1.52 + (i + 0.18 + 0.32 * (k % 3)) * 3.04 / plots.size(), 0, -0.4 + (k / 3) * 0.4)
			plant.rotation.y = (i * 9 + k) * 1.7
			plant.scale = Vector3.ONE * (0.75 if crop.key == "herb" and left == 0 else 1.0)
			_beds[room].add_child(plant)
	LookPaint.dress(_beds[room])


func _place(scene: PackedScene, at: Vector3, yaw: float) -> Node3D:
	var model: Node3D = scene.instantiate()
	model.position = at
	model.rotation.y = yaw
	add_child(model)
	return model


## Tezgâhın arkasında, meydana bakar.
func _add_merchant(holder: Node3D, ground: float, is_master: bool) -> void:
	var person: Node3D = PERSON.instantiate()
	person.position = Vector3(0, ground, -0.85)
	person.rotation.y = PI
	if is_master:
		FighterView.wear(person, FighterView.OUTFITS["grandmaster"])
	for part in person.find_children("Armor_*", "MeshInstance3D") + person.find_children("Shoulder_*", "MeshInstance3D"):
		part.visible = is_master and not ("Head" in part.name or "Legs" in part.name)
	FighterView.hang_arms(person)
	holder.add_child(person)


## Görünüşü biyomdan gelir; model ve ölçü kurallardaki kutudandır.
func _add_to_crowd(box: CombatArena.Box) -> void:
	var at := Transform3D(Basis(Vector3.UP, box.yaw), box.center)
	var size := box.size if box.look == "rock" else Vector3.ONE * box.size.y / TREE_HEIGHT
	var chunk := Vector2i(floori(box.center.x / CHUNK), floori(box.center.z / CHUNK))
	_crowds.get_or_add([chunk, box.look, _layout.biome_at(box.center)], []).append(at.scaled_local(size))


func _plant_crowds() -> void:
	var meshes: Dictionary[Array, Mesh] = {}
	for key: Array in _crowds:
		var kind := [key[1], key[2]]
		if not meshes.has(kind):
			meshes[kind] = _crowd_mesh(key[1], key[2])
		var places: Array = _crowds[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[kind]
		many.instance_count = places.size()
		var center := Vector3((key[0].x + 0.5) * CHUNK, 0, (key[0].y + 0.5) * CHUNK)
		for i in places.size():
			var place: Transform3D = places[i]
			place.origin -= center
			many.set_instance_transform(i, place)
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.position = center
		view.visibility_range_end = FAR
		add_child(view)
	_crowds.clear()


## Modelin biyom renklerindeki kopyası.
static func _crowd_mesh(look: String, biome: String) -> Mesh:
	var colors := BIOMES[biome]
	var model: Node3D = (ROCK if look == "rock" else TREES[biome]).instantiate()
	var part: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = part.mesh.duplicate()
	model.free()
	for i in mesh.get_surface_count():
		var shared: StandardMaterial3D = mesh.surface_get_material(i)
		var color: Color = shared.albedo_color
		if look == "rock":
			color *= colors[3]
		elif shared.resource_name == "mat_needles":
			color = colors[2]
		elif shared.resource_name == "mat_bark":
			color = colors[1]
		mesh.surface_set_material(i, ModelPaint.painted(shared, color))
	return mesh


func _add_sign(station: RegionLayout.Station) -> void:
	var sign := Label3D.new()
	sign.text = station.name
	sign.font_size = 40
	sign.pixel_size = 0.006
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(0.85, 0.78, 0.62)
	sign.outline_size = 10
	# Geçitlerin kemeri yüksektir; yazı modelin arkasında kalmasın.
	sign.position = station.position + Vector3.UP * (4.2 if station.kind in ["gate", "door", "rift"] else 3.1)
	sign.visibility_range_end = 22.0
	add_child(sign)


func _build_nest(arena: CombatArena, camp: RegionLayout.Camp) -> void:
	var center := Vector3.ZERO
	for spot in camp.spots:
		center += spot / camp.spots.size()
	for i in 14:
		var angle := i * 2.4
		var at := center + Vector3(cos(angle), 0, sin(angle)) * (0.6 + i * 0.3)
		at.y = arena.base_height(at.x, at.z) + 0.05
		var bone := _add(self, _box(Vector3(0.07, 0.07, 0.45)), at, Color(0.55, 0.52, 0.43))
		bone.rotation = Vector3(0, i * 1.7, 0.2)
	_add_light(center + Vector3.UP * 1.6, Color(0.5, 0.65, 0.3), 1.2, 8.0)


## Dünyanın zemini saniyeler sürer; bu yüzden ayrı iş parçacığında çalışır ve sahneye dokunmaz.
func _shape_terrain(layout: RegionLayout) -> void:
	var terrain := layout.arena.terrain
	var edge := layout.arena.half_extent + RIM
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	var count := int(edge * 2.0 / STEP) + 1
	var picture := Image.create_empty(count, count, false, Image.FORMAT_RGB8)
	var shares := Image.create_empty(count, count, false, Image.FORMAT_RGBA8)
	var heights := Image.create_empty(count, count, false, Image.FORMAT_RF)
	for iz in count:
		if _is_abandoned:
			return
		for ix in count:
			var x := -edge + ix * STEP
			var z := -edge + iz * STEP
			var outside := maxf(absf(x), absf(z)) - layout.arena.half_extent
			var y := shown_height(layout.arena, x, z)
			var tint := _ground_color(x, z).lerp(Color(0.23, 0.21, 0.18), 0.35 * clampf(y * 0.18 + 0.4, 0.0, 1.0))
			if outside > 0.0:
				tint = Color(0.16, 0.17, 0.17)
			for place in layout.places:
				if absf(x - place.position.x) > place.radius or absf(z - place.position.z) > place.radius:
					continue
				var distance := Vector2(x - place.position.x, z - place.position.z).length()
				tint = tint.lerp(Color(0.25, 0.22, 0.18), 0.6 * (1.0 - smoothstep(place.radius * 0.5, place.radius, distance)))
			# Yamacın kuzeybatıya bakan yüzü açık, ötekisi koyudur.
			var slope := y - terrain.height(x - STEP, z - STEP)
			picture.set_pixel(ix, iz, (tint * 1.5).lightened(clampf(slope * 0.12, 0.0, 0.25)).darkened(clampf(-slope * 0.2, 0.0, 0.4)))
			tool.set_color(tint)
			var share := _ground_share(x, z)
			shares.set_pixel(ix, iz, share)
			heights.set_pixel(ix, iz, Color(y, 0, 0))
			tool.set_custom(0, share)
			tool.set_uv(Vector2(x, z) / GROUND_SIZE)
			tool.add_vertex(Vector3(x, y, z))
	for iz in count - 1:
		for ix in count - 1:
			var corner := iz * count + ix
			for index: int in [corner, corner + 1, corner + count, corner + 1, corner + count + 1, corner + count]:
				tool.add_index(index)
	tool.generate_normals()
	map_image = picture
	share_image = shares
	height_image = heights
	map_across = count * STEP
	_ground_tool = tool


func _lay_terrain() -> void:
	WorkerThreadPool.wait_for_task_completion(_ground_task)
	_ground_task = -1
	var ground := MeshInstance3D.new()
	ground.mesh = _ground_tool.commit()
	_ground_tool = null
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = GROUND_SHADER
	material.set_shader_parameter("maps", GROUNDS.values().map(func(one: Array) -> Texture2D: return one[0]))
	material.set_shader_parameter("tones", PackedColorArray(GROUNDS.values().map(func(one: Array) -> Color: return one[1])))
	ground.material_override = material
	add_child(ground)
	LookPaint.dress_ground(ground)
	visible = true


## Görünen zeminin yüksekliği: yürünemeyen sınır, dünyayı çeviren yamaç olarak görünür.
static func shown_height(arena: CombatArena, x: float, z: float) -> float:
	return arena.terrain.height(x, z) + maxf(0.0, maxf(absf(x), absf(z)) - arena.half_extent) * 1.1


## Zemin dokularının köşedeki payı; GROUNDS'un ilki kalan paydır.
func _ground_share(x: float, z: float) -> Color:
	var share := Color(0, 0, 0, 0)
	for offset: Vector2 in BLEND:
		var kind := GROUNDS.keys().find(_layout.biome_at(Vector3(x + offset.x, 0, z + offset.y)))
		if kind > 0:
			share[kind - 1] += 0.25
	return share


## Biyom sınırında renk yumuşak geçer.
func _ground_color(x: float, z: float) -> Color:
	var color := Color(0, 0, 0)
	for offset: Vector2 in BLEND:
		color += BIOMES[_layout.biome_at(Vector3(x + offset.x, 0, z + offset.y))][0] * 0.25
	return color


## Inner Domain odası: boşlukta yüzen taş bir ada (B7).
func _build_room(center: Vector3) -> void:
	_place(DOMAIN_FLOOR, center, 0.0)
	for i in 12:
		var angle := TAU * i / 12.0
		var at := center + Vector3(cos(angle), 0, sin(angle)) * (CombatArena.ROOM_HALF * 1.55) + Vector3.UP * (0.4 + sin(i * 1.7))
		var shard := _place(DOMAIN_CRYSTAL, at, 0.0)
		shard.rotation = Vector3(0.2 * sin(i), angle, 0.2 * cos(i))
		shard.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(i * 2.1)))
		ModelPaint.light_up(shard, "mat_glow", 1.2)
	_add_light(center + Vector3.UP * 4.5, Color(0.72, 0.7, 0.95), 2.2, 16.0)


## Kapalı zindanın zemini ve iki türünün de meşaleleri.
func _build_lair(lair: RegionLayout.Lair) -> void:
	var center := lair.center if lair.is_closed() else lair.position
	if lair.is_closed():
		_pave(center)
	for spot in TORCHES:
		var torch := _place(TORCH, center + spot[0], spot[1])
		if lair.is_closed():
			ModelPaint.paint(torch, "mat_glow", Color(0.4, 0.85, 0.6), 2.0)
		else:
			ModelPaint.light_up(torch, "mat_glow", 2.0)
		_add_light(center + spot[0] + Vector3.FORWARD.rotated(Vector3.UP, spot[1]) * 0.6 + Vector3.UP * 0.5,
				Color(0.5, 0.85, 0.65) if lair.is_closed() else Color(1.0, 0.58, 0.3), 4.0, 15.0)


func _pave(center: Vector3) -> void:
	var across := CombatArena.HALL_HALF * 2.0
	var count := roundi(across / 4.0)
	var tile: Node3D = DUNGEON_FLOOR.instantiate()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = (tile.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	tile.free()
	many.instance_count = count * count
	for i in count * count:
		var at := Vector3((i % count + 0.5) / count - 0.5, 0, (i / count + 0.5) / count - 0.5) * across
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (i * 7 % 4) * PI * 0.5) * Basis.from_scale(Vector3.ONE * (across / count / 4.0)), at))
	var floor_view := MultiMeshInstance3D.new()
	floor_view.multimesh = many
	floor_view.position = center
	add_child(floor_view)


func _add_light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.add_to_group(RichLook.LAMP_GROUP)
	add_child(light)


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(color)
	part.position = at
	parent.add_child(part)
	return part


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	return _materials[color]


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
