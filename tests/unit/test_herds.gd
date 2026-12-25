extends WorldCase
## Yaratık nüfusu ve göçü (B18): bölge, av baskısı, iklim, mevsim; av hayvanlarının mevsimlik yeri (B17, B18).

const NEST := Vector3(-60, 0, -60)
const OTHER := Vector3(180, 0, -60)
const FAR := Vector3(300, 0, 300)


func furnish(layout: RegionLayout) -> void:
	layout.arena.half_extent = 400.0
	layout.add_biome("forest", 0, 0)
	layout.add_camp("ghoul", NEST, 4, 3.0)
	layout.add_camp("ghoul", OTHER, 4, 3.0)
	layout.add_camp("warden", Vector3(-200, 0, -200), 1, 0.0)
	layout.add_place("Batı İni", NEST, 20.0)
	layout.add_place("Doğu İni", OTHER, 20.0)


func setup(zone: String, random_seed: int = 1) -> void:
	super.setup(zone, random_seed)
	leave()


func leave() -> void:
	place(A, FAR)
	place(B, FAR + Vector3(4, 0, 0))
	run(Creatures.TEND_EVERY)


func herd(nest: int = 0) -> Herds.Herd:
	return world.herds.all[nest]


func living(nest: int = 0) -> int:
	return world.creatures.living(nest)


## Yuvadaki herkesi öldürür ve pencereleri geçirir.
func clear_out(nest: int = 0) -> void:
	place(A, world.layout.camps[nest].spots[0] + Vector3(0, 0, 40))
	for spot in world.creatures.members(nest):
		if spot.is_awake:
			world.combat._lose_health(world.combat.fighters[spot.id], 10000.0, A, log)
			world.creatures.after_step([log[-1]], [])
	leave()
	world.combat.tick += seconds("creatures.body_s") + CombatRules.to_ticks(101.0)
	run(2)


func test_one_hunt_is_refilled_but_farming_thins_the_nest() -> void:
	var full := living()
	check_eq(full, 4, "ilkbaharda ormandaki yuva")
	clear_out()
	check(living() >= full - 2, "bir avda yuva çöktü: %d" % living())
	for i in 6:
		clear_out()
	check_eq(living(), 1, "durmadan avlanan yuva seyrelmedi")
	check(world.creatures.is_nest_alive(0), "yuva bütün bütün boşaldı")
	herd(1).stock = 0.0
	var before := herd().stock
	run(CombatRules.to_ticks(60.0))
	check(herd().stock > before, "yuva toparlanmıyor")


func test_a_guest_never_replaces_the_fallen_before_the_window() -> void:
	place(A, NEST + Vector3(0, 0, 40))
	var fallen := world.creatures.members(0)[0]
	world.combat._lose_health(world.combat.fighters[fallen.id], 10000.0, A, log)
	world.creatures.after_step([log[-1]], [])
	leave()
	run(120)
	check_eq(living(), 3, "ölenin yeri hemen doldu")
	world.combat.tick = fallen.born_at
	run(2)
	check(fallen.is_alive and living() == 4, "penceresi dolunca doğmadı")


func test_risk_zone_sets_how_fast_a_nest_recovers() -> void:
	var gained: Array[float] = []
	for zone: String in ["green", "black"]:
		setup(zone)
		herd().stock = 1.0
		run(300)
		gained.append(herd().stock)
	check(gained[0] > gained[1], "yeşil ile siyah aynı hızda doldu: %s" % [gained])


func test_season_and_climate_change_the_number() -> void:
	var climate := world.climate
	climate.set_season(Climate.Season.WINTER)
	var winter := world.herds.capacity(herd())
	climate.set_season(Climate.Season.SUMMER)
	var summer := world.herds.capacity(herd())
	check(winter > summer + 1.0, "gulyabani kışın çoğalmıyor: %.2f, %.2f" % [winter, summer])
	check(world.herds.fit("ash_ghoul", NEST) > world.herds.fit("frost_ghoul", NEST), "ılıman yerde kül ve buz sürüsü aynı")
	world.layout.biomes[0].kind = "mountain"
	var cold := world.herds.fit("frost_ghoul", NEST)
	climate.set_season(Climate.Season.WINTER)
	check(world.herds.fit("frost_ghoul", NEST) > cold, "kış buz sürüsüne yaramadı")
	world.layout.biomes[0].kind = "forest"
	# Yazın fazlası dağılır, ganimet bırakmaz.
	climate.set_season(Climate.Season.SUMMER)
	herd().stock = 2.0
	herd(1).stock = 2.0
	run(60)
	check_eq(living(), 2, "fazlası dağılmadı")
	check_eq(world.objects.all.size(), 0, "dağılan ganimet bıraktı")


