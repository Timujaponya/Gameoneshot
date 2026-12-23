extends AbilityCase
## Yay, ok ve kalkan (9.28-9.34).


func _draw(distance: float, ticks: int, ammo: String = "") -> void:
	setup(distance)
	arm(A, "hunting_bow")
	world.arrows = ArrowTip.shared(balance)
	if ammo:
		a.ammo = ItemCatalog.shared(balance).by_key(ammo).id
		a.ammo_left = 5
	run(ticks, command(Press.LIGHT))
	run(60)


func test_full_draw_hits_harder_and_flies_faster() -> void:
	_draw(6.0, rules.draw_full_ticks + 2)
	var full := dealt()
	_draw(6.0, rules.draw_min_ticks + 2)
	check(dealt() > 0.0 and dealt() < full * 0.7, "yarım çekiş %.1f, tam %.1f" % [dealt(), full])


func test_arrow_falls_with_distance() -> void:
	_draw(12.0, rules.draw_full_ticks + 2)
	check_eq(count(Type.HIT), 1, "orta menzil")
	_draw(28.0, rules.draw_full_ticks + 2)
	run(60)
	check_eq(count(Type.HIT), 0, "ok düşmüyor")


func test_same_shot_is_the_same_every_time() -> void:
	_draw(9.0, 70)
	var damage := dealt()
	_draw(9.0, 70)
	check_eq(dealt(), damage, "atış rastgele")


func test_wounds_and_waiting_shake_the_aim() -> void:
	arm(A, "hunting_bow")
	var def := world.defs[A]
	a.start(Action.DRAW, 0)
	a.action_tick = rules.draw_full_ticks + 14
	var calm := absf(Archery.sway(a, def, rules))
	a.wounds[BodyZones.Zone.ARMS] = 1.0
	check(absf(Archery.sway(a, def, rules)) > calm * 1.5, "yara etkisiz")


func test_holding_too_long_lowers_the_bow() -> void:
	arm(A, "hunting_bow")
	run(240, command(Press.LIGHT))
	check(a.stamina < world.defs[A].stamina * 0.75, "beklemek bedava")
	run(500, command(Press.LIGHT))
	check_eq(count(Type.SHOT), 0, "tutarken ok çıktı")
	check_eq(a.action, Action.FREE, "tükenince yay inmedi")


func test_arrow_material_matters() -> void:
	_draw(6.0, 60, "wood_arrow")
	var wood := dealt()
	check_eq([a.ammo_left, world.spent_arrows.size()], [4, 1], "ok eksilmedi")
	_draw(6.0, 60, "iron_arrow")
	check(dealt() > wood, "demir uç farksız")
	check_eq(world.landed_arrows.size(), 1, "demir ok bedende kalır")
	_draw(6.0, 60, "ember_arrow")
	check(log.any(func(e: CombatEvent) -> bool: return e.type == Type.AFFLICTED and e.zone == Status.BURN), "kor ok yakmadı")


func test_dodge_and_parry_stop_a_projectile() -> void:
	setup(6.0)
	be(a, "ranger")
	use(Slot.FIRST, book.by_key("javelin").windup + 9)
	run(30, command(), command(Press.DODGE, Vector2(0, 1), PI))
	check_eq(count(Type.HIT), 0, "kaçış mermiyi durdurmadı")
	check_eq(count(Type.EVADED), 1, "kaçış sayılmadı")
	setup(6.0)
	be(a, "ranger")
	use(Slot.FIRST, book.by_key("javelin").windup + 8)
	run(30, command(), command(Press.PARRY, Vector2.ZERO, PI))
	check_eq([count(Type.PARRIED), count(Type.HIT), count(Type.STAGGERED)], [1, 0, 0], "mermi parry'si")


func test_carried_shield_stops_arrows_from_the_front_only() -> void:
	for turn: float in [PI, 0.0]:
		setup(6.0)
		arm(A, "hunting_bow")
		arm(B, "guard_sword")
		# Kalkan sol önde: ok oradan gelir.
		var side := b.to_world(CombatWorld.SHIELD_AT).x if turn == PI else 0.0
		a.position.x = side
		b.yaw = turn
		run(60, command(Press.LIGHT), command(0, Vector2.ZERO, turn))
		run(40, command(), command(0, Vector2.ZERO, turn))
		check_eq(count(Type.HIT), 0 if turn == PI else 1, "yön %.1f" % turn)


func test_shield_blocks_wider_and_better() -> void:
	arm(B, "guard_sword")
	run(20, command(), command(Press.BLOCK, Vector2.ZERO, PI * 0.55))
	run(60, command(Press.LIGHT), command(Press.BLOCK, Vector2.ZERO, PI * 0.55))
	check(count(Type.BLOCKED) >= 1 and count(Type.HIT) == 0, "yandan gelen geçti")


func test_wall_stops_an_arrow() -> void:
	setup(8.0)
	arm(A, "hunting_bow")
	world.arena.add_box(Vector3(0, 1.5, -4), Vector3(3, 3, 0.5))
	run(60, command(Press.LIGHT))
	run(60)
	check_eq([count(Type.HIT), count(Type.HIT_WALL)], [0, 1], "duvar")
