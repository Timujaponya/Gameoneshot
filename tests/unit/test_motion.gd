extends TestCase
## Bedenin hareketi (B2 Okunabilirlik, Fiziksel isabet; 9.11, 9.23): görüntü kuralın yolundan ve bölgelerinden ayrılmaz.

const Action := FighterState.Action
const DT := 1.0 / 60.0

var balance: Node
var rules: CombatRules


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	rules = CombatRules.load_from(balance)


func _view(name: String) -> FighterView:
	var def := FighterDef.load_from(balance, name)
	var view := FighterView.for_kind(def.kind, Color.WHITE)
	tree.root.add_child(view)
	view.setup(def)
	return view


func _state(view: FighterView) -> FighterState:
	var s := FighterState.new()
	s.kind = view.def.kind
	s.gear = view.def.gear.duplicate()
	s.health = view.def.health
	return s


func _show(view: FighterView, s: FighterState, frames: int = 1, delta: float = DT) -> void:
	for i in frames:
		view.show_state(s.to_array(), s, view.def, rules, 1.0, delta)


## Tabanın dünyadaki yeri.
func _sole(view: FighterView, i: int) -> Vector3:
	return view._motion._shins[i].global_transform * Vector3(0, -KneeCut.SOLE, 0)


func _head(view: FighterView) -> Vector3:
	return view.to_local(view._motion.neck.global_transform * Vector3(0, 1.69 - BodyMotion.NECK, 0))


func test_blade_follows_the_rule_path_while_active() -> void:
	for name: String in ["player", "ghoul", "warden"]:
		var view := _view(name)
		var s := _state(view)
		_show(view, s, 20)
		for index in view.def.attacks.size():
			if view.def.is_brawl(index):
				continue
			var attack := view.def.attacks[index]
			s.action = Action.ATTACK
			s.attack_index = index
			s.action_length = attack.total()
			for tick in attack.windup + attack.active:
				s.action_tick = tick
				_show(view, s)
				# show_state alpha 1 ile adımın sonunu çizer.
				var progress := (tick + 1.0 - attack.windup) / attack.active
				if progress < 0.0 or progress > 1.0:
					continue
				var points := BladeSweep.blade_points(attack.pose_at(progress), 1.0)
				check(view._sword.position.distance_to(points[0]) < 0.001, "%s %s: el yoldan ayrı" % [name, attack.name])
				check((-view._sword.basis.z).distance_to(points[1] - points[0]) < 0.001, "%s %s: silah yoldan ayrı" % [name, attack.name])
			s.action = Action.FREE
			s.attack_index = -1
			_show(view, s, 30)
		view.queue_free()


func test_head_stays_near_its_hit_zone() -> void:
	# Duruşta, yürürken, koşarken, savunurken ve vururken baş, vurulabildiği yerden bir baş boyundan fazla ayrılmaz.
	for name: String in ["player", "ghoul", "guard", "wraith"]:
		var view := _view(name)
		var s := _state(view)
		var middle := Vector3(0, 1.69, 0)
		var limit := 0.24 if not view.is_beast else 0.38
		for speed: float in [0.0, 3.4, 5.8]:
			s.velocity = Vector3(0, 0, -speed)
			s.sprinting = speed > 5.0
			for i in 60:
				_show(view, s)
				check(_head(view).distance_to(middle) < limit, "%s %.1f m/sn: baş %s" % [name, speed, _head(view)])
		s.velocity = Vector3.ZERO
		s.sprinting = false
		s.action = Action.BLOCK
		_show(view, s, 30)
		check(_head(view).distance_to(middle) < limit, "%s savunma: baş %s" % [name, _head(view)])
		for index in view.def.attacks.size():
			s.action = Action.ATTACK
			s.attack_index = index
			s.action_length = view.def.attacks[index].total()
			for tick in s.action_length:
				s.action_tick = tick
				_show(view, s)
				check(_head(view).distance_to(middle) < limit + 0.06, "%s %s %d: baş %s" % [name, view.def.attacks[index].name, tick, _head(view)])
		view.queue_free()


func test_planted_foot_does_not_slide() -> void:
	for case: Array in [["player", 3.4, 1.0], ["player", 5.8, 1.0], ["player", 2.5, -1.0], ["ghoul", 3.1, 1.0], ["warden", 2.6, 1.0]]:
		var view := _view(case[0])
		var s := _state(view)
		s.velocity = Vector3(0, 0, -case[1] * case[2])
		s.sprinting = case[1] > 5.0
		var slid := 0.0
		var planted := 0
		var old: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var lowest := INF
		for frame in 180:
			s.position += s.velocity * DT
			_show(view, s)
			for i in 2:
				var at := _sole(view, i)
				if frame > 60:
					lowest = minf(lowest, at.y)
					if at.y < 0.012 and old[i].y < 0.012:
						slid += Vector2(at.x - old[i].x, at.z - old[i].z).length()
						planted += 1
				old[i] = at
		check(planted > 20, "%s: ayak yere basmıyor (%d kare)" % [case, planted])
		check(slid / maxf(1.0, planted) < case[1] * DT * 0.2, "%s: ayak kare başına %.3f m kayıyor" % [case, slid / maxf(1.0, planted)])
		check(lowest > -0.03, "%s: ayak yere giriyor %.3f" % [case, lowest])
		view.queue_free()


