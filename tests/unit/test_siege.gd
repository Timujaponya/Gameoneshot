extends EconomyCase
## Kuşatma araçları (9.59–9.65): kurma, mürettebat, balistik, yıkım, aşınma, sabotaj ve ele geçirme.

const Kind := SiegeEngine.Kind
const SITE := Vector3(-50, 0, -50)

var engines: Engines


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	engines = world.engines
	place(A, SITE)
	place(B, SITE + Vector3(0, 0, 40))


## A'nın kurduğu, dolu ve hazır araç; A yanında durur.
func set_up(kind: Kind = Kind.BALLISTA) -> SiegeEngine:
	var key := "ballista_kit" if kind == Kind.BALLISTA else "catapult_part"
	for i in engines._specs[kind].parts:
		give(A, item_of(key))
		check(act(A, Op.USE, bag(A).find_custom(func(one: Item) -> bool: return one.def.key == key)), "kurulamadı")
	give(A, item_of("siege_bolt" if kind == Kind.BALLISTA else "stone", 5))
	var engine: SiegeEngine = engines.all.values()[0]
	engine.reload_ticks = 0
	return engine


func board(engine: SiegeEngine, id: int = A) -> void:
	world.combat.reset_fighter(id, engine.post(), engine.base_yaw)
	var press := command(Press.INTERACT, Vector2.ZERO, engine.base_yaw)
	run(2, press if id == A else command(), press if id == B else command(0, Vector2.ZERO, PI))


## Bir atış ve merminin düştüğü yer.
func fire(engine: SiegeEngine) -> Vector3:
	run(1, command(0, Vector2.ZERO, engine.base_yaw))
	log.clear()
	run(1, command(Press.LIGHT, Vector2.ZERO, engine.base_yaw))
	for i in 400:
		run(1, command(0, Vector2.ZERO, engine.base_yaw))
		for event in log:
			if event.type == Type.HIT_WALL or event.type == Type.BURST:
				return event.position
	return Vector3.INF


func wall_at(z: float, stuff: Piece.Stuff = Piece.Stuff.WOOD) -> Building:
	world.society.hall.guilds.found("Taş", "bora", 0)
	var one := Building.new()
	one.id = 1
	one.guild = 1
	one.origin = SITE + Vector3(0, 0, z)
	world.buildings.all[1] = one
	for x in range(-1, 2):
		for kind: Piece.Kind in [Piece.Kind.FOUNDATION, Piece.Kind.WALL]:
			var piece := Piece.new()
			piece.kind = kind
			piece.stuff = stuff
			piece.slot = Vector4i(x, 0, 0, Piece.Side.BASE if kind == Piece.Kind.FOUNDATION else Piece.Side.NORTH)
			one.add(piece, world.layout.arena)
	return one


func test_ballista_kit_is_ready_at_once_but_a_catapult_needs_all_parts() -> void:
	give(A, item_of("catapult_part"))
	act(A, Op.USE, 0)
	var engine: SiegeEngine = engines.all.values()[0]
	check(not engines.is_ready(engine), "tek parçayla kuruldu (9.61)")
	board(engine)
	check_eq(a.crew, 0, "yarım araca geçildi")
	for i in 2:
		give(A, item_of("catapult_part"))
		act(A, Op.USE, 0)
	check(engines.is_ready(engine) and engines.all.size() == 1, "parçalar birleşmedi")


func test_engines_are_not_set_up_in_town_or_in_combat() -> void:
	give(A, item_of("ballista_kit"))
	place(A, TOWN + Vector3(0, 0, 6))
	check(not act(A, Op.USE, 0), "yerleşimde kuruldu")
	place(A, SITE)
	a.combat_ticks = 300
	check(not act(A, Op.USE, 0), "savaşta kuruldu")
	check_eq(amount_of(A, "ballista_kit"), 1, "takım kayboldu")


func test_crew_stands_still_and_leaves_with_the_same_key() -> void:
	var engine := set_up()
	board(engine)
	check_eq([a.crew, engine.crew], [engine.id, A], "başına geçilmedi")
	var at := a.position
	run(60, command(Press.HEAVY, Vector2(0, -1), engine.base_yaw))
	check(a.position.distance_to(at) < 0.05 and a.action == Action.FREE, "araç başında yürüdü ya da vurdu")
	run(1)
	run(1, command(Press.INTERACT))
	check_eq([a.crew, engine.crew], [0, 0], "bırakılmadı")


func test_aim_follows_the_fighter_within_the_arc() -> void:
	var engine := set_up()
	board(engine)
	run(200, command(0, Vector2.ZERO, engine.base_yaw + 0.4))
	check_near(angle_difference(engine.base_yaw, engine.yaw), 0.4, "namlu karaktere uymadı (4.1-4)", 0.03)
	run(300, command(0, Vector2.ZERO, engine.base_yaw + 2.5))
	check_near(angle_difference(engine.base_yaw, engine.yaw), deg_to_rad(45), "yayın dışına döndü", 0.03)


func test_shot_flies_in_an_arc_and_higher_goes_farther() -> void:
	var engine := set_up()
	board(engine)
	engine.pitch = 0.0
	var short := fire(engine).distance_to(engine.position)
	engine.reload_ticks = 0
	engine.pitch = 0.12
	var far := fire(engine).distance_to(engine.position)
	check(short > 10.0 and far > short + 8.0, "balistik: %.1f, %.1f" % [short, far])
	check_eq(amount_of(A, "siege_bolt"), 3, "mühimmat")
	check(engine.durability < 1.0, "atış aşındırmadı (9.63)")


