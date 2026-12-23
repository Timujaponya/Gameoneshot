extends AbilityCase
## Mastery dallarının üçüncü yuvası (B8 Sınıflar ve mastery, V-60). Çağrılar test_servants.gd'dedir.


func _add(id: int, at: Vector3, party: int = 0) -> FighterState:
	var s := world.add_fighter(id, FighterDef.load_from(balance, "player"), at)
	s.party = party
	return s


## Savaşçıyı durumunu bozmadan taşır.
func place(id: int, at: Vector3) -> void:
	world.fighters[id].position = at
	world.fighters[id].velocity = Vector3.ZERO


func test_every_branch_is_open() -> void:
	for mastery: AbilityBook.Mastery in book.masteries.slice(1):
		check(mastery.ability != null and mastery.passive_share > 0.0, "%s kapalı" % mastery.key)


func test_berserker_reaps_life_three_times() -> void:
	setup(1.6)
	be(a, "warrior", "berserker")
	a.health = 40.0
	use_fully("frenzy")
	check_eq(count(Type.HIT), 3, "vuruş")
	check(a.health > 45.0, "can almadı: %.1f" % a.health)


func test_guardian_wards_friends_only() -> void:
	setup(3.0)
	be(a, "warrior", "guardian")
	var friend := _add(3, Vector3(2, 0, 0), 1)
	a.party = 1
	use_fully("shield_call")
	check(a.effects[Status.WARD] > 0 and friend.effects[Status.WARD] > 0, "dost korunmadı")
	check_eq(b.effects[Status.WARD], 0, "düşman korundu")


func test_ward_reduces_damage() -> void:
	setup(1.6)
	var losses: Array[float] = []
	for ward in 2:
		b.health = 100.0
		b.effects[Status.WARD] = ward * 1000
		be(a, "warrior")
		a.cooldowns.fill(0)
		a.stamina = 100.0
		place(A, Vector3.ZERO)
		place(B, Vector3(0, 0, -1.6))
		use_fully("earthsplitter", 60)
		losses.append(100.0 - b.health)
	check_near(losses[1] / losses[0], rules.ward_damage, "koruma payı", 0.02)


func test_marksman_pierces_the_line() -> void:
	setup(5.0)
	be(a, "ranger", "marksman")
	var second := _add(3, Vector3(0, 0, -7.5))
	use_fully("piercing_shot", 40)
	check(b.health < 100.0 and second.health < 100.0, "ikisini de delmedi")
	check_eq(count(Type.HIT), 2, "her birine bir kez")


func test_piercing_shot_stops_at_a_guard() -> void:
	setup(5.0)
	be(a, "ranger", "marksman")
	var second := _add(3, Vector3(0, 0, -9.0))
	use(Slot.MASTERY, 120, command(Press.BLOCK, Vector2.ZERO, PI))
	check_eq(count(Type.BLOCKED), 1, "block")
	check_eq(second.health, 100.0, "savunmadan geçti")


func test_pyromancer_wall_burns_who_crosses() -> void:
	setup(12.0)
	be(a, "mage", "pyromancer")
	use_fully("fire_wall")
	check_eq(world.fields.size(), 3, "alan sayısı")
	place(B, Vector3(2.1, 0, -4))
	run(20)
	check(b.effects[Status.BURN] > 0, "duvarın ucu yakmadı")
	check_eq(a.effects[Status.BURN], 0, "kendini yaktı")


func test_frostweaver_roots_and_chills() -> void:
	setup(3.0)
	be(a, "mage", "frostweaver")
	use_fully("frost_nova")
	check(b.effects[Status.ROOT] > 0 and b.effects[Status.FROST] > 0, "ayaz tutmadı")


func test_restorer_heals_cleanses_and_revives() -> void:
	setup(12.0)
	be(a, "cleric", "restorer")
	a.party = 1
	var hurt := _add(3, Vector3(2, 0, 0), 1)
	var fallen := _add(4, Vector3(-2, 0, 0), 1)
	hurt.health = 40.0
	hurt.effects[Status.PLAGUE] = 500
	world._lose_health(fallen, 500.0, B, log)
	check(fallen.is_down() and fallen.blood_ticks > 0, "kurulum")
	use_fully("renewal")
	check(hurt.health > 65.0, "iyileşmedi: %.1f" % hurt.health)
	check_eq(hurt.effects[Status.PLAGUE], 0, "arınmadı")
	check(not fallen.is_down(), "kalkmadı")


