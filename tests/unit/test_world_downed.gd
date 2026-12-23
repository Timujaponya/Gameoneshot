extends WorldCase
## Yere düşme, kan kaybı, yardım, bitirme, bölgesel yara (B9 Düşme ve yara).


func test_zero_health_bleeds_before_death() -> void:
	knock_down(B)
	check(b.is_down() and not b.is_dead(), "düşen hemen öldü")
	run(seconds("downed.bleed_s") - 1)
	check_eq(count(Type.DIED), 0, "erken ölüm")
	run(1)
	check_eq(count(Type.DIED), 1, "kan kaybından ölüm")
	check(b.is_dead(), "ölü sayılmadı")


func test_real_blow_downs_and_wounds_the_zone() -> void:
	b.health = 5.0
	run(60, command(Press.LIGHT))
	check(b.is_down() and not b.is_dead(), "vuruş yere düşürmedi")
	check(b.worst_wound() > 0.0, "yara oluşmadı")


func test_friend_can_lift_light_and_heavy_wounds() -> void:
	for wound: float in [0.2, 0.9]:
		setup("yellow")
		knock_down(B, wound)
		var needed := seconds("downed.help_heavy_s" if wound > 0.5 else "downed.help_light_s")
		run(needed - 1, command(Press.INTERACT))
		check(b.is_down(), "yara %.1f: erken kalktı" % wound)
		run(1, command(Press.INTERACT))
		check(not b.is_down(), "yara %.1f: kalkmadı" % wound)
		check_near(b.health, 25.0, "can", 1.0)
		check(b.worst_wound() > wound - 0.05, "yara kalktıktan sonra sürmeli")


func test_help_stops_bleeding_and_is_interrupted_by_movement() -> void:
	knock_down(B, 0.9)
	b.blood_ticks = 40
	run(120, command(Press.INTERACT))
	check(not b.is_dead(), "yardım edilirken öldü")
	run(10, command(Press.INTERACT, Vector2(1, 0)))
	check_eq(a.channel_tick, 0, "yürürken ilerleme")


func test_hit_interrupts_helper() -> void:
	knock_down(B)
	run(60, command(Press.INTERACT))
	check(a.channel_tick > 50, "yardım başlamadı")
	world.combat.fighters[A].channel_tick = 90
	var hit := CombatEvent.create(Type.HIT, 9, Vector3.ZERO, A)
	world._queued.append(hit)
	run(1, command(Press.INTERACT))
	check(a.channel_tick <= 1, "vurulunca kesilmedi")


func test_self_help_needs_bandage_only_when_heavy() -> void:
	knock_down(B, 0.2)
	run(seconds("downed.self_help_s"), command(), command(Press.INTERACT))
	check(not b.is_down(), "hafif yarada kendi kalkamadı")
	setup("yellow")
	knock_down(B, 0.9)
	run(seconds("downed.self_help_s") + 5, command(), command(Press.INTERACT))
	check(b.is_down(), "ağır yarada malzemesiz kalktı")
	setup("yellow")
	bag(B).append(item("bandage"))
	knock_down(B, 0.9)
	run(seconds("downed.self_help_s"), command(), command(Press.INTERACT))
	check(not b.is_down(), "sargıyla kalkamadı")
	check_eq(bag(B).size(), 0, "sargı harcanmadı")
	check_near(b.wounds[BodyZones.Zone.TORSO], 0.3, "sargı sonrası yara", 0.01)


func test_enemy_can_finish_and_victim_can_give_up() -> void:
	knock_down(B)
	run(seconds("downed.finish_s"), command(Press.FINISH))
	check_eq(count(Type.DIED), 1, "bitirme")
	setup("yellow")
	knock_down(B)
	run(seconds("downed.give_up_s"), command(), command(Press.FINISH))
	check_eq(count(Type.DIED), 1, "vazgeçme")


func test_wounds_weaken_and_heal_with_rest() -> void:
	var rules := world.combat.rules
	place(A, Vector3(-20, 0, 0))
	run(30, command(0, Vector2(1, 0), -PI / 2))
	var healthy := a.velocity.length()
	a.wounds[BodyZones.Zone.LEGS] = 1.0
	run(30, command(0, Vector2(1, 0), -PI / 2))
	check_near(a.velocity.length(), healthy * (1.0 - rules.wound_speed), "bacak yarası", 0.05)
	a.wounds[BodyZones.Zone.ARMS] = 1.0
	var attack := world.combat.defs[A].attacks[0]
	check(FighterStep.attack_cost(a, attack, rules) > attack.stamina_cost, "kol yarası bedeli artırmadı")
	a.wounds = [0.0, 0.5, 0.0, 0.0]
	b.wounds = [0.0, 0.5, 0.0, 0.0]
	b.position = world.layout.bind_points[0].position
	run(300)
	check(a.wounds[1] < 0.5, "yara kendiliğinden iyileşmedi")
	check(b.wounds[1] < a.wounds[1] - 0.05, "dinlenme iyileşmeyi hızlandırmadı")
