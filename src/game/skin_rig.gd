class_name SkinRig
extends RefCounted
## İskeletli modeli oyunun hareketine bağlar. İki kaynak vardır: modelin klibi (BodyClips) ya da klip yoksa koddaki hareket
## (BodyMotion). Kollar her durumda silahın kabzasına uzanır; silahın yolu kuraldan gelir, klipten gelmez (9.11). Yalnızca görüntüdür.
##
## Hesap iskeletin kendi uzayında yapılır; modelin ölçeği (cm), yönü ve kemik eksenleri serbesttir. Dönüşler dinlenme duruşundan farktır.

## Kemiğin oyundaki işi -> yan ve ayraç dışında adı. Yaygın adlar tanınır (Godot, Mixamo, Meshy, Blender, Unreal); tanınmayan
## data/look/rigs.json "bones" içine yazılır.
const NAMES: Dictionary[String, Array] = {
	"Hips": ["hips", "hip", "pelvis"], "Spine": ["spine", "spine01", "spine1", "spine2", "spine02", "spine03", "abdomen", "chest", "upperchest", "torso"],
	"Neck": ["neck", "neck01"], "Head": ["head"],
	"UpperArm": ["upperarm", "arm", "uparm"], "LowerArm": ["lowerarm", "forearm"], "Hand": ["hand", "wrist"],
	"UpperLeg": ["upperleg", "upleg", "thigh"], "LowerLeg": ["lowerleg", "leg", "calf", "shin"], "Foot": ["foot", "ankle"],
}
const NEEDED: Array[String] = ["Hips", "Head", "UpperArm_L", "UpperArm_R", "LowerArm_L", "LowerArm_R", "Hand_L", "Hand_R",
	"UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R"]
const HOOFED: Array[String] = ["Leg_1", "Leg_2", "Leg_3", "Leg_4", "Neck"]
## Avucun ortasının bilekten uzaklığı, metre; rigs.json "palm" değiştirir.
const PALM := 0.08
## Klip ne yaparsa yapsın kalça isabet bölgelerinden bundan çok uzaklaşmaz, metre (B2 Fiziksel isabet).
const LEASH := 0.35
## Klipler ve koddaki hareket arasındaki geçiş, sn.
const FADE_S := 0.14
## Eğilmenin belde olan payı, gerisi göğüste: omuz ve baş koddaki bedenin yerinden kopmaz.
const BEND := 0.85
const META := &"skin_rig"

## Klipler; modelde hiç yoksa null.
var clips: BodyClips
var model: Node3D
var skeleton: Skeleton3D
## Bu karede duruşu klip mi verdi.
var is_clip := false

var _frame: Node3D
var _palm := PALM
## Kemiğin işi -> sırası.
var _bones: Dictionary[String, int] = {}
## Sıra -> işi, üst kemik önce; işi olmayan ara kemikler de buradadır.
var _order: Array[int] = []
var _jobs: Dictionary[int, String] = {}
var _arm_bones: Array[int] = []
var _rests: Dictionary[int, Transform3D] = {}
var _globals: Dictionary[int, Transform3D] = {}
## İskelet uzayından bedenin kendi uzayına.
var _out: Transform3D
var _in: Transform3D
var _turn: Basis
## Modelin bacak boyunun koddakine oranı.
var _tall := 1.0
var _shown := ""
var _faded := 1.0
var _from: Array[Quaternion] = []
var _from_hips := Vector3.ZERO


## frame: hareketin oynattığı düğümlerin kökü; model onun altına girer.
func _init(frame: Node3D, new_model: Node3D, new_skeleton: Skeleton3D, key: String) -> void:
	_frame = frame
	model = new_model
	skeleton = new_skeleton
	var notes := LookBook.section("rigs", "models").get(key, {}) as Dictionary
	_palm = notes.get("palm", PALM)
	_bones = bones_of(skeleton, notes.get("bones", {}))
	if _bones.has("UpperArm_L") and _place_in_model(_bones["UpperArm_L"]).x > 0.0:
		# Önü +Z'ye bakan model: sol kolu sağda duruyor.
		model.rotate_y(PI)
	frame.add_child(model)
	model.name = "Skinned"
	frame.set_meta(META, self)
	resize()
	for job in _bones:
		_jobs[_bones[job]] = job
	for i in _jobs.keys():
		var at: int = i
		while at >= 0:
			if at not in _order:
				_order.append(at)
			at = skeleton.get_bone_parent(at)
	for i in skeleton.get_bone_count():
		_rests[i] = skeleton.get_bone_global_rest(i)
	_order = _sorted(_order)
	for side: String in BodyFrame.SIDES:
		if _bones.has("Hand_" + side):
			_arm_bones.append_array([_bones["UpperArm_" + side], _bones["LowerArm_" + side]])
	if _bones.has("UpperLeg_L"):
		_tall = (_out * _rests[_bones["UpperLeg_L"]].origin).y / BodyMotion.HIP.y
	var player := model.find_children("*", "AnimationPlayer", true, false)
	clips = BodyClips.open(player[0] if player else null, model, skeleton, notes)


