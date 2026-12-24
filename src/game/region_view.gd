class_name RegionView
extends Node3D
## Bölgenin görünümü: arazi, ağaç, kaya, yapı, ruh taşı. Yer ve ölçü kurallardan gelir.
## Öz kapısı, sandık, kule, pano ve karakol geçici şekildir (ASSETS_TODO.md).

const STEP := 2.0
const ROCK := preload("res://assets/models/prop_rock.glb")
const TREE := preload("res://assets/models/prop_tree_dead.glb")
const TREE_HEIGHT := 6.5
const PERSON := preload("res://assets/models/chr_wanderer.glb")
const GROUND := preload("res://assets/textures/tex_ground_moss_dirt_albedo.png")
const GROUND_SIZE := 4.0
## Dokunun ortalama parlaklığı; köşe rengi bununla bölünür ki arazi istenen tonda kalsın.
const GROUND_TONE := Color(0.267, 0.224, 0.188)
## Köşe rengi 1'de kesilir; kar gibi dokudan açık zeminler için malzeme bu kadar parlatılır.
const GROUND_RANGE := 3.0
## Pivotu çarpışma kutusunun merkezinde olan modeller ve hangi kutu ölçüsü için yapıldıkları.
const MODELS: Dictionary[String, Array] = {
	"house": [preload("res://assets/models/prop_house_vale.glb"), Vector3(5, 3.4, 4)],
	"wood": [preload("res://assets/models/prop_palisade.glb"), Vector3(0.4, 2.4, 6.0)],
	"pillar": [preload("res://assets/models/prop_ruin_pillar.glb"), Vector3(1.3, 4.5, 1.3)],
	"ruin": [preload("res://assets/models/prop_ruin_wall.glb"), Vector3(0.9, 3.0, 5.2)],
	"bind": [preload("res://assets/models/prop_soulstone.glb"), Vector3(0.8, 2.6, 0.8)],
	"forge": [preload("res://assets/models/prop_forge.glb"), Vector3(1.5, 1.4, 1.0)],
	"bench": [preload("res://assets/models/prop_bench.glb"), Vector3(1.8, 1.35, 0.9)],
	"cauldron": [preload("res://assets/models/prop_cauldron.glb"), Vector3(1.0, 1.3, 1.0)],
	"merchant": [preload("res://assets/models/prop_stall.glb"), Vector3(2.4, 1.4, 0.9)],
	"terminal": [preload("res://assets/models/prop_terminal.glb"), Vector3(1.0, 2.8, 0.6)],
}
## İş yeri modelinin önü -Z'dir, kutunun meydana bakan yüzü +Z; kutunun altı da bu kadar gömülüdür.
const WORKPLACES: Array[String] = ["forge", "bench", "cauldron", "merchant", "terminal"]
const SUNK := 0.4
## Işık saçan modeller: [kutu merkezinden yükseklik, renk, güç, erim].
const LIGHTS: Dictionary[String, Array] = {
	"bind": [1.8, Color(0.5, 0.75, 0.95), 1.6, 9.0], "forge": [1.2, Color(1.0, 0.55, 0.25), 2.6, 8.0],
	"cauldron": [0.9, Color(0.5, 0.8, 0.35), 1.3, 5.0], "merchant": [1.0, Color(1.0, 0.7, 0.4), 1.6, 7.0],
	"terminal": [1.0, Color(0.65, 0.5, 0.95), 1.8, 7.0],
}

const COLORS: Dictionary[String, Color] = {
	"stone": Color(0.25, 0.26, 0.26), "wood": Color(0.2, 0.15, 0.11),
	"pillar": Color(0.34, 0.34, 0.35),
	"bench": Color(0.3, 0.21, 0.13), "chest": Color(0.24, 0.17, 0.11), "gate": Color(0.22, 0.2, 0.27), "border": Color(0.16, 0.16, 0.17),
	"dungeon": Color(0.17, 0.17, 0.18),
}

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

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _layout: RegionLayout
var _drawn_works: Dictionary[int, bool] = {}
## [parça karesi, "rock" ya da "tree", biyom] -> dönüşümler.
var _crowds: Dictionary[Array, Array] = {}


