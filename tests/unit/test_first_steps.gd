extends EconomyCase
## İlk otuz dakika (B19): sıra, sayılan işler, bedava rehber, ölümde kalanlar, kayıt.

const Step := FirstSteps.Step
const NEST := Vector3(-62, 0, 62)
const GRAVE := Vector3(-60, 0, -70)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.arena.half_extent = 200.0
	layout.add_station("board", "Pano", TOWN + Vector3(-10, 0, 0), "Kasaba")
	layout.add_station("guide", "Rehber", TOWN + Vector3(10, 0, 0), "Kasaba")
	layout.stations[-1].facing = Vector3(-1, 0, 0)
	layout.add_place("Kasaba", TOWN, 15.0)
	layout.add_place("Kuru Dere", NEST, 11.0)
	layout.add_camp("starved_ghoul", NEST, 2, 3.5)
	layout.add_place("Unutulmuş Mezarlık", GRAVE, 11.0)
	layout.add_camp("starved_ghoul", GRAVE, 3, 3.5)
	layout.add_place("Söğüt Taşı", TOWN + Vector3(80, 0, 0), 8.0)


func before_each() -> void:
	super()
	setup("green")


func has(step: Step, id: int = A) -> bool:
	return player(id).steps & 1 << step != 0


func event(type: CombatEvent.Type, source: int, target: int = 0, at: Vector3 = Vector3.ZERO) -> Array[CombatEvent]:
	return [CombatEvent.create(type, source, at, target)]


func test_steps_come_in_order_and_early_ones_count() -> void:
	check_eq(FirstSteps.current(0), Step.PATH, "ilk iş")
	check_eq(FirstSteps.current(1 << Step.PATH | 1 << Step.CAMERA), Step.WALK, "atlanan iş")
	check_eq(FirstSteps.current(FirstSteps.ALL), FirstSteps.NONE, "bitince")
	check(act(A, Op.SAW_CAMERA), "kamera")
	check(has(Step.CAMERA) and not has(Step.PATH), "sırası gelmeden yapılan sayılmadı")


func test_doing_things_marks_them() -> void:
	place(A, player_stone(A))
	run(FirstSteps.EVERY_TICKS * 2)
	check(not has(Step.WALK), "durduğu yerde yürüdü")
	place(A, player_stone(A) + Vector3(15, 0, 0))
	act(A, Op.PATH, 0, 0, 1)
	run(FirstSteps.EVERY_TICKS * 2)
	check(has(Step.WALK) and has(Step.PATH), "yürüme ve sınıf")
	run(1, command(Press.DODGE))
	run(60)
	check(has(Step.DODGE), "kaçış")
	world.give(A, Item.create(ItemCatalog.shared(balance).by_key("herb"), 1.0, 2))
	check(act(A, Op.CRAFT, 0, 0, recipe("bandage")), "sargı yapılmadı")
	check(has(Step.CRAFT), "üretim")
	place(A, TOWN + Vector3(-10, 0, 1))
	run(1)
	check(act(A, Op.OPEN, 0, 0, world.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "board")), "pano açılmadı")
	run(FirstSteps.EVERY_TICKS)
	check(has(Step.BOARD), "pano")
	check(not has(Step.BORDER) and not has(Step.FALL) and not has(Step.FIGHT), "yapılmayan sayıldı")
	check(not has(Step.CRAFT, B), "başkasının işi sayıldı")


func test_first_fall_by_death_or_by_clearing_the_graveyard() -> void:
	knock_down(A)
	world.combat.fighters[A].blood_ticks = 1
	run(5)
	check(has(Step.FALL), "ölen öğrenmedi")
	check(was_told(A, Note.LOST_ITEM), "ne kaybettiği söylenmedi")
	var nest := world.creatures.spots.filter(func(s: Creatures.Spot) -> bool:
		return s.is_alive and s.home.distance_to(GRAVE) < 12.0)
	place(B, GRAVE + Vector3(30, 0, 0))
	check_eq(nest.size(), 3, "mezarlık")
	for i in 3:
		check(not has(Step.FALL, B), "yuva bitmeden sayıldı")
		world._queued.append(world.combat.kill(nest[i].id, B))
		run(1)
	check(has(Step.FALL, B) and has(Step.FIGHT, B), "yuvayı temizleyen sayılmadı")


func test_the_guide_is_free_for_the_current_step_only() -> void:
	player(A).money = 0
	place(A, TOWN + Vector3(9, 0, 1))
	run(1)
	var nest := world.first_steps.place_of(Step.FIGHT)
	check(not act(A, Op.HIRE_GUIDE, 0, 0, nest), "sırası gelmeden bedava")
	player(A).steps = (1 << Step.FIGHT) - 1
	check(act(A, Op.HIRE_GUIDE, 0, 0, nest), "yeni gelen parasız kaldı")
	check_eq(world.guides.all[0].rest, 0, "varınca borç")
	act(A, Op.SEND_OFF)


func test_other_maps_have_no_first_steps() -> void:
	var there := FirstSteps.new(balance, RegionLayouts.vale())
	check(not there.is_on, "vadide akış")
	var steps := FirstSteps.new(balance, RegionLayouts.world())
	check(steps.is_on, "dünyada akış yok")
	var home := RegionLayouts.world().bind_points[0].position
	for step: int in [Step.FIGHT, Step.FALL, Step.GATHER, Step.DOMAIN, Step.BOARD, Step.BORDER]:
		var goal: Variant = steps.target(step, home)
		check(goal != null and home.distance_to(goal) < 130.0, "%s için yer yok ya da uzak" % Step.keys()[step])
		check_eq(world.risk.slice_at(RegionLayouts.world().slices, goal), 0, "yeni gelen yeşilin dışına yollandı")


func test_steps_are_saved_and_old_players_are_not_new() -> void:
	player(A).steps = 37
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave._write_player(player(A), 0, world)))
	var catalog := ItemCatalog.shared(balance)
	check_eq(WorldSave._read_player(data, 0, catalog, world).steps, 37, "kayıt")
	data.erase("steps")
	check_eq(WorldSave._read_player(data, 0, catalog, world).steps, FirstSteps.ALL, "eski kayıt")
	check_eq(NetCodec.read_growth(NetCodec.growth(player(A), RecipeBook.shared(balance)), world.experience.book, RecipeBook.shared(balance))[1], 37, "paket")


func test_every_step_has_a_text() -> void:
	for step in Step.size():
		check_eq(FirstStepsPanel.TEXTS[step].size(), 2, Step.keys()[step])


func player_stone(id: int) -> Vector3:
	return world.layout.bind_points[player(id).bound].position
