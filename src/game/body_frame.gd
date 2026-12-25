class_name BodyFrame
extends RefCounted
## Modeli, hareketin beklediği düğümlerle açar (docs/ART_GUIDE.md "Karakter"). Ayrı parçalı model olduğu gibi gelir. İskeletli modelin
## düğümleri burada boş kurulur: hareket kodu onları oynatır, SkinRig kemikleri peşlerinden götürür; sert zırh, saç ve silah da onlara takılır.
## Böylece modelin iskeletli olup olmadığını çizim kodunun gerisi bilmez.

const SIDES: Array[String] = ["L", "R"]


static func skeleton_of(model: Node) -> Skeleton3D:
	var found := model.find_children("*", "Skeleton3D", true, false)
	return null if found.is_empty() else found[0]


## İki ayaklı: Body, UpperArm_* ve Forearm_* düğümleri olan kök.
static func open(scene: PackedScene) -> Node3D:
	var model: Node3D = scene.instantiate()
	var skeleton := skeleton_of(model)
	if skeleton == null:
		return model
	var root := Node3D.new()
	root.name = model.name
	var body := _add(root, root, "Body", Vector3.ZERO, false)
	for part: String in ["Head", "Torso", "Cape", "Shoulder_L", "Shoulder_R"]:
		_add(root, body, part)
	_add(root, body.get_node("Head"), "Armor_Head")
	_add(root, body.get_node("Torso"), "Armor_Torso")
	for i in 2:
		var side := SIDES[i]
		_add(root, _add(root, body, "Leg_" + side, Vector3(0.135 * (2 * i - 1), BodyMotion.HIP.y, 0)), "Armor_Legs_" + side)
		_add(root, root, "UpperArm_" + side)
		_add(root, _add(root, root, "Forearm_" + side), "Armor_Arms_" + side)
	SkinRig.new(root, model, skeleton, _key_of(scene))
	return root


## Dört ayaklı: Leg_1..4, Neck ve Saddle düğümleri olan kök.
static func open_hoofed(scene: PackedScene) -> Node3D:
	var model: Node3D = scene.instantiate()
	var skeleton := skeleton_of(model)
	if skeleton == null:
		return model
	var root := Node3D.new()
	root.name = model.name
	var rig := SkinRig.new(root, model, skeleton, _key_of(scene))
	for part: String in SkinRig.HOOFED:
		_add(root, root, part, rig.rest_place(part))
	_add(root, root, "Saddle")
	return root


## Takımın bir parçasının ağı. path Body'ye göredir (FighterView.GEAR_PARTS); iskeletli takımda yalnızca son adı aranır.
static func gear_mesh(gear: Node3D, path: String) -> Mesh:
	var part := gear.get_node("Body").get_node(path) if skeleton_of(gear) == null else gear.find_child(path.get_file(), true, false)
	return (part as MeshInstance3D).mesh


static func _add(root: Node3D, parent: Node3D, name: String, at: Vector3 = Vector3.ZERO, has_mesh: bool = true) -> Node3D:
	var part: Node3D = MeshInstance3D.new() if has_mesh else Node3D.new()
	part.name = name
	part.position = at
	parent.add_child(part)
	part.owner = root
	return part


static func _key_of(scene: PackedScene) -> String:
	return scene.resource_path.get_file().get_basename()
