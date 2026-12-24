extends WorldCase
## Yaratık ve boss (B18, 9.23, B10): fark etme, kovalama, dönme, yer işaretli saldırı, sabit havuz.

const FOE := Creatures.FIRST_ID

var foe: FighterState


## A, yaratıktan distance kadar uzakta; B uzakta.
func _meet(creature: String, distance: float, random_seed: int = 1) -> void:
	setup("yellow", random_seed)
	var layout := world.layout
	layout.camps.clear()
	layout.add_camp(creature, Vector3.ZERO, 1, 0.0)
	world.creatures = Creatures.new(balance, layout, world.combat, world.objects, world.random)
	place(A, Vector3(0, 0, distance))
	foe = world.combat.fighters[FOE]
	foe.yaw = PI
	place(B, Vector3(90, 0, 90))


func _kill_foe() -> void:
	world.combat._lose_health(foe, 10000.0, A, log)
	log.append(world.combat.kill(FOE, A))
	world._queued.append(log[-1])
	run(1)


func test_notices_by_distance_direction_and_sight() -> void:
	for case: Array in [[9.0, PI, false, true], [15.0, PI, false, false], [9.0, 0.0, false, false], [9.0, PI, true, false]]:
		_meet("ghoul", case[0])
		foe.yaw = case[1]
		if case[2]:
			world.combat.arena.add_box(Vector3(0, 1.5, 4.5), Vector3(12, 3, 0.5))
		run(1)
		check_eq(world.creatures.spots[0].brain.target_id == A, case[3], "fark etme %s" % [case])


func test_ghoul_chases_attacks_and_goes_home() -> void:
	_meet("ghoul", 9.0)
	for i in 600:
		run(1)
		a.health = 100.0
		if count(Type.HIT) > 1:
			break
	check(count(Type.HIT) > 1, "gulyabani vuramadı")
	place(A, Vector3(70, 0, 0))
	run(900)
	check(foe.position.distance_to(Vector3.ZERO) < 4.5, "yuvasına dönmedi: %s" % foe.position)


func test_ghoul_walks_around_a_wall() -> void:
	_meet("ghoul", 8.0)
	run(5)
	world.combat.arena.add_box(Vector3(0, 1.5, 4), Vector3(4, 3, 0.6))
	run(420)
	check(count(Type.HIT) + count(Type.BLOCKED) > 0, "duvarı dolanamadı: %s" % foe.position)


func test_creatures_do_not_hurt_each_other_but_strangers_do() -> void:
	_meet("ghoul", 9.0)
	world.combat.fighters[A].party = Creatures.PARTY
	check_near(world.combat.damage_share(FOE, A), 0.0, "aynı tür")
	world.combat.fighters[A].party = 0
	check_near(world.combat.damage_share(FOE, A), 1.0, "oyuncuya")


func _slam(at: Vector3, input: Callable = Callable()) -> void:
	_meet("warden", 30.0)
	foe.yaw = PI
	place(A, at)
	var def := world.combat.defs[FOE]
	world.creatures.spots[0].is_alive = false
	world.creatures.spots[0].is_awake = false
	world.creatures.spots[0].body_until = 0
	world.creatures.spots[0].born_at = 1 << 40
	foe.start(Action.ATTACK, def.attacks[def.special_index].total())
	foe.attack_index = def.special_index
	for i in def.attacks[def.special_index].windup + 8:
		var left := def.attacks[def.special_index].windup - foe.action_tick
		run(1, input.call(left) if input.is_valid() else command())


func test_slam_hits_only_its_marked_circle() -> void:
	_slam(Vector3(0, 0, 5.0))
	check_eq(count(Type.HIT), 1, "daire içi")
	_slam(Vector3(0, 0, 5.8))
	check_eq(count(Type.HIT), 0, "daire dışı")
	_slam(Vector3(0, 0, -2.0))
	check_eq(count(Type.HIT), 0, "arkası")


func test_slam_can_be_dodged_blocked_but_not_parried() -> void:
	_slam(Vector3(0, 0, 3.0), func(left: int) -> CombatInput: return command(Press.DODGE if left == 5 else 0, Vector2(0, -1)))
	check_eq(count(Type.HIT), 0, "kaçış")
	_slam(Vector3(0, 0, 3.0), func(_left: int) -> CombatInput: return command(Press.BLOCK))
	check_eq(count(Type.BLOCKED), 1, "block")
	_slam(Vector3(0, 0, 3.0), func(left: int) -> CombatInput: return command(Press.PARRY if left == 6 else 0))
	check_eq([count(Type.PARRIED), count(Type.HIT)], [0, 1], "parry")


