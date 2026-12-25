class_name SkinnedModel
extends RefCounted
## Denemeler için iskeletli model: oyundaki ayrı parçalı gezgini tek iskelete diker, GLB'ye yazıp geri okur. Bilerek başka
## kaynaktan gelmiş gibidir: Mixamo kemik adları, santimetre ölçeği, önü +Z, kolları yana açık, kendi klipleri olan bir dosya.

const CM := 100.0
## Kemik: üstü, yeri (metre, modelin önü -Z iken).
const BONES: Array[Array] = [
	["Hips", -1, Vector3(0, 0.95, 0)], ["Spine", 0, Vector3(0, 1.05, 0)], ["Spine1", 1, Vector3(0, 1.18, 0)], ["Spine2", 2, Vector3(0, 1.3, 0)],
	["Neck", 3, Vector3(0, 1.52, 0)], ["Head", 4, Vector3(0, 1.6, 0)],
	["LeftShoulder", 3, Vector3(-0.08, 1.42, 0)], ["LeftArm", 6, Vector3(-0.29, 1.38, 0)], ["LeftForeArm", 7, Vector3(-0.63, 1.38, 0)], ["LeftHand", 8, Vector3(-0.89, 1.38, 0)],
	["RightShoulder", 3, Vector3(0.08, 1.42, 0)], ["RightArm", 10, Vector3(0.29, 1.38, 0)], ["RightForeArm", 11, Vector3(0.63, 1.38, 0)], ["RightHand", 12, Vector3(0.89, 1.38, 0)],
	["LeftUpLeg", 0, Vector3(-0.135, 0.8, 0)], ["LeftLeg", 14, Vector3(-0.135, 0.38, 0)], ["LeftFoot", 15, Vector3(-0.135, 0.08, 0)],
	["RightUpLeg", 0, Vector3(0.135, 0.8, 0)], ["RightLeg", 17, Vector3(0.135, 0.38, 0)], ["RightFoot", 18, Vector3(0.135, 0.08, 0)],
]


## clips: yürüme, durma, vuruş ve düşme klipleri de konsun mu.
static func person(has_clips: bool = false, source: PackedScene = FighterView.BODY_MODEL) -> PackedScene:
	var rest: Node3D = source.instantiate()
	for side: String in ["L", "R"]:
		var out := -1.0 if side == "L" else 1.0
		var turn := Basis.looking_at(Vector3(out, 0, 0), Vector3.UP)
		(rest.get_node("UpperArm_" + side) as Node3D).transform = Transform3D(turn, Vector3(0.29 * out, 1.38, 0))
		(rest.get_node("Forearm_" + side) as Node3D).transform = Transform3D(turn, Vector3(0.63 * out, 1.38, 0))
	var root := Node3D.new()
	root.name = "Import"
	var armature := Node3D.new()
	armature.name = "Armature"
	armature.scale = Vector3.ONE / CM
	root.add_child(armature)
	var skeleton := _skeleton(BONES, "mixamorig_")
	armature.add_child(skeleton)
	for part: MeshInstance3D in rest.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var one: Node3D = part
		while one != rest:
			at = one.transform * at
			one = one.get_parent() as Node3D
		_sew(skeleton, part, at)
	rest.free()
	if has_clips:
		_add_clips(root, skeleton)
	return _through_glb(root)


## Dört ayaklı: bacak ve boyun düğümleri aynı adlı kemik olur.
static func beast(source: PackedScene, has_clips: bool = false) -> PackedScene:
	var rest: Node3D = source.instantiate()
	var root := Node3D.new()
	root.name = "Import"
	var armature := Node3D.new()
	armature.name = "Armature"
	armature.scale = Vector3.ONE / CM
	root.add_child(armature)
	var bones: Array[Array] = [["Root", -1, Vector3(0, 0.5, 0)]]
	for job in SkinRig.HOOFED:
		bones.append([job, 0, (rest.find_child(job) as Node3D).position])
	var skeleton := _skeleton(bones, "", false)
	armature.add_child(skeleton)
	for part: MeshInstance3D in rest.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var one: Node3D = part
		while one != rest:
			at = one.transform * at
			one = one.get_parent() as Node3D
		_sew(skeleton, part, at, String(part.name) if part.name in SkinRig.HOOFED else "Root")
	rest.free()
	if has_clips:
		_add_clips(root, skeleton, [["walk", 1.0, "Neck", 0.6, 0.0], ["attack", 2.0, "Neck", 0.8, 0.0]], "")
	return _through_glb(root)


