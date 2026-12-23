extends EconomyCase
## Tırmanma, halat ve taşınır köprü (B16 10.10).

const UP := Vector2(0, -1)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.arena.add_box(Vector3(-40, 1.5, -40), Vector3(6, 3, 4), 0.0, "rock")
	layout.arena.add_box(Vector3(-60, 4, -40), Vector3(8, 8, 8), 0.0, "cliff")
	layout.arena.add_box(Vector3(-60, 4, -53), Vector3(8, 8, 8), 0.0, "ice_cliff")
	layout.arena.add_box(Vector3(-20, 1.5, -40), Vector3(6, 3, 4), 0.0, "house")
	layout.add_camp("ghoul", Vector3(-40, 0, -30), 1, 0.0)


func climb(ticks: int, move: Vector2 = UP) -> void:
	run(ticks, command(Press.JUMP, move))


## Tepeye varınca durur; tuşu bırakmayan öteki yandan yürüyüp düşerdi.
func climb_to_top(id: int) -> void:
	var s := world.combat.fighters[id]
	run(20, command(Press.JUMP, UP), command(Press.JUMP, UP, 0.0))
	for i in 500:
		if s.action != Action.CLIMB:
			return
		run(1, command(Press.JUMP, UP), command(Press.JUMP, UP, 0.0))


func test_holding_jump_climbs_a_rock() -> void:
	place(A, Vector3(-40, 0, -37.4))
	var before := a.stamina
	climb(40)
	check_eq(a.action, Action.CLIMB, "tutunmadı")
	climb(160)
	check_near(a.position.y, 3.0, "tepede değil", 0.01)
	check(a.grounded and a.action == Action.FREE, "tepede ayakta değil")
	check(a.stamina < before - 20.0, "soluk harcamadı")


func test_letting_go_falls_and_pulling_back_descends() -> void:
	place(A, Vector3(-40, 0, -37.4))
	climb(80)
	var high := a.position.y
	check(high > 0.8, "çıkmadı")
	climb(30, Vector2.ZERO)
	check_near(a.position.y, high, "asılı durmadı", 0.01)
	climb(30, -UP)
	check(a.position.y < high - 0.3, "inmedi")
	run(60)
	check_eq([a.position.y, a.action], [0.0, Action.FREE], "bırakınca düşmedi")


func test_only_some_surfaces_can_be_climbed() -> void:
	for x: float in [-20.0, -60.0]:
		place(A, Vector3(x, 0, -37.4 if x > -30.0 else -35.4))
		climb(200)
		check(a.position.y < 1.5, "tırmanılmaz yüzeye çıktı: %s" % a.position)


func test_exhaustion_drops_the_climber() -> void:
	place(A, Vector3(-40, 0, -37.4))
	climb(60)
	a.stamina = 1.0
	climb(60)
	check(a.position.y < 1.2 and a.action != Action.CLIMB, "soluksuz tırmandı")


func test_a_hit_that_staggers_drops_the_climber() -> void:
	place(A, Vector3(-40, 0, -37.4))
	climb(60)
	a.start(Action.STAGGER, 40)
	var high := a.position.y
	climb(30)
	check(a.position.y < high - 0.4, "sendeleyen asılı kaldı")


func rope_up() -> void:
	place(A, Vector3(-60, 0, -35.3))
	var index := give(A, item("rope"))
	check(act(A, Op.USE, index), "halat kurulamadı")


func test_a_rope_opens_the_cliff_to_everyone() -> void:
	rope_up()
	check_eq(amount_of(A, "rope"), 0, "halat çantada kaldı")
	place(A, Vector3(-50, 0, -30))
	place(B, Vector3(-60, 0, -35.4))
	climb_to_top(B)
	check_near(b.position.y, 8.0, "halatla çıkılmadı", 0.01)
	check(b.stamina > 0.0, "soluk yetmedi")


func test_taking_down_and_expiring() -> void:
	rope_up()
	place(B, world.rigs.all.values()[0].position)
	run(seconds("rigs.take_s") + 2, command(), command(Press.INTERACT, Vector2.ZERO, PI))
	check_eq([world.rigs.all.size(), amount_of(B, "rope"), world.layout.arena.ropes.size()], [0, 1, 0], "sökme")
	rope_up()
	world.rigs.all.values()[0].left = 2
	run(3)
	check(world.rigs.all.is_empty(), "ömrü bitmedi")


