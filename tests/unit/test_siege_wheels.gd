extends EconomyCase
## Tekerlekli kuşatma araçları: koçbaşı ve kule (9.59–9.64).

const Kind := SiegeEngine.Kind
const SITE := Vector3(-50, 0, -30)
const WALL := Vector4i(0, 0, 0, Piece.Side.NORTH)

class Slope:
	extends Terrain
	## z -40'a dek düz, sonra gittikçe dikleşen yokuş.
	func height(_x: float, z: float) -> float:
		return maxf(0.0, -40.0 - z) ** 2 * 0.03

var engines: Engines


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	engines = world.engines
	place(A, SITE)
	place(B, SITE + Vector3(0, 0, 40))


## A'nın kurup başına geçtiği araç; -Z'ye bakar.
func set_up(kind: Kind) -> SiegeEngine:
	for i in engines._specs[kind].parts:
		give(A, item_of(SiegeEngine.KEYS[kind] + "_part"))
		check(act(A, Op.USE, bag(A).find_custom(func(one: Item) -> bool: return one.def.engine == SiegeEngine.KEYS[kind])), "kurulamadı")
	var engine: SiegeEngine = engines.all.values()[0]
	engine.reload_ticks = 0
	world.combat.reset_fighter(A, engine.post(), 0.0)
	check(engines.man(world, A, engine), "başına geçilemedi")
	return engine


func push(ticks: int, yaw: float = 0.0, buttons: int = 0) -> void:
	run(ticks, command(buttons, Vector2(0, -1).rotated(-yaw), yaw))


## Önü -Z'de, z kadar uzakta üç hücrelik duvar; arkasında bir kat döşemesi.
func wall_at(z: float, stuff: Piece.Stuff = Piece.Stuff.WOOD) -> Building:
	world.society.hall.guilds.found("Taş", "bora", 0)
	var one := Building.new()
	one.id = 1
	one.guild = 1
	one.origin = SITE + Vector3(0, 0.12, z)
	# Duvarın dışı karaktere baksın diye yapı ters durur.
	one.yaw = PI
	world.buildings.all[1] = one
	for x in range(-1, 2):
		for made: Array in [[Piece.Kind.FOUNDATION, 0, Piece.Side.BASE], [Piece.Kind.WALL, 0, Piece.Side.NORTH], [Piece.Kind.FLOOR, 1, Piece.Side.BASE]]:
			var piece := Piece.new()
			piece.kind = made[0]
			piece.stuff = stuff
			piece.slot = Vector4i(x, 0, made[1], made[2])
			one.add(piece, world.layout.arena)
	return one


func test_ram_rolls_where_it_is_pushed_and_carries_its_crew() -> void:
	var engine := set_up(Kind.RAM)
	var from := engine.position
	push(120)
	check_near(from.z - engine.position.z, 2.0 * balance.num("engines.ram.pace"), "itilen yol", 0.1)
	check(a.position.distance_to(engine.post()) < 0.05, "iten geride kaldı")
	check(world.layout.arena.push_out(from + Vector3(0, 0, 1.4), 0.1, 1.8).distance_to(from + Vector3(0, 0, 1.4)) < 0.01, "eski yerinde engel kaldı")
	check(world.layout.arena.push_out(engine.position, 0.3, 1.8).distance_to(engine.position) > 0.5, "yeni yerinde engel yok")
	push(240, 0.6)
	check_near(engine.yaw, 0.6, "karakterin baktığı yöne dönmedi (4.1-4)", 0.03)
	check(engine.durability < 1.0, "yürümek aşındırmadı (9.63)")


func test_ram_stops_at_a_wall_and_breaks_it() -> void:
	var one := wall_at(-14.0)
	var engine := set_up(Kind.RAM)
	push(1200)
	var tip := engine.position.z - 1.5
	var face := one.center_of(one.pieces[WALL]).z + 0.15
	check(tip > face - 0.01 and tip < face + 0.2, "duvarda durmadı: %.2f, %.2f" % [tip, face])
	var before := one.pieces[WALL].durability
	run(2)
	run(12, command(Press.LIGHT))
	check(not one.pieces.has(WALL) or one.pieces[WALL].durability < before - 0.4, "darbe işlemedi")
	for i in 4:
		engine.reload_ticks = 0
		run(2)
		run(12, command(Press.LIGHT))
	check(not one.pieces.has(WALL), "duvar dayandı")
	check(was_told(B, Note.UNDER_ATTACK), "savunana haber gitmedi")


