extends AbilityCase
## Yedi sınıfın yetenekleri (B8 Sınıflar ve mastery). Aşama ölçütü: her sınıf en az iki yetenekle oynanır.


func test_warrior_earthsplitter_hits_and_sunders() -> void:
	setup(2.0)
	be(a, "warrior")
	use_fully("earthsplitter")
	check_eq(count(Type.HIT), 1, "vuruş")
	check(b.effects[Status.SUNDER] > 0, "zırh gevşemedi")


func test_warrior_charge_reaches_and_hits_once() -> void:
	setup(4.0)
	be(a, "warrior")
	use_fully("charge")
	check_eq(count(Type.HIT), 1, "vuruş")
	check(a.position.z < -2.0, "atılmadı")


func test_ranger_javelin_flies_and_drops() -> void:
	setup(10.0)
	be(a, "ranger")
	var javelin := book.by_key("javelin")
	use(Slot.FIRST, javelin.windup + 5)
	check_eq(count(Type.HIT), 0, "mermi anında vurdu")
	run(60)
	check_eq(count(Type.HIT), 1, "vuruş")
	setup(60.0)
	be(a, "ranger")
	use(Slot.FIRST, 200)
	check_eq(count(Type.HIT_WALL), 1, "mızrak düşmedi")


func test_ranger_leap_retreats_and_pushes() -> void:
	setup(1.6)
	be(a, "ranger")
	use_fully("gale_leap")
	check(a.position.z > 3.5, "geri sıçramadı: %.1f" % a.position.z)
	check(b.position.z < -1.9 and b.effects[Status.SLOW] > 0, "rüzgâr itmedi")


func test_mage_flame_burns_while_channelled() -> void:
	setup(3.5)
	be(a, "mage")
	use_fully("flame_stream")
	check(count(Type.HIT) >= 6, "kanalize az vurdu: %d" % count(Type.HIT))
	check(b.effects[Status.BURN] > 0, "yanmıyor")
	var health := b.health
	run(60)
	check(b.health < health, "yanık can götürmedi")


func test_mage_ice_chills() -> void:
	setup(8.0)
	be(a, "mage")
	use_fully("ice_lance", 40)
	check_eq(count(Type.HIT), 1, "vuruş")
	check(b.effects[Status.FROST] > 0, "donmadı")


func test_cleric_tether_drains_foe_and_heals_friend() -> void:
	setup(6.0)
	be(a, "cleric")
	a.health = 50.0
	use_fully("life_tether")
	check(b.health < world.defs[B].health and a.health > 50.0, "emmedi")
	setup(6.0)
	be(a, "cleric")
	a.party = 1
	b.party = 1
	b.health = 40.0
	use_fully("life_tether")
	check(b.health > 60.0, "dost iyileşmedi: %.1f" % b.health)
	check_eq(count(Type.HIT), 0, "dosta vurdu")


func test_cleric_wave_splits_friend_and_foe() -> void:
	setup(2.0)
	be(a, "cleric")
	a.party = 1
	var friend := world.add_fighter(3, player_def, Vector3(2, 0, 0))
	friend.party = 1
	friend.health = 30.0
	a.health = 50.0
	use_fully("life_wave")
	check(friend.health >= 47.0 and b.health < world.defs[B].health and a.health >= 60.0, "dalga")


func test_rogue_step_passes_through_untouched() -> void:
	setup(1.4)
	be(a, "rogue")
	use_fully("shadow_step")
	check(a.position.z < -4.0, "içinden geçemedi: %.1f" % a.position.z)
	setup(1.4)
	be(a, "rogue")
	put_in_attack(b, "slash_right", attack_def("slash_right").windup - 2)
	use(Slot.FIRST, 14)
	check_eq(count(Type.HIT), 0, "kayarken vuruldu")


func test_rogue_cut_poisons_and_likes_backs() -> void:
	be(a, "rogue")
	use_fully("venom_cut")
	var front := dealt()
	check(b.effects[Status.POISON] > 0, "zehir yok")
	setup(1.5)
	be(a, "rogue")
	b.yaw = 0.0
	run(2, skill(Slot.SECOND), command())
	run(20, command(), command())
	check(dealt() > front * 1.2, "sırt farkı yok")


func test_summoner_volley_and_wraith() -> void:
	setup(6.0)
	be(a, "summoner")
	use_fully("spirit_volley", 30)
	check_eq(count(Type.HIT), 4, "ruh oku")
	a.essence = 100.0
	use_fully("call_wraith")
	check_eq(world.summons.size(), 1, "çağrı")


func test_artificer_bomb_bursts_and_burns() -> void:
	setup(7.0)
	be(a, "artificer")
	use_fully("firebomb", 90)
	check_eq(count(Type.BURST), 1, "patlama")
	check(count(Type.HIT) == 1 and b.effects[Status.BURN] > 0, "patlama vurmadı")
	use_fully("turret")
	check_eq(world.summons.size(), 1, "taret")


