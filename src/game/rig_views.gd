class_name RigViews
extends Node3D
## Asılı halatlar, taşınır köprüler (10.10) ve işaret taşları (10.17). Modeller geçici şekildir (ASSETS_TODO.md).

const ROPE := Color(0.42, 0.34, 0.22)
const WOOD := Color(0.27, 0.19, 0.12)
const STONE := Color(0.42, 0.42, 0.4)
const IRON := Color(0.33, 0.34, 0.37)

var _views: Dictionary[int, Node3D] = {}


func show_rigs(rigs: Dictionary[int, Rigs.Rig]) -> void:
	for id: int in _views.keys():
		if not rigs.has(id):
			_views[id].queue_free()
			_views.erase(id)
	for id in rigs:
		if not _views.has(id):
			_views[id] = _build(rigs[id])
			add_child(_views[id])
			_views[id].position = rigs[id].position
			_views[id].rotation.y = rigs[id].yaw


func _build(rig: Rigs.Rig) -> Node3D:
	var root := Node3D.new()
	if rig.kind == Rigs.Kind.ROPE:
		var line := CylinderMesh.new()
		line.top_radius = 0.03
		line.bottom_radius = 0.03
		line.height = rig.length + 0.1
		_add(root, line, Vector3(0, rig.length * 0.5, -0.4), ROPE)
		for i in ceili(rig.length / 0.8):
			_add(root, _box(Vector3(0.1, 0.09, 0.1)), Vector3(0, 0.4 + i * 0.8, -0.4), ROPE.darkened(0.2))
		_add(root, _box(Vector3(0.5, 0.07, 0.07)), Vector3(0, rig.length + 0.05, -0.55), IRON)
		_add(root, _box(Vector3(0.07, 0.07, 0.5)), Vector3(0, rig.length + 0.05, -0.65), IRON)
		return root
	if rig.kind == Rigs.Kind.SIGN:
		# Üst üste taşlar ve gösterdiği yöne dizilmiş ok.
		for i in 4:
			_add(root, _box(Vector3(0.42 - i * 0.09, 0.13, 0.36 - i * 0.08)), Vector3(0.02 * sin(i * 2.0), 0.06 + i * 0.13, 0), STONE.darkened(0.08 * (i % 2)))
		for spot: Vector2 in [Vector2(0, -0.4), Vector2(0, -0.6), Vector2(0, -0.8), Vector2(-0.14, -0.66), Vector2(0.14, -0.66)]:
			_add(root, _box(Vector3(0.12, 0.08, 0.12)), Vector3(spot.x, 0.04, spot.y), STONE.lightened(0.2))
		return root
	var width: float = Balance.list("rigs.bridge_size")[0]
	for side: float in [-1.0, 1.0]:
		_add(root, _box(Vector3(0.12, 0.2, rig.length + 0.6)), Vector3(side * width * 0.46, -0.06, -rig.length * 0.5), WOOD.darkened(0.25))
	for i in floori((rig.length + 0.6) / 0.4):
		_add(root, _box(Vector3(width, 0.06, 0.32)), Vector3(0, 0.03, 0.1 - i * 0.4), WOOD.lightened(0.06 * sin(i * 2.1)))
	return root


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	made.material_override = material
	parent.add_child(made)