func build(layout: RegionLayout) -> void:
	_layout = layout
	if layout.arena.terrain:
		_build_terrain(layout)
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
	show_works()
	for station in layout.stations:
		_add_sign(station)
	for place in layout.places:
		if place.has_secret:
			# Yarı gömülü oyma taş; ipucu olmadan dikkat çekmez.
			_add(self, _box(Vector3(0.55, 0.3, 0.4)), place.secret + Vector3.UP * 0.06, COLORS["stone"]).rotation = Vector3(0.2, 0.7, 0.1)
	for camp in layout.camps:
		if camp.creature.ends_with("ghoul"):
			_build_nest(layout.arena, camp)
		else:
			_add_light(camp.spots[0] + Vector3.UP * 4.0, Color(0.75, 0.25, 0.16), 2.4, 16.0)


## Dünya olayıyla yükselen ortak yapılar (geçici şekil); her biri bir kez çizilir.
func show_works() -> void:
	for i in _layout.works.size():
		var work := _layout.works[i]
		if not work.is_raised or _drawn_works.has(i):
			continue
		_drawn_works[i] = true
		var holder := Node3D.new()
		holder.position = Vector3(work.position.x, _layout.arena.base_height(work.position.x, work.position.z), work.position.z)
		holder.rotation.y = work.yaw
		add_child(holder)
		var tall := RegionLayout.WORK_SIZE.y
		for corner: Vector3 in [Vector3(1.2, 0, 1.2), Vector3(-1.2, 0, 1.2), Vector3(-1.2, 0, -1.2), Vector3(1.2, 0, -1.2)]:
			_add(holder, _box(Vector3(0.28, tall, 0.28)), corner + Vector3.UP * tall * 0.45, COLORS["wood"])
		for level in 3:
			for turn in 4:
				var beam := _add(holder, _box(Vector3(2.9, 0.16, 0.12)), Vector3(0, 0.9 + level * 1.7, 1.2).rotated(Vector3.UP, turn * PI * 0.5), COLORS["wood"].lightened(0.06))
				beam.rotation = Vector3(0, turn * PI * 0.5, 0.35 * (1 - level % 2 * 2))
		_add(holder, _box(Vector3(3.4, 0.25, 3.4)), Vector3.UP * (tall - 1.9), COLORS["bench"])
		_add(holder, _box(Vector3(3.6, 0.3, 3.6)), Vector3.UP * (tall + 0.2), COLORS["wood"].darkened(0.2))
		_add_light(holder.position + Vector3.UP * (tall - 1.0), Color(1.0, 0.65, 0.35), 3.0, 20.0)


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
		if box.look == "merchant":
			_add_merchant(holder, -box.size.y * 0.5 + SUNK)
		if LIGHTS.has(box.look):
			var light: Array = LIGHTS[box.look]
			_add_light(box.center + Vector3.UP * float(light[0]), light[1], light[2], light[3])
		return
	var ground := -box.size.y * 0.5 + 0.4
	match box.look:
		"border":
			# Direğin iki yüzü, iki yanındaki bölgenin rengindedir.
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["border"])
			for side: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)]:
				var zone := RiskZones.slice_at(_layout.slices, box.center + side * 2.0)
				var gem := _add(holder, _box(Vector3(0.16, 0.5, 0.16)), side * 0.17 + Vector3(0, 1.0, 0), Color.WHITE)
				var glow := StandardMaterial3D.new()
				glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				glow.albedo_color = ZONE_COLORS[zone]
				gem.material_override = glow
		"cliff", "ice_cliff":
			_build_cliff(holder, box)
		"tower":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["pillar"].darkened(0.25))
			_add(holder, _box(Vector3(box.size.x + 0.7, 0.5, box.size.z + 0.7)), Vector3(0, box.size.y * 0.5, 0), COLORS["pillar"])
			for i in 4:
				var corner := Vector3(1, 0, 1).rotated(Vector3.UP, i * PI / 2) * box.size.x * 0.45
				_add(holder, _box(Vector3(0.8, 1.1, 0.8)), corner + Vector3(0, box.size.y * 0.5 + 0.7, 0), COLORS["pillar"])
			_add_light(box.center + Vector3(0, box.size.y * 0.5 + 1.5, 0), Color(1.0, 0.65, 0.35), 3.0, 18.0)
		"vault", "depot":
			_add(holder, _box(Vector3(box.size.x, 0.75, box.size.z)), Vector3(0, ground + 0.38, 0), COLORS["chest"])
			_add(holder, _box(Vector3(box.size.x + 0.08, 0.22, box.size.z + 0.08)), Vector3(0, ground + 0.84, 0), COLORS["chest"].lightened(0.1))
			for side: float in [-0.32, 0.32]:
				_add(holder, _box(Vector3(0.1, 1.0, box.size.z + 0.12)), Vector3(side * box.size.x, ground + 0.5, 0), Color(0.36, 0.32, 0.26))
			_add_light(box.center + Vector3.UP * 1.0, Color(0.95, 0.75, 0.45), 1.2, 6.0)
		"dungeon":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["dungeon"])
			_add(holder, _box(Vector3(box.size.x + 0.25, 0.35, box.size.z + 0.25)), Vector3(0, box.size.y * 0.5, 0), COLORS["dungeon"].lightened(0.12))
		"gate", "door", "rift":
			for side: float in [-1.0, 1.0]:
				_add(holder, _box(Vector3(0.35, box.size.y, box.size.z)), Vector3(side * (box.size.x * 0.5 - 0.17), 0, 0), COLORS["gate"])
			_add(holder, _box(Vector3(box.size.x + 0.3, 0.4, box.size.z + 0.1)), Vector3(0, box.size.y * 0.5, 0), COLORS["gate"].lightened(0.08))
			var veil := StandardMaterial3D.new()
			veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			veil.albedo_color = Color(0.3, 0.75, 0.55, 0.55) if box.look == "rift" else Color(0.55, 0.5, 0.85, 0.55)
			_add(holder, _box(Vector3(box.size.x - 0.7, box.size.y - 0.4, 0.06)), Vector3.ZERO, Color.WHITE).material_override = veil
			_add_light(box.center + Vector3.UP * 0.5, Color(0.6, 0.55, 0.95), 1.8, 7.0)
		"board":
			for side: float in [-1.0, 1.0]:
				_add(holder, _box(Vector3(0.14, box.size.y, 0.14)), Vector3(side * box.size.x * 0.46, 0, 0), COLORS["wood"])
			_add(holder, _box(Vector3(box.size.x, 1.2, 0.1)), Vector3(0, 0.35, 0), COLORS["bench"])
			for i in 5:
				var sheet := _add(holder, _box(Vector3(0.28, 0.36, 0.13)), Vector3(-0.74 + i * 0.37, 0.35 + 0.22 * sin(i * 2.3), 0), Color(0.62, 0.57, 0.45))
				sheet.rotation.z = 0.12 * sin(i * 1.7)
			_add_light(box.center + Vector3.UP * 1.2, Color(1.0, 0.75, 0.45), 1.4, 6.0)
		"garden":
			# Geçici: kenarlıklı toprak ve filizler (ASSETS_TODO).
			_add(holder, _box(Vector3(box.size.x, 0.45, box.size.z)), Vector3(0, ground + 0.22, 0), COLORS["wood"])
			_add(holder, _box(Vector3(box.size.x - 0.2, 0.06, box.size.z - 0.2)), Vector3(0, ground + 0.45, 0), Color(0.13, 0.09, 0.06))
			for i in 18:
				var sprout := _add(holder, _box(Vector3(0.05, 0.3, 0.05)), Vector3(-1.4 + (i % 6) * 0.56, ground + 0.6, -0.4 + (i / 6) * 0.4), Color(0.28, 0.36, 0.16))
				sprout.rotation = Vector3(0.25 * sin(i * 2.1), i * 0.9, 0.25 * cos(i * 1.3))
			_add_light(box.center + Vector3.UP * 1.4, Color(0.8, 0.9, 0.6), 1.2, 6.0)
		"guide":
			# Yolları gösteren tahtalı direk.
			_add(holder, _box(Vector3(0.14, 2.6, 0.14)), Vector3(0, ground + 1.3, 0), COLORS["wood"])
			for i in 3:
				var plank := _add(holder, _box(Vector3(1.0, 0.22, 0.06)), Vector3(0.25 * (1 - i % 2 * 2), ground + 2.3 - i * 0.36, 0.08), COLORS["bench"])
				plank.rotation.y = 0.5 * (i - 1)
			_add_light(box.center + Vector3.UP * 1.2, Color(1.0, 0.75, 0.45), 1.2, 6.0)
		"grandmaster":
			# Geçici: kütük üstünde büyük örs, arkasında usta (ASSETS_TODO).
			_add(holder, _box(Vector3(0.7, 0.55, 0.6)), Vector3(0, ground + 0.27, 0), COLORS["wood"])
			_add(holder, _box(Vector3(0.45, 0.25, 0.35)), Vector3(0, ground + 0.66, 0), Color(0.16, 0.17, 0.2))
			_add(holder, _box(Vector3(1.5, 0.22, 0.48)), Vector3(0, ground + 0.88, 0), Color(0.22, 0.23, 0.27))
			_add_merchant(holder, ground)
			_add_light(box.center + Vector3(0, 0.9, -0.3), Color(1.0, 0.5, 0.25), 2.4, 8.0)
		"stable":
			# Geçici: üç bölmeli, önü açık ahır (ASSETS_TODO).
			_add(holder, _box(Vector3(box.size.x, box.size.y - 0.4, 0.12)), Vector3(0, ground + 1.2, -box.size.z * 0.5 + 0.06), COLORS["wood"])
			for i in 4:
				_add(holder, _box(Vector3(0.14, 2.4, box.size.z)), Vector3(box.size.x * (i / 3.0 - 0.5), ground + 1.2, 0), COLORS["bench"])
			for i in 3:
				_add(holder, _box(Vector3(box.size.x / 3.0 - 0.2, 0.3, 0.4)), Vector3(box.size.x * (i - 1) / 3.0, ground + 0.6, box.size.z * 0.5 - 0.2), Color(0.45, 0.38, 0.18))
			_add(holder, _box(Vector3(box.size.x + 0.6, 0.14, box.size.z + 0.9)), Vector3(0, ground + 2.65, 0.1), COLORS["wood"].darkened(0.2)).rotation.x = 0.16
			_add_light(box.center + Vector3.UP * 1.4, Color(1.0, 0.75, 0.45), 1.4, 8.0)
		"guard":
			_add(holder, _box(Vector3(box.size.x, 1.0, box.size.z)), Vector3(0, ground + 0.5, 0), COLORS["gate"])
			for side: float in [-1.0, 1.0]:
				_add(holder, _box(Vector3(0.12, 3.0, 0.12)), Vector3(side * box.size.x * 0.5, ground + 1.5, 0.3), COLORS["wood"])
				_add(holder, _box(Vector3(0.5, 1.3, 0.04)), Vector3(side * box.size.x * 0.5, ground + 2.2, 0.38), Color(0.2, 0.28, 0.42))
			_add_light(box.center + Vector3.UP * 1.4, Color(0.75, 0.8, 1.0), 1.5, 7.0)
		_:
			_add(holder, _box(box.size), Vector3.ZERO, COLORS.get(box.look, COLORS["stone"]))