static func of(frame: Node) -> SkinRig:
	return frame.get_meta(META) if frame.has_meta(META) else null


## Kemiklerin işi, adlarından; aliases rigs.json'daki açık adlardır.
static func bones_of(skeleton: Skeleton3D, aliases: Dictionary = {}) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	var spine: Array[int] = []
	for job: String in aliases:
		if skeleton.find_bone(aliases[job]) >= 0:
			found[job] = skeleton.find_bone(aliases[job])
	for i in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(i)
		if name in HOOFED:
			found.get_or_add(name, i)
			if name != "Neck":
				continue
		var parts := _split_name(name)
		for job in NAMES:
			if parts[0] in NAMES[job]:
				var key: String = job + parts[1]
				# Kol ve bacağın yanı bellidir, gövdenin yoktur.
				if (parts[1] == "") == (job in ["Hips", "Spine", "Neck", "Head"]):
					if job == "Spine":
						spine.append(i)
					else:
						found.get_or_add(key, i)
	# Omurganın en altı bel, en üstü göğüstür; adları kaynağa göre ters sırada olabilir.
	if not spine.is_empty():
		var hung := func(i: int) -> int: return spine.filter(func(other: int) -> bool: return _is_above(skeleton, other, i)).size()
		spine.sort_custom(func(a: int, b: int) -> bool: return hung.call(a) < hung.call(b))
		found.get_or_add("Chest", spine[-1])
		if spine.size() > 1:
			found.get_or_add("Spine", spine[0])
	return found


static func _is_above(skeleton: Skeleton3D, bone: int, below: int) -> bool:
	var at := skeleton.get_bone_parent(below)
	while at >= 0 and at != bone:
		at = skeleton.get_bone_parent(at)
	return at == bone


## Adın yandan ve ayraçtan arınmış hâli ve yanı ("", "_L", "_R").
static func _split_name(name: String) -> Array[String]:
	var plain := name.to_lower().replace("mixamorig", "").trim_prefix(":").trim_prefix("_")
	var side := ""
	for pair: Array in [["left", "_L"], ["right", "_R"]]:
		if plain.begins_with(pair[0]):
			plain = plain.trim_prefix(pair[0])
			side = pair[1]
	if side.is_empty() and plain.length() > 2 and plain[-2] in "._- " and plain[-1] in "lr":
		side = "_L" if plain[-1] == "l" else "_R"
		plain = plain.left(-2)
	for mark: String in [".", "_", "-", " ", ":"]:
		plain = plain.replace(mark, "")
	return [plain, side]


## Modelin ölçeği değişince (vücut tipi) çağrılır.
func resize() -> void:
	_out = _to_frame(skeleton)
	_in = _out.affine_inverse()
	_turn = _out.basis.orthonormalized()


## Kemiğin dinlenme yeri, bedenin uzayında.
func rest_place(job: String) -> Vector3:
	return _out * _rests[_bones[job]].origin if _bones.has(job) else Vector3.ZERO


## İskelete dikili ağlar, adıyla başlayanlar.
func parts(prefix: String = "") -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for part: MeshInstance3D in model.find_children(prefix + "*", "MeshInstance3D", true, false):
		found.append(part)
	return found


## Bedenin kendi zırhını çıkarır; yerine kuşanılan gelir.
func strip() -> void:
	for part in parts("Armor_") + parts("Shoulder_"):
		part.get_parent().remove_child(part)
		part.free()


## Aynı kemik adlarına dikilmiş giysi parçası. Kemikler adla eşleşir (içe aktarmanın skins/use_named_skins ayarı).
func put_on(part: MeshInstance3D) -> void:
	var added := MeshInstance3D.new()
	added.name = part.name
	added.mesh = part.mesh
	added.skin = part.skin
	skeleton.add_child(added)
	added.skeleton = NodePath("..")


