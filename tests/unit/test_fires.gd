extends EconomyCase
## Yangın ve elementin yapıya yayılması (9.52).

const Kind := Piece.Kind
const Stuff := Piece.Stuff
const Side := Piece.Side
const SITE := Vector3(-50, 0, -50)
const NORTH := Vector4i(0, 0, 0, Side.NORTH)

var fires: Fires
var one: Building


## Rüzgârsız, kuru bir yer; temeli olan boş yapı.
func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	fires = world.fires
	world.society.hall.guilds.found("Kül", "ada", 0)
	world.society.hall.guilds.found("Taş", "bora", 0)
	place(A, SITE)
	place(B, SITE + Vector3(0, 0, 30))
	one = Building.new()
	one.id = 1
	one.guild = world.buildings.guild_id(world, A)
	one.origin = SITE + Vector3(0, 0, -20)
	one.funds = 10000.0
	world.buildings.all[1] = one
	for x in 4:
		piece(Kind.FOUNDATION, Vector4i(x, 0, 0, Side.BASE))
	world.climate.hold(Climate.Kind.CLEAR)


func piece(kind: Kind, slot: Vector4i, stuff: Stuff = Stuff.WOOD) -> Piece:
	var made := Piece.new()
	made.kind = kind
	made.stuff = stuff
	made.slot = slot
	one.add(made, world.layout.arena)
	return made


func scorch(at: Vector3, damage: float, element: String = "fire", source: int = B) -> void:
	var made := Scorch.new()
	made.position = at
	made.radius = 0.4
	made.element = element
	made.damage = damage
	made.source = source
	fires._scorch(world, made)


func light(what: Piece) -> void:
	scorch(one.center_of(what), 1.05 / balance.num("fire.heat_per_damage"))


func pass_time(count: float) -> void:
	run(roundi(count * 60))


func test_wood_catches_fire_stone_and_metal_do_not() -> void:
	var walls: Array[Piece] = []
	for i in 2:
		walls.append(piece(Kind.WALL, Vector4i(i * 2, 0, 0, Side.NORTH), i as Stuff))
		light(walls[i])
	light(one.pieces[Vector4i(3, 0, 0, Side.BASE)])
	check_eq([walls[0].is_burning, walls[1].is_burning], [true, false], "malzeme")
	check(not one.pieces[Vector4i(3, 0, 0, Side.BASE)].is_burning, "gömülü temel yandı")


func test_heat_adds_up_and_fades() -> void:
	var wall := piece(Kind.WALL, NORTH)
	var small: float = 0.6 / balance.num("fire.heat_per_damage")
	scorch(one.center_of(wall), small)
	check(not wall.is_burning, "tek kıvılcım yetti")
	pass_time(45)
	check_near(wall.heat, 0.0, "soğumadı", 0.01)
	scorch(one.center_of(wall), small)
	scorch(one.center_of(wall), small)
	check(wall.is_burning, "ısı birikmedi")


func test_fire_spreads_to_the_neighbour_and_burns_out() -> void:
	var walls: Array[Piece] = []
	for x in 4:
		walls.append(piece(Kind.WALL, Vector4i(x, 0, 0, Side.NORTH)))
	light(walls[0])
	pass_time(20)
	check(not walls[1].is_burning, "hemen sıçradı")
	pass_time(35)
	check(walls[1].is_burning, "sıçramadı")
	pass_time(240)
	check(walls.all(func(wall: Piece) -> bool: return not wall.is_burning), "sönmedi")
	check(walls[0].is_charred() and one.pieces.get(NORTH) == walls[0], "sağlam duvar yıkıldı ya da kömürleşmedi")
	check_near(walls[0].durability, 1.0 - balance.num("fire.loss"), "hasar", 0.03)
	light(walls[0])
	check(not walls[0].is_burning, "kömür yeniden yandı")