## Dik kaya: üst üste kaymış katmanlar çarpışma kutusunu kaplar. Buzlu olan parlak ve mavidir, tırmanılmaz (10.10).
func _build_cliff(holder: Node3D, box: CombatArena.Box) -> void:
	var is_icy := box.look == "ice_cliff"
	var color := Color(0.5, 0.64, 0.74) if is_icy else Color(0.3, 0.31, 0.33)
	_add(holder, _box(box.size), Vector3.ZERO, color)
	for i in 7:
		var layer := _add(holder, _box(Vector3(box.size.x + 0.25 + 0.2 * sin(i * 2.7), box.size.y / 9.0, box.size.z + 0.25 + 0.2 * cos(i * 1.9))),
				Vector3(0, box.size.y * (i / 7.0 - 0.45), 0), color.darkened(0.12 + 0.1 * sin(i * 3.1)))
		layer.rotation.y = 0.02 * sin(i * 2.2)
	if is_icy:
		var ice := StandardMaterial3D.new()
		ice.albedo_color = color
		ice.roughness = 0.08
		ice.metallic_specular = 0.9
		for part: MeshInstance3D in holder.get_children():
			part.material_override = ice


## Tezgâhın arkasında, meydana bakar.
func _add_merchant(holder: Node3D, ground: float) -> void:
	var person: Node3D = PERSON.instantiate()
	person.position = Vector3(0, ground, -0.85)
	person.rotation.y = PI
	for part in person.find_children("Armor_*", "MeshInstance3D") + person.find_children("Shoulder_*", "MeshInstance3D"):
		part.visible = false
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
			meshes[kind] = _crowd_mesh(key[1], BIOMES[key[2]])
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
static func _crowd_mesh(look: String, colors: Array) -> Mesh:
	var model: Node3D = (ROCK if look == "rock" else TREE).instantiate()
	var part: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = part.mesh.duplicate()
	model.free()
	for i in mesh.get_surface_count():
		var shared: StandardMaterial3D = mesh.surface_get_material(i)
		var color: Color = shared.albedo_color * colors[3]
		if look == "tree":
			color = colors[2] if shared.resource_name == "mat_needles" else colors[1]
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
	sign.position = station.position + Vector3.UP * 3.1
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


