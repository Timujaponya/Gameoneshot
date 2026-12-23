extends EconomyCase
## Sigorta (B9) ve iksirler (9.18-9.20).


func _insured_sword() -> Item:
	var sword := item("steel_sword")
	player(B).inventory.worn[0] = sword
	world.sync_gear(B)
	check(act(B, Op.INSURE, 0, 0, GameWorld.WORN_PLACE), "sigortalanamadı")
	return sword


func _die() -> void:
	knock_down(B)
	b.blood_ticks = 1
	run(1)


func test_fee_is_a_fifth_and_paid_from_fund_first() -> void:
	setup("black")
	player(B).money = 200
	var sword := _insured_sword()
	var fee := ceili(sword.def.value / 5.0)
	check_eq(player(B).money, 200 - fee, "kurulum ücreti beşte bir")
	act(B, Op.FUND, 0, 10)
	_die()
	check(player(B).inventory.worn[0] == sword, "sigortalı kılıç düştü")
	check_eq([player(B).fund, player(B).money], [0, 200 - 2 * fee], "önce fon, sonra bakiye")
	check(was_told(B, Note.INSURANCE_PAID), "bildirim yok")
	check_eq(corpses()[0].items.size(), 3, "sigortasız parçalar düşmeli (siyah %100)")


func test_short_balance_drops_the_item() -> void:
	setup("black")
	player(B).money = 20
	var sword := _insured_sword()
	check(was_told(B, Note.INSURANCE_LOW), "düşük bakiye uyarısı")
	_die()
	check(player(B).inventory.worn[0] == null, "ücretsiz korundu")
	check(corpses()[0].items.has(sword) and not sword.is_insured, "cesette sigortasız olmalı")
	check(was_told(B, Note.INSURANCE_SHORT), "bildirim yok")


func test_small_potion_is_quick_and_mobile() -> void:
	a.health = 40.0
	give(A, item_of("small_potion", 2))
	a.combat_ticks = 300
	check(act(A, Op.USE, 0), "savaşta içilemedi")
	run(20, command(0, Vector2(1, 0), -PI / 2))
	check(a.velocity.length() > 2.0, "içerken yürünemiyor")
	run(seconds("potions.kinds.small_potion.drink_s") + seconds("potions.kinds.small_potion.over_s"))
	check_near(a.health, 65.0, "can", 0.5)
	check_eq(amount_of(A, "small_potion"), 1, "kalan iksir")
	check_eq(count(Type.DRANK), 1, "olay")


func test_large_potion_is_slow_interruptible_and_gradual() -> void:
	a.health = 20.0
	give(A, item_of("large_potion", 1))
	a.combat_ticks = 6000
	act(A, Op.USE, 0)
	run(30, command(0, Vector2(1, 0), -PI / 2))
	check(a.velocity.length() < 1.5, "büyük iksir yavaşlatmadı")
	world._queued.append(CombatEvent.create(Type.HIT, 9, Vector3.ZERO, A))
	run(1)
	check_eq([a.drinking, amount_of(A, "large_potion")], [0, 1], "darbe kesmedi")
	act(A, Op.USE, 0)
	run(seconds("potions.kinds.large_potion.drink_s") + 60)
	check(a.health > 22.0 and a.health < 40.0, "kademeli değil: %f" % a.health)
	run(seconds("potions.kinds.large_potion.over_s"))
	check_near(a.health, 85.0, "toplam", 1.0)


func test_attack_stops_drinking() -> void:
	give(A, item("large_potion"))
	act(A, Op.USE, 0)
	run(3, command(Press.LIGHT))
	check_eq([a.drinking, amount_of(A, "large_potion")], [0, 1], "saldırırken içti")


func test_shared_cooldown_and_tolerance() -> void:
	give(A, item_of("small_potion", 5))
	give(A, item("large_potion"))
	give(A, item("stamina_tonic"))
	act(A, Op.USE, 0)
	run(100)
	check(not act(A, Op.USE, 1), "aynı kategori beklemedi (9.20)")
	check(was_told(A, Note.POTION_WAIT), "haber yok")
	check(act(A, Op.USE, 2), "başka kategori içilebilmeli")
	run(100)
	var gains: Array[float] = []
	for i in 4:
		a.health = 10.0
		a.combat_ticks = 6000
		world.combat.tick += seconds("potions.cooldown_s")
		check(act(A, Op.USE, 0), "iksir %d" % i)
		run(200)
		gains.append(a.health - 10.0)
	check(gains[3] < gains[0] - 3.0, "tolerans etkiyi azaltmadı: %s" % [gains])
	check(a.fatigue_ticks > 0, "aşırı kullanımın yan etkisi yok")


func test_potion_does_not_heal_wounds() -> void:
	a.health = 40.0
	a.wounds = [0.0, 0.8, 0.0, 0.0]
	a.combat_ticks = 6000
	give(A, item("small_potion"))
	act(A, Op.USE, 0)
	run(200)
	check_near(a.wounds[1], 0.8, "yara (9.19)")
