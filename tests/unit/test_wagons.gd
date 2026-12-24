extends EconomyCase
## Yük arabası ve yol muhafızları (B17 Kaynaklar ve lojistik).

const STABLE := TOWN + Vector3(0, 0, 0.5)
const FAR_STABLE := Vector3(-60, 0, -60)
const SITE := Vector3(-30, 0, 0)

var engines: Engines
var wagons: Wagons
var escorts: Escorts


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("stable", "Ahır", STABLE, "Kasaba")
	layout.add_station("stable", "Ahır", FAR_STABLE, "Uzak")


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	engines = world.engines
	wagons = world.wagons
	escorts = world.escorts


func wagon_at(at: Vector3 = SITE) -> SiegeEngine:
	place(A, at + Vector3(0, 0, 3.5))
	place(B, at + Vector3(0, 0, 45))
	player(A).inventory.bag.clear()
	give(A, item_of("wagon_kit"))
	check(act(A, Op.USE, 0), "kurulamadı")
	return engines.all.values()[-1]


func drive(engine: SiegeEngine) -> void:
	world.combat.reset_fighter(A, engine.post(), 0.0)
	check(engines.man(world, A, engine), "sürülemedi")


func open_bed(engine: SiegeEngine) -> void:
	place(A, engine.position - engine.forward() * 3.0)
	check(act(A, Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + Wagons.BED_PLACE + engine.id), "kasa açılmadı")


func fill(engine: SiegeEngine, key: String, amount: int) -> void:
	for i in amount:
		engine.bed.take(item_of(key), false)


func station(town: String) -> int:
	return world.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "stable" and one.town == town)


func test_wagon_carries_far_more_than_a_person() -> void:
	var engine := wagon_at()
	open_bed(engine)
	var kg := 0.0
	for i in 40:
		player(A).inventory.bag.clear()
		give(A, item_of("wood", 5))
		if not act(A, Op.STORE, 0, 5):
			break
		kg = engine.bed.kg()
	check(kg > balance.num("bag.capacity_kg") * balance.num("bag.max_load"), "az taşıdı: %.0f kg" % kg)
	check(kg <= wagons.num("carry_kg"), "sınırı aştı")
	place(B, a.position + Vector3(0.5, 0, 0))
	check(not act(B, Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + Wagons.BED_PLACE + engine.id), "yabancı kasayı açtı")


func test_manual_drive_and_load_slows() -> void:
	var engine := wagon_at()
	drive(engine)
	var from := engine.position
	run(120, command(0, Vector2(0, -1)))
	var empty := engine.position.distance_to(from)
	check(empty > 4.0, "yürümedi: %.1f" % empty)
	fill(engine, "iron_ore", 200)
	from = engine.position
	run(120, command(0, Vector2(0, -1)))
	var loaded := engine.position.distance_to(from)
	check(loaded < empty * 0.95 and loaded > empty * 0.4, "yük etkisiz: %.1f, %.1f" % [empty, loaded])


func test_wagon_follows_the_road_by_itself() -> void:
	# Doğrudan yolun üstünde bir duvar: araba çevresinden dolanır.
	world.layout.arena.add_box(Vector3(-45, 1.5, -30), Vector3(24, 3, 1.5), 0.0)
	var engine := wagon_at()
	open_bed(engine)
	check(act(A, Op.SEND_WAGON, -1, 0, station("Uzak")), "yola çıkmadı")
	check_eq(a.crew, engine.id, "sürücü başa geçmedi")
	for i in 60:
		run(60)
		if engine.route.is_empty():
			break
	check(was_told(A, Note.WAGON_ARRIVED), "varmadı: %s" % engine.position)
	check(engine.position.distance_to(FAR_STABLE) < 14.0, "uzakta durdu: %.1f" % engine.position.distance_to(FAR_STABLE))


func test_driver_takes_the_reins_back() -> void:
	var engine := wagon_at()
	open_bed(engine)
	act(A, Op.SEND_WAGON, -1, 0, station("Uzak"))
	run(60)
	check(not engine.route.is_empty(), "yol yok")
	run(2, command(0, Vector2(0, 1)))
	check(engine.route.is_empty() and was_told(A, Note.WAGON_TAKEN), "dizgin alınamadı")
	engines.leave(world, engine)
	var still := engine.position
	run(120)
	check_eq(engine.position, still, "sürücüsüz yürüdü")
	check(engines.all.has(engine.id), "bırakılan araba kayboldu")