func test_fallen_body_and_its_corpse_lie_alike() -> void:
	var view := _view("player")
	var s := _state(view)
	_show(view, s, 10)
	s.action = Action.DOWN
	for tick in 60:
		s.action_tick = tick
		_show(view, s)
	check_near(view._body.rotation.x, PI / 2, "yatış", 0.01)
	check_near(view._body.position.y, 0.16, "yükseklik", 0.04)
	for i in 2:
		check(_sole(view, i).y > -0.05, "ayak yerin altında: %s" % _sole(view, i))
	# Sonradan gören de aynı duruşu görür.
	var late := _view("player")
	s.action_tick = 600
	_show(late, s)
	check_near(late._body.rotation.x, PI / 2, "geç gelenin gördüğü yatış", 0.01)
	# Ceset, sahibinin düşmüş bedeninin aynısıdır; silahsızdır.
	var spot := Node3D.new()
	spot.position = Vector3(4, 0, -7)
	spot.rotation.y = 1.2
	tree.root.add_child(spot)
	var body := view.twin()
	spot.add_child(body)
	body.setup(body.def)
	body.lie_dead(rules)
	check(body.position == Vector3.ZERO and body.rotation == Vector3.ZERO, "ana düğümün yerine oturmadı")
	check_near(body._body.rotation.x, PI / 2, "cesedin yatışı", 0.01)
	check(body._body.position.distance_to(view._body.position) < 0.02, "ceset düşen bedenden ayrı duruyor")
	check(not body._sword.visible, "cesette silah duruyor")
	view.queue_free()
	late.queue_free()
	spot.queue_free()


## Yabancının cesedi de düşen beden gibi yatar: tabanı yerde, başı +Z'de.
func test_unknown_body_lies_along_the_fall() -> void:
	var model: Node3D = ObjectViews.UNKNOWN_BODY.instantiate()
	var box: AABB = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_aabb()
	check(box.position.y > -0.01 and box.end.y < 0.45, "yerden kopuk ya da gömülü: %s" % box)
	check(box.position.z > -0.1 and box.end.z > 1.7, "yanlış yöne uzanıyor: %s" % box)
	model.free()


func test_hands_do_not_jump_between_poses() -> void:
	# Eylem değişince eller sıçramaz; pençede vuran el değişse de.
	for name: String in ["player", "ghoul"]:
		var view := _view(name)
		var s := _state(view)
		_show(view, s, 30)
		var hands := func() -> Array: return [(view._model_arms[0][1] as Node3D).transform * Vector3(0, 0, -0.34), (view._model_arms[1][1] as Node3D).transform * Vector3(0, 0, -0.34)]
		var acts: Array[Array] = [[Action.ATTACK, 1], [Action.ATTACK, 0], [Action.FREE, -1], [Action.STAGGER, -1], [Action.BLOCK, -1], [Action.FREE, -1], [Action.ATTACK, 1]]
		for act in acts:
			var old: Array = hands.call()
			s.action = act[0]
			s.attack_index = act[1]
			s.action_length = view.def.attacks[act[1]].total() if act[1] >= 0 else 45
			s.action_tick = 0
			_show(view, s)
			var now: Array = hands.call()
			for i in 2:
				check(now[i].distance_to(old[i]) < 0.25, "%s %s: el %d %.2f m sıçradı" % [name, act, i, now[i].distance_to(old[i])])
			for tick in range(1, s.action_length):
				s.action_tick = tick
				_show(view, s)
		view.queue_free()


func test_a_blow_rocks_the_body_and_it_settles() -> void:
	var view := _view("player")
	var s := _state(view)
	_show(view, s, 30)
	view.recoil(Vector3.BACK, 1.0)
	var farthest := 0.0
	for i in 60:
		_show(view, s)
		farthest = maxf(farthest, view._motion._jolt.x)
	check(farthest > 0.1, "beden darbeyle savrulmadı: %.3f" % farthest)
	check(view._motion._jolt.length() < 0.02, "beden durulmadı")
	# Uzun bir kare yayı patlatmaz.
	view.recoil(Vector3.BACK, 1.0)
	_show(view, s, 5, 1.0)
	check(view._motion._jolt.length() < 0.75, "uzun karede yay patladı")
	view.queue_free()


func test_knee_cut_keeps_the_leg_whole() -> void:
	for scene: PackedScene in [FighterView.BODY_MODEL, FighterView.BEAST_MODEL, FighterView.FOES["hound"], FighterView.FOES["demon"], FighterView.FOES["drake"]]:
		var model: Node3D = scene.instantiate()
		var leg: MeshInstance3D = model.get_node("Body/Leg_L")
		var whole := leg.get_aabb()
		var shin := KneeCut.split(leg) as MeshInstance3D
		var both := leg.get_aabb().merge(shin.get_aabb())
		check(both.position.distance_to(whole.position) < 0.02 and both.end.distance_to(whole.end) < 0.02, "%s: bacak eksildi %s %s" % [scene.resource_path, whole, both])
		check(leg.get_aabb().position.y < -KneeCut.KNEE and shin.get_aabb().end.y > -KneeCut.KNEE - 0.045, "dizde aralık var")
		model.free()


