class_name WeaponProps
extends RefCounted
## Modeli henüz olmayan silahların geçici şekilleri (ASSETS_TODO.md): yay, kalkan, taret.

const WOOD := Color(0.36, 0.24, 0.14)
const IRON := Color(0.42, 0.43, 0.46)
const STRING_REACH := 0.62


## Kabza ortada, kollar ∓Z boyunca, kiriş +Y tarafında.
static func bow() -> Node3D:
	var root := Node3D.new()
	add_box(root, Vector3(0.045, 0.045, 0.24), Vector3.ZERO, WOOD.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		var limb := add_box(root, Vector3(0.035, 0.03, 0.34), Vector3(0, 0.035, 0.27 * side), WOOD)
		limb.rotation.x = -0.25 * side
		var tip := add_box(root, Vector3(0.028, 0.024, 0.24), Vector3(0, 0.13, 0.52 * side), WOOD)
		tip.rotation.x = -0.6 * side
		add_box(root, Vector3(0.008, 0.008, 1.0), Vector3.ZERO, Color(0.8, 0.77, 0.68)).name = "String%d" % int(side)
	var arrow := add_box(root, Vector3(0.016, 0.72, 0.016), Vector3.ZERO, Color(0.55, 0.45, 0.3))
	arrow.name = "Arrow"
	add_box(arrow, Vector3(0.03, 0.07, 0.03), Vector3(0, -0.37, 0), IRON)
	pull(root, 0.0, false)
	return root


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
	for layer: Array in [[radius, 0.05, 0.0, IRON], [radius * 0.88, 0.06, -0.01, WOOD], [radius * 0.24, 0.12, -0.03, IRON]]:
		var disc := CylinderMesh.new()
		disc.top_radius = layer[0]
		disc.bottom_radius = layer[0]
		disc.height = layer[1]
		var part := add_mesh(root, disc, Vector3(0, 0, layer[2]), layer[3])
		part.rotation.x = PI / 2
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
