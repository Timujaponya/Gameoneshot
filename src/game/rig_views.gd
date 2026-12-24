class_name RigViews
extends Node3D
## Asılı halatlar, taşınır köprüler (10.10) ve işaret taşları (10.17).

const ROPE := Color(0.42, 0.34, 0.22)
const HOOK := preload("res://assets/models/prop_rope_hook.glb")
const BRIDGE := preload("res://assets/models/prop_bridge.glb")
const CAIRN := preload("res://assets/models/prop_cairn.glb")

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
		var hook: Node3D = HOOK.instantiate()
		root.add_child(hook)
		hook.position = Vector3(0, rig.length + 0.05, -0.45)
	else:
		root.add_child((CAIRN if rig.kind == Rigs.Kind.SIGN else BRIDGE).instantiate())
	LookPaint.dress(root)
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