func _build_terrain(layout: RegionLayout) -> void:
	var terrain := layout.arena.terrain
	var edge := layout.arena.half_extent + 24.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := int(edge * 2.0 / STEP) + 1
	map_image = Image.create_empty(count, count, false, Image.FORMAT_RGB8)
	map_across = count * STEP
	for iz in count:
		for ix in count:
			var x := -edge + ix * STEP
			var z := -edge + iz * STEP
			var outside := maxf(absf(x), absf(z)) - layout.arena.half_extent
			# Yürünemeyen sınır, vadiyi çeviren yamaç olarak görünür.
			var y := terrain.height(x, z) + maxf(0.0, outside) * 1.1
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
			map_image.set_pixel(ix, iz, (tint * 1.5).lightened(clampf(slope * 0.12, 0.0, 0.25)).darkened(clampf(-slope * 0.2, 0.0, 0.4)))
			tool.set_color(tint / GROUND_TONE / GROUND_RANGE)
			tool.set_uv(Vector2(x, z) / GROUND_SIZE)
			tool.add_vertex(Vector3(x, y, z))
	for iz in count - 1:
		for ix in count - 1:
			var corner := iz * count + ix
			for index: int in [corner, corner + 1, corner + count, corner + 1, corner + count + 1, corner + count]:
				tool.add_index(index)
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = GROUND
	material.albedo_color = Color(GROUND_RANGE, GROUND_RANGE, GROUND_RANGE)
	material.roughness = 0.95
	ground.material_override = material
	add_child(ground)


