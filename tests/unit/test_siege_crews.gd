extends EconomyCase
## Kuşatma mürettebatı (9.60) ve büyülü koruma (9.62).

const Kind := SiegeEngine.Kind
const SITE := Vector3(-50, 0, -30)

var engines: Engines
var crews: Crews


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("registry", "Kâtip", TOWN + Vector3(0, 0, 0.5))


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	engines = world.engines
	crews = world.crews


## A'nın tuttuğu, yanına gelmiş mürettebat.
func hire(at: Vector3 = SITE) -> Crews.Crewman:
	player(A).money = 500
	check(act(A, Op.HIRE_CREW), "tutulamadı")
	var man: Crews.Crewman = crews.all.values()[-1]
	place(A, at)
	place(B, at + Vector3(0, 0, 40))
	world.combat.reset_fighter(man.id, at + Vector3(1.2, 0, 1.2), 0.0)
	return man


func set_up(kind: Kind) -> SiegeEngine:
	var spec := engines._specs[kind]
	for i in spec.parts:
		give(A, Item.create(spec.item))
		act(A, Op.USE, bag(A).find_custom(func(one: Item) -> bool: return one.def == spec.item))
	var engine: SiegeEngine = engines.all.values()[0]
	engine.reload_ticks = 0
	world.combat.reset_fighter(A, engine.post(), 0.0)
	engines.man(world, A, engine)
	return engine


func wait_for(engine: SiegeEngine, man: Crews.Crewman) -> void:
	for i in 300:
		run(1)
		if engine.crew == man.id:
			return
	check(false, "mürettebat başa geçmedi")


func hand_over(engine: SiegeEngine, man: Crews.Crewman) -> void:
	run(2)
	run(1, command(Press.HEAVY))
	check_eq([a.crew, man.engine], [0, engine.id], "devredilmedi")
	wait_for(engine, man)


func test_hiring_costs_money_and_has_a_limit() -> void:
	player(A).money = 500
	var price := int(crews.num("price"))
	check(act(A, Op.HIRE_CREW) and act(A, Op.HIRE_CREW), "tutulamadı")
	check(not act(A, Op.HIRE_CREW) and was_told(A, Note.CREW_LIMIT), "sınır yok")
	check_eq(player(A).money, 500 - 2 * price, "bedel")
	place(B, SITE)
	player(B).money = 500
	check(not act(B, Op.HIRE_CREW), "kâtipten uzakta tutuldu")


func test_crewman_follows_and_never_strikes() -> void:
	var man := hire()
	place(A, SITE + Vector3(0, 0, -15))
	run(300)
	var s := world.combat.fighters[man.id]
	check(s.position.distance_to(a.position) < 4.0, "izlemedi: %.1f" % s.position.distance_to(a.position))
	check_eq(s.action, Action.FREE, "bir şeyler yapıyor")


func test_crew_keeps_firing_at_the_last_aim() -> void:
	var man := hire()
	var engine := set_up(Kind.BALLISTA)
	give(A, item_of("siege_bolt", 5))
	engine.pitch = 0.05
	hand_over(engine, man)
	var aim := engine.yaw
	check_eq([engine.stock, amount_of(A, "siege_bolt")], [5, 0], "mühimmat yüklenmedi")
	engine.reload_ticks = 0
	run(10)
	check_eq(engine.stock, 4, "atmadı")
	# Nişan kendi kendine düşmana dönmez.
	world.combat.reset_fighter(B, engine.position + Vector3(8, 0, -8), 0.0)
	run(120)
	check_eq([engine.yaw, snappedf(engine.pitch, 0.001)], [aim, 0.05], "mürettebat nişanı değiştirdi")


func test_player_takes_the_engine_back() -> void:
	var man := hire()
	var engine := set_up(Kind.BALLISTA)
	hand_over(engine, man)
	world.combat.reset_fighter(A, engine.position + Vector3(1.4, 0, 0), 0.0)
	run(2)
	run(1, command(Press.INTERACT))
	check_eq([engine.crew, man.engine, world.combat.fighters[man.id].crew], [A, 0, 0], "devralınamadı (9.60)")


func test_crew_drives_a_ram_into_the_gate_and_breaks_it() -> void:
	var man := hire()
	var engine := set_up(Kind.RAM)
	world.society.hall.guilds.found("Taş", "bora", 0)
	var one := Building.new()
	one.id = 1
	one.guild = 1
	one.origin = engine.position + Vector3(0, 0.1, -9)
	one.yaw = PI
	world.buildings.all[1] = one
	for kind: Piece.Kind in [Piece.Kind.FOUNDATION, Piece.Kind.GATE]:
		var piece := Piece.new()
		piece.kind = kind
		piece.slot = Vector4i(0, 0, 0, Piece.Side.BASE if kind == Piece.Kind.FOUNDATION else Piece.Side.NORTH)
		one.add(piece, world.layout.arena)
	hand_over(engine, man)
	run(60 * 25)
	check(one.find(Piece.Kind.GATE) == null, "kapı ayakta")
	check(was_told(B, Note.UNDER_ATTACK), "savunana haber gitmedi: suç tutanındır")