func test_wreck_spills_the_cargo() -> void:
	var engine := wagon_at()
	fill(engine, "wood", 30)
	var kg := engine.bed.kg()
	var events: Array[CombatEvent] = []
	engines.wreck(world, engine, B, events)
	var lying := 0.0
	for object: WorldObject in world.objects.all.values():
		for one in object.items:
			lying += one.kg() if one.def.key == "wood" and object.kind == WorldObject.Kind.ITEM else 0.0
	check_near(lying, kg, "yerdeki yük", 0.01)


func test_unattended_wagon_can_be_seized_with_its_load() -> void:
	var engine := wagon_at()
	fill(engine, "wood", 10)
	place(A, SITE + Vector3(0, 0, 50))
	world.combat.reset_fighter(B, engine.position - engine.forward() * 3.0, engine.yaw)
	run(seconds("engines.seize_s") + 5, command(), command(Press.INTERACT))
	check(engines.is_owner(world, engine, B), "ele geçirilemedi")
	run(1)
	check(act(B, Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + Wagons.BED_PLACE + engine.id), "ganimet kasası açılmadı")


func test_stabled_wagon_is_safe_and_comes_back() -> void:
	var engine := wagon_at(TOWN + Vector3(14, 0, 0))
	fill(engine, "wood", 10)
	place(A, TOWN)
	check(act(A, Op.WAGON_IN, -1, 0, engine.id), "teslim alınmadı")
	check(engines.all.is_empty() and wagons.stabled.size() == 1, "dünyada kaldı")
	check(not act(B, Op.WAGON_OUT, -1, 0, engine.id), "başkası aldı")
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	setup("yellow")
	WorldSave.apply(world, data, balance)
	a = world.add_player(A, "ada") if not world.players.has(A) else a
	check_eq(wagons.stabled.size(), 1, "kayıtta yok")
	check_eq(wagons.stabled[0].bed.kg(), engine.bed.kg(), "yükü eksik")
	place(A, TOWN)
	check(act(A, Op.WAGON_OUT, -1, 0, engine.id), "çıkmadı")
	check(engines.all.size() == 1 and wagons.stabled.is_empty(), "çıkan araba dünyada değil")


func test_pack_needs_an_empty_bed() -> void:
	var engine := wagon_at()
	fill(engine, "wood", 1)
	place(A, engine.post())
	check(not engines.pack(world, A) and was_told(A, Note.WAGON_NOT_EMPTY), "dolu kasa söküldü")
	engine.bed.bag.clear()
	check(engines.pack(world, A), "boş araba sökülmedi")


func test_heavy_goods_are_cheaper_by_wagon() -> void:
	# 4.1-1: hafif ve değerli eşya kurumla, ağır yük kervanla ucuzdur. Ölçü: teslimatın eşya değerine oranı.
	var market := world.economy.market
	var light := item_of("steel_sword")
	var heavy := item_of("iron_ore", 5)
	var share := func(one: Item) -> float: return market.delivery_fee(one) / maxf(1.0, one.def.value * one.count)
	check(share.call(light) < 0.1, "hafif eşya pahalı: %.2f" % share.call(light))
	check(share.call(heavy) > share.call(light) * 2.0, "ağır yük ucuz: %.2f" % share.call(heavy))


func hire_escort(at: Vector3 = SITE) -> Escorts.Escort:
	player(A).money = 500
	check(act(A, Op.HIRE_ESCORT), "tutulamadı")
	var man: Escorts.Escort = escorts.all.values()[-1]
	place(A, at)
	place(B, at + Vector3(0, 0, 40))
	world.combat.reset_fighter(man.id, at + Vector3(1.5, 0, 1.5), 0.0)
	return man