func test_ram_blow_is_short_and_hurts_whoever_stands_there() -> void:
	var engine := set_up(Kind.RAM)
	world.combat.reset_fighter(B, engine.position + Vector3(0, 0, -5.0), PI)
	run(12, command(Press.LIGHT))
	check_eq(b.health, world.combat.defs[B].health, "uzaktakine erişti")
	engine.reload_ticks = 0
	world.combat.reset_fighter(B, engine.position + Vector3(0, 0, -2.2), PI)
	run(2)
	run(12, command(Press.LIGHT))
	check(b.health < world.combat.defs[B].health, "önündekine değmedi")


func test_a_person_in_front_stops_it_but_a_downed_one_does_not() -> void:
	var engine := set_up(Kind.RAM)
	world.combat.reset_fighter(B, engine.position + Vector3(0, 0, -3.0), PI)
	push(180)
	check(engine.position.z - 1.5 > b.position.z, "insanın içinden geçti")
	var at := engine.position.z
	knock_down(B)
	push(120)
	check(engine.position.z < at - 1.0, "yerdeki durdurdu")


func test_steep_ground_stops_wheels() -> void:
	var engine := set_up(Kind.RAM)
	var arena := world.layout.arena
	check(engines._may_roll(world, engine, engine.position + Vector3(0, 0, -0.02), 0.0), "düz yerde durdu")
	arena.add_box(engine.position + Vector3(0, 0.1, -2.0), Vector3(3, 0.2, 0.3))
	push(120)
	check(engine.position.z < SITE.z - 4.0, "alçak eşikte takıldı")
	arena.terrain = Slope.new()
	var at := engine.position
	push(300)
	check(at.z - engine.position.z > 3.0 and engine.position.z > SITE.z - 20.0, "yokuşta doğru yerde durmadı (9.61): %s" % engine.position)
	check_near(engine.position.y, arena.base_height(engine.position.x, engine.position.z), "yere basmıyor")


func test_helper_pushes_faster() -> void:
	world.society.hall.guilds.found("Kül", "ada", 0).members["bora"] = Guilds.Rank.MEMBER
	var engine := set_up(Kind.RAM)
	engine.guild = 1
	var from := engine.position.z
	push(60)
	var alone := from - engine.position.z
	from = engine.position.z
	for i in 60:
		world.combat.reset_fighter(B, engine.position + Vector3(1.4, 0, 0.5), 0.0)
		push(1)
	check_near((from - engine.position.z) / alone, 1.0 + balance.num("engines.helper_push"), "yardımcı itmedi (9.60)", 0.05)


func test_tower_lets_people_over_the_wall() -> void:
	var one := wall_at(-16.0)
	var engine := set_up(Kind.TOWER)
	push(1500)
	check(engine.position.z - 2.1 < one.center_of(one.pieces[WALL]).z + 0.4, "kule duvara varmadı")
	engines.leave(world, engine)
	world.combat.reset_fighter(A, engine.position + Vector3(0, 0, 3.0), 0.0)
	for i in 300:
		run(1, command(0, Vector2(0, -1)))
		if a.position.z < one.center_of(one.pieces[WALL]).z - 1.0:
			break
	check(a.position.y > 2.8 and a.position.z < one.center_of(one.pieces[WALL]).z - 0.5, "surun üstüne geçilemedi: %s" % a.position)


func test_moving_tower_carries_the_people_on_it() -> void:
	var engine := set_up(Kind.TOWER)
	world.combat.reset_fighter(B, engine.position + Vector3(0.3, 3.0, -1.4), 0.0)
	run(5)
	push(300, 0.3)
	var local := engine.to_local(b.position)
	check(absf(local.x - 0.3) < 0.1 and absf(local.z + 1.4) < 0.1 and absf(local.y - 3.0) < 0.05, "üstündeki düştü: %s" % local)


func test_half_built_tower_neither_rolls_nor_blocks_the_sky() -> void:
	give(A, item_of("tower_part"))
	act(A, Op.USE, 0)
	var engine: SiegeEngine = engines.all.values()[0]
	check(not engines.man(world, A, engine), "yarım kule yürüdü (9.61)")
	check(engine.boxes.size() == 1 and engine.boxes[0].top() < 1.0, "yarım kule tam yükseklikte")


func test_sabotaged_ram_does_not_move() -> void:
	var engine := set_up(Kind.RAM)
	engine.is_sabotaged = true
	var from := engine.position
	push(60)
	check(engine.position.distance_to(from) < 0.01, "bozuk araç yürüdü (9.64)")


func test_wheels_stay_out_of_town() -> void:
	var engine := set_up(Kind.RAM)
	engine.position = TOWN + Vector3(-balance.num("engines.town_distance") - 1.0, 0, 0)
	check(not engines._may_roll(world, engine, TOWN + Vector3(-balance.num("engines.town_distance") + 1.0, 0, 0), 0.0), "yerleşime girdi")
