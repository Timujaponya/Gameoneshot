extends AbilityCase
## Yumruk, tekme, itme ve boğuşma (9.40-9.44).


func _hold(apart: float = 1.1) -> void:
	setup(apart)
	run(2, command(Press.GRAPPLE), command(0, Vector2.ZERO, PI))
	run(20, command(), command(0, Vector2.ZERO, PI))


func test_bare_hands_can_fight() -> void:
	setup(1.1)
	arm(A, "")
	run(2, command(Press.LIGHT))
	run(30)
	check_eq(count(Type.HIT), 1, "yumruk")
	check(b.health < 100.0, "hasar")


func test_uppercut_belongs_to_experts() -> void:
	for brawl: int in [0, rules.brawl_expert]:
		setup(1.1)
		arm(A, "")
		a.brawl = brawl
		var seen: Dictionary[int, bool] = {}
		for i in 160:
			run(1, command(Press.LIGHT if i % 8 < 4 else 0), command(0, Vector2.ZERO, PI))
			if a.action == Action.ATTACK:
				seen[a.attack_index] = true
		check_eq(seen.size(), 3 if brawl else 2, "zincir, beceri %d" % brawl)


func test_gauntlets_harden_the_fist() -> void:
	var gear := world.defs[A].gear.duplicate()
	gear[ItemDef.Slot.ARMS] = ItemCatalog.shared(balance).by_key("warden_gauntlets").id
	check(FighterDef.for_gear(balance, 0, gear).fist_power > world.defs[A].fist_power, "kolluk payı")


func test_kick_drains_a_guard_and_wears_no_steel() -> void:
	setup(1.3)
	var guard := command(Press.BLOCK, Vector2.ZERO, PI)
	run(20, command(), guard)
	run(2, command(Press.KICK), guard)
	run(24, command(), guard)
	check_eq(count(Type.BLOCKED), 1, "block")
	check_eq(first(Type.BLOCKED).ability, CombatEvent.BRAWL, "silah vuruşu sayıldı")
	check(b.stamina < 72.0, "savunmayı yormadı: %.0f" % b.stamina)


func test_kick_cannot_be_parried_but_is_dodged() -> void:
	setup(1.3)
	run(2, command(Press.KICK), command(0, Vector2.ZERO, PI))
	run(11, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.PARRY, Vector2.ZERO, PI))
	run(10, command(), command(0, Vector2.ZERO, PI))
	check_eq(count(Type.PARRIED), 0, "tekme parry edildi")
	check_eq(count(Type.HIT), 1, "tekme")
	setup(1.3)
	run(2, command(Press.KICK), command(0, Vector2.ZERO, PI))
	run(12, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.DODGE, Vector2(1, 0), PI))
	run(20, command(), command(0, Vector2.ZERO, PI))
	check_eq(count(Type.HIT), 0, "kaçana değdi")


func test_shove_pushes_without_harm() -> void:
	setup(1.2)
	run(10, command(Press.BLOCK), command(0, Vector2.ZERO, PI))
	run(2, command(Press.BLOCK | Press.KICK), command(0, Vector2.ZERO, PI))
	run(40, command(), command(0, Vector2.ZERO, PI))
	check_eq(b.health, 100.0, "itme can götürdü")
	check(b.position.z < -1.8, "itilmedi: %.2f" % b.position.z)


func test_grab_beats_a_guard() -> void:
	setup(1.1)
	var guard := command(Press.BLOCK, Vector2.ZERO, PI)
	run(20, command(), guard)
	run(2, command(Press.GRAPPLE), guard)
	run(20, command(), guard)
	check_eq([a.action, b.action], [Action.HOLD, Action.HELD], "tutmadı")
	check_eq([a.grip, b.grip], [B, A], "eşler")


func test_blow_parry_and_dodge_answer_a_grab() -> void:
	setup(1.2)
	run(2, command(), command(Press.LIGHT, Vector2.ZERO, PI))
	run(8, command(), command(0, Vector2.ZERO, PI))
	run(2, command(Press.GRAPPLE), command(0, Vector2.ZERO, PI))
	run(20, command(), command(0, Vector2.ZERO, PI))
	check_eq(count(Type.GRABBED), 0, "vuruş kapmayı bozmadı")
	setup(1.2)
	run(2, command(Press.GRAPPLE), command(0, Vector2.ZERO, PI))
	run(8, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.PARRY, Vector2.ZERO, PI))
	run(10, command(), command(0, Vector2.ZERO, PI))
	check_eq(a.action, Action.STAGGER, "parry geri çevirmedi")
	setup(1.2)
	run(2, command(Press.GRAPPLE), command(0, Vector2.ZERO, PI))
	run(10, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.DODGE, Vector2(1, 0), PI))
	run(10, command(), command(0, Vector2.ZERO, PI))
	check_eq(count(Type.GRABBED), 0, "kaçanı tuttu")


