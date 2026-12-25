class_name AssetCheck
extends RefCounted
## Gelen bir asset yerine geçeceği dosyanın işini görür mü (docs/ART_GUIDE.md "Asset değiştirme"): ölçü, yön, parça ve malzeme adı,
## üçgen, kemik. Modellerin beklenen hâli data/look/specs.json'dadır; hem tools/check_asset.sh hem test_assets.gd bunu kullanır.
## Bulgu "hata" ile başlarsa oyun bozulur ya da rehbere uymaz, "uyarı" ise bakılması gerekendir.

const SPECS := "res://data/look/specs.json"
const TRIANGLES: Dictionary[String, int] = {"chr": 8000, "gear": 8000, "wpn": 1500, "prop": 1000}
## Kutunun bir kenarı boyunun bu kadarı oynayabilir, en az SLACK_M.
const SLACK := 0.15
const SLACK_M := 0.05
const TIP_M := 0.03
## Pivotu parçanın döndüğü yer olan düğümler.
const PIVOT_M := 0.03
const TEXTURE_MAX := 2048
const FILE_MAX := 5 * 1024 * 1024
## İskelet bunlarsız bağlanmaz.
const BONES: Array[String] = ["Hips", "Head", "UpperArm_L", "UpperArm_R", "LowerArm_L", "LowerArm_R", "Hand_L", "Hand_R",
		"UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R"]
## Dizilen parça komşusuyla birleşir, ölçüsü kesindir.
const TILED: Array[String] = ["prop_city_", "prop_isle_edge_", "prop_domain_"]
const ZONES: Array[String] = ["mat_head_", "mat_torso_", "mat_arms_", "mat_legs_"]


static func specs() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SPECS))["models"]


## Dosya name'in yerine geçebilir mi. spec boşsa yalnızca türün genel sınırlarına bakılır.
static func model(scene: PackedScene, name: String, spec: Dictionary) -> PackedStringArray:
	if scene == null:
		return ["hata: GLB açılamadı"]
	var root := scene.instantiate()
	var found: PackedStringArray = []
	var limit: int = spec.get("triangles", TRIANGLES.get(name.get_slice("_", 0), TRIANGLES["prop"]))
	var count := triangles(root)
	if count == 0:
		found.append("hata: içinde ağ yok")
	elif count > limit:
		found.append("hata: %d üçgen, sınır %d" % [count, limit])
	found.append_array(_surfaces(root))
	for wrong in root.find_children("*", "Light3D", true, false) + root.find_children("*", "Camera3D", true, false):
		found.append("uyarı: %s ışık ya da kamera, dışa aktarılmamalı" % wrong.name)
	var skeleton := BodyFrame.skeleton_of(root)
	if skeleton:
		found.append_array(_skinned(scene, root, skeleton, name, spec))
	elif not spec.is_empty():
		found.append_array(_jointed(root, name, spec))
	if not spec.is_empty():
		found.append_array(_materials(root, spec))
	root.free()
	return found


static func texture(image: Texture2D, name: String) -> PackedStringArray:
	if image == null:
		return ["hata: %s okunamadı" % name]
	var size := Vector2i(image.get_size())
	if size.x > TEXTURE_MAX or size.y > TEXTURE_MAX:
		return ["hata: %s %dx%d, en çok %d" % [name, size.x, size.y, TEXTURE_MAX]]
	if nearest_po2(size.x) != size.x or nearest_po2(size.y) != size.y:
		return ["uyarı: %s %dx%d, kenarı 2'nin kuvveti değil" % [name, size.x, size.y]]
	return []


static func triangles(root: Node) -> int:
	var count := 0
	for part in _meshes(root):
		count += part.mesh.get_faces().size() / 3
	return count


## Şimdiki modelin kaydı. Kodda adı geçen düğüm ve malzemeler zorunludur, ötekiler serbesttir.
static func spec_of(scene: PackedScene, name: String, code: String) -> Dictionary:
	var root := scene.instantiate()
	var box := _box(root)
	var limit: int = TRIANGLES.get(name.get_slice("_", 0), TRIANGLES["prop"])
	var spec := {"min": _list(box.position), "max": _list(box.end), "triangles": maxi(limit, ceili(triangles(root) / 500.0) * 500)}
	var nodes := {}
	for node: Node in root.find_children("*", "Node3D", true, false):
		if _is_in_code(node.name, code):
			nodes[str(root.get_path_to(node))] = _list((node as Node3D).position)
	if not nodes.is_empty():
		spec["nodes"] = nodes
	var materials: Array[String] = []
	for material in _all_materials(root):
		if '"%s"' % material.resource_name in code and material.resource_name not in materials:
			materials.append(material.resource_name)
	if not materials.is_empty():
		spec["materials"] = materials
	if _all_materials(root).any(_is_zoned):
		spec["zoned"] = true
	root.free()
	return spec


