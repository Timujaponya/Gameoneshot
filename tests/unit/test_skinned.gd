extends TestCase
## İskeletli model (SkinRig, BodyClips): aynı hareketi yapar, klibi varsa oynatır, savaşın zamanını ve silahın yolunu değiştirmez.

const Action := FighterState.Action
const DT := 1.0 / 60.0
## Kaydedilen modeller; testler arasında yeniden kurulmaz.
static var _made: Dictionary[String, PackedScene] = {}
var _rules: CombatRules


func before_each() -> void:
	_rules = CombatRules.load_from(tree.root.get_node("Balance"))


func _model(key: String) -> PackedScene:
	if not _made.has(key):
		_made[key] = SkinnedModel.beast(PreyShape.MODELS["wolf"], true) if key == "wolf" else SkinnedModel.person(key == "clips")
	return _made[key]


func _view(model: PackedScene, kind: String = "player") -> FighterView:
	var def := FighterDef.load_from(tree.root.get_node("Balance"), kind)
	var view := FighterView.for_kind(def.kind, Color.WHITE)
	if model:
		view.body_model = model
	tree.root.add_child(view)
	view.setup(def)
	if view._motion:
		view._motion.breath = 0.0
	return view


func _state(view: FighterView) -> FighterState:
	var s := FighterState.new()
	s.kind = view.def.kind
	s.gear = view.def.gear.duplicate()
	s.health = view.def.health
	return s


func _show(view: FighterView, s: FighterState) -> void:
	view.show_state(s.to_array(), s, view.def, _rules, 1.0, DT)


func _bone(view: FighterView, job: String) -> Vector3:
	return view._rig._out * view._rig.skeleton.get_bone_global_pose(view._rig._bones[job]).origin