func test_gap_stops_the_fire() -> void:
	var near := piece(Kind.WALL, NORTH)
	var far := piece(Kind.WALL, Vector4i(3, 0, 0, Side.NORTH))
	light(near)
	pass_time(70)
	check_eq(far.heat, 0.0, "uzaktaki ısındı")
	check(near.is_charred() and not far.is_charred(), "yanlış yer yandı")


func test_weak_wall_falls_and_takes_its_load() -> void:
	var wall := piece(Kind.WALL, NORTH)
	var floor_ := piece(Kind.FLOOR, Vector4i(0, 0, 1, Side.BASE), Stuff.STONE)
	wall.durability = 0.3
	light(wall)
	pass_time(45)
	check(not one.pieces.has(NORTH) and not one.pieces.has(floor_.slot), "çökmedi")
	check(not one.rubble.is_empty(), "enkaz yok")


func test_wind_carries_fire_downwind() -> void:
	var wind := Vector2.RIGHT.rotated(-one.yaw) * 8.0
	var way := one.center_of(piece(Kind.WALL, NORTH))
	var down := fires._reaching(way, way + Vector3(3, 0, 0), 1.5, wind)
	var up := fires._reaching(way, way - Vector3(3, 0, 0), 1.5, wind)
	var still := fires._reaching(way, way + Vector3(3, 0, 0), 1.5, Vector2.ZERO)
	check(down > still and still > up, "rüzgâr: %.3f %.3f %.3f" % [down, still, up])
	check(fires._reaching(way, way + Vector3(0, 3, 0), 1.5, Vector2.ZERO) > still, "yukarı daha çabuk çıkmıyor")


func test_rain_shields_and_puts_out() -> void:
	world.layout.add_biome("forest", SITE.x, SITE.z)
	world.climate.hold(Climate.Kind.RAIN)
	var wall := piece(Kind.WALL, NORTH)
	light(wall)
	check(not wall.is_burning, "yağmurda tutuştu")
	wall.is_burning = true
	wall.heat = 1.0
	pass_time(30)
	check(not wall.is_burning and not wall.is_charred(), "yağmur söndürmedi")


func test_plate_holds_back_the_heat() -> void:
	var wall := piece(Kind.WALL, NORTH)
	piece(Kind.PLATE, Vector4i(0, 0, 0, Side.PLATE_NORTH), Stuff.METAL)
	light(wall)
	check(not wall.is_burning and wall.heat > 0.0, "levha korumadı")


func test_cold_puts_out_and_wind_magic_fans() -> void:
	var wall := piece(Kind.WALL, NORTH)
	var next := piece(Kind.WALL, Vector4i(1, 0, 0, Side.NORTH))
	light(wall)
	scorch(one.center_of(wall), 6.0, "wind")
	check(next.heat > 0.15, "harlamadı")
	scorch(one.center_of(wall), 26.0, "cold")
	check(not wall.is_burning and wall.fuel > 0.9, "ayaz söndürmedi")


func test_standing_in_flames_burns() -> void:
	var wall := piece(Kind.WALL, NORTH)
	light(wall)
	place(A, one.center_of(wall) - Vector3.UP + Vector3(0, 0, 0.6))
	place(B, one.center_of(wall) - Vector3.UP + Vector3(0, 0, 2.5))
	pass_time(2)
	check(a.effects[Effects.Status.BURN] > 0 and a.health < world.combat.defs[A].health, "alev yakmadı")
	check_eq(b.effects[Effects.Status.BURN], 0, "uzaktakini yaktı")


func test_anyone_can_douse_by_hand() -> void:
	var wall := piece(Kind.WALL, NORTH)
	light(wall)
	world.combat.reset_fighter(B, one.center_of(wall) - Vector3.UP + Vector3(0, 0, 1.6), 0.0)
	run(roundi(balance.num("fire.douse_s") * 60) + 5, null, command(Press.FINISH))
	check(not wall.is_burning, "söndürülmedi")
	check(not wall.is_charred(), "yakıt bitti")