func test_a_watched_nest_never_shrinks_before_your_eyes() -> void:
	place(A, NEST + Vector3(0, 0, 45))
	var before := living()
	herd().stock = 1.0
	run(180)
	check_eq(living(), before, "bakanın önünde yok oldu")


func test_bosses_and_dungeons_keep_their_own_rules() -> void:
	check(not world.herds.all.has(2), "bossun nüfusu var")
	check_eq(world.creatures.members(2).size(), 1, "bossa konuk yeri açıldı")
	check(world.herds.has_room(2), "bossun doğuşu nüfusa bağlandı")


func test_the_crowded_nest_sends_a_band_that_really_walks() -> void:
	world.herds.force(herd(), 1.5)
	world.herds.force(herd(1), 0.0)
	leave()
	check_eq([living(), living(1)], [6, 1], "kurulum")
	var total := herd().stock + herd(1).stock
	check(world.herds.set_out(world, herd(), herd(1)), "göç başlamadı")
	check_near(herd().stock + herd(1).stock, total, "yolda yaratık çoğaldı ya da kayboldu", 0.01)
	check_eq([living(), living(1)], [3, 4], "sayım")
	var one := world.creatures.travellers()[0]
	check(one.home.distance_to(NEST) < 6.0, "yola yuvasından çıkmadı")
	run(1200)
	var walked := one.home.distance_to(NEST)
	check(walked > 20.0 and walked < 40.0, "20 saniyede %.0f m" % walked)
	check(not world.combat.fighters.has(one.id), "kimse yokken savaşçısı var")
	# Yolun kenarında bekleyen onları görür.
	place(A, one.home + Vector3(0, 0, 40))
	check(world.combat.fighters.has(one.id), "yolda görünmüyor")
	var me := world.combat.fighters[one.id]
	var from := me.position
	run(1200)
	check(me.position.x - from.x > 20.0, "sürü yürümüyor: %.1f m" % (me.position.x - from.x))
	check(me.position.distance_to(one.home) < 6.0, "sürüden koptu")
	leave()
	run(CombatRules.to_ticks(200.0))
	check(world.creatures.travellers().is_empty() and one.trek == null, "varmadı")
	check_eq(one.home, one.place, "yeni yuvasına yerleşmedi")


func test_a_traveller_killed_on_the_way_does_not_arrive() -> void:
	world.herds.force(herd(), 1.5)
	world.herds.force(herd(1), 0.0)
	leave()
	world.herds.set_out(world, herd(), herd(1))
	run(600)
	var one := world.creatures.travellers()[0]
	place(A, one.home + Vector3(0, 0, 40))
	var stock := herd(1).stock
	world.combat._lose_health(world.combat.fighters[one.id], 10000.0, A, log)
	world.creatures.after_step([log[-1]], [])
	check(not one.is_alive and not world.creatures.travellers().has(one), "ölen yürüyor")
	check(herd(1).stock < stock, "yoldaki av nüfustan düşmedi")
	check(not world.objects.all.is_empty() or world.combat.fighters.has(one.id), "bedeni yok")


func test_bands_go_around_towns_and_never_into_a_milder_zone() -> void:
	check_eq(world.herds.way(NEST, OTHER).size(), 2, "açık arazide düz yol")
	world.layout.add_bind_point("Köy", Vector3(60, 0, -60), 1, 1.0)
	var way := world.herds.way(NEST, OTHER)
	check(way.size() == 3, "köyün içinden geçiyor")
	for i in range(1, way.size()):
		check(Geometry3D.get_closest_point_to_segment(Vector3(60, 0, -60), way[i - 1], way[i]).distance_to(Vector3(60, 0, -60)) > 45.0, "köye sokuldu")
	# Doğusu yeşil olan dünyada kırmızının sürüsü yeşilden geçmez.
	world.layout.bind_points.pop_back()
	world.risk.slices = [0, 2, 2, 2]
	check(world.herds.way(Vector3(-100, 0, 20), Vector3(-100, 0, 200)).size() > 0, "kendi bölgesinde yol yok")
	check(world.herds.way(Vector3(-5, 0, 200), Vector3(200, 0, -5)).is_empty(), "yeşilden geçti")