func test_bridge_spans_a_real_gap_only() -> void:
	var index := give(A, item("bridge"))
	place(A, Vector3(20, 0, -40))
	check(not act(A, Op.USE, index), "düz yere köprü")
	check(was_told(A, Note.RIG_BAD_GROUND), "neden söylenmedi")
	place(A, Vector3(-60, 8, -43.7))
	check(act(A, Op.USE, index), "köprü kurulamadı")
	var boxes := world.layout.arena.boxes.size()
	run(140, command(0, UP))
	check(a.position.y > 7.9 and a.position.z < -49.2, "karşıya geçilmedi: %s" % a.position)
	world.rigs.remove(world.rigs.all.values()[0])
	check_eq(world.layout.arena.boxes.size(), boxes - 1, "köprü kutusu kaldı")


func test_rigs_are_limited_saved_and_sent() -> void:
	rope_up()
	var data: Array = JSON.parse_string(JSON.stringify(world.rigs.to_data(), "", false, true))
	var other := Rigs.new(balance, CombatArena.new())
	other.apply_data(data)
	check_eq(other.to_data(), world.rigs.to_data(), "kayıt")
	var twin: Array[Rigs.Rig] = [other.all.values()[0]]
	var client := Rigs.new(balance, CombatArena.new())
	client.accept(twin)
	client.accept(twin)
	check_eq(client.all.size(), 1, "istemci")
	client.accept([])
	check(client.all.is_empty(), "istemciden kalkmadı")
	for i in 2:
		var extra := Rigs.Rig.new()
		extra.owner = player(A).number
		extra.left = 100
		world.rigs.add(extra)
	place(A, Vector3(-57, 0, -35.3))
	check(not act(A, Op.USE, give(A, item("rope"))), "sınır aşıldı")
	check(was_told(A, Note.RIG_LIMIT), "sınır söylenmedi")


## Kayanın tepesindeki yerden vurulmaz; oklanan yaratık da orada beklemez.
func test_creatures_do_not_wait_below_a_perched_archer() -> void:
	var ghoul := world.combat.fighters[Creatures.FIRST_ID]
	place(B, Vector3(80, 0, 80))
	place(A, Vector3(-40, 3, -39))
	run(200)
	check(world.creatures.spots[0].brain.target_id != A, "ulaşamadığını kovaladı")
	var from := ghoul.position.distance_to(a.position)
	ghoul.health -= 10.0
	run(120)
	check(ghoul.position.distance_to(a.position) > from + 4.0, "vurulunca kaçmadı")


func test_the_world_has_a_place_for_rope_and_bridge() -> void:
	var layout := RegionLayouts.world()
	world = GameWorld.new(balance, layout, "red", 3)
	a = world.add_player(A, "ada")
	b = world.add_player(B, "bora")
	var place_id := layout.places.find_custom(func(p: RegionLayout.Place) -> bool: return p.name == "İkiz Kayalar")
	var at := layout.places[place_id].position
	var ground := layout.arena.base_height(at.x, at.z)
	place(A, Vector3(at.x - 7.0, ground, at.z + 5.2))
	check(act(A, Op.USE, give(A, item("rope"))), "halat")
	climb_to_top(A)
	check_near(a.position.y, ground + 7.6, "ilk kaya", 0.05)
	world.combat.reset_fighter(A, Vector3(at.x - 2.8, a.position.y, at.z), -PI / 2)
	check(act(A, Op.USE, give(A, item("bridge"))), "köprü")
	player(A).chart.stages[place_id] = Chart.Stage.RESEARCHED
	for i in 200:
		world.step({A: command(0, Vector2(1, 0), -PI / 2)})
	check(a.position.y > ground + 7.0 and a.position.x > at.x + 5.0, "ikinci kaya: %s" % a.position)
	for i in seconds("exploration.research_s") + 60:
		world.step({A: command(Press.INTERACT, Vector2.ZERO, -PI / 2)})
	check_eq(player(A).chart.stages[place_id], int(Chart.Stage.SECRET), "sır")