## Biyom sınırında renk yumuşak geçer.
func _ground_color(x: float, z: float) -> Color:
	var color := Color(0, 0, 0)
	for offset: Vector2 in [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]:
		color += BIOMES[_layout.biome_at(Vector3(x + offset.x, 0, z + offset.y))][0] * 0.25
	return color


## Inner Domain odası: boşlukta yüzen taş bir ada (B7). Geçici şekildir.
func _build_room(center: Vector3) -> void:
	var half := CombatArena.ROOM_HALF
	_add(self, _box(Vector3(half * 2.0 + 0.6, 1.0, half * 2.0 + 0.6)), center + Vector3.DOWN * 0.5, Color(0.2, 0.2, 0.24))
	_add(self, _box(Vector3(half * 1.2, 0.02, half * 1.2)), center + Vector3.UP * 0.01, Color(0.27, 0.23, 0.3))
	for i in 12:
		var angle := TAU * i / 12.0
		var shard := PrismMesh.new()
		shard.size = Vector3(0.6, 1.4 + 0.8 * absf(sin(i * 2.1)), 0.5)
		var at := center + Vector3(cos(angle), 0, sin(angle)) * (half * 1.5) + Vector3.UP * (0.4 + sin(i * 1.7))
		_add(self, shard, at, Color(0.34, 0.28, 0.46)).rotation = Vector3(0.2 * sin(i), angle, 0.2 * cos(i))
	_add_light(center + Vector3.UP * 4.5, Color(0.72, 0.7, 0.95), 2.2, 16.0)


## Kapalı zindanın zemini ve iki türünün de meşaleleri (geçici şekil).
func _build_lair(lair: RegionLayout.Lair) -> void:
	var center := lair.center if lair.is_closed() else lair.position
	if lair.is_closed():
		var across := CombatArena.HALL_HALF * 2.0
		_add(self, _box(Vector3(across, 1.0, across)), center + Vector3.DOWN * 0.5, Color(0.13, 0.13, 0.14))
		for i in 26:
			var slab := _add(self, _box(Vector3(2.6, 0.03, 1.9)), center + Vector3(sin(i * 2.4) * 14.0, 0.005 + 0.001 * i, cos(i * 3.7) * 14.0), Color(0.18, 0.175, 0.17))
			slab.rotation.y = i * 0.8
	for spot: Vector3 in [Vector3(-10, 2.6, 10), Vector3(12, 2.6, 8), Vector3(8, 2.6, -9), Vector3(-9, 2.6, -8)]:
		_add(self, _box(Vector3(0.12, 0.5, 0.12)), center + spot, Color(0.55, 0.3, 0.12))
		_add_light(center + spot + Vector3.UP * 0.5, Color(1.0, 0.58, 0.3) if not lair.is_closed() else Color(0.5, 0.85, 0.65), 4.0, 15.0)


func _add_light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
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


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 1
	return mesh