func test_crew_waits_while_the_hirer_is_away() -> void:
	var man := hire()
	var engine := set_up(Kind.BALLISTA)
	give(A, item_of("siege_bolt", 5))
	hand_over(engine, man)
	engine.reload_ticks = 0
	world.remove_player(A)
	for i in 30:
		world.step({})
	check_eq([engine.stock, engine.crew], [5, man.id], "sahipsizken attı")


func test_enemy_must_deal_with_the_crew_before_seizing() -> void:
	var man := hire()
	var engine := set_up(Kind.BALLISTA)
	hand_over(engine, man)
	place(A, SITE + Vector3(0, 0, 60))
	world.combat.reset_fighter(B, engine.position + Vector3(1.6, 0, 0), 0.0)
	run(seconds("engines.seize_s") + 10, command(), command(Press.INTERACT))
	check_eq(engine.account, "ada", "mürettebatı varken alındı (9.62)")
	world.combat._lose_health(world.combat.fighters[man.id], 1000.0, B, log)
	world._queued.append(world.combat.kill(man.id, B))
	run(5)
	check(was_told(A, Note.CREW_DIED) and engine.crew == 0, "ölünce bırakmadı")
	run(seconds("engines.seize_s") + 10, command(), command(Press.INTERACT))
	check_eq(engine.account, "bora", "ele geçirilemedi")
	run(seconds("crews.body_s"))
	check(crews.all.is_empty() and not world.combat.fighters.has(man.id), "beden kalkmadı")


func test_contract_ends() -> void:
	var man := hire()
	man.left = 3
	run(5)
	check(crews.all.is_empty() and was_told(A, Note.CREW_LEFT), "sözleşme bitmedi")


func test_crew_and_stock_survive_a_restart() -> void:
	var man := hire()
	var engine := set_up(Kind.BALLISTA)
	give(A, item_of("siege_bolt", 5))
	hand_over(engine, man)
	engine.ward = 0.5
	engine.yaw = 0.2
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	setup("yellow", 2)
	WorldSave.apply(world, data, balance)
	var same: SiegeEngine = engines.all.values()[0]
	check_eq([same.stock, same.ward, snappedf(same.yaw, 0.01)], [5, 0.5, 0.2], "araç")
	check_eq(crews.all.size(), 1, "mürettebat")
	for i in 120:
		world.step({})
	check_eq(same.crew, crews.all.keys()[0], "başına dönmedi")


func test_breaking_an_engine_spills_its_stock() -> void:
	place(A, SITE)
	var engine := set_up(Kind.BALLISTA)
	engine.stock = 6
	engines.leave(world, engine)
	engines.hurt(world, engine, 9999.0, "siege", B, log)
	check(world.objects.all.values().any(func(o: WorldObject) -> bool: return o.items[0].def.key == "siege_bolt" and o.items[0].count == 6), "mühimmat yitti")


func test_ward_soaks_damage_then_breaks() -> void:
	place(A, SITE)
	var engine := set_up(Kind.BALLISTA)
	engines.leave(world, engine)
	give(A, item_of("ward_seal", 2))
	check(act(A, Op.USE, bag(A).find_custom(func(one: Item) -> bool: return one.def.key == "ward_seal")), "işlenmedi")
	check_eq([amount_of(A, "ward_seal"), engine.ward], [1, 1.0], "mühür")
	check(not act(A, Op.USE, bag(A).find_custom(func(one: Item) -> bool: return one.def.key == "ward_seal")), "üst üste işlendi")
	var strength := engines.num("ward_strength")
	engines.hurt(world, engine, strength * 0.5, "siege", B, log)
	check_eq(engine.durability, 1.0, "korunurken hasar aldı")
	engines.hurt(world, engine, strength * 0.5 + 26.0, "siege", B, log)
	check_near(engine.durability, 0.9, "artan hasar işlemedi", 0.01)
	check_eq(engine.ward, 0.0, "mühür erimedi")


func test_ward_must_be_broken_before_sabotage() -> void:
	place(A, SITE)
	var engine := set_up(Kind.BALLISTA)
	engines.leave(world, engine)
	engine.ward = 1.0
	world.combat.reset_fighter(B, engine.position + Vector3(1.6, 0, 0), 0.0)
	place(A, SITE + Vector3(0, 0, 40))
	var once := seconds("engines.sabotage_s") + 5
	run(once, command(), command(Press.FINISH))
	check(engine.ward == 0.0 and not engine.is_sabotaged and was_told(B, Note.WARD_BROKEN), "mühür tek seferde aşıldı (9.62)")
	run(once, command(), command(Press.FINISH))
	check(engine.is_sabotaged, "sonra bozulamadı")
