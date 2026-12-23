extends CombatCase
## Stamina (B3 Stamina, 9.22).


func test_regeneration_is_slower_in_combat() -> void:
	a.stamina = 10.0
	b.stamina = 10.0
	b.combat_ticks = 600
	run(60)
	check_near(a.stamina, 10.0 + rules.regen_rest, "savaş dışı", 0.01)
	check_near(b.stamina, 10.0 + rules.regen_combat, "savaşta", 0.01)


func test_sprint_costs_stamina_and_walk_does_not() -> void:
	run(60, command(0, Vector2(1, 0), -PI / 2))
	check_near(a.stamina, 100.0, "yürürken")
	run(60, command(Press.SPRINT, Vector2(1, 0), -PI / 2))
	check(a.stamina < 95.0 and a.sprinting, "koşu stamina harcamadı")


func test_empty_stamina_leaves_only_walking() -> void:
	a.stamina = 0.1
	run(30, command(Press.SPRINT, Vector2(1, 0), -PI / 2))
	check(a.exhausted and not a.sprinting, "stamina bitince koşu sürüyor")
	check_near(Vector2(a.velocity.x, a.velocity.z).length(), rules.walk_speed, "yürüme hızı", 0.01)
	run(1)
	for button: int in [Press.DODGE, Press.HEAVY, Press.PARRY, Press.JUMP, Press.BLOCK]:
		run(1, command(button))
		check_eq(a.action, Action.FREE, "bitkinken eylem %d" % button)
		run(1)
	check_eq(count(Type.DENIED), 5, "reddedilen eylem")


func test_exhaustion_ends_after_recovery() -> void:
	a.stamina = 0.0
	a.exhausted = true
	run(60)
	check(not a.exhausted, "bitkinlik geçmedi")


func test_jump_costs_and_lands() -> void:
	run(1, command(Press.JUMP))
	check_near(a.stamina, 100.0 - rules.jump_cost, "zıplama maliyeti")
	run(15)
	check(a.position.y > 0.5, "havalanmadı")
	run(60)
	check(a.grounded and a.position.y == 0.0, "yere inmedi")


func test_health_returns_only_out_of_combat() -> void:
	a.health = 50.0
	b.health = 50.0
	b.combat_ticks = 600
	run(60)
	check(a.health > 50.0, "savaş dışında can yenilenmedi (9.21)")
	check_near(b.health, 50.0, "savaşta can")