func test_escort_costs_wages_and_has_a_limit() -> void:
	player(A).money = 500
	check(act(A, Op.HIRE_ESCORT) and act(A, Op.HIRE_ESCORT), "tutulamadı")
	check(not act(A, Op.HIRE_ESCORT) and was_told(A, Note.ESCORT_LIMIT), "sınır yok")
	check_eq(player(A).money, 500 - 2 * int(escorts.num("price")), "ücret")
	for man: Escorts.Escort in escorts.all.values():
		man.left = 1
	run(1)
	check(escorts.all.is_empty() and was_told(A, Note.ESCORT_LEFT), "sözleşme bitmedi")


func test_escort_leaves_peaceful_strangers_alone() -> void:
	var man := hire_escort()
	place(B, SITE + Vector3(2.0, 0, -2.0))
	run(300)
	check_eq(b.health, world.combat.defs[B].health, "durduk yere saldırdı")
	check(world.combat.fighters[man.id].position.distance_to(a.position) < 6.0, "yanında durmadı")


func test_escort_strikes_back_at_the_raider() -> void:
	hire_escort()
	place(B, SITE + Vector3(0, 0, -1.6))
	run(1, command(), command(Press.LIGHT, Vector2.ZERO, PI))
	run(40)
	check(a.health < world.combat.defs[A].health, "vuruş değmedi")
	run(420)
	check(b.health < world.combat.defs[B].health, "muhafız karşılık vermedi")
	check(not world.society.justice.is_aggressor(A), "savunma suç sayıldı")


func test_escort_walks_beside_the_wagon() -> void:
	var engine := wagon_at()
	place(A, TOWN)
	var man := hire_escort()
	open_bed(engine)
	act(A, Op.SEND_WAGON, -1, 0, station("Uzak"))
	run(900)
	check(world.combat.fighters[man.id].position.distance_to(engine.position) < 9.0, "geride kaldı: %.1f" % world.combat.fighters[man.id].position.distance_to(engine.position))
	check(not engine.route.is_empty() or was_told(A, Note.WAGON_ARRIVED), "muhafız yolu tıkadı")


## Gerçek dünyada her ahırdan ötekine araba yolu vardır; biri baştan sona gidilir.
func test_every_stable_is_reachable_in_the_world() -> void:
	var layout := RegionLayouts.build(RegionLayouts.Map.WORLD)
	world = GameWorld.new(balance, layout, "yellow", 1)
	world.climate.hold(Climate.Kind.CLEAR)
	a = world.add_player(A, "ada")
	b = world.add_player(B, "bora")
	var stables: Array[int] = []
	for i in layout.stations.size():
		if layout.stations[i].kind == "stable":
			stables.append(i)
	check(stables.size() >= 3, "ahır eksik")
	for from in stables:
		var engine := SiegeEngine.new()
		engine.id = 900 + from
		engine.kind = SiegeEngine.Kind.WAGON
		engine.account = "ada"
		engine.bed = world.wagons.new_bed()
		check(world.wagons._roll_out(world, engine, layout.stations[from]), "%s ahırından araba çıkamıyor" % layout.stations[from].town)
		for to in stables:
			if to == from:
				continue
			place(A, engine.position - engine.forward() * 3.0)
			a.position.y = layout.arena.base_height(a.position.x, a.position.z)
			world.players[A].open_worker = Wagons.BED_PLACE + engine.id
			var is_found := world.act(A, Op.SEND_WAGON, -1, GameWorld.ANY_ITEM, 0, to)
			check(is_found, "%s - %s yolu yok" % [layout.stations[from].town, layout.stations[to].town])
			world.engines.leave(world, engine)
			if to != stables[-1] or from != stables[0]:
				engine.route.clear()
	var wagon: SiegeEngine = world.engines.all[900 + stables[0]]
	world.combat.reset_fighter(A, wagon.post(), 0.0)
	check(world.engines.man(world, A, wagon), "sürülemedi")
	for i in 240:
		a.health = world.combat.defs[A].health
		run(60)
		if wagon.route.is_empty():
			break
	check(was_told(A, Note.WAGON_ARRIVED), "varmadı: %s, %s" % [wagon.position, player(A).messages.map(func(m: WorldPlayer.Message) -> int: return m.note)])