func test_burning_piece_cannot_be_mended_and_mending_renews_it() -> void:
	var wall := piece(Kind.WALL, NORTH)
	wall.durability = 0.5
	light(wall)
	check(not wall.can_mend(false, balance), "yanarken onarıldı")
	wall.is_burning = false
	wall.fuel = 0.0
	wall.mend(false, balance)
	check(not wall.is_charred(), "onarılan kömür kaldı")


func test_arson_is_a_raid_and_warns_the_guild() -> void:
	light(piece(Kind.WALL, NORTH))
	check(was_told(A, Note.UNDER_ATTACK) and was_told(A, Note.BUILDING_ON_FIRE), "lonca haber almadı")


func test_thrown_fire_reaches_the_wall() -> void:
	# Ateş kabı ve ateş duvarı gerçek yetenekten geçer.
	for key: String in ["firebomb", "fire_wall", "flame_stream"]:
		var wall := piece(Kind.WALL, NORTH)
		var ability := world.combat.rules.book.by_key(key)
		var at := one.center_of(wall) - Vector3.UP + Vector3(0, 0, 1.2)
		place(B, at)
		b.yaw = 0.0
		var events: Array[CombatEvent] = []
		var strikes: Array[Strike] = []
		match key:
			"firebomb":
				Caster._burst(world.combat, B, at, ability.burst, ability.hit, 1.0, ability.id, strikes, events)
			"fire_wall":
				var field := Field.new()
				field.source = B
				field.ability = ability
				field.position = at
				field.left = ability.every * 2
				world.combat.add_field(field)
				for i in ability.every:
					Caster.tend_fields(world.combat, events)
			"flame_stream":
				Caster._strike_area(world.combat, b, ability, [], true, strikes, events)
		check_eq(world.combat.scorches.size(), 1, key + " iz bırakmadı")
		fires.step(world, events)
		check(wall.heat > 0.0, key + " ısıtmadı")
		one.remove(wall, world.layout.arena)


func test_ward_takes_the_heat_and_engine_burns_without_it() -> void:
	var engine := SiegeEngine.new()
	engine.id = 5
	engine.account = "ada"
	engine.position = SITE + Vector3(0, 0, -8)
	engine.ward = 0.5
	world.engines.add(engine)
	var hot: float = 1.2 / balance.num("fire.heat_per_damage")
	scorch(engine.position + Vector3.UP, hot)
	check(not engine.is_burning and engine.ward < 0.5, "mühür korumadı")
	engine.ward = 0.0
	scorch(engine.position + Vector3.UP, hot)
	check(engine.is_burning and was_told(A, Note.ENGINE_ON_FIRE), "araç yanmadı")
	engine.durability = 0.2
	pass_time(30)
	check(not world.engines.all.has(5), "yanan araç dağılmadı")


func test_fire_survives_a_restart() -> void:
	var wall := piece(Kind.WALL, NORTH)
	light(wall)
	pass_time(5)
	var rows: Array = JSON.parse_string(JSON.stringify(world.buildings.to_data()))
	world.buildings.all.clear()
	world.buildings.apply_data(rows, world)
	var back: Piece = world.buildings.all[1].pieces[NORTH]
	check(back.is_burning, "ateş unutuldu")
	check_near(back.fuel, wall.fuel, "yakıt", 0.001)


func test_packet_carries_fire_and_char() -> void:
	light(piece(Kind.WALL, NORTH))
	piece(Kind.WALL, Vector4i(2, 0, 0, Side.NORTH)).fuel = 0.0
	var seen := NetCodec.read_building(NetCodec.building(one, true))
	check(seen.pieces[NORTH].is_burning and not seen.pieces[NORTH].is_charred(), "alev")
	check(seen.pieces[Vector4i(2, 0, 0, Side.NORTH)].is_charred(), "kömür")
