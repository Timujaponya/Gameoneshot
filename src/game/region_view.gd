class_name RegionView
extends Node3D
## Bölgenin görünümü: arazi, ağaç, kaya, yapı, ruh taşı. Yer ve ölçü kurallardan gelir.
## Ağaç, ruh taşı ve iş yerleri geçici şekildir (ASSETS_TODO.md).

const STEP := 2.0
const GROUND := preload("res://assets/textures/tex_ground_moss_dirt_albedo.png")
const GROUND_SIZE := 4.0
## Dokunun ortalama parlaklığı; köşe rengi bununla bölünür ki arazi istenen tonda kalsın.
const GROUND_TONE := Color(0.267, 0.224, 0.188)
## Pivotu çarpışma kutusunun merkezinde olan modeller ve hangi kutu ölçüsü için yapıldıkları.
const MODELS: Dictionary[String, Array] = {
	"house": [preload("res://assets/models/prop_house_vale.glb"), Vector3(5, 3.4, 4)],
	"wood": [preload("res://assets/models/prop_palisade.glb"), Vector3(0.4, 2.4, 6.0)],
	"pillar": [preload("res://assets/models/prop_ruin_pillar.glb"), Vector3(1.3, 4.5, 1.3)],
	"ruin": [preload("res://assets/models/prop_ruin_wall.glb"), Vector3(0.9, 3.0, 5.2)],
	"rock": [preload("res://assets/models/prop_rock.glb"), Vector3.ONE],
}

const COLORS: Dictionary[String, Color] = {
	"stone": Color(0.25, 0.26, 0.26), "wood": Color(0.2, 0.15, 0.11),
	"pillar": Color(0.34, 0.34, 0.35),
	"forge": Color(0.24, 0.23, 0.23), "bench": Color(0.3, 0.21, 0.13), "cauldron": Color(0.17, 0.17, 0.18),
	"merchant": Color(0.28, 0.2, 0.13), "terminal": Color(0.2, 0.23, 0.28),
	"bind": Color(0.2, 0.25, 0.3), "tree": Color(0.14, 0.11, 0.09),
}

var _materials: Dictionary[Color, StandardMaterial3D] = {}


func build(layout: RegionLayout) -> void:
	if layout.arena.terrain:
		_build_terrain(layout)
	for box in layout.arena.boxes:
		_build_box(box)
	for station in layout.stations:
		_add_sign(station)
	for camp in layout.camps:
		if camp.creature == "ghoul":
			_build_nest(layout.arena, camp)
		else:
			_add_light(camp.spots[0] + Vector3.UP * 4.0, Color(0.75, 0.25, 0.16), 2.4, 16.0)