static func _skeleton(bones: Array[Array], prefix: String, is_turned: bool = true) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for i in bones.size():
		skeleton.add_bone(prefix + bones[i][0])
		if bones[i][1] >= 0:
			skeleton.set_bone_parent(i, bones[i][1])
		# Kemik eksenleri de başka: her kemik kendi çevresinde ayrı dönmüş.
		var turn := Basis.from_euler(Vector3(0.7 * i, 0.4 * i, 0.0)) if i > 0 else Basis.IDENTITY
		var place := Transform3D(turn, (_turned(bones[i][2]) if is_turned else bones[i][2] as Vector3) * CM)
		var above := skeleton.get_bone_global_rest(bones[i][1]) if bones[i][1] >= 0 else Transform3D.IDENTITY
		skeleton.set_bone_rest(i, above.affine_inverse() * place)
	skeleton.reset_bone_poses()
	return skeleton


## Modelin önü +Z'ye bakar.
static func _turned(at: Vector3) -> Vector3:
	return Vector3(-at.x, at.y, -at.z)


static func _bone_of(part: MeshInstance3D, y: float) -> String:
	var name := part.name + ":" + part.get_parent().name
	var side := "Left" if "_L" in name else "Right"
	if "Forearm" in name:
		return side + "ForeArm"
	if "UpperArm" in name:
		return side + "Arm"
	if "Leg_" in name:
		return side + ("UpLeg" if y > 0.38 and not "Armor" in part.name else "Leg")
	return "Head" if "Head" in name else "Spine2"


static func _sew(skeleton: Skeleton3D, part: MeshInstance3D, at: Transform3D, bone: String = "") -> void:
	var mesh := ArrayMesh.new()
	for i in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = []
		var weights: PackedFloat32Array = []
		for k in points.size():
			var place := at * points[k]
			var name := bone if bone else "mixamorig_" + _bone_of(part, place.y)
			bones.append_array([skeleton.find_bone(name), 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
			points[k] = (place if bone else _turned(place)) * CM
			normals[k] = at.basis * normals[k] if bone else _turned(at.basis * normals[k])
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(i, part.mesh.surface_get_material(i))
	var sewn := MeshInstance3D.new()
	sewn.name = part.name
	sewn.mesh = mesh
	sewn.skin = skeleton.create_skin_from_rest_transforms()
	skeleton.add_child(sewn)
	sewn.skeleton = NodePath("..")


## Klip: ad, süre, kemik, açı, kalçanın kayması (m); ikinci yarıda geri döner.
const CLIPS: Array[Array] = [["idle", 2.0, "Spine2", 0.1, 0.0], ["walk", 1.0, "LeftUpLeg", 0.6, 0.0], ["attack", 3.0, "Spine", 0.8, 5.0], ["down", 0.5, "Hips", 1.5, 0.0]]


static func _add_clips(root: Node3D, skeleton: Skeleton3D, clips: Array[Array] = CLIPS, prefix: String = "mixamorig_") -> void:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	var library := AnimationLibrary.new()
	for clip in clips:
		var made := Animation.new()
		made.length = clip[1]
		var bone := skeleton.find_bone(prefix + clip[2])
		var rest := skeleton.get_bone_rest(bone)
		var track := made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(track, NodePath("Armature/Skeleton3D:" + prefix + clip[2]))
		for part: float in [0.0, 0.5, 1.0]:
			var turn := Quaternion(Vector3.RIGHT, float(clip[3]) * (1.0 - absf(part * 2.0 - 1.0)))
			made.rotation_track_insert_key(track, part * clip[1], rest.basis.get_rotation_quaternion() * turn)
		if clip[4] > 0.0:
			track = made.add_track(Animation.TYPE_POSITION_3D)
			made.track_set_path(track, NodePath("Armature/Skeleton3D:mixamorig_Hips"))
			var hips := skeleton.get_bone_rest(0).origin
			made.position_track_insert_key(track, 0.0, hips)
			made.position_track_insert_key(track, clip[1], hips + Vector3(0, 0, clip[4] * CM))
		library.add_animation(clip[0], made)
	player.add_animation_library("", library)


static func _through_glb(root: Node3D) -> PackedScene:
	_own(root, root)
	var out := GLTFDocument.new()
	var state := GLTFState.new()
	out.append_from_scene(root, state)
	var bytes := out.generate_buffer(state)
	root.free()
	var back := GLTFDocument.new()
	var read := GLTFState.new()
	back.append_from_buffer(bytes, "", read)
	var made := back.generate_scene(read)
	_own(made, made)
	var scene := PackedScene.new()
	scene.pack(made)
	made.free()
	return scene


static func _own(node: Node, root: Node) -> void:
	for one in node.get_children():
		one.owner = root
		_own(one, root)