func test_migration_starts_by_itself() -> void:
	herd().stock = 6.0
	herd(1).stock = 1.0
	for spot in world.creatures.members(0):
		if not spot.is_alive:
			world.creatures.revive(spot)
	for spot in world.creatures.members(1).slice(1):
		world.creatures.withdraw(spot)
	world.combat.tick = seconds("herds.trek.every_s") - 1
	run(2)
	check(not world.creatures.travellers().is_empty(), "dengesiz yuvalar göçe yol açmadı")


func test_hunger_and_fear_change_the_notice_range() -> void:
	check_near(world.herds.mood(0), 1.0, "olağan sürü", 0.05)
	herd().stock = 6.0
	check(world.herds.mood(0) > 1.1, "kalabalık yuva aç değil")
	herd().stock = 1.0
	check(world.herds.mood(0) < 0.9, "kırılmış sürü ürkek değil")


func test_population_survives_the_save() -> void:
	world.herds.force(herd(), 1.5)
	world.herds.force(herd(1), 0.0)
	leave()
	world.herds.set_out(world, herd(), herd(1))
	run(600)
	var at := world.creatures.travellers()[0].home
	world.wildlife._pressure["1 deer"] = 3.0
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var kept := [herd().stock, herd(1).stock]
	setup("yellow", 9)
	WorldSave.apply(world, data, balance)
	check_near(herd().stock, kept[0], "nüfus", 0.01)
	check_near(herd(1).stock, kept[1], "göçülen yuva", 0.01)
	check_near(world.wildlife.slowness(1, "deer"), 1.6, "av baskısı", 0.01)
	check_eq([living(), living(1)], [3, 4], "sayım")
	check_eq(world.creatures.travellers().size(), 3, "yoldakiler")
	var one := world.creatures.travellers()[0]
	check_near(one.home.distance_to(at), 0.0, "yoldakinin yeri", 0.1)
	run(1200)
	check(one.home.distance_to(at) > 20.0, "kayıttan dönen sürü yürümüyor")
	# Eski kayıtta nüfus yazılı değildir.
	data.erase("herds")
	data.erase("wildlife")
	setup("yellow", 9)
	WorldSave.apply(world, data, balance)
	check_near(herd().stock, world.herds.capacity(herd()), "eski kayıt", 0.01)


func test_hunting_slows_the_game_of_that_zone() -> void:
	check_near(world.wildlife.slowness(1, "deer"), 1.0, "avsız bölge")
	world.wildlife._pressure["1 deer"] = 5.0
	check_near(world.wildlife.slowness(1, "deer"), 2.0, "av baskısı", 0.001)
	check_near(world.wildlife.slowness(2, "deer"), 1.0, "öteki bölge")
	run(120)
	check(world.wildlife._pressure["1 deer"] < 5.0, "unutulmuyor")


func test_deer_leave_the_mountain_in_winter() -> void:
	var biomes := world.layout.biomes
	biomes[0].kind = "mountain"
	biomes[0].position = Vector3(-300, 0, 0)
	world.layout.add_biome("forest", 300, 0)
	for i in 40:
		world.layout.add_site("herb", -300.0 + 15.0 * i, 100.0 + 20.0 * (i % 5))
	world.climate.set_season(Climate.Season.SUMMER)
	world.wildlife = Wildlife.new(balance, world.layout, world.risk, 3)
	var on_mountain := func() -> int:
		return world.wildlife.all.values().filter(func(one: Wildlife.Animal) -> bool:
			return one.kind == "deer" and world.layout.biome_at(one.home) == "mountain").size()
	place(A, Vector3(390, 0, -390))
	place(B, Vector3(386, 0, -390))
	run(180)
	for one: Wildlife.Animal in world.wildlife.all.values():
		if one.kind == "deer":
			one.home = Vector3(-200, 0, 100 + one.id % 7 * 8)
	var summer: int = on_mountain.call()
	check(summer >= 3, "yazın dağda geyik yok")
	world.climate.set_season(Climate.Season.WINTER)
	for i in 200:
		world.wildlife._roam_on(world)
		world.combat.tick = 60 * (i + 1)
		world.wildlife.step(world, [], [])
		world.combat.tick += 1
		world.wildlife.step(world, [], [])
	check(on_mountain.call() < summer, "kışın dağdan inmediler")