func test_no_ammo_no_shot_and_reload_takes_time() -> void:
	var engine := set_up()
	board(engine)
	fire(engine)
	var left := amount_of(A, "siege_bolt")
	engine.reload_ticks = 200
	run(1, command(Press.LIGHT, Vector2.ZERO, engine.base_yaw))
	check_eq(amount_of(A, "siege_bolt"), left, "dolmadan attı")
	player(A).inventory.bag.clear()
	engine.reload_ticks = 0
	run(1)
	run(1, command(Press.LIGHT, Vector2.ZERO, engine.base_yaw))
	check(was_told(A, Note.NO_SIEGE_AMMO), "mühimmatsız attı")


func test_a_helper_speeds_up_the_reload() -> void:
	var engine := set_up()
	world.society.hall.guilds.found("Kül", "ada", 0).members["bora"] = Guilds.Rank.MEMBER
	engine.guild = 1
	board(engine)
	engine.reload_ticks = 300
	run(60)
	var alone := 300 - engine.reload_ticks
	world.combat.reset_fighter(B, engine.position + Vector3(1.8, 0, 0), 0.0)
	engine.reload_ticks = 300
	run(60)
	check_near(300 - engine.reload_ticks, alone * 2, "yardımcı hızlandırmadı (9.60)", 3)


func test_bolts_break_a_wall_down() -> void:
	var one := wall_at(-22.0)
	var engine := set_up()
	board(engine)
	engine.pitch = 0.0
	var target := one.pieces[Vector4i(0, 0, 0, Piece.Side.NORTH)]
	for i in 3:
		if not one.pieces.has(target.slot):
			break
		engine.reload_ticks = 0
		fire(engine)
	check(not one.pieces.has(target.slot) or target.durability < 0.4, "duvar dayandı: %s" % target.durability)
	check(was_told(B, Note.UNDER_ATTACK), "savunana haber gitmedi")


func test_catapult_stone_hits_everything_near_its_landing() -> void:
	var engine := set_up(Kind.CATAPULT)
	board(engine)
	var at := fire(engine)
	check(at != Vector3.INF, "taş düşmedi")
	var one := wall_at(at.z - SITE.z)
	world.combat.reset_fighter(B, at + Vector3(0, 0, 3.5), 0.0)
	b.position = Vector3(at.x + 1.0, 0.1, at.z + 2.0)
	var before := b.health
	engine.reload_ticks = 0
	fire(engine)
	check(one.pieces.values().filter(func(piece: Piece) -> bool: return piece.durability < 1.0).size() >= 2, "alan hasarı yapıya işlemedi")
	check(b.health < before, "yakındaki yaralanmadı")


func test_bolt_wounds_and_is_not_parried() -> void:
	var engine := set_up()
	board(engine)
	engine.pitch = 0.0
	world.combat.reset_fighter(B, engine.position + engine.forward() * 9.0, engine.base_yaw + PI)
	fire(engine)
	run(60)
	check(b.health < 60.0, "cıvata yaralamadı: %s" % b.health)


func test_unmanned_enemy_engine_can_be_seized() -> void:
	var engine := set_up()
	board(engine)
	world.combat.reset_fighter(B, engine.position + Vector3(1.6, 0, 0), 0.0)
	run(seconds("engines.seize_s") + 10, command(), command(Press.INTERACT))
	check_eq(engine.account, "ada", "mürettebatı varken alındı")
	engines.leave(world, engine)
	place(A, SITE + Vector3(0, 0, 30))
	run(seconds("engines.seize_s") + 10, command(), command(Press.INTERACT))
	check_eq(engine.account, "bora", "ele geçirilemedi (9.62)")
	check(was_told(A, Note.ENGINE_TAMPERED), "sahibine haber gitmedi")


func test_sabotage_is_visible_and_stops_the_engine_until_mended() -> void:
	var engine := set_up()
	world.combat.reset_fighter(B, engine.position + Vector3(1.6, 0, 0), 0.0)
	place(A, SITE + Vector3(0, 0, 30))
	run(seconds("engines.sabotage_s") + 5, command(), command(Press.FINISH))
	check(engine.is_sabotaged and engine.band() == 2, "sabotaj görünmüyor (9.64)")
	place(B, SITE + Vector3(0, 0, 60))
	board(engine)
	var before := amount_of(A, "siege_bolt")
	run(1)
	run(1, command(Press.LIGHT))
	check_eq(amount_of(A, "siege_bolt"), before, "bozuk araç attı")
	engines.leave(world, engine)
	a.combat_ticks = 0
	give(A, item_of("wood", 5))
	run(seconds("engines.mend_s") + 5, command(Press.FINISH))
	check(not engine.is_sabotaged and engine.durability > 0.8, "onarılamadı")


func test_packing_returns_the_kit_and_clears_the_ground() -> void:
	var engine := set_up()
	check(act(A, Op.DISMANTLE), "sökülemedi")
	check_eq([amount_of(A, "ballista_kit"), engines.all.size()], [1, 0], "takım")
	check(world.layout.arena.push_out(engine.position, 0.3, 1.8).distance_to(engine.position) < 0.01, "görünmez engel kaldı")


func test_engine_in_the_open_wears_out() -> void:
	var engine := set_up()
	engine.durability = 0.00001
	run(61)
	check_eq(engines.all.size(), 0, "yıpranan araç durdu")


func test_engine_survives_a_restart() -> void:
	var engine := set_up(Kind.CATAPULT)
	engine.durability = 0.7
	engine.is_sabotaged = true
	var data: Array = JSON.parse_string(JSON.stringify(engines.to_data()))
	var other := Engines.new(balance, CombatArena.new())
	other.apply_data(data)
	var same: SiegeEngine = other.all.values()[0]
	check_eq([same.kind, same.parts, same.is_sabotaged, same.account], [Kind.CATAPULT, 3, true, "ada"], "kayıt")
