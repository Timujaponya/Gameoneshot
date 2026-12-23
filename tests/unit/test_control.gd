extends AbilityCase
## Kontrol etkileri, azalan verim, kontrol bozma, elementler (9.1-9.5, 9.26).


func _hit(target: FighterState, element: String, effects: Dictionary[int, int] = {}) -> float:
	var attack := AttackDef.new()
	attack.damage = 10.0
	attack.damage_type = element
	attack.penetration = 100.0
	attack.effects = effects
	var strike := Caster._strike(A, a.position, book.by_key("earthsplitter"), target, 1, target.position, 1.0)
	strike.can_crit = false
	strike.attack = attack
	var before := target.health
	world._apply(strike, Action.FREE, log)
	return before - target.health


func test_repeated_control_fades_then_stops() -> void:
	var lengths: Array[int] = []
	for i in 4:
		b.effects[Status.STUN] = 0
		world.afflict(b, {Status.STUN: 100}, A, log)
		lengths.append(b.effects[Status.STUN])
	check_eq(lengths, [100, 50, 25, 0], "azalan verim")


func test_root_and_stun_share_resistance() -> void:
	world.afflict(b, {Status.STUN: 100}, A, log)
	world.afflict(b, {Status.ROOT: 100}, A, log)
	check_eq(b.effects[Status.ROOT], 50, "ortak direnç")


func test_resistance_wears_off() -> void:
	world.afflict(b, {Status.ROOT: 100}, A, log)
	run(rules.control_window_ticks + 1)
	world.afflict(b, {Status.ROOT: 100}, A, log)
	check_eq(b.effects[Status.ROOT], 100, "direnç sıfırlanmadı")


func test_boss_is_controlled_briefly() -> void:
	var boss := world.add_fighter(7, FighterDef.load_from(balance, "warden"), Vector3(5, 0, 0))
	world.afflict(boss, {Status.STUN: 100}, A, log)
	check(boss.effects[Status.STUN] < 50, "boss tam sersemledi")


func test_stun_stops_and_break_free_ends_it() -> void:
	world.afflict(b, {Status.STUN: 120}, A, log)
	run(10, command(), command(Press.LIGHT, Vector2(1, 0), PI))
	check_eq(b.action, Action.STAGGER, "sersemken davrandı")
	run(4, command(), command(Press.SKILL_5, Vector2.ZERO, PI))
	check(b.action != Action.STAGGER and b.effects[Status.STUN] == 0, "silkinemedi")
	check(b.effects[Status.RESIST] > 0, "koruma yok")
	world.afflict(b, {Status.STUN: 120}, A, log)
	check_eq(b.effects[Status.STUN], 0, "korunurken sersemledi")


func test_break_free_does_not_end_a_plain_stagger() -> void:
	world._stagger(b, 60, A, log)
	run(5, command(), command(Press.SKILL_5, Vector2.ZERO, PI))
	check_eq(b.action, Action.STAGGER, "poise sendelemesi bozuldu")


func test_block_stops_effects() -> void:
	setup(3.5)
	be(a, "mage")
	run(20, command(), command(Press.BLOCK, Vector2.ZERO, PI))
	use(Slot.FIRST, 40, command(Press.BLOCK, Vector2.ZERO, PI))
	check(count(Type.BLOCKED) > 0 and b.effects[Status.BURN] == 0, "blokta yandı")


func test_shock_needs_water() -> void:
	var dry := _hit(b, "lightning")
	b.effects[Status.WET] = 100
	var wet := _hit(b, "lightning")
	check_near(wet / dry, rules.shock_factor, "ıslak çarpanı", 0.01)
	check(b.effects[Status.STUN] > 0 and b.effects[Status.WET] == 0, "çarpılmadı")


func test_cold_freezes_the_frosted() -> void:
	_hit(b, "cold", {Status.FROST: 200})
	check_eq(b.effects[Status.STUN], 0, "ilk soğuk dondurdu")
	_hit(b, "cold", {Status.FROST: 200})
	check(b.effects[Status.STUN] > 0 and b.effects[Status.FROST] == 0, "ikinci soğuk dondurmadı")


func test_fire_melts_then_steams() -> void:
	b.effects[Status.FROST] = 200
	var burn: Dictionary[int, int] = {Status.BURN: 200}
	var full := _hit(b, "fire", burn)
	check(b.effects[Status.WET] > 0 and b.effects[Status.BURN] == 0, "erimedi")
	check_near(_hit(b, "fire", burn) / full, rules.steam_factor, "buhar", 0.01)


func test_wind_spreads_fire_to_foes_only() -> void:
	var near := world.add_fighter(3, player_def, b.position + Vector3(2, 0, 0))
	var far := world.add_fighter(4, player_def, b.position + Vector3(9, 0, 0))
	b.effects[Status.BURN] = 60
	_hit(b, "wind")
	check(near.effects[Status.BURN] > 0 and far.effects[Status.BURN] == 0 and a.effects[Status.BURN] == 0, "sıçrama")


func test_party_shortens_effects_by_zone() -> void:
	a.party = 1
	b.party = 1
	world.friendly_fire = 0.25
	world.afflict(b, {Status.SLOW: 100}, A, log)
	check_eq(b.effects[Status.SLOW], 25, "dost payı")


func test_dying_to_poison_belongs_to_the_poisoner() -> void:
	world.afflict(b, {Status.POISON: 300}, A, log)
	b.health = 1.0
	run(60)
	check_eq(first(Type.DOWNED).source, A, "sorumlu")
