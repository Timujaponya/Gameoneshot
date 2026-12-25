extends EconomyCase
## Sıcağın etkisi (B17 Biyomlar, iklim ve zaman): bunalma, hazırlık, gölge, su ve gece.

const WILD := Vector3(-40, 0, -40)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_biome("volcanic", 0, 0)


func before_each() -> void:
	super()
	world.climate.set_season(Climate.Season.SUMMER)
	world.climate.day = 0.5
	place(A, WILD)
	place(B, WILD + Vector3(20, 0, 0))


func dress(id: int, keys: Array) -> void:
	player(id).inventory.worn.fill(null)
	for key: String in keys:
		check(player(id).inventory.wear(give(id, item(key))), "%s giyilmedi" % key)
	world.sync_gear(id)


func swelter(ticks: int = 0) -> void:
	run(ticks if ticks else seconds("climate.heat_s") + 10)


func test_heat_builds_slowly_and_slows_recovery() -> void:
	dress(A, ["fur_hood", "fur_vest"])
	run(300)
	check(a.heat > 0.0 and a.heat < 0.1, "sıcak birden çarptı: %.2f" % a.heat)
	swelter()
	check(a.heat > 0.8, "kürkle volkanda bunalmadı: %.2f" % a.heat)
	check_near(a.chill, 0.0, "sıcakta üşüdü")
	place(B, WILD + Vector3(20, 0, 0))
	b.heat = 0.0
	a.stamina = 10.0
	b.stamina = 10.0
	a.regen_delay = 0
	b.regen_delay = 0
	run(30)
	check(a.stamina - 10.0 < (b.stamina - 10.0) * 0.7, "bunalan aynı hızda soluklandı: %.1f, %.1f" % [a.stamina, b.stamina])


func test_light_clothes_prepare_you_and_plate_does_not() -> void:
	var goal := func(keys: Array) -> float:
		dress(A, keys)
		return world.weathering._heat_of(world, A, a)
	var bare: float = goal.call([])
	var leather: float = goal.call(["leather_vest"])
	var plate: float = goal.call(["iron_helm", "iron_cuirass"])
	var fur: float = goal.call(["fur_hood", "fur_vest"])
	check(bare <= leather and leather < plate and plate < fur, "sıra: %s" % [[bare, leather, plate, fur]])


func test_only_hot_country_is_hot() -> void:
	dress(A, ["leather_hood", "leather_vest", "leather_bracers", "leather_greaves"])
	var goal := func(biome: String, season: Climate.Season) -> float:
		world.layout.biomes[0].kind = biome
		world.climate.set_season(season)
		return world.weathering._heat_of(world, A, a)
	check_near(goal.call("forest", Climate.Season.SUMMER), 0.0, "yaz ormanı deriyle bunalttı")
	check_near(goal.call("mountain", Climate.Season.SUMMER), 0.0, "dağ bunalttı")
	check(goal.call("steppe", Climate.Season.SUMMER) > 0.1, "yaz bozkırı serin")
	check_near(goal.call("steppe", Climate.Season.SPRING), 0.0, "ilkbahar bozkırı bunalttı")
	check(goal.call("volcanic", Climate.Season.SUMMER) > goal.call("steppe", Climate.Season.SUMMER), "volkan bozkırdan serin")
	world.climate.day = 0.0
	check_near(goal.call("steppe", Climate.Season.SUMMER), 0.0, "gece yürüyen de bunaldı")


func test_shade_water_wet_clothes_and_towns_cool() -> void:
	dress(A, ["leather_vest"])
	var goal := func(at: Vector3) -> float:
		a.position = at
		return world.weathering._heat_of(world, A, a)
	var open: float = goal.call(WILD)
	check(open > 0.2, "kurulum: %.2f" % open)
	check_near(goal.call(TOWN), 0.0, "yerleşimde bunaldı")
	world.layout.arena.add_box(WILD + Vector3(0, 4, 0), Vector3(3, 0.3, 3))
	var shade: float = goal.call(WILD)
	check(shade < open, "gölge serinletmedi")
	a.effects[Effects.Status.WET] = 600
	check(goal.call(WILD + Vector3(8, 0, 0)) < open, "ıslak giysi serinletmedi")
	a.effects[Effects.Status.WET] = 0
	var stream := RegionLayout.Stream.new()
	stream.width = 4.0
	stream.points = [Vector3(-80, 0, -60), Vector3(80, 0, -60)]
	world.layout.streams.append(stream)
	check_near(goal.call(Vector3(-40, 0, -61)), 0.0, "çayda bunaldı")
	check(goal.call(Vector3(-40, 0, -64)) > 0.2, "çayın kıyısı çay sayıldı")
	check(goal.call(Vector3(-40, 2.5, -61)) > 0.2, "köprü çay sayıldı")
	var tent := world.camps.pitch(WILD + Vector3(20, 0, 20), 0.0, "ada", A, world.risk)
	var by_fire: float = goal.call(tent.position)
	tent.fuel_ticks = 0
	check(goal.call(tent.position) < by_fire, "yanan ateş ısıtmadı")


func test_mint_water_cools() -> void:
	a.heat = 0.9
	world.climate.day = 0.0
	world.climate.set_season(Climate.Season.SUMMER)
	var place_in_bag := give(A, item("mint_water"))
	check(world.act(A, GameWorld.Op.USE, place_in_bag), "içilmedi")
	b.heat = 0.9
	run(CombatRules.to_ticks(balance.num("potions.kinds.mint_water.drink_s") + 4.0))
	check(a.heat < b.heat - 0.2, "nane suyu serinletmedi: %.2f, %.2f" % [a.heat, b.heat])


func test_heat_is_kept_and_sent() -> void:
	a.heat = 0.5
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	check_near(data.players["ada"].state.heat, 0.5, "kayıt")
	var again := FighterState.new()
	again.apply_array(a.to_array())
	check_near(again.heat, 0.5, "durum")
	check_near(a.copy().heat, 0.5, "kopya")
