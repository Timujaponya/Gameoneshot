extends CombatCase
## Kaçış, block, parry (B3 Kaçış, 9.8, 9.28, 9.29).


## B'nin aktif saldırısı altında A'nın verilen eylem adımındaki sonucu: vuruldu mu?
func _hit_while_dodging_at(tick: int) -> bool:
	setup(1.3)
	a.start(Action.DODGE, rules.dodge_iframe_ticks + rules.dodge_recovery_ticks)
	a.action_tick = tick - 1
	put_in_attack(b, "thrust", attack_def("thrust").windup + attack_def("thrust").active - 2)
	run(1)
	return count(Type.HIT) == 1


func test_dodge_window_edges() -> void:
	check_eq(rules.dodge_iframe_ticks, 15, "0,25 sn")
	check(not _hit_while_dodging_at(1), "pencerenin başında vuruldu")
	check(not _hit_while_dodging_at(14), "pencerenin son adımında vuruldu")
	check(_hit_while_dodging_at(15), "pencere bittiği hâlde vurulmadı")


func test_dodge_length_and_cost() -> void:
	run(1, command(Press.DODGE, Vector2(1, 0)))
	check_near(a.stamina, 100.0 - FighterStep.dodge_cost(a, player_def, rules), "maliyet")
	run(32)
	check_eq(a.action, Action.DODGE, "32. adım")
	run(1)
	check_eq(a.action, Action.FREE, "0,55 sn sonu")
	check(a.position.x > 2.5 and absf(a.position.z) < 0.01, "kaçış yönü/mesafesi: %s" % a.position)


func test_at_most_three_dodges_in_a_row() -> void:
	for i in 200:
		a.stamina = 100.0
		a.exhausted = false
		run(1, command(Press.DODGE if i % 5 == 0 else 0, Vector2(1, 0)))
	check(count(Type.DODGED) >= 3, "kaçış sayısı")
	setup(5.0)
	for i in 33 * 4:
		a.stamina = 100.0
		run(1, command(Press.DODGE if i % 5 == 0 else 0, Vector2(1, 0)))
	check_eq(count(Type.DODGED), 3, "art arda kaçış")


func test_heavier_armor_shortens_and_costs_more() -> void:
	var heavy := FighterDef.load_from(balance, "player")
	heavy.armor_weight = 1.0
	world.add_fighter(3, heavy, Vector3(0, 0, 5))
	for i in 34:
		world.step({A: command(Press.DODGE, Vector2(1, 0)), 3: command(Press.DODGE, Vector2(1, 0))})
	check(world.fighters[3].position.x < a.position.x - 0.3, "ağır zırh mesafeyi düşürmedi")
	check(world.fighters[3].stamina < a.stamina, "ağır zırh maliyeti artırmadı")


func test_sustained_damage_ignores_dodge() -> void:
	run(3, command(Press.DODGE, Vector2(1, 0)))
	check(world.is_invulnerable(a), "dokunulmaz değil")
	world.apply_sustained_damage(A, 5.0)
	check_near(a.health, 95.0, "alan hasarı")


func _strike_blocking(name: String, stamina: float, target_yaw: float = 0.0) -> void:
	setup(1.4)
	run(20, command(Press.BLOCK, Vector2.ZERO, target_yaw))
	a.stamina = stamina
	put_in_attack(b, name, attack_def(name).windup - 1)
	run(attack_def(name).active + 1, command(Press.BLOCK, Vector2.ZERO, target_yaw))


func test_block_reduces_damage_and_costs_stamina_and_poise() -> void:
	_strike_blocking("slash_right", 100.0)
	check_eq(count(Type.BLOCKED), 1, "block")
	check(a.health > 95.0 and a.health < 100.0, "block hasarı: %f" % a.health)
	check(a.stamina < 100.0 - 10.0, "block stamina harcamadı")
	check(a.poise_taken > 0.0, "block poise harcamadı")
	check_eq(attack_def("slash_right").phase_at(b.action_tick), AttackDef.Phase.RECOVERY, "kılıç blokta durur")


func test_block_weakens_at_low_stamina() -> void:
	_strike_blocking("slash_right", 100.0)
	var full := a.health
	_strike_blocking("slash_right", 20.0)
	check(a.health < full, "düşük staminada block zayıflamadı")
	check_near(DamageRules.block_strength(rules.block_weak_below, rules), 1.0, "eşikte güç")


func test_block_breaks_when_stamina_runs_out() -> void:
	_strike_blocking("overhead", 20.0)
	check_eq(count(Type.GUARD_BROKEN), 1, "savunma kırılması")
	check_eq(a.action, Action.STAGGER, "kırılınca sendeleme")


func test_block_does_not_cover_the_back() -> void:
	_strike_blocking("slash_right", 100.0, PI)
	check_eq(count(Type.BLOCKED), 0, "arkadan block")
	check_eq(count(Type.HIT), 1, "arkadan isabet")


func _strike_parrying_at(tick: int) -> void:
	setup(1.4)
	a.start(Action.PARRY, FighterStep.parry_length(rules))
	a.action_tick = tick - 1
	put_in_attack(b, "thrust", attack_def("thrust").windup + attack_def("thrust").active - 2)
	run(1)


func test_parry_window_edges() -> void:
	var opens := rules.parry_startup_ticks
	var closes := opens + rules.parry_window_ticks
	for case: Array in [[opens - 1, 0], [opens, 1], [closes - 1, 1], [closes, 0]]:
		_strike_parrying_at(case[0])
		check_eq(count(Type.PARRIED), case[1], "parry, adım %d" % case[0])


func test_parry_stops_attack_and_frees_defender() -> void:
	_strike_parrying_at(rules.parry_startup_ticks)
	check_near(a.health, 100.0, "parry sonrası can")
	check_eq(b.action, Action.STAGGER, "saldıran sendeler")
	check_eq(a.action, Action.FREE, "savunan serbest")


func test_parry_is_cheaper_than_blocking_any_attack() -> void:
	for attack in player_def.attacks:
		check(rules.parry_cost < attack.block_cost, "%s: parry block'tan pahalı (9.8)" % attack.name)
