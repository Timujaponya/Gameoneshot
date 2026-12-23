extends CombatCase
## Saldırı evreleri, iptal, yön düzeltmesi, isabet (9.9, 9.10, 9.11, 9.24, B2 Fiziksel isabet).


func test_hit_lands_only_in_active_phase() -> void:
	var attack := attack_def("slash_right")
	run(1, command(Press.LIGHT))
	run(attack.windup - 1)
	check_near(b.health, 100.0, "hazırlıkta can")
	run(attack.active)
	check_eq(count(Type.HIT), 1, "isabet")
	var after := b.health
	check(after < 100.0, "hasar yok")
	run(attack.recovery + 5)
	check_near(b.health, after, "toparlanmada can")
	check_eq(a.action, Action.FREE, "saldırı sonu")


func test_every_attack_reaches_and_misses_by_distance() -> void:
	for name: String in ["slash_right", "slash_low", "thrust", "overhead"]:
		for distance: float in [1.5, 3.6]:
			setup(distance)
			put_in_attack(a, name, 0)
			run(attack_def(name).total())
			check_eq(count(Type.HIT), 1 if distance < 2.0 else 0, "%s, %.1f m" % [name, distance])


func test_attack_does_not_seek_target() -> void:
	setup(1.5)
	b.position = Vector3(0, 0, 1.5)
	run(1, command(Press.HEAVY))
	run(120)
	check_eq(count(Type.HIT), 0, "arkadaki hedefe isabet")
	check_near(a.yaw, 0.0, "yön kendiliğinden değişti")


func test_turning_is_limited_by_phase() -> void:
	var attack := attack_def("overhead")
	run(1, command(Press.HEAVY))
	run(attack.windup - 1)
	var before := a.yaw
	run(attack.active, command(0, Vector2.ZERO, PI / 2))
	var turned := a.yaw - before
	check(turned > 0.0 and turned <= attack.turn_active * attack.active * CombatRules.DT + 0.001,
			"aktif evrede dönüş: %f" % turned)


func test_windup_cancel_costs_extra_and_closes() -> void:
	var attack := attack_def("overhead")
	run(1, command(Press.HEAVY))
	run(5)
	run(1, command(Press.DODGE))
	check_eq(a.action, Action.DODGE, "erken iptal")
	check_near(a.stamina, 100.0 - attack.stamina_cost - player_def.cancel_cost
			- FighterStep.dodge_cost(a, player_def, rules), "iptal maliyeti")
	setup(3.0)
	put_in_attack(a, "overhead", attack.cancel_windup_ticks)
	run(1, command(Press.DODGE))
	check_eq(a.action, Action.ATTACK, "geç iptal")


func test_attack_cannot_be_cancelled_into_attack_in_windup() -> void:
	run(1, command(Press.HEAVY))
	run(3)
	run(1, command(Press.LIGHT))
	check_eq(player_def.attacks[a.attack_index].name, "overhead", "süren saldırı")


func test_light_attacks_chain_in_order() -> void:
	setup(5.0)
	var seen: Array[String] = []
	for i in 260:
		run(1, command(Press.LIGHT if i % 8 == 0 else 0))
		var name := player_def.attacks[a.attack_index].name if a.action == Action.ATTACK else ""
		if name and (seen.is_empty() or seen.back() != name):
			seen.append(name)
		a.stamina = 100.0
	check_eq(seen.slice(0, 4), ["slash_right", "slash_low", "thrust", "slash_right"] as Array[String], "zincir")


func test_wall_stops_the_blade() -> void:
	setup(1.5)
	world.arena.add_box(Vector3(0, 1.5, -0.75), Vector3(4, 3, 0.1))
	put_in_attack(a, "thrust", 0)
	run(attack_def("thrust").total())
	check_eq(count(Type.HIT), 0, "duvar arkasına isabet")
	check_eq(count(Type.HIT_WALL), 1, "duvara çarpma")


func test_blades_pass_and_both_fighters_can_hit() -> void:
	put_in_attack(a, "slash_right", 0)
	put_in_attack(b, "slash_right", 0)
	run(40)
	check_eq(count(Type.HIT), 2, "karşılıklı isabet (9.11)")
	check_near(a.health, b.health, "eşit hasar")


func test_one_swing_hits_each_target_once() -> void:
	world.add_fighter(3, player_def, Vector3(-0.9, 0, -1.2), PI)
	put_in_attack(a, "slash_right", 0)
	run(attack_def("slash_right").total())
	var targets := log.filter(func(e: CombatEvent) -> bool: return e.type == Type.HIT) \
			.map(func(e: CombatEvent) -> int: return e.target)
	targets.sort()
	check_eq(targets, [2, 3], "vurulanlar")
