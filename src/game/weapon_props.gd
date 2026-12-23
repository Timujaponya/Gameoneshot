class_name WeaponProps
extends RefCounted
## Yay ve kalkan: modele kodla oynayan parçaları ekler.

const BOW := preload("res://assets/models/wpn_bow.glb")
const ARROW := preload("res://assets/models/wpn_arrow.glb")
const ARROW_LENGTH := 0.72
const SHIELD := preload("res://assets/models/wpn_shield_round.glb")
const SHIELD_RADIUS := 0.4

const ROCK := preload("res://assets/models/prop_rock.glb")

const WOOD := Color(0.36, 0.24, 0.14)
const IRON := Color(0.42, 0.43, 0.46)
const STRING_REACH := 0.62


## Kabzası sıfırda, ucu -Z'de duran silah modeli; bilinmeyende null. Dal geçici şekildir (ASSETS_TODO.md).
static func weapon(key: String) -> Node3D:
	if key == "bow":
		return bow()
	if key.ends_with("crossbow"):
		return crossbow(key == "heavy_crossbow")
	if key == "branch":
		var root := Node3D.new()
		var stick := CylinderMesh.new()
		stick.top_radius = 0.045
		stick.bottom_radius = 0.026
		stick.height = 1.0
		add_mesh(root, stick, Vector3(0, 0, -0.35), WOOD).rotation.x = -PI / 2
		var twig := CylinderMesh.new()
		twig.top_radius = 0.008
		twig.bottom_radius = 0.018
		twig.height = 0.22
		add_mesh(root, twig, Vector3(0.07, 0.02, -0.55), WOOD).rotation = Vector3(-PI / 2, -0.7, 0)
		return root
	if key == "rock":
		var root := Node3D.new()
		var rock: Node3D = ROCK.instantiate()
		rock.scale = Vector3(0.19, 0.16, 0.21)
		rock.position.z = -0.1
		root.add_child(rock)
		return root
	if not FighterView.WEAPONS.has(key):
		return null
	return (FighterView.WEAPONS[key][0] as PackedScene).instantiate()


## Geçici şekil (ASSETS_TODO.md): kundak -Z boyunca, kabza sıfırda, kollar yanlarda. cock() kirişi ve cıvatayı oynatır.
static func crossbow(is_heavy: bool) -> Node3D:
	var root := Node3D.new()
	var size := 1.25 if is_heavy else 1.0
	add_box(root, Vector3(0.055, 0.07, 0.78) * size, Vector3(0, 0, -0.14 * size), WOOD)
	add_box(root, Vector3(0.05, 0.13, 0.16) * size, Vector3(0, -0.04, 0.22 * size), WOOD)
	add_box(root, Vector3(0.1, 0.05, 0.05) * size, Vector3(0, 0.01, -0.5 * size), IRON)
	for side: float in [-1.0, 1.0]:
		var limb := add_box(root, Vector3(0.36, 0.035, 0.045) * size, Vector3(0.17 * side, 0.02, -0.46) * size, IRON if is_heavy else WOOD)
		limb.rotation.y = -0.35 * side
		add_box(root, Vector3(0.008, 0.008, 1.0), Vector3.ZERO, Color(0.8, 0.77, 0.68)).name = "Cord%d" % int(side)
	var bolt := Node3D.new()
	bolt.name = "Bolt"
	bolt.add_child(ARROW.instantiate())
	bolt.scale = Vector3.ONE * 0.6
	root.add_child(bolt)
	root.set_meta(&"size", size)
	cock(root, 0.0, false)
	return root


static func cock(root: Node3D, part: float, has_bolt: bool) -> void:
	var size: float = root.get_meta(&"size")
	var nock := Vector3(0, 0.045, lerpf(-0.36, -0.08, part)) * size
	for side: float in [-1.0, 1.0]:
		var end := Vector3(0.33 * side, 0.02, -0.4) * size
		var along := nock - end
		(root.get_node("Cord%d" % int(side)) as Node3D).transform = Transform3D(
				Basis.looking_at(along.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, along.length())), (nock + end) * 0.5)
	var bolt: Node3D = root.get_node("Bolt")
	bolt.visible = has_bolt
	bolt.position = nock + Vector3(0, 0.005, -0.21)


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
