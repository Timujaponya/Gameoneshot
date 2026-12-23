class_name WeaponProps
extends RefCounted
## Yay ve kalkan: modele kodla oynayan parçaları ekler.

const BOW := preload("res://assets/models/wpn_bow.glb")
const ARROW := preload("res://assets/models/wpn_arrow.glb")
const ARROW_LENGTH := 0.72
const SHIELD := preload("res://assets/models/wpn_shield_round.glb")
const SHIELD_RADIUS := 0.4

const WOOD := Color(0.36, 0.24, 0.14)
const IRON := Color(0.42, 0.43, 0.46)
const STRING_REACH := 0.62


## Kabza ortada, kollar ∓Z boyunca, kiriş +Y tarafında. Kiriş ve ok çekişle oynadığı için modelde değil, buradadır.
static func bow() -> Node3D:
	var root: Node3D = BOW.instantiate()
	add_string(root)
	return root


static func add_string(root: Node3D) -> void:
	for side: int in [-1, 1]:
		add_box(root, Vector3(0.008, 0.008, 1.0), Vector3.ZERO, Color(0.8, 0.77, 0.68)).name = "String%d" % side
	var arrow := Node3D.new()
	arrow.name = "Arrow"
	root.add_child(arrow)
	# Okun ucu modelde -Z'ye, burada -Y'ye bakar.
	var model: Node3D = ARROW.instantiate()
	model.rotation.x = -PI / 2
	arrow.add_child(model)
	pull(root, 0.0, false)


## Kirişi ve oku çekişe göre yerleştirir; nock kabzadan geriye uzaklıktır.
static func pull(root: Node3D, draw: float, has_arrow: bool) -> void:
	var nock := Vector3(0, 0.2 + 0.42 * draw, 0)
	for side: float in [-1.0, 1.0]:
		var end := Vector3(0, 0.2, STRING_REACH * side)
		var half: Node3D = root.get_node("String%d" % int(side))
		var along := nock - end
		half.transform = Transform3D(Basis.looking_at(along.normalized(), Vector3.RIGHT)
				* Basis.from_scale(Vector3(1, 1, along.length())), (nock + end) * 0.5)
	var arrow: Node3D = root.get_node("Arrow")
	arrow.visible = has_arrow
	arrow.position = nock + Vector3(0, -0.36, 0)


## Yüzü -Z'ye bakan yuvarlak kalkan.
static func shield(radius: float) -> Node3D:
	var root := Node3D.new()
	var model: Node3D = SHIELD.instantiate()
	model.scale = Vector3.ONE * radius / SHIELD_RADIUS
	root.add_child(model)
	return root


static func add_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add_mesh(parent, mesh, at, color)


static func add_mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	material.metallic = 0.5 if color == IRON else 0.0
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