## Bir çizim adımı: duruşu klip varsa klipten, yoksa BodyMotion'dan alır. Kolları sonra reach() uzatır.
func step(motion: BodyMotion, body: Node3D, s: FighterState, def: FighterDef, rules: CombatRules, tick: float, delta: float) -> void:
	var cue := clips.cue(s, def, rules, tick, motion, delta) if clips else BodyClips.Cue.new()
	_start_fade(cue.clip)
	is_clip = cue.clip != ""
	if is_clip:
		clips.show(cue)
		_leash(1.0 if s.is_down() else LEASH)
	else:
		follow(body.transform, motion.chest.basis, motion.neck.basis, motion.leg_turns(), motion.shin_turns())
	# Geçiş sürerken kemikler koddaki yerinde değildir; sert zırh yine kemiklerle gider.
	var is_fading := _faded < 1.0
	_fade(delta)
	if is_clip or is_fading:
		_read_back(motion)


## Dört ayaklının adımı; klibi yoksa HoofGait'in oynattığı düğümler geçer.
func step_hoofed(speed: float, phase: float, delta: float, is_alive: bool) -> void:
	_show_hoofed(clips.roam_hoofed(speed, phase, delta, is_alive) if clips else BodyClips.Cue.new(), delta)


func strike_hoofed(attack: AttackDef, tick: float) -> void:
	_show_hoofed(clips.strike(attack, tick) if clips else BodyClips.Cue.new(), 0.0)


func _show_hoofed(cue: BodyClips.Cue, delta: float) -> void:
	_start_fade(cue.clip)
	is_clip = cue.clip != ""
	if is_clip:
		clips.show(cue)
	else:
		_follow_hoofs()
	_fade(delta)


## Klibin elleri silahı taşıyor mu: yalnızca eylemsizken; vuruşta ve savunmada silahın yolu kuraldandır.
func carries(s: FighterState) -> bool:
	return is_clip and s.action == FighterState.Action.FREE and clips.has_hands()


## Elin avucu ve tuttuğu silahın yönü, bedenin uzayında: kollar yana açık dinlenme duruşunda avuç yere, başparmak öne bakar.
func grip(side: int) -> Array:
	var i := _bones["Hand_" + BodyFrame.SIDES[side]]
	var at := skeleton.get_bone_global_pose(i)
	var fore := skeleton.get_bone_global_pose(_bones["LowerArm_" + BodyFrame.SIDES[side]]).origin
	var turn := _turn * at.basis.orthonormalized() * _rests[i].basis.orthonormalized().inverse() * _turn.inverse()
	var wrist := _out * at.origin
	return [wrist + (wrist - _out * fore).normalized() * _palm, turn * Vector3.FORWARD]


## Koddaki hareketin düğümlerinden kemiklere. Bacak ve baldır dönüşleri kendi üst düğümüne göredir.
func follow(body: Transform3D, chest: Basis, head: Basis, legs: Array[Basis], shins: Array[Basis]) -> void:
	var hips := body.basis.orthonormalized()
	var turns: Dictionary[String, Basis] = {"Hips": hips, "Chest": hips * chest}
	turns["Head"] = turns["Chest"] * head
	turns["Spine"] = hips.slerp(turns["Chest"], BEND)
	turns["Neck"] = (turns["Chest"] as Basis).slerp(turns["Head"], 0.5)
	for i in 2:
		var side := BodyFrame.SIDES[i]
		turns["UpperLeg_" + side] = hips * legs[i]
		turns["LowerLeg_" + side] = turns["UpperLeg_" + side] * shins[i]
	var rest := rest_place("Hips") / _tall
	_pose(turns, (body * (rest / Vector3(body.basis.x.length(), 1.0, body.basis.z.length()))) * _tall)
	_seat_head(body, chest)


## Kod gövdeyi tek yerden, belden büker; omurga daha yukarıdan. Fark omurganın köküne verilir ki baş isabet bölgesinin yanında kalsın.
func _seat_head(body: Transform3D, chest: Basis) -> void:
	var job := "Spine" if _bones.has("Spine") else "Chest"
	if not _bones.has(job) or not _bones.has("Head"):
		return
	var waist := Vector3.UP * BodyMotion.WAIST
	var want := body * (waist + chest * (rest_place("Head") / _tall - waist)) * _tall
	var above := _globals[skeleton.get_bone_parent(_bones[job])]
	var off := _in * want - _globals[_bones["Head"]].origin
	skeleton.set_bone_pose_position(_bones[job], skeleton.get_bone_rest(_bones[job]).origin + above.basis.inverse() * off)


