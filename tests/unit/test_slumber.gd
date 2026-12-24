extends WorldCase
## Yakınında oyuncu olmayanın savaşçısı yoktur (docs/WORLD.md D.2); bunu oyuncu fark edemez.

const NEST := Vector3(80, 0, -80)
const POST := Vector3(-90, 0, -90)

var spot: Creatures.Spot


func furnish(layout: RegionLayout) -> void:
	layout.arena.half_extent = 400.0
	layout.add_camp("ghoul", NEST, 2, 3.0)
	layout.add_station("terminal", "Ulak", POST + Vector3(3, 0, 0), "Köy")
	layout.add_post("Köy", POST)


func setup(zone: String, random_seed: int = 1) -> void:
	super.setup(zone, random_seed)
	spot = world.creatures.spots[0]
	leave()


## İki oyuncu da her şeyden uzakta.
func leave() -> void:
	place(A, Vector3(380, 0, 380))
	place(B, Vector3(376, 0, 380))
	run(Creatures.TEND_EVERY)


func near(at: Vector3, distance: float) -> void:
	place(A, at + Vector3(0, 0, distance))


func has_fighter() -> bool:
	return world.combat.fighters.has(spot.id)


func test_a_far_nest_has_no_fighters_and_wakes_before_it_is_seen() -> void:
	check(spot.is_alive and not spot.is_awake and not has_fighter(), "uzaktaki yuva ayakta")
	var wake := balance.num("creatures.wake_range") as float
	check(wake > balance.num("creatures.ghoul.notice_range") * 4.0, "yaratık görüş alanından yeni çıkarken uyanıyor")
	near(NEST, wake + 10.0)
	check(not has_fighter(), "uzaktan uyandı")
	near(NEST, wake - 1.0)
	check(has_fighter(), "yaklaşınca uyanmadı")
	check_eq(world.combat.fighters[spot.id].position, spot.home, "yeri")
	near(NEST, wake * 1.1)
	run(Creatures.TEND_EVERY)
	check(has_fighter(), "sınırda gidip gelince uyudu")
	leave()
	check(not has_fighter(), "uzaklaşınca uyumadı")


func test_wounds_last_through_sleep_and_heal_with_time() -> void:
	near(NEST, 20.0)
	var full := world.combat.fighters[spot.id].health
	world.combat.fighters[spot.id].health = full * 0.3
	world.combat.fighters[spot.id].wounds[BodyZones.Zone.TORSO] = 0.4
	world.combat.zone_damage[spot.id][BodyZones.Zone.TORSO] = 25.0
	leave()
	check(not has_fighter(), "yaralı uyumadı")
	near(NEST, 20.0)
	var s := world.combat.fighters[spot.id]
	check(s.health < full * 0.4, "kaçıp dönünce iyileşmiş")
	check_near(world.combat.zone_damage[spot.id][BodyZones.Zone.TORSO], 25.0, "bölge hasarı (B10)")
	leave()
	world.combat.tick += CombatRules.to_ticks(3600.0)
	near(NEST, 20.0)
	check(world.combat.fighters[spot.id].health > full * 0.9, "bir saatte iyileşmedi")


func test_a_chasing_creature_does_not_vanish() -> void:
	near(NEST, 20.0)
	world.combat.fighters[spot.id].position = NEST + Vector3(0, 0, 190)
	place(A, NEST + Vector3(0, 0, 200))
	run(Creatures.TEND_EVERY)
	check(has_fighter(), "peşindeki yaratık oyuncunun yanında yok oldu")


## Doğuş penceresi (B18) kimse yokken de işler.
func test_the_respawn_window_runs_while_nobody_is_near() -> void:
	near(NEST, 40.0)
	world.combat._lose_health(world.combat.fighters[spot.id], 10000.0, -1, log)
	world.creatures.after_step(log, [])
	log.clear()
	check(not spot.is_alive, "ölmedi")
	leave()
	world.combat.tick = spot.born_at - 1
	check(not spot.is_alive, "erken doğdu")
	run(3)
	check(spot.is_alive and not has_fighter(), "uzaktayken doğmadı ya da savaşçı üretti")
	near(NEST, 40.0)
	check(has_fighter(), "dönünce ayakta değil")


func test_guards_sleep_and_wake_at_their_post() -> void:
	var guard := world.society.justice.guards.all[0]
	check(guard.is_alive and not guard.is_awake and not world.combat.fighters.has(guard.id), "uzaktaki muhafız ayakta")
	near(POST, 20.0)
	run(Creatures.TEND_EVERY)
	check(guard.is_awake, "yanına gelince uyanmadı")
	check(world.combat.fighters[guard.id].position.distance_to(guard.post) < 1.0, "nöbet yerinde değil")
	leave()
	run(Creatures.TEND_EVERY)
	check(not world.combat.fighters.has(guard.id), "uzaklaşınca uyumadı")


## Kareli ayırma, bütün çiftlere bakanla aynı sonucu verir (9.12).
func test_separation_by_cells_equals_every_pair() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for i in 40:
		world.combat.add_fighter(500 + i, FighterDef.load_from(balance, "ghoul"), Vector3.ZERO, 0.0)
	var ids := world.combat.fighters.keys()
	for round_nr in 20:
		var old: Dictionary[int, Vector3] = {}
		var start: Dictionary[int, Vector3] = {}
		for id in ids:
			start[id] = Vector3(random.randf_range(-9, 9), 0, random.randf_range(-9, 9))
			old[id] = start[id] - Vector3(random.randf_range(-0.1, 0.1), 0, random.randf_range(-0.1, 0.1))
			world.combat.fighters[id].position = start[id]
		world.combat._separate(ids, old)
		var got := ids.map(func(id: int) -> Vector3: return world.combat.fighters[id].position)
		for id in ids:
			world.combat.fighters[id].position = start[id]
		_separate_all(ids, old)
		if got != ids.map(func(id: int) -> Vector3: return world.combat.fighters[id].position):
			check(false, "%d. dizilişte ayrıldı" % round_nr)
	check(true, "")


func _separate_all(ids: Array, old: Dictionary[int, Vector3]) -> void:
	var combat := world.combat
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var one := combat.fighters[ids[i]]
			var two := combat.fighters[ids[j]]
			if combat._is_ghost(one) or combat._is_ghost(two):
				continue
			var shifts := combat._separation(one, two, combat._flat(one.position - old[one.id]), combat._flat(two.position - old[two.id]),
					combat.defs[one.id].mass, combat.defs[two.id].mass)
			combat._shift(one, shifts[0])
			combat._shift(two, shifts[1])