func _build_box(box: CombatArena.Box) -> void:
	var holder := Node3D.new()
	holder.position = box.center
	holder.rotation.y = box.yaw
	add_child(holder)
	if MODELS.has(box.look):
		var model: Node3D = (MODELS[box.look][0] as PackedScene).instantiate()
		model.scale = box.size / (MODELS[box.look][1] as Vector3)
		holder.add_child(model)
		return
	var ground := -box.size.y * 0.5 + 0.4
	match box.look:
		"tree":
			_add(holder, _cylinder(0.12, 0.3, box.size.y), Vector3.ZERO, COLORS["tree"])
			for i in 3:
				var width := 1.9 - i * 0.5
				var crown := _cylinder(0.0, width, 2.2)
				_add(holder, crown, Vector3(0, box.size.y * 0.5 - 2.2 + i * 1.25, 0), Color(0.1, 0.14, 0.11).lightened(i * 0.03))
		"bind":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["bind"])
			var rune := StandardMaterial3D.new()
			rune.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rune.albedo_color = Color(0.55, 0.78, 0.9)
			var mark := _add(holder, _box(Vector3(0.16, 1.1, box.size.z + 0.04)), Vector3(0, 0.3, 0), Color.WHITE)
			mark.material_override = rune
			_add_light(box.center + Vector3.UP * 1.8, Color(0.5, 0.75, 0.95), 1.6, 9.0)
		"forge":
			_add(holder, _box(Vector3(box.size.x, 0.8, box.size.z)), Vector3(0, ground, 0), COLORS["forge"])
			_add(holder, _box(Vector3(0.75, 0.2, 0.32)), Vector3(-0.2, ground + 0.5, 0), Color(0.4, 0.42, 0.45))
			_add(holder, _box(Vector3(0.5, 1.6, 0.8)), Vector3(0.55, ground + 0.8, 0.1), COLORS["pillar"].darkened(0.4))
			_add_light(box.center + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.25), 2.6, 8.0)
		"bench":
			_add(holder, _box(Vector3(box.size.x, 0.12, box.size.z)), Vector3(0, ground + 0.85, 0), COLORS["bench"])
			for side: float in [-1.0, 1.0]:
				_add(holder, _box(Vector3(0.14, 0.9, box.size.z * 0.9)), Vector3(side * box.size.x * 0.4, ground + 0.4, 0), COLORS["bench"].darkened(0.25))
			_add(holder, _box(Vector3(0.6, 0.05, 0.4)), Vector3(0.2, ground + 0.94, 0), Color(0.42, 0.3, 0.2))
		"cauldron":
			var pot := SphereMesh.new()
			pot.radius = 0.55
			pot.height = 0.95
			_add(holder, pot, Vector3(0, ground + 0.5, 0), COLORS["cauldron"])
			_add(holder, _cylinder(0.42, 0.42, 0.06), Vector3(0, ground + 0.95, 0), Color(0.32, 0.45, 0.24))
			_add_light(box.center + Vector3.UP * 0.9, Color(0.5, 0.8, 0.35), 1.3, 5.0)
		"merchant":
			_add(holder, _box(Vector3(box.size.x, 1.0, box.size.z)), Vector3(0, ground + 0.5, 0), COLORS["merchant"])
			for side: float in [-1.0, 1.0]:
				_add(holder, _box(Vector3(0.1, 2.5, 0.1)), Vector3(side * 1.1, ground + 1.25, -0.2), COLORS["wood"])
			_add(holder, _box(Vector3(box.size.x + 0.4, 0.08, 1.5)), Vector3(0, ground + 2.5, 0), Color(0.36, 0.16, 0.12)).rotation.x = 0.15
			# Tezgâhın arkasındaki tüccar.
			var body := CapsuleMesh.new()
			body.radius = 0.27
			body.height = 1.5
			_add(holder, body, Vector3(0, ground + 0.8, 0.85), Color(0.23, 0.26, 0.2))
			var head := SphereMesh.new()
			head.radius = 0.16
			head.height = 0.33
			_add(holder, head, Vector3(0, ground + 1.68, 0.85), Color(0.55, 0.43, 0.35))
			_add_light(box.center + Vector3.UP * 1.0, Color(1.0, 0.7, 0.4), 1.6, 7.0)
		"terminal":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["terminal"])
			var glyph := StandardMaterial3D.new()
			glyph.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glyph.albedo_color = Color(0.72, 0.6, 0.92)
			_add(holder, _box(Vector3(0.6, 0.9, box.size.z + 0.05)), Vector3(0, 0.35, 0), Color.WHITE).material_override = glyph
			_add_light(box.center + Vector3.UP, Color(0.65, 0.5, 0.95), 1.8, 7.0)
		_:
			_add(holder, _box(box.size), Vector3.ZERO, COLORS.get(box.look, COLORS["stone"]))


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
	for iz in count:
		for ix in count:
			var x := -edge + ix * STEP
			var z := -edge + iz * STEP
			var outside := maxf(absf(x), absf(z)) - layout.arena.half_extent
			# Yürünemeyen sınır, vadiyi çeviren yamaç olarak görünür.
			var y := terrain.height(x, z) + maxf(0.0, outside) * 1.1
			var tint := Color(0.17, 0.19, 0.15).lerp(Color(0.23, 0.21, 0.18), clampf(y * 0.18 + 0.4, 0.0, 1.0))
			if outside > 0.0:
				tint = Color(0.16, 0.17, 0.17)
			for place in layout.places:
				var distance := Vector2(x - place.position.x, z - place.position.z).length()
				tint = tint.lerp(Color(0.25, 0.22, 0.18), 0.6 * (1.0 - smoothstep(place.radius * 0.5, place.radius, distance)))
			tool.set_color(tint / GROUND_TONE)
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
	material.roughness = 0.95
	ground.material_override = material
	add_child(ground)


func _add_light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _materials[color]
	part.position = at
	parent.add_child(part)
	return part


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
