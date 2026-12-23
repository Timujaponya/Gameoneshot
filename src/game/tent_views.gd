class_name TentViews
extends Node3D
## Oyuncu kampları (B16 Kamp): çadır, yatak, sandık, ateş. Yanan ateşin ışığı ve dumanı uzaktan görünür.
## Modeller geçici şekildir (ASSETS_TODO.md).

const CANVAS := Color(0.3, 0.25, 0.18)
const CANVAS_OLD := Color(0.2, 0.19, 0.17)
const WOOD := Color(0.24, 0.17, 0.11)
const FIRE_AT := Vector3(0, 0, 0.9)

var _views: Dictionary[int, Node3D] = {}
var _looks: Dictionary[int, bool] = {}
var _time := 0.0


func show_tents(tents: Dictionary[int, Campsites.Tent], delta: float) -> void:
	_time += delta
	for id: int in _views.keys():
		if not tents.has(id) or tents[id].is_abandoned != _looks[id]:
			_views[id].queue_free()
			_views.erase(id)
	for id in tents:
		var tent := tents[id]
		if not _views.has(id):
			_views[id] = _build(tent.is_abandoned)
			_looks[id] = tent.is_abandoned
			add_child(_views[id])
			_views[id].position = tent.position
			_views[id].rotation.y = tent.yaw
		var fire: Node3D = _views[id].get_node("Fire")
		fire.visible = tent.is_burning()
		var light: OmniLight3D = fire.get_node("Light")
		light.light_energy = 2.6 + 0.5 * sin(_time * 11.0 + id) + 0.3 * sin(_time * 23.0)
		for i in 5:
			var puff: MeshInstance3D = fire.get_node("Smoke%d" % i)
			var rise := fposmod(_time * 0.14 + i * 0.2, 1.0)
			puff.position = Vector3(rise * 2.4, 1.2 + rise * 16.0, 0)
			puff.scale = Vector3.ONE * (0.45 + rise * 2.4)
			puff.transparency = 0.2 + 0.75 * rise


func _build(is_old: bool) -> Node3D:
	var root := Node3D.new()
	var cloth := PrismMesh.new()
	cloth.size = Vector3(2.2, 0.9 if is_old else 1.45, 2.0)
	_add(root, cloth, Vector3(0, cloth.size.y * 0.5, -0.9), CANVAS_OLD if is_old else CANVAS)
	_add(root, _box(Vector3(0.7, 0.08, 1.5)), Vector3(-0.55, 0.05, 0.55), Color(0.27, 0.2, 0.16))
	_add(root, _box(Vector3(0.62, 0.42, 0.42)), Vector3(1.1, 0.21, 0.35), WOOD)
	_add(root, _box(Vector3(0.66, 0.07, 0.46)), Vector3(1.1, 0.44, 0.35), WOOD.lightened(0.12))
	for i in 6:
		_add(root, _box(Vector3(0.16, 0.13, 0.16)), FIRE_AT + Vector3(cos(i * PI / 3), 0, sin(i * PI / 3)) * 0.34 + Vector3.UP * 0.06, Color(0.25, 0.25, 0.26))
	var fire := Node3D.new()
	fire.name = "Fire"
	root.add_child(fire)
	for i in 3:
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = 0.17 - i * 0.03
		flame.height = 0.6 - i * 0.12
		flame.radial_segments = 6
		_glow(_add(fire, flame, FIRE_AT + Vector3(0.12 * (i - 1), 0.36, 0.07 * (i % 2)), Color.WHITE), Color(1.0, 0.5 + i * 0.14, 0.16))
	for i in 5:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 8
		ball.rings = 4
		var puff := _add(fire, ball, Vector3.ZERO, Color.WHITE)
		puff.name = "Smoke%d" % i
		var smoke := StandardMaterial3D.new()
		smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.albedo_color = Color(0.3, 0.31, 0.32, 0.6)
		puff.material_override = smoke
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = FIRE_AT + Vector3.UP * 1.0
	light.light_color = Color(1.0, 0.6, 0.3)
	light.omni_range = 11.0
	fire.add_child(light)
	return root


static func _glow(part: MeshInstance3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	part.material_override = material


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