## Çizim kodunun bütünü, adların arandığı yer.
static func code() -> String:
	var text := ""
	var folders: Array[String] = ["res://src/game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				text += FileAccess.get_file_as_string(folder.path_join(file))
	return text


## "Leg_L" kodda "Leg_" + yan diye geçer; sondaki yan ve sayı atılıp aranır.
static func _is_in_code(name: String, code: String) -> bool:
	var stem := name
	var cut := name.rfind("_")
	if cut > 0 and (name.substr(cut + 1) in BodyFrame.SIDES or name.substr(cut + 1).is_valid_int()):
		stem = name.left(cut + 1)
	return '"' + stem in code or "/" + stem in code


static func _jointed(root: Node, name: String, spec: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = []
	var nodes: Dictionary = spec.get("nodes", {})
	for path: String in nodes:
		var node := root.get_node_or_null(path) as Node3D
		if node == null:
			found.append("hata: %s düğümü yok" % path)
		elif node.position.distance_to(_vector(nodes[path])) > PIVOT_M:
			found.append("hata: %s pivotu %s, beklenen %s" % [path, node.position, _vector(nodes[path])])
	for node: Node3D in root.find_children("*", "Node3D", true, false):
		if not node.transform.basis.is_equal_approx(Basis.IDENTITY):
			found.append("uyarı: %s dönük ya da ölçekli, dışa aktarmadan önce uygulanmalı" % node.name)
	var box := _box(root)
	var low := _vector(spec["min"])
	var high := _vector(spec["max"])
	var tiled := TILED.any(func(start: String) -> bool: return name.begins_with(start))
	for axis in 3:
		var slack := SLACK_M if tiled else maxf(SLACK_M, (high[axis] - low[axis]) * SLACK)
		# Namlunun ucu kuraldaki boya denk gelir (blade_length).
		var tip := TIP_M if name.begins_with("wpn_") and axis == 2 else slack
		if absf(box.position[axis] - low[axis]) > tip or absf(box.end[axis] - high[axis]) > slack:
			found.append("hata: %s ekseninde %.2f – %.2f m, beklenen %.2f – %.2f m (pay %.2f)" % ["xyz"[axis], box.position[axis], box.end[axis],
					low[axis], high[axis], slack])
	return found


static func _skinned(scene: PackedScene, root: Node, skeleton: Skeleton3D, name: String, spec: Dictionary) -> PackedStringArray:
	var nodes: Dictionary = spec.get("nodes", {})
	var found: PackedStringArray = []
	if name.begins_with("gear_"):
		for path: String in nodes:
			if "Armor_" in path and root.find_child(path.get_file(), true, false) == null:
				found.append("hata: %s ağı yok" % path.get_file())
		return found
	var notes: Dictionary = LookBook.section("rigs", "models").get(name, {})
	var bones := SkinRig.bones_of(skeleton, notes.get("bones", {}))
	var hoofed := nodes.has("Leg_1") or nodes.has("Body/Leg_1")
	if not hoofed and not spec.is_empty() and not nodes.has("Body"):
		return ["hata: %s kımıldamayan bir model, iskeletle değişmez" % name]
	for job: String in ["Leg_1", "Leg_2", "Leg_3", "Leg_4"] if hoofed else BONES:
		if not bones.has(job):
			found.append("hata: %s kemiği bulunamadı (adı farklıysa data/look/rigs.json'a bones yazılır)" % job)
	if hoofed or not found.is_empty():
		return found
	var frame := BodyFrame.open(scene)
	var rig := SkinRig.of(frame)
	var hip := rig.rest_place("UpperLeg_L").y
	if absf(hip / BodyMotion.HIP.y - 1.0) > SLACK:
		found.append("hata: kalça %.2f m yüksekte, beklenen %.2f m; ölçü ya da kök yanlış" % [hip, BodyMotion.HIP.y])
	var hand := rig.rest_place("Hand_L")
	var arm := hand - rig.rest_place("UpperArm_L")
	if absf(arm.y) > absf(arm.x) * 0.5:
		found.append("uyarı: kol yana açık değil; dinlenme duruşu T olmalı")
	for part in rig.parts():
		if part.skin == null:
			found.append("uyarı: %s iskelete bağlı değil" % part.name)
	var known: PackedStringArray = []
	for player: AnimationPlayer in root.find_children("*", "AnimationPlayer", true, false):
		known.append_array(player.get_animation_list())
	if not known.is_empty():
		print("  klipler: ", ", ".join(known))
	frame.free()
	return found


static func _materials(root: Node, spec: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = []
	var names := _all_materials(root).map(func(material: Material) -> String: return material.resource_name)
	for name: String in spec.get("materials", []):
		if name not in names:
			found.append("uyarı: %s malzemesi yok; oyun onu boyuyor" % name)
	if spec.has("zoned") and not _all_materials(root).any(_is_zoned):
		found.append("uyarı: malzeme adları bölgeli değil (%s*); vuruş parlaması bütün bedende görünür" % "*, ".join(ZONES))
	return found


static func _surfaces(root: Node) -> PackedStringArray:
	var found: PackedStringArray = []
	var seen: Array[Material] = []
	for part in _meshes(root):
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i)
			if material == null:
				found.append("hata: %s malzemesiz" % part.name)
			elif material not in seen:
				seen.append(material)
				if material is BaseMaterial3D and (material as BaseMaterial3D).albedo_texture:
					found.append_array(texture((material as BaseMaterial3D).albedo_texture, material.resource_name))
	return found


static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh:
			found.append(part)
	if root is MeshInstance3D and (root as MeshInstance3D).mesh:
		found.append(root)
	return found


static func _all_materials(root: Node) -> Array[Material]:
	var found: Array[Material] = []
	for part in _meshes(root):
		for i in part.mesh.get_surface_count():
			if part.get_active_material(i):
				found.append(part.get_active_material(i))
	return found


static func _is_zoned(material: Material) -> bool:
	return ZONES.any(func(start: String) -> bool: return material.resource_name.begins_with(start))


static func _box(root: Node) -> AABB:
	var box := AABB()
	var is_first := true
	for part in _meshes(root):
		var at := Transform3D.IDENTITY
		var node: Node = part
		while node and node != root:
			at = (node as Node3D).transform * at
			node = node.get_parent()
		box = at * part.get_aabb() if is_first else box.merge(at * part.get_aabb())
		is_first = false
	return box


static func _list(at: Vector3) -> Array:
	return [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]


static func _vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])