func test_hoofs_keep_pace_with_the_ground() -> void:
	for speed: float in [1.5, 4.0, 7.0]:
		var shape := PreyShape.new("wolf")
		tree.root.add_child(shape)
		var leg: Node3D = shape.find_child("Leg_1", true, false)
		var length := leg.position.y
		for i in 60:
			shape.stride(speed, DT)
		var ratios: Array[float] = []
		var old := leg.rotation.x
		for i in 60:
			shape.stride(speed, DT)
			var moved := length * (sin(old) - sin(leg.rotation.x)) / DT
			if moved > 0.0:
				ratios.append(moved / speed)
			old = leg.rotation.x
		ratios.sort()
		check(absf(ratios[ratios.size() / 2] - 1.0) < 0.25, "%.1f m/sn: ayak yerin %.2f katı hızla gidiyor" % [speed, ratios[ratios.size() / 2]])
		shape.queue_free()


## Ağın dünyadaki en alçak noktası.
func _lowest(part: MeshInstance3D) -> float:
	var low := INF
	for point in part.mesh.get_faces():
		low = minf(low, (part.global_transform * point).y)
	return low


func _is_shown(part: MeshInstance3D) -> bool:
	return part.mesh != null and not part.mesh is ImmediateMesh and part.is_visible_in_tree()


## Pelerin, flama, balyoz, silah, kalkan ve kollar toprağa gömülmez; kalkınca sırttaki yük eski biçimine döner.
func test_nothing_worn_sinks_when_a_person_falls() -> void:
	var views: Array[FighterView] = []
	for kind: String in ["player", "guard", "holy_guard", "house_guard", "soldier", "escort", "guide", "crewman", "laborer", "crypt_keeper", "raider", "raider_archer", "raid_chief"]:
		views.append(_view(kind))
	var townsman := FighterDef.load_from(balance, "townsman")
	for trade: String in ["elder", "trader", "smith", "healer", "hunter", "innkeeper"]:
		var view := FighterView.for_resident(trade, 3)
		tree.root.add_child(view)
		view.setup(townsman)
		view.name = "folk_" + trade
		views.append(view)
	for view in views:
		var s := _state(view)
		_show(view, s, 10)
		var before: Dictionary[Node3D, Transform3D] = {}
		for part: Node3D in view._motion.chest.get_children():
			before[part] = part.transform
		s.action = Action.DOWN
		for tick in 60:
			s.action_tick = tick
			_show(view, s)
		var key: String = view.name if view.name.begins_with("folk_") else FighterDef.KINDS[view.def.kind]
		for part: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
			if _is_shown(part):
				var low := _lowest(part)
				check(low > -0.09, "%s: %s yerin %.0f cm altında" % [key, part.name, -low * 100.0])
		s.action = Action.FREE
		_show(view, s, 90)
		for part in before:
			if part != view._motion.neck and part != view._motion._cape:
				check(part.transform.is_equal_approx(before[part]), "%s: %s ezik kaldı" % [key, part.name])
		if view._motion._cape:
			check_near(view._motion._cape.basis.get_scale().z, 1.0, key + " pelerini", 0.01)
		view.queue_free()


func test_rising_body_sits_up_over_planted_feet() -> void:
	var view := _view("player")
	var s := _state(view)
	s.action = Action.DOWN
	for tick in 60:
		s.action_tick = tick
		_show(view, s)
	s.action = Action.FREE
	for i in 50:
		_show(view, s)
		var pelvis := view.to_local(view._body.global_transform * BodyMotion.HIP)
		var back := absf(view._body.rotation.x)
		check(back < 0.6 or pelvis.y < 0.45, "sırtı yatıkken kalça havada: %s" % pelvis)
		if i > 12:
			for k in 2:
				check(absf(_sole(view, k).y) < 0.09, "%d. kare: ayak yerde değil %s" % [i, _sole(view, k)])
	check_near(view._body.rotation.x, 0.0, "doğrulma", 0.01)
	view.queue_free()


func test_far_fighter_moves_every_frame_and_poses_every_other() -> void:
	var eye := Camera3D.new()
	tree.root.add_child(eye)
	eye.global_position = Vector3(0, 2, FighterView.FAR + 20.0)
	eye.make_current()
	var view := _view("player")
	var s := _state(view)
	s.velocity = Vector3(3.4, 0, 0)
	var posed := 0
	for i in 20:
		await tree.process_frame
		s.position.x += 3.4 * DT
		var old := view._motion.phase
		_show(view, s)
		check_near(view.global_position.x, s.position.x, "yer", 0.001)
		posed += int(view._motion.phase != old)
	check(posed >= 8 and posed <= 12, "20 karede %d duruş" % posed)
	view.queue_free()
	eye.queue_free()