func test_duelist_reflects_a_projectile() -> void:
	setup(10.0)
	be(a, "ranger")
	be(b, "warrior", "duelist")
	var fly := book.by_key("javelin").windup + 14
	use(Slot.FIRST, fly)
	run(2, command(), command(Press.SKILL_3, Vector2.ZERO, PI))
	run(50)
	check_eq(count(Type.PARRIED), 1, "savuşturma")
	check(log.any(func(e: CombatEvent) -> bool: return e.type == Type.HIT and e.source == B and e.target == A), "geri dönen mızrak vurmadı")


func test_trapper_snare_roots_who_steps_and_can_be_broken() -> void:
	setup(8.0)
	be(a, "ranger", "trapper")
	use_fully("snare", 70)
	check_eq(world.fields.size(), 1, "kapan")
	b.position = world.fields.values()[0].position
	run(2)
	check(b.effects[Status.ROOT] > 0 and world.fields.is_empty(), "köklenmedi")
	var at := b.position
	run(30, command(), command(Press.SPRINT, Vector2(1, 0), PI))
	check_near(b.position.distance_to(at), 0.0, "köklüyken yürüdü", 0.2)
	setup(8.0)
	be(a, "ranger", "trapper")
	use_fully("snare", 70)
	b.position = world.fields.values()[0].position + Vector3(0, 0, -1.5)
	run(40, command(), command(Press.LIGHT, Vector2.ZERO, PI))
	check_eq(count(Type.DISPELLED), 1, "kapan kırılmadı")


func test_stormcaller_strikes_at_a_distance() -> void:
	setup(7.0)
	be(a, "mage", "stormcaller")
	use_fully("thunderfall")
	check_eq(count(Type.HIT), 1, "yıldırım")


func test_warden_ground_heals_friends_and_slows_foes() -> void:
	setup(2.0)
	be(a, "cleric", "warden")
	a.health = 40.0
	use_fully("sanctuary", 120)
	check(a.health > 48.0, "alan iyileştirmedi: %.1f" % a.health)
	check(b.effects[Status.SLOW] > 0, "yavaşlatmadı")


func test_trickster_smoke_hides() -> void:
	be(a, "rogue", "trickster")
	use_fully("smoke")
	check(world.is_hidden(a), "duman gizlemedi")
	run(book.by_key("smoke").life)
	check(not world.is_hidden(a), "duman dağılmadı")


func test_necromancer_needs_a_body() -> void:
	be(a, "summoner", "necromancer")
	use(Slot.MASTERY, 4)
	check_eq(first(Type.DENIED).zone, CombatEvent.Lack.NO_BODY, "sebep")
	check_near(a.essence, 100.0, "öz geri gelmedi", 0.01)
	var body := world.add_fighter(9, FighterDef.load_from(balance, "ghoul"), Vector3(2, 0, 0))
	body.party = -1
	world._lose_health(body, 999.0, A, log)
	use_fully("raise_dead")
	check_eq(world.summons.size(), 1, "ölü kalkmadı")
	check(world.body_near(a.position, 9.0) == null, "beden iki kez kullanılır")


func test_demolitionist_mine_throws_back() -> void:
	setup(8.0)
	be(a, "artificer", "demolitionist")
	use_fully("landmine", 80)
	var mine: Field = world.fields.values()[0]
	a.position = mine.position
	run(3)
	check_eq(world.fields.size(), 1, "sahibi bastı")
	a.position = Vector3(0, 0, 9)
	b.position = mine.position
	run(3)
	check(count(Type.BURST) == 1 and count(Type.HIT) == 1, "mayın patlamadı")


func test_weapon_skills_follow_the_weapon() -> void:
	for pair: Array in [["steel_sword", "whirl"], ["guard_sword", "shield_bash"], ["hunting_bow", "arrow_fan"]]:
		setup(1.6)
		arm(A, pair[0])
		check_eq(book.in_slot(a, world.defs[A], Slot.WEAPON).key, pair[1], pair[0])
		use_fully(pair[1], 20)
		check(count(Type.HIT) >= 1, "%s vurmadı" % pair[1])


## B8: mastery ham güç değildir.
func test_mastery_stays_within_its_bands() -> void:
	var cap: float = balance.num("mastery.max_passive_stat_bonus")
	var band: float = balance.num("mastery.ability_damage_band")
	for mastery in book.masteries.slice(1):
		check(mastery.passive_share <= cap, "%s pasifi yüksek" % mastery.key)
		if mastery.ability == null or mastery.ability.full_damage() == 0.0:
			continue
		var near := book.paths[mastery.path].abilities.any(func(base: AbilityDef) -> bool:
			return base.full_damage() > 0.0 and absf(mastery.ability.full_damage() / base.full_damage() - 1.0) <= band)
		check(near, "%s hasarı bandın dışında" % mastery.ability.key)