## Dört ayaklının düğümlerinden kemiklere.
func _follow_hoofs() -> void:
	var turns: Dictionary[String, Basis] = {}
	for job in HOOFED:
		if _bones.has(job):
			turns[job] = (_frame.get_node(job) as Node3D).basis
	_pose(turns, Vector3.INF)


## Kolun iki kemiğini kabzaya uzatır; yetişmezse kol uzar, silah kaymaz. bend dirseğin çıktığı yöndür.
func reach(side: int, grip_at: Vector3, bend: Vector3) -> void:
	var name := BodyFrame.SIDES[side]
	if not _bones.has("Hand_" + name):
		return
	var upper := _bones["UpperArm_" + name]
	var fore := _bones["LowerArm_" + name]
	var hand := _bones["Hand_" + name]
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(upper))
	var from := _out * (above * skeleton.get_bone_rest(upper).origin)
	var rest_from := _out * _rests[upper].origin
	var rest_elbow := _out * _rests[fore].origin
	var rest_wrist := _out * _rests[hand].origin
	var long_a := rest_from.distance_to(rest_elbow)
	var long_b := rest_elbow.distance_to(rest_wrist)
	var far := maxf(0.05, from.distance_to(grip_at))
	var way := (grip_at - from) / far
	var stretch := maxf(1.0, (far - _palm) / ((long_a + long_b) * 0.99))
	long_a *= stretch
	long_b = long_b * stretch + _palm
	far = maxf(far, absf(long_a - long_b) + 0.01)
	var out := (bend - way * bend.dot(way)).normalized()
	var lean := acos(clampf((long_a * long_a + far * far - long_b * long_b) / (2.0 * long_a * far), -1.0, 1.0))
	var elbow := from + (way * cos(lean) + out * sin(lean)) * long_a
	var hinge := out.cross(way)
	_set_global(upper, above, _limb_turn(elbow - from, hinge, rest_elbow - rest_from), from)
	var upper_now := Transform3D(_basis_of(upper, _limb_turn(elbow - from, hinge, rest_elbow - rest_from)), _in * from)
	_set_global(fore, upper_now, _limb_turn(grip_at - elbow, hinge, rest_wrist - rest_elbow), elbow)
	skeleton.set_bone_pose_position(hand, skeleton.get_bone_rest(hand).origin * stretch)
	skeleton.set_bone_pose_rotation(hand, skeleton.get_bone_rest(hand).basis.get_rotation_quaternion())


## Elle kurulmuş, hareket etmeyen beden (ceset, tezgâhtar): kemikler düğümlerin şu anki yerine gelir.
static func settle(frame: Node3D) -> void:
	var rig := of(frame)
	if rig == null:
		return
	var body: Node3D = frame.get_node("Body")
	var legs: Array[Basis] = []
	var shins: Array[Basis] = []
	for side: String in BodyFrame.SIDES:
		var leg: Node3D = body.get_node("Leg_" + side)
		legs.append(leg.basis)
		shins.append((leg.get_node("Leg_%s_Shin" % side) as Node3D).basis if leg.has_node("Leg_%s_Shin" % side) else Basis.IDENTITY)
	rig.follow(body.transform, Basis.IDENTITY, Basis.IDENTITY, legs, shins)
	for i in 2:
		var fore: Node3D = frame.get_node("Forearm_" + BodyFrame.SIDES[i])
		var upper: Node3D = frame.get_node("UpperArm_" + BodyFrame.SIDES[i])
		var tip := fore.transform * Vector3(0, 0, -FighterView.ARM_PART)
		rig.reach(i, tip, fore.position - (upper.position + tip) * 0.5 + Vector3(0, 0, 0.01))


## turns: işi -> bedenin uzayında dinlenmeden dönüş. İşi olmayan ara kemik üstüyle gider.
func _pose(turns: Dictionary[String, Basis], hips_at: Vector3) -> void:
	for i in _order:
		var job: String = _jobs.get(i, "")
		var up := skeleton.get_bone_parent(i)
		var above := _globals[up] if up >= 0 else Transform3D.IDENTITY
		if turns.has(job):
			var at := above * skeleton.get_bone_rest(i).origin
			if job == "Hips" and hips_at.is_finite():
				at = _in * hips_at
				skeleton.set_bone_pose_position(i, above.affine_inverse() * at)
			var turned := _basis_of(i, turns[job])
			_globals[i] = Transform3D(turned, at)
			skeleton.set_bone_pose_rotation(i, (above.basis.orthonormalized().inverse() * turned).get_rotation_quaternion())
		else:
			_globals[i] = above * skeleton.get_bone_rest(i)
			if i not in _arm_bones:
				skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