func test_pillar_shelters_from_slam() -> void:
	_meet("warden", 30.0)
	world.combat.arena.add_box(Vector3(0, 2, 2.4), Vector3(1.2, 4, 0.8))
	var arena := world.combat.arena
	check(arena.first_hit(Vector3(0, 1, 0), Vector3(0, 1, 4)) != null, "sütun kurulmadı")
	place(A, Vector3(0, 0, 4.0))
	var def := world.combat.defs[FOE]
	var struck := world.combat._strike_area(foe, def.attacks[def.special_index], [a])
	check_eq(struck.contacts.size(), 0, "sütunun arkası")


func test_boss_drops_its_own_gear_scaled_by_zone_damage() -> void:
	var full := 0
	var helms := 0
	for number in 30:
		_meet("warden", 30.0, number)
		var toughness: float = balance.num("loot_pools.warden.gear_toughness") * world.combat.defs[FOE].health
		world.combat.zone_damage[FOE] = [toughness * 1.1, toughness * 0.5, 0.0, 0.0]
		_kill_foe()
		for object: WorldObject in world.objects.all.values():
			match object.items[0].def.key:
				"warden_helm":
					helms += 1
				"warden_cuirass":
					check_near(object.items[0].durability, 0.5, "hasarlı göğüs", 0.001)
				"warden_blade", "warden_greaves":
					full += 1
					check_near(object.items[0].durability, 1.0, "hasarsız parça", 0.001)
	check_eq(helms, 0, "parçalanan miğfer düştü")
	check(full > 40, "boss takımı seyrek düşüyor: %d/60" % full)


func test_pool_is_the_same_for_one_or_ten_fighters() -> void:
	# B10 Sabit havuz: aynı tohumda, tek kişiyle ve on kişiyle ganimet birebir aynıdır.
	for number in 10:
		var results: Array = []
		for crowd in [1, 10]:
			_meet("warden", 6.0, number)
			for i in crowd - 1:
				world.add_player(10 + i)
				world.combat.reset_fighter(10 + i, Vector3(3 + i, 0, 8), 0.0)
			world.random.seed = number
			_kill_foe()
			results.append(world.objects.all.values().map(func(o: WorldObject) -> String: return o.items[0].def.key))
		check(results[0].size() >= 3, "havuz boş")
		check_eq(results[1], results[0], "ganimet")


func test_hits_are_counted_per_zone() -> void:
	_meet("warden", 30.0)
	place(A, Vector3(0, 0, 1.8))
	world.creatures.spots[0].is_alive = false
	world.creatures.spots[0].body_until = 1 << 40
	run(60, command(Press.LIGHT))
	var total := 0.0
	for one in world.combat.zone_damage[FOE]:
		total += one
	check_near(total, 300.0 - foe.health, "bölge toplamı", 0.01)
	check(total > 0.0, "isabet yok")


func test_boss_returns_within_its_window() -> void:
	_meet("warden", 30.0)
	_kill_foe()
	var window: Vector2 = balance.num_range("creatures.warden.respawn_s")
	var spot := world.creatures.spots[0]
	var wait := spot.born_at - world.combat.tick
	check(wait >= int(window.x * 60.0) - 1 and wait <= int(window.y * 60.0) + 1, "pencere dışı: %d" % wait)
	world.combat.tick = spot.born_at
	run(Creatures.TEND_EVERY + 1)
	check(spot.is_alive and not world.combat.fighters[FOE].is_down(), "boss dönmedi")
	check_near(world.combat.fighters[FOE].health, 300.0, "sabit güç (B18)")


func test_ghoul_waits_for_players_to_leave() -> void:
	_meet("ghoul", 5.0)
	_kill_foe()
	world.combat.tick = world.creatures.spots[0].born_at
	run(2)
	check(not world.creatures.spots[0].is_alive, "oyuncunun önünde doğdu")
	place(A, Vector3(0, 0, 60))
	run(2)
	check(world.creatures.spots[0].is_alive, "oyuncu gidince doğmadı")
