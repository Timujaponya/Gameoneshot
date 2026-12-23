class_name RegionView
extends Node3D
## Bölgenin görünümü: arazi, ağaç, kaya, yapı, ruh taşı. Yer ve ölçü kurallardan gelir; modeller geçicidir
## (ASSETS_TODO.md).

const STEP := 2.0

const COLORS: Dictionary[String, Color] = {
	"stone": Color(0.25, 0.26, 0.26), "rock": Color(0.23, 0.24, 0.24), "wood": Color(0.2, 0.15, 0.11),
	"house": Color(0.27, 0.24, 0.21), "ruin": Color(0.29, 0.29, 0.3), "pillar": Color(0.34, 0.34, 0.35),
	"bind": Color(0.2, 0.25, 0.3), "tree": Color(0.14, 0.11, 0.09),
}

var _materials: Dictionary[Color, StandardMaterial3D] = {}


func build(layout: RegionLayout) -> void:
	if layout.arena.terrain:
		_build_terrain(layout)
	for box in layout.arena.boxes:
		_build_box(box)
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
	var ground := -box.size.y * 0.5 + 0.4
	match box.look:
		"tree":
			_add(holder, _cylinder(0.12, 0.3, box.size.y), Vector3.ZERO, COLORS["tree"])
			for i in 3:
				var width := 1.9 - i * 0.5
				var crown := _cylinder(0.0, width, 2.2)
				_add(holder, crown, Vector3(0, box.size.y * 0.5 - 2.2 + i * 1.25, 0), Color(0.1, 0.14, 0.11).lightened(i * 0.03))
		"house":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["house"])
			var roof := PrismMesh.new()
			roof.size = Vector3(box.size.x + 0.8, 1.8, box.size.z + 0.8)
			_add(holder, roof, Vector3(0, box.size.y * 0.5 + 0.9, 0), Color(0.17, 0.12, 0.1))
			_add(holder, _box(Vector3(1.0, 1.9, 0.1)), Vector3(0, ground + 0.95, box.size.z * 0.5 + 0.03), Color(0.12, 0.08, 0.06))
		"bind":
			_add(holder, _box(box.size), Vector3.ZERO, COLORS["bind"])
			var rune := StandardMaterial3D.new()
			rune.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rune.albedo_color = Color(0.55, 0.78, 0.9)
			var mark := _add(holder, _box(Vector3(0.16, 1.1, box.size.z + 0.04)), Vector3(0, 0.3, 0), Color.WHITE)
			mark.material_override = rune
			_add_light(box.center + Vector3.UP * 1.8, Color(0.5, 0.75, 0.95), 1.6, 9.0)
		"rock":
			var rock := SphereMesh.new()
			rock.radius = 0.5
			rock.height = 1.0
			rock.radial_segments = 7
			rock.rings = 4
			# Kürenin köşeleri kutununkini biraz aşar; yürürken kayanın içine girilmez.
			_add(holder, rock, Vector3.ZERO, COLORS["rock"]).scale = box.size * Vector3(1.25, 1.1, 1.25)
		_:
			_add(holder, _box(box.size), Vector3.ZERO, COLORS.get(box.look, COLORS["stone"]))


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
			tool.set_color(tint)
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