func _basis_of(bone: int, turn: Basis) -> Basis:
	return _turn.inverse() * turn * _turn * _rests[bone].basis.orthonormalized()


func _set_global(bone: int, above: Transform3D, turn: Basis, at: Vector3) -> void:
	skeleton.set_bone_pose_position(bone, above.affine_inverse() * (_in * at))
	skeleton.set_bone_pose_rotation(bone, (above.basis.orthonormalized().inverse() * _basis_of(bone, turn)).get_rotation_quaternion())


## Parçanın dinlenmeden dönüşü: yönü along, dirseğin menteşesi hinge. Dinlenmede dirsek öne bükülür sayılır.
static func _limb_turn(along: Vector3, hinge: Vector3, rest_along: Vector3) -> Basis:
	return _limb_frame(along, hinge) * _limb_frame(rest_along, rest_along.cross(Vector3.FORWARD)).inverse()


static func _limb_frame(along: Vector3, hinge: Vector3) -> Basis:
	var x := along.normalized()
	var y := (hinge - x * hinge.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Klibin verdiği duruşu hareketin düğümlerine yazar ki zırh, saç, pelerin ve omuz kemiklerle gitsin.
func _read_back(motion: BodyMotion) -> void:
	var hips := _turn_of("Hips")
	var chest := _turn_of("Chest") if _bones.has("Chest") else (_turn_of("Spine") if _bones.has("Spine") else hips)
	var legs: Array[Basis] = []
	var shins: Array[Basis] = []
	for side: String in BodyFrame.SIDES:
		var leg := _turn_of("UpperLeg_" + side)
		legs.append(hips.inverse() * leg)
		shins.append(leg.inverse() * _turn_of("LowerLeg_" + side))
	var at := _out * skeleton.get_bone_global_pose(_bones["Hips"]).origin / _tall
	motion.take(Transform3D(hips, at - hips * (rest_place("Hips") / _tall)), hips.inverse() * chest, chest.inverse() * _turn_of("Head"), legs, shins)


func _turn_of(job: String) -> Basis:
	var i := _bones[job]
	return _turn * skeleton.get_bone_global_pose(i).basis.orthonormalized() * _rests[i].basis.orthonormalized().inverse() * _turn.inverse()


## Klipteki yer değiştirme bedeni kuralın yerinden koparmaz.
func _leash(length: float) -> void:
	var i := _bones["Hips"]
	var up := skeleton.get_bone_parent(i)
	var above := skeleton.get_bone_global_pose(up) if up >= 0 else Transform3D.IDENTITY
	var at := _out * (above * skeleton.get_bone_pose_position(i))
	var rest := rest_place("Hips")
	var away := Vector2(at.x - rest.x, at.z - rest.z).limit_length(length)
	skeleton.set_bone_pose_position(i, above.affine_inverse() * (_in * Vector3(rest.x + away.x, at.y, rest.z + away.y)))


## Kaynak değişince eski duruştan yumuşak geçer.
func _start_fade(clip: String) -> void:
	if clip == _shown:
		return
	_shown = clip
	_faded = 0.0
	_from.resize(skeleton.get_bone_count())
	for i in _from.size():
		_from[i] = skeleton.get_bone_pose_rotation(i)
	if _bones.has("Hips"):
		_from_hips = skeleton.get_bone_pose_position(_bones["Hips"])


func _fade(delta: float) -> void:
	if _faded >= 1.0:
		return
	_faded = minf(1.0, _faded + delta / FADE_S)
	var part := smoothstep(0.0, 1.0, _faded)
	for i in _from.size():
		skeleton.set_bone_pose_rotation(i, _from[i].slerp(skeleton.get_bone_pose_rotation(i), part))
	if _bones.has("Hips"):
		skeleton.set_bone_pose_position(_bones["Hips"], _from_hips.lerp(skeleton.get_bone_pose_position(_bones["Hips"]), part))


func _sorted(bones: Array[int]) -> Array[int]:
	var depth := func(i: int) -> int:
		var steps := 0
		while i >= 0:
			steps += 1
			i = skeleton.get_bone_parent(i)
		return steps
	bones.sort_custom(func(a: int, b: int) -> bool: return depth.call(a) < depth.call(b))
	return bones


func _to_frame(node: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	var one: Node3D = node
	while one and one != _frame:
		at = one.transform * at
		one = one.get_parent() as Node3D
	return at


func _place_in_model(bone: int) -> Vector3:
	return _to_frame(skeleton) * skeleton.get_bone_global_rest(bone).origin
