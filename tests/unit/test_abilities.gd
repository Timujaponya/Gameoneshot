extends AbilityCase
## Yetenek altyapısı: cast tipleri, kesilme, öz enerjisi, yuvalar (B3 Cast tipleri, B4, 9.6, 9.14, 9.22).


func test_data_is_consistent() -> void:
	for i in range(1, book.all.size()):
		var ability := book.all[i]
		check_eq(ability.id, i, ability.key)
		if ability.is_natural:
			# Bedeli ve hazırlığı onu salan yaratık saldırısındadır (test_bosses).
			continue
		check(ability.cooldown > 0 and ability.stamina + ability.essence > 0.0, "%s bedelsiz" % ability.key)
		check(ability.cast != AbilityDef.Cast.INSTANT or ability.windup == 0, "%s anlık ama hazırlıklı" % ability.key)
		check(ability.cast == AbilityDef.Cast.INSTANT or ability.windup > 0, "%s hazırlıksız" % ability.key)
	check_eq(book.paths.size(), 8, "yedi sınıf")
	check_eq(book.masteries.size(), 22, "yirmi bir dal")
	for path in book.paths.slice(1):
		check_eq(path.abilities.size(), 2, path.key)
		check_eq(book.masteries.filter(func(m: AbilityBook.Mastery) -> bool: return m != null and m.path == path.id).size(), 3, path.key + " dalları")


func test_casting_spends_and_waits() -> void:
	be(a, "mage")
	var ice := book.by_key("ice_lance")
	use(Slot.SECOND, 5)
	check_near(a.essence, world.defs[A].essence - ice.essence, "öz", 0.01)
	check_eq(a.action, Action.CAST, "eylem")
	run(ice.total())
	check(a.cooldowns[Slot.SECOND] > 0, "bekleme yok")
	log.clear()
	use(Slot.SECOND, 4)
	check_eq(count(Type.CAST_STARTED), 0, "beklerken kullanıldı")
	check_eq(first(Type.DENIED).zone, CombatEvent.Lack.COOLDOWN, "sebep")


func test_no_essence_no_spell() -> void:
	be(a, "mage")
	a.essence = 5.0
	use(Slot.FIRST, 4)
	check_eq(a.action, Action.FREE, "özsüz büyü")
	check_eq(first(Type.DENIED).zone, CombatEvent.Lack.ESSENCE, "sebep")


func test_empty_slot_does_nothing() -> void:
	use(Slot.FIRST, 4)
	check_eq(first(Type.DENIED).zone, CombatEvent.Lack.NOTHING_THERE, "sınıfsız")
	be(a, "warrior")
	log.clear()
	use(Slot.MASTERY, 4)
	check_eq(first(Type.DENIED).zone, CombatEvent.Lack.NOTHING_THERE, "dalsız")


func test_defence_cancels_windup_and_shortens_cooldown() -> void:
	be(a, "warrior")
	use(Slot.FIRST, 10)
	run(6, command(Press.DODGE))
	check_eq(a.action, Action.DODGE, "kaçış")
	check_eq(count(Type.INTERRUPTED), 1, "kesilme")
	check(a.cooldowns[Slot.FIRST] <= roundi(book.by_key("earthsplitter").cooldown * rules.interrupted_cooldown), "bekleme kısalmadı")
	run(60)
	check_eq(count(Type.HIT), 0, "kesilen yetenek vurdu")


func test_strong_hit_breaks_windup_and_weak_does_not() -> void:
	for poise: float in [5.0, 30.0]:
		setup(1.5)
		be(a, "mage")
		use(Slot.SECOND, 10)
		var strike := Caster._strike(B, b.position, book.by_key("earthsplitter"), a, 1, a.position, 0.1)
		var attack := AttackDef.new()
		attack.damage = 1.0
		attack.damage_type = "blunt"
		attack.poise_damage = poise
		strike.attack = attack
		world._apply(strike, Action.FREE, log)
		check_eq(a.action, Action.CAST if poise < 20.0 else Action.FREE, "poise %d" % poise)


func test_instant_cast_is_never_broken() -> void:
	be(a, "cleric")
	use(Slot.SECOND, 3)
	world._disturb_cast(a, 40.0, log)
	check_eq(a.action, Action.CAST, "anlık kesildi")


func test_light_hits_lengthen_a_channel_up_to_a_limit() -> void:
	be(a, "summoner")
	var call := book.by_key("call_wraith")
	use(Slot.FIRST, 20)
	for i in 20:
		world._disturb_cast(a, 3.0, log)
	check_eq(a.cast_held, rules.cast_hold_max_ticks, "uzama sınırı")
	var tick := a.action_tick
	run(rules.cast_hold_max_ticks - 1)
	check_eq(a.action_tick, tick, "kanalize durmadı")
	check_eq(world.summons.size(), 0, "erken geldi")
	run(call.total() - tick)
	check_eq(world.summons.size(), 1, "çağrı gelmedi")


func test_moving_breaks_a_deployment() -> void:
	be(a, "artificer")
	run(2, skill(Slot.FIRST))
	run(book.by_key("turret").total(), command(0, Vector2(1, 0)))
	check_eq(world.summons.size(), 0, "yürürken kuruldu")
	check_eq(count(Type.INTERRUPTED), 1, "kesilme")


func test_focus_restores_faster_but_leaves_open() -> void:
	b.position.z = -20.0
	a.essence = 0.0
	run(60)
	var plain := a.essence
	a.essence = 0.0
	run(60, command(Press.FOCUS, Vector2(0, -1)))
	check(a.essence > plain * 2.0, "odak hızlandırmadı: %.1f / %.1f" % [a.essence, plain])
	check(Vector2(a.position.x, a.position.z).length() < 0.01, "odaklanırken yürüdü")
	var taken := a.poise_taken
	world._take_poise(a, 10.0, false, B, log)
	check_near(a.poise_taken - taken, 10.0 * rules.focus_poise, "savunmasızlık", 0.01)


func test_swap_takes_time_and_keeps_cooldowns() -> void:
	arm(A, "steel_sword", "hunting_bow")
	a.cooldowns[Slot.WEAPON] = 400
	run(rules.swap_ticks - 4, command(Press.SWAP))
	check_eq(count(Type.SWAPPED), 0, "anında değişti")
	run(10)
	check_eq(count(Type.SWAPPED), 1, "değişmedi")
	check(a.cooldowns[AbilityBook.SPARE_COOLDOWN] > 350 and a.cooldowns[Slot.WEAPON] == 0, "beklemeler takas olmadı")


func test_prediction_matches_server_while_casting() -> void:
	b.position.z = -40.0
	be(a, "rogue")
	var twin := CombatWorld.new(rules, CombatArena.new())
	twin.add_fighter(A, world.defs[A], a.position, a.yaw)
	twin.fighters[A].apply_array(a.to_array())
	var nobody: Array[FighterState] = []
	for i in 150:
		var input := command(CombatInput.SKILLS[i / 40 % 2] if i % 40 < 3 else 0, Vector2(0.4, -1), 0.3)
		run(1, input)
		twin.predict(A, input, nobody)
	check_near(twin.fighters[A].position.distance_to(a.position), 0.0, "yer", 0.0001)
	check_eq(twin.fighters[A].cooldowns, a.cooldowns, "beklemeler")