func test_knee_then_toss() -> void:
	_hold()
	check_eq(b.action, Action.HELD, "tutmadı")
	run(2, command(Press.LIGHT))
	run(2)
	check_near(100.0 - b.health, 7.0, "diz", 4.0)
	check_eq(b.action, Action.HELD, "diz bıraktı")
	run(2, command(Press.HEAVY))
	run(20)
	check_eq(b.action, Action.STAGGER, "fırlatılan sendelemedi")
	check_eq(a.action, Action.FREE, "eli dolu kaldı")
	check(b.position.z < -2.0, "savrulmadı: %.2f" % b.position.z)


func test_expert_slams() -> void:
	var losses: Array[float] = []
	for brawl: int in [0, rules.brawl_expert]:
		_hold()
		a.brawl = brawl
		run(2, command(Press.HEAVY))
		run(4)
		losses.append(100.0 - b.health)
	check(losses[1] > losses[0] * 1.3, "uzman farkı: %s" % [losses])


func test_struggle_frees_faster_when_fresh_and_skilled() -> void:
	var times: Array[int] = []
	for kind in 3:
		_hold()
		a.stamina = 100.0
		b.stamina = 25.0 if kind == 1 else 100.0
		b.brawl = 50 if kind == 2 else 0
		var ticks := 0
		while b.action == Action.HELD and ticks < 300:
			ticks += 1
			run(1, command(), command(Press.DODGE if ticks % 10 < 5 else 0, Vector2.ZERO, PI))
		times.append(ticks)
	check(times[2] < times[0] and times[0] < times[1], "kurtulma süreleri: %s" % [times])


func test_timed_reversal_swaps_the_roles() -> void:
	_hold()
	run(2, command(), command(Press.GRAPPLE, Vector2.ZERO, PI))
	check_eq([a.action, b.action], [Action.HELD, Action.HOLD], "tersine dönmedi")
	_hold()
	run(60)
	run(2, command(), command(Press.GRAPPLE, Vector2.ZERO, PI))
	check_eq([a.action, b.action], [Action.HOLD, Action.HELD], "geç basış da çevirdi")


func test_third_party_breaks_the_hold() -> void:
	_hold()
	var third := world.add_fighter(3, FighterDef.load_from(balance, "player"), a.position + Vector3(1.3, 0, 0), PI / 2)
	third.combat_ticks = 0
	for i in 40:
		var inputs: Dictionary[int, CombatInput] = {A: command(), B: command(0, Vector2.ZERO, PI), 3: command(Press.LIGHT if i < 2 else 0, Vector2.ZERO, PI / 2)}
		log.append_array(world.step(inputs))
	check(a.health < 100.0, "üçüncü vuramadı")
	check(a.action != Action.HOLD and b.action != Action.HELD, "darbe çözmedi")


func test_hold_ends_by_itself_and_shorter_with_full_hands() -> void:
	var times: Array[int] = []
	for weapon: String in ["steel_sword", "warden_blade"]:
		setup(1.1)
		arm(A, weapon)
		run(2, command(Press.GRAPPLE))
		run(20)
		var ticks := 0
		while b.action == Action.HELD and ticks < 400:
			ticks += 1
			run(1, command(), command(0, Vector2.ZERO, PI))
		times.append(ticks)
	check(times[0] < 200 and times[1] < times[0] * 0.75, "süreler: %s" % [times])


func test_boss_is_too_heavy_to_hold() -> void:
	setup(1.4)
	world.change_def(B, FighterDef.load_from(balance, "warden"))
	run(2, command(Press.GRAPPLE))
	run(20)
	check_eq(count(Type.GRABBED), 0, "bossu tuttu")


func test_held_can_only_break_free_by_skill() -> void:
	_hold()
	be(b, "warrior")
	run(2, command(), command(Press.SKILL_1, Vector2.ZERO, PI))
	check_eq(b.action, Action.HELD, "tutulan yetenek kullandı")
	run(2, command(), command(0, Vector2.ZERO, PI))
	run(3, command(), command(Press.SKILL_5, Vector2.ZERO, PI))
	check(a.action != Action.HOLD, "silkin çözmedi")