func test_plague_halves_healing_and_spreads_once_weaker() -> void:
	setup(6.0)
	be(a, "cleric", "plaguebringer")
	var near := _add(3, b.position + Vector3(2, 0, 0))
	use_fully("plague_bolt", 90)
	check(b.effects[Status.PLAGUE] > 0 and b.effects[Status.POISON] > 0, "veba tutmadı")
	check(near.effects[Status.PLAGUE] > 0, "yayılmadı")
	check(near.effects[Status.PLAGUE] < b.effects[Status.PLAGUE], "yayılan zayıflamadı")
	b.health = 20.0
	world.heal(B, 20.0, B, 0, log)
	check_near(b.health, 30.0, "iyileşme payı", 0.01)
	run(900)
	check_eq(near.effects[Status.PLAGUE] + b.effects[Status.PLAGUE], 0, "veba sönmedi")


func test_assassin_silences_skills_but_not_steel() -> void:
	setup(1.5)
	be(a, "rogue", "assassin")
	be(b, "warrior")
	use(Slot.MASTERY, 30)
	check(b.effects[Status.SILENCE] > 0, "susmadı")
	run(2, command(), command(Press.SKILL_1, Vector2.ZERO, PI))
	check(b.action != Action.CAST, "susturulan yetenek kullandı")
	run(2, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.LIGHT, Vector2.ZERO, PI))
	check_eq(b.action, Action.ATTACK, "silahı da sustu")
	run(80, command(), command(0, Vector2.ZERO, PI))
	run(2, command(), command(Press.SKILL_5, Vector2.ZERO, PI))
	check_eq(b.effects[Status.SILENCE], 0, "kontrol bozma çözmedi")


func test_shadowdancer_returns_to_the_mark() -> void:
	setup(20.0)
	be(a, "rogue", "shadowdancer")
	use(Slot.MASTERY, 50)
	check_eq(world.fields.size(), 1, "iz")
	place(A, Vector3(8, 0, 0))
	use(Slot.MASTERY, 12)
	check_near(a.position.distance_to(Vector3.ZERO), 0.0, "dönmedi", 0.3)
	check_eq(world.fields.size(), 0, "iz kaldı")
	check(a.cooldowns[Slot.MASTERY] > 600, "bekleme başlamadı")


func test_shadow_mark_has_a_leash_and_an_end() -> void:
	setup(20.0)
	be(a, "rogue", "shadowdancer")
	use(Slot.MASTERY, 50)
	place(A, Vector3(27, 0, 0))
	var far := a.position
	use(Slot.MASTERY, 12)
	check_near(a.position.distance_to(far), 0.0, "uzaktan döndü", 0.3)
	run(610)
	check(world.fields.is_empty(), "iz sönmedi")
	check(a.cooldowns[Slot.MASTERY] > 700, "sönen izden sonra bekleme yok")


func test_demonologist_pays_in_blood() -> void:
	setup(12.0)
	be(a, "summoner", "demonologist")
	a.health = 10.0
	use(Slot.MASTERY, 6)
	check_eq(count(Type.DENIED), 1, "canı yetmeden çağırdı")
	a.health = 60.0
	a.combat_ticks = 600
	use_fully("call_demon")
	check_near(a.health, 60.0 - book.by_key("call_demon").blood, "bedel", 0.01)
	check_eq(world.summons.size(), 1, "çağrı")


func test_alchemist_flask_mends_friends_and_soaks_foes() -> void:
	setup(6.2)
	be(a, "artificer", "alchemist")
	a.party = 1
	var friend := _add(3, b.position + Vector3(1.4, 0, 0), 1)
	friend.health = 40.0
	use_fully("elixir_flask", 90)
	check(friend.health > 50.0, "dost iyileşmedi: %.1f" % friend.health)
	check(b.effects[Status.WET] > 0 or b.effects[Status.SLOW] > 0, "düşman ıslanmadı")
	check_eq(b.health, 100.0, "hasar vermemeli")
