class_name WeaponProps
extends RefCounted
## Yay ve kalkan: modele kodla oynayan parçaları ekler.

const BOW := preload("res://assets/models/wpn_bow.glb")
const ARROW := preload("res://assets/models/wpn_arrow.glb")
const ARROW_LENGTH := 0.72
const SHIELD := preload("res://assets/models/wpn_shield_round.glb")
const SHIELD_RADIUS := 0.4

const ROCK := preload("res://assets/models/prop_rock.glb")

const LIGHT_CROSSBOW := preload("res://assets/models/wpn_crossbow_light.glb")
const HEAVY_CROSSBOW := preload("res://assets/models/wpn_crossbow_heavy.glb")
const BOLT := preload("res://assets/models/wpn_bolt.glb")
const STRING_REACH := 0.62


## Kabzası sıfırda, ucu -Z'de duran silah modeli; bilinmeyende null.
static func weapon(key: String) -> Node3D:
	if key == "bow":
		return bow()
	if key.ends_with("crossbow"):
		return crossbow(key == "heavy_crossbow")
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


## Kundak -Z boyunca, kabza sıfırda, kollar yanlarda. Kiriş ve cıvata modelde değildir; onları cock() oynatır.
static func crossbow(is_heavy: bool) -> Node3D:
	var root: Node3D = (HEAVY_CROSSBOW if is_heavy else LIGHT_CROSSBOW).instantiate()
	var size := 1.25 if is_heavy else 1.0
	for side: int in [-1, 1]:
		add_box(root, Vector3(0.008, 0.008, 1.0), Vector3.ZERO, Color(0.8, 0.77, 0.68)).name = "Cord%d" % side
	var bolt: Node3D = BOLT.instantiate()
	bolt.name = "Bolt"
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
	bolt.position = nock + Vector3(0, 0.005, -0.2)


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
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
