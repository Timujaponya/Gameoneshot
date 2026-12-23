extends NetCase
## Koçbaşı, mürettebat, mühür ve yangın iki istemciyle, kötü hatta (9.52, 9.59–9.62).

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Kind := Piece.Kind
const Side := Piece.Side

var ada: MatchClient
var bora: MatchClient
var told: Dictionary[int, Array] = {}
var site := Vector3.ZERO


func before_each() -> void:
	super()
	start_server("red", false, RegionLayouts.Map.TRAINING)
	ada = add_client(100.0, 20.0, 2.0)
	bora = add_client(100.0, 20.0, 2.0)
	run(90)
	server.game.climate.hold(Climate.Kind.CLEAR)
	for client: MatchClient in [ada, bora]:
		told[client.id] = []
		client.told.connect(func(m: WorldPlayer.Message) -> void: told[client.id].append(m.note))
	# Boş, düz bir köşe.
	server.world.arena.boxes.clear()
	put(ada, site)
	put(bora, site + Vector3(4, 0, 4))
	run(20)


func put(client: MatchClient, at: Vector3) -> void:
	at.y = server.world.arena.ground_height(at + Vector3.UP * 2.0)
	real(client).position = at


func add_engine(kind: SiegeEngine.Kind, at: Vector3) -> SiegeEngine:
	var engine := SiegeEngine.new()
	engine.id = 3
	engine.kind = kind
	engine.account = server.game.players[ada.id].account
	engine.position = at
	engine.parts = server.game.engines._specs[kind].parts
	server.game.engines.add(engine)
	return engine


func add_wall(at: Vector3) -> Building:
	var one := Building.new()
	one.id = 1
	one.origin = at
	one.funds = 10000.0
	for slot: Vector4i in [Vector4i(0, 0, 0, Side.BASE), Vector4i(1, 0, 0, Side.BASE), Vector4i(0, 0, 0, Side.NORTH), Vector4i(1, 0, 0, Side.NORTH)]:
		var piece := Piece.new()
		piece.slot = slot
		piece.kind = Kind.WALL if slot.w == Side.NORTH else Kind.FOUNDATION
		one.add(piece, server.world.arena)
	server.game.buildings.all[1] = one
	return one


func test_ram_rolls_and_strikes_on_both_screens() -> void:
	var one := add_wall(site + Vector3(0, 0.1, -10))
	var engine := add_engine(SiegeEngine.Kind.RAM, site + Vector3(0, 0, -3))
	run(20)
	server.game.engines.man(server.game, ada.id, engine)
	run(20)
	var start := engine.position
	run(120, func(k: int) -> CombatInput: return command(0, Vector2(0, -1) if clients[k] == ada else Vector2.ZERO, 0.0))
	check(engine.position.distance_to(start) > 1.5, "yürümedi")
	run(30)
	for client: MatchClient in [ada, bora]:
		check(client.engines.all[3].position.distance_to(engine.position) < 0.05, "yeri tutmuyor")
	check(ada.world.fighters[ada.id].position.distance_to(real(ada).position) < 0.1, "başındaki kaydı")
	var wall := one.pieces[Vector4i(0, 0, 0, Side.NORTH)]
	run(500, func(k: int) -> CombatInput:
		return command(Press.LIGHT if clients[k] == ada and server.world.tick % 20 < 5 else 0, Vector2(0, -1) if clients[k] == ada else Vector2.ZERO, 0.0))
	check(wall.durability < 1.0, "duvara vurmadı")


func test_crew_and_ward_reach_the_owner() -> void:
	var engine := add_engine(SiegeEngine.Kind.BALLISTA, site + Vector3(0, 0, -3))
	server.game.give(ada.id, Item.create(ItemCatalog.shared(balance).by_key("siege_bolt"), 1.0, 5))
	var man := Crews.Crewman.new()
	man.account = engine.account
	man.left = 100000
	server.game.crews._enlist(server.game, man, engine.post() + Vector3(1.5, 0, 0.5), 0.0)
	server.game.engines.man(server.game, ada.id, engine)
	engine.ward = 1.0
	run(30)
	run(6, func(k: int) -> CombatInput: return command(Press.HEAVY if clients[k] == ada else 0))
	run(120)
	check(told[ada.id].has(Note.CREW_TAKES_OVER), "devredilmedi")
	check_eq([ada.engines.all[3].crew, bora.engines.all[3].crew], [man.id, man.id], "mürettebat ekranda yok")
	check(bora.engines.all[3].ward > 0.0, "mühür karşı ekranda yok")
	check(bora.shown.has(man.id) and bora.world.defs[man.id] != null, "mürettebat görünmüyor")
	run(500)
	check(engine.stock < 5, "atmadı")
	check_eq([ada.engines.all[3].stock, bora.engines.all[3].stock], [engine.stock, 0], "mühimmat sayısı yanlış kişiye gitti")


func test_fire_is_seen_and_doused_over_the_wire() -> void:
	var one := add_wall(site + Vector3(0, 0.1, -6))
	run(30)
	var slot := Vector4i(0, 0, 0, Side.NORTH)
	var scorch := Scorch.new()
	scorch.position = one.center_of(one.pieces[slot])
	scorch.radius = 0.3
	scorch.element = "fire"
	scorch.damage = 60.0
	scorch.source = ada.id
	server.game.fires._scorch(server.game, scorch)
	run(30)
	check(ada.buildings.all[1].pieces[slot].is_burning and bora.buildings.all[1].pieces[slot].is_burning, "alev görünmüyor")
	put(bora, one.center_of(one.pieces[slot]) + Vector3(0, 0, 1.6))
	real(bora).yaw = 0.0
	run(20)
	var seen := bora.world.fighters[bora.id]
	check(not Fires.burning_ahead(seen, bora.buildings, bora.engines, 2.0).is_empty(), "ipucu çıkmaz")
	run(CombatRules.to_ticks(balance.num("fire.douse_s")) + 30, func(k: int) -> CombatInput:
		return command(Press.FINISH if clients[k] == bora else 0))
	run(20)
	check(not one.pieces[slot].is_burning, "sönmedi")
	check(not ada.buildings.all[1].pieces[slot].is_burning, "söndüğü görünmüyor")
