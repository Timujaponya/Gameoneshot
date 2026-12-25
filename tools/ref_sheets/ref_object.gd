class_name RefObject
extends RefCounted
## Savaşçı olmayan referans modeli: silah, tek yapı ya da parçalardan dizilen yapı. assets.json "object":
## {"glb": ad} | {"weapon": WeaponProps anahtarı} | {"parts": [[ad, [x, y, z], yaw°], ...]} | {"town": [[görünüş, [x, z], [en, boy, derinlik], yaw°, biyom], ...]}

## Hazır parçaların hangisinin basıldığını da tutan MeshKit.
class Tally:
	extends MeshKit
	var used: Dictionary[String, bool] = {}

	func stamp(name: String, at: Transform3D) -> void:
		used[name] = true
		super(name, at)


## Kurulan düğüm; parts'a kullanılan model dosyalarının adları yazılır.
static func build(asset: Dictionary, parts: Array[String] = []) -> Node3D:
	var made: Dictionary = asset.object
	var root := Node3D.new()
	if made.has("weapon"):
		root.add_child(WeaponProps.weapon(made.weapon))
	elif made.has("glb"):
		_add(root, made.glb, Vector3.ZERO, 0.0, parts)
	elif made.has("parts"):
		for one: Array in made.parts:
			_add(root, one[0], Vector3(one[1][0], one[1][1], one[1][2]), one[2], parts)
	else:
		var tally: Dictionary[String, bool] = {}
		for one: Array in made.town:
			var kit := Tally.new()
			var box := CombatArena.Box.new()
			box.look = one[0]
			box.size = Vector3(one[2][0], one[2][1], one[2][2])
			box.center = Vector3(one[1][0], box.size.y * 0.5 - RegionView.SUNK, one[1][1])
			box.yaw = deg_to_rad(one[3])
			TownKit.new(kit, HouseStyle.of(one[4])).add(box)
			root.add_child(kit.build())
			tally.merge(kit.used)
		parts.append_array(tally.keys())
	for name: String in asset.get("also", []):
		parts.append(name)
	parts.sort()
	return root


static func _add(root: Node3D, name: String, at: Vector3, yaw: float, parts: Array[String]) -> void:
	var model: Node3D = LookBook.model(name).instantiate()
	# Seyrek eş ayrıntılı ağın üstüne biner.
	for far in model.find_children("Far", "MeshInstance3D", true, false):
		far.free()
	root.add_child(model)
	model.position = at
	model.rotation.y = deg_to_rad(yaw)
	if name not in parts:
		parts.append(name)


## Çizilen ağlar (gölge ağı sayılmaz).
static func meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if node is MeshInstance3D and node.mesh:
		found.append(node)
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if part.mesh and part.name != MeshKit.SHADE:
			found.append(part)
	return found


static func box_of(parts: Array[MeshInstance3D]) -> AABB:
	var box := AABB()
	var is_first := true
	for part in parts:
		for corner in part.mesh.get_faces():
			var at := part.global_transform * corner
			if is_first:
				box = AABB(at, Vector3.ZERO)
				is_first = false
			box = box.expand(at)
	return box


static func triangles_of(parts: Array[MeshInstance3D]) -> int:
	var count := 0
	for part in parts:
		count += part.mesh.get_faces().size() / 3
	return count
