extends CombatCase
## Gecikme telafisi: isabet, saldıranın gördüğü ana göre sınanır; üst sınırı vardır (TECH.md).

const KEEP := 15


func _with_history(distance: float) -> void:
	setup(distance)
	world.history = CombatHistory.new(KEEP)


## B yana koşarken A saplar. A rakibini delay adım geriden görür ve gördüğü yere nişan alır.
func _thrust_at_runner(delay: int, compensated: bool) -> int:
	_with_history(1.3)
	# Saplama aktifken A'nın gördüğü B tam karşıda olsun.
	b.position.x = -1.9 + delay / 60.0 * rules.sprint_speed
	put_in_attack(a, "thrust", 0)
	var seen: Dictionary[int, float] = {}
	for i in 60:
		var shown := world.history.sample(B, world.tick - delay)
		var target := shown.position if shown else b.position
		var input := command(0, Vector2.ZERO, atan2(-target.x, -target.z))
		if compensated:
			seen[A] = float(world.tick - delay)
		log.append_array(world.step({A: input, B: command(Press.SPRINT, Vector2.RIGHT, -PI / 2)}, seen))
	return count(Type.HIT)


func test_sample_interpolates_position_and_action() -> void:
	var history := CombatHistory.new(20)
	var s := FighterState.new()
	s.id = 5
	history.record(10, [s])
	s.position.x = 1.0
	s.start(Action.DODGE, 33)
	s.action_tick = 1
	history.record(14, [s])
	check_near(history.sample(5, 12.0).position.x, 0.5, "yer")
	check_eq(history.sample(5, 12.0).action, Action.FREE, "kaçıştan önce")
	check_eq(history.sample(5, 13.5).action, Action.DODGE, "kaçış başladı")
	check(history.sample(6, 12.0) == null, "bilinmeyen savaşçı")


func test_sample_does_not_slide_through_teleport() -> void:
	var history := CombatHistory.new(20)
	var s := FighterState.new()
	history.record(1, [s])
	s.position.x = 9.0
	history.record(3, [s])
	var x := history.sample(0, 2.0).position.x
	check(x == 0.0 or x == 9.0, "ışınlanma arasında kaydı: %f" % x)


func test_delayed_attacker_hits_what_they_see() -> void:
	check_eq(_thrust_at_runner(0, false), 1, "gecikmesiz")
	check_eq(_thrust_at_runner(10, true), 1, "telafili")
	check_eq(_thrust_at_runner(10, false), 0, "telafisiz (karşılaştırma)")


func test_rewind_is_capped() -> void:
	_with_history(1.3)
	run(3)
	b.position = Vector3(8, 0, 8)
	run(KEEP + 2)
	put_in_attack(a, "slash_right", attack_def("slash_right").windup - 1)
	for i in 12:
		log.append_array(world.step({}, {A: 0.0}))
	check_eq(count(Type.HIT), 0, "sınırdan eski yere isabet")


func test_defence_is_read_from_the_present() -> void:
	# B şimdi blokluyor; A eski görüntüde bloksuz görse de blok geçerlidir.
	_with_history(1.3)
	run(4)
	put_in_attack(a, "slash_right", attack_def("slash_right").windup - 8)
	for i in 30:
		log.append_array(world.step({B: command(Press.BLOCK, Vector2.ZERO, PI)}, {A: float(world.tick - 14)}))
	check_eq(count(Type.BLOCKED), 1, "blok")


func test_dodge_counts_from_either_view() -> void:
	# Kaçış şimdi bitmiş ama saldıranın gördüğü anda sürüyorsa da, tersi de isabet etmez (B3 Kaçış).
	for lead: int in [2, rules.dodge_iframe_ticks + 2]:
		_with_history(1.3)
		run(2)
		b.start(Action.DODGE, rules.dodge_iframe_ticks + rules.dodge_recovery_ticks)
		for i in lead:
			world.step({})
			b.position = Vector3(0, 0, -1.3)
		put_in_attack(a, "slash_right", attack_def("slash_right").windup + 3)
		log = world.step({}, {A: float(world.tick - 8)})
		check_eq(count(Type.HIT), 0, "kaçışın %d. adımı" % lead)


func test_prediction_matches_server_when_alone() -> void:
	setup(20.0)
	world.arena.add_box(Vector3(0.9, 1.5, -1.2), Vector3(0.5, 3, 0.5))
	var client := CombatWorld.new(rules, world.arena)
	client.add_fighter(A, player_def, Vector3.ZERO)
	for i in 400:
		var pick := 1 << ((i / 40) % 7)
		var input := command(pick if i % 40 < 4 else 0, Vector2.from_angle(i * 0.03), sin(i * 0.02))
		var mine: Array[CombatEvent] = client.predict(A, input, [])
		log.append_array(world.step({A: input}))
		for event in mine:
			if event.type == Type.HIT_WALL:
				check_eq(count(Type.HIT_WALL) > 0, true, "sunucu da duvarı gördü")
	check_eq(client.fighters[A].to_array(), a.to_array(), "tahmin")


func test_prediction_does_not_walk_through_others() -> void:
	setup(2.0)
	var others: Array[FighterState] = [b]
	for i in 120:
		world.predict(A, command(0, Vector2(0, -1)), others)
	check_near(a.position.distance_to(b.position), BodyZones.RADIUS * 2.0, "aralık", 0.02)
	check_eq(b.position, Vector3(0, 0, -2), "rakibin yeri")