func test_common_bone_names_are_known() -> void:
	for names: Array in [
		["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"],
		["mixamorig:Hips", "mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2", "mixamorig:Neck", "mixamorig:Head", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand", "mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot"],
		["Hips", "Spine02", "Spine01", "Spine", "neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "LeftUpLeg", "LeftLeg", "LeftFoot"],
		["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "upperarm_l", "lowerarm_l", "hand_l", "thigh_l", "calf_l", "foot_l"],
		["hips", "spine", "chest", "upper_chest", "neck", "head", "upper_arm.L", "forearm.L", "hand.L", "thigh.L", "shin.L", "foot.L"]]:
		var skeleton := Skeleton3D.new()
		for i in names.size():
			skeleton.add_bone((names[i] as String).replace(":", "_"))
			if i > 0:
				skeleton.set_bone_parent(i, i - 1)
		var found := SkinRig.bones_of(skeleton)
		check_eq([found.get("Hips"), found.get("Spine"), found.get("Chest"), found.get("Neck"), found.get("Head"), found.get("UpperArm_L"), found.get("LowerArm_L"),
				found.get("Hand_L"), found.get("UpperLeg_L"), found.get("LowerLeg_L"), found.get("Foot_L")], [0, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11], names[0] + " " + names[1])
		skeleton.free()


func test_skinned_body_moves_like_the_jointed_one() -> void:
	# Aynı ölçüde model, klipsiz: baş, taban ve eller ayrı parçalı bedendekiyle aynı yerdedir, silah kuralın yolundadır.
	var plain := _view(null)
	var skinned := _view(_model("plain"))
	check(skinned._rig != null and skinned._rig.clips == null, "iskelet bulunmadı")
	for case: Array in [[Action.FREE, Vector3(0, 0, -3.4), 50], [Action.ATTACK, Vector3.ZERO, 30], [Action.BLOCK, Vector3.ZERO, 20], [Action.STAGGER, Vector3(0, 0, 1), 20],
			[Action.DOWN, Vector3.ZERO, 60], [Action.FREE, Vector3.ZERO, 12]]:
		for view: FighterView in [plain, skinned]:
			var s := _state(view)
			s.action = case[0]
			s.velocity = case[1]
			s.attack_index = 0 if s.action == Action.ATTACK else -1
			s.action_length = 40
			for tick: int in case[2]:
				s.action_tick = tick
				_show(view, s)
		var what := "%s:" % Action.keys()[case[0]]
		check(skinned._sword.transform.is_equal_approx(plain._sword.transform), what + " silah ayrı yerde")
		for i in 2:
			var side: String = BodyFrame.SIDES[i]
			var ankle: Vector3 = plain._body.transform * (plain._motion._legs[i].transform * (plain._motion._shins[i].transform * Vector3(0, -0.72, 0)))
			check(_bone(skinned, "Foot_" + side).distance_to(ankle) < 0.03, "%s %s ayak %.3f m ayrı" % [what, side, _bone(skinned, "Foot_" + side).distance_to(ankle)])
			var fore: Node3D = plain._model_arms[i][1]
			var fist := fore.transform * Vector3(0, 0, -FighterView.ARM_PART)
			var grip: Vector3 = skinned._rig.grip(i)[0]
			check(grip.distance_to(fist) < 0.02, "%s %s el %.3f m ayrı" % [what, side, grip.distance_to(fist)])
		var head := plain._body.transform * (plain._motion.chest.transform * (plain._motion.neck.transform * Vector3(0, 0.08, 0)))
		check(_bone(skinned, "Head").distance_to(head) < 0.05, "%s baş %.3f m ayrı" % [what, _bone(skinned, "Head").distance_to(head)])
	plain.queue_free()
	skinned.queue_free()


func test_clip_follows_the_rule_and_not_the_other_way() -> void:
	# Klip 3 sn sürer ve bedeni 5 m yürütür; vuruşun süresi, silahın yolu ve bedenin yeri yine kuraldandır (9.11, 9.23).
	var view := _view(_model("clips"))
	var s := _state(view)
	s.action = Action.ATTACK
	s.attack_index = 0
	var attack := view.def.attacks[0]
	var times: Array[float] = []
	for tick in attack.total():
		s.action_tick = tick
		_show(view, s)
		check(view._rig.is_clip, "klip oynamadı")
		times.append(view._rig.clips._player.current_animation_position)
		if tick >= attack.windup and tick < attack.windup + attack.active:
			# alpha 1: çizilen an bir sonraki adımdır.
			var points := BladeSweep.blade_points(attack.pose_at(minf(1.0, (tick + 1.0 - attack.windup) / attack.active)), 1.0)
			check(view._sword.position.distance_to(points[0]) < 0.001, "silah yoldan ayrı")
			check((view._rig.grip(1)[0] as Vector3).distance_to(points[0]) < 0.02, "el kabzada değil")
		var hips := _bone(view, "Hips")
		check(Vector2(hips.x, hips.z).length() <= SkinRig.LEASH + 0.001, "beden kuralın yerinden %.2f m koptu" % Vector2(hips.x, hips.z).length())
	check_near(times[attack.windup - 1], 3.0 * 0.4, "vuruşun başladığı an", 0.02)
	check_near(times[attack.windup + attack.active - 1], 3.0 * 0.6, "vuruşun bittiği an", 0.02)
	# Klibi olmayan hareketi kod çizer.
	s.action = Action.BLOCK
	s.attack_index = -1
	for tick in 20:
		s.action_tick = tick
		_show(view, s)
	check(not view._rig.is_clip, "olmayan klip oynadı")
	view.queue_free()


func test_rising_without_a_clip_is_drawn_by_code() -> void:
	# Düşme klibi olup kalkışı olmayan modelde beden birden ayağa dikilmez.
	var view := _view(_model("clips"))
	var s := _state(view)
	s.action = Action.DOWN
	for tick in 60:
		s.action_tick = tick
		_show(view, s)
	s.action = Action.FREE
	for tick in 3:
		s.action_tick = tick
		_show(view, s)
		# Geçiş boyunca sert zırhın asıldığı baldır düğümü kemikle aynı yerdedir.
		var ankle: Vector3 = view._body.transform * (view._motion._legs[0].transform * (view._motion._shins[0].transform * Vector3(0, -0.72, 0)))
		check(ankle.distance_to(_bone(view, "Foot_L")) < 0.05, "zırh kemikten %.2f m ayrı" % ankle.distance_to(_bone(view, "Foot_L")))
	check(not view._rig.is_clip, "kalkarken durma klibi oynadı")
	for tick in 120:
		_show(view, s)
	check(view._rig.is_clip, "kalktıktan sonra klibe dönmedi")
	view.queue_free()


func test_clip_carries_armour_with_the_body() -> void:
	var view := _view(_model("clips"))
	var s := _state(view)
	s.action = Action.DOWN
	for tick in 15:
		s.action_tick = tick
		_show(view, s)
	# Kalça klipte öne döner; ona takılı sert parçaların düğümü de döner.
	check(view._body.basis.get_rotation_quaternion().angle_to(Quaternion.IDENTITY) > 0.5, "zırh yerinde kaldı")
	view.queue_free()


func test_missing_armour_shows_on_a_skinned_body() -> void:
	var view := _view(_model("plain"))
	check(view._rig.parts("Armor_").is_empty(), "modelin kendi zırhı çıkmadı")
	for zone in FighterView.GEAR_PARTS:
		for path: String in FighterView.GEAR_PARTS[zone]:
			var name := path.get_file()
			var part := view.find_child(name, true, false) as MeshInstance3D
			check((part != null and part.mesh != null) == (view.def.armor[zone] > 0), "%s: zırh ile görüntü ayrı" % name)
	view.flash_zone(BodyZones.Zone.HEAD)
	_show(view, _state(view))
	for zone: int in [BodyZones.Zone.HEAD, BodyZones.Zone.LEGS]:
		var is_lit := (view._zone_materials[zone][0] as StandardMaterial3D).emission_energy_multiplier > 0.5
		check_eq(is_lit, zone == BodyZones.Zone.HEAD, "%d. bölge parlaması" % zone)
	view.queue_free()


func test_skinned_clothes_are_sewn_to_the_bones() -> void:
	var view := _view(_model("plain"))
	var before := view._rig.parts("Torso").size()
	FighterView.wear(view._rig._frame, _model("clips"))
	check_eq(view._rig.parts("Torso").size(), before, "gövde iki kat")
	var torso := view._rig.parts("Torso")[0]
	check(torso.get_node(torso.skeleton) == view._rig.skeleton and torso.skin != null, "kemiklere dikilmedi")
	view.queue_free()


func test_still_bodies_accept_a_skinned_model() -> void:
	# Ceset ve tezgâhtar FighterView'dan geçmez.
	var body := BodyFrame.open(_model("plain"))
	tree.root.add_child(body)
	FighterView.hang_arms(body)
	var rig := SkinRig.of(body)
	check((rig.grip(0)[0] as Vector3).y < 0.9 and (rig.grip(1)[0] as Vector3).y < 0.9, "kolları yanına inmedi")
	BodyMotion.lay_out(body.get_node("Body"))
	check(rig._out * rig.skeleton.get_bone_global_pose(rig._bones["Foot_L"]).origin != rig.rest_place("Foot_L"), "bacakları yatmadı")
	body.queue_free()


func test_skinned_beast_walks_and_strikes() -> void:
	var frame := BodyFrame.open_hoofed(_model("wolf"))
	var rig := SkinRig.of(frame)
	var gait := HoofGait.new(frame)
	var own: Node3D = PreyShape.MODELS["wolf"].instantiate()
	for job in SkinRig.HOOFED:
		check((frame.get_node(job) as Node3D).position.distance_to((own.find_child(job) as Node3D).position) < 0.001, job + ": yeri")
	own.free()
	tree.root.add_child(frame)
	for i in 30:
		gait.step(3.0, DT)
		rig.step_hoofed(3.0, gait.phase, DT, true)
	check(rig.is_clip, "yürüyüş klibi oynamadı")
	rig.clips = null
	for i in 30:
		gait.step(3.0, DT)
		rig.step_hoofed(3.0, gait.phase, DT, true)
	var bone := rig._bones["Leg_1"]
	var turn := rig.skeleton.get_bone_global_pose(bone).basis.orthonormalized() * rig._rests[bone].basis.orthonormalized().inverse()
	check(turn.is_equal_approx((frame.get_node("Leg_1") as Node3D).basis), "bacak kemiği düğümü izlemiyor")
	frame.queue_free()
