extends EconomyCase
## Takvim, mevsim, hava ve etkileri (B17 Biyomlar, iklim ve zaman; 4.1-3, 9.5, 9.30, 9.63, 10.7, 10.12, 10.17).

const WILD := Vector3(-40, 0, -40)
const Sort := Climate.Kind


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_biome("forest", 0, 0)
	layout.add_camp("ghoul", Vector3(-80, 0, 60), 2, 1.0)


func before_each() -> void:
	super()
	world.climate.day = 0.5
	place(A, WILD)
	place(B, WILD + Vector3(30, 0, 0))


func biome(kind: String) -> void:
	world.layout.biomes[0].kind = kind


func degrees() -> float:
	return world.climate.temperature(world.layout, WILD)


func test_seasons_turn_and_change_the_heat() -> void:
	var climate := world.climate
	var length := int(balance.num("seasons.length_days"))
	for one in 4:
		climate.days = one * length + length / 2
		check_eq(climate.season(), one, "mevsim")
	climate.days = 4 * length
	check_eq(climate.season(), Climate.Season.SPRING, "yıl başa dönmedi")
	climate.set_season(Climate.Season.SUMMER)
	var summer := degrees()
	climate.set_season(Climate.Season.WINTER)
	check_near(summer - degrees(), 13.0, "yaz ile kış farkı", 0.01)
	# Mevsim bir gecede değişmez.
	climate.days = length - 1
	climate.day = 0.999
	var last := climate.seasonal([0.0, 10.0, 0.0, 0.0])
	climate.days = length
	climate.day = 0.0
	check_near(last, climate.seasonal([0.0, 10.0, 0.0, 0.0]), "mevsim sınırında sıçrama", 0.05)


func test_weather_follows_from_seed_and_clock() -> void:
	var one := Climate.new(balance)
	var two := Climate.new(balance)
	one.weather_seed = 77
	two.weather_seed = 77
	var differs := false
	for i in 200:
		one.advance(5 * 3600)
		two.advance(5 * 3600)
		var sky := one.sky_of("steppe")
		check(sky.kind == two.sky_of("steppe").kind and sky.wind == two.sky_of("steppe").wind, "iki taraf farklı hava buldu")
		differs = differs or one.kind_in("steppe", i) != Climate.Kind.CLEAR
	check(differs, "hava hiç değişmedi")


func test_each_biome_keeps_its_own_weather() -> void:
	var climate := Climate.new(balance)
	var spells := 4 * int(balance.num("seasons.length_days") * balance.num("climate.day_s") / balance.num("weather.spell_s"))
	var seen := {}
	for name: String in balance.keys("weather.chances"):
		seen[name] = PackedInt32Array()
		seen[name].resize(Climate.KINDS.size())
		for spell in spells:
			seen[name][climate.kind_in(name, spell)] += 1
		check(seen[name][Sort.RAIN] > 0 and seen[name][Sort.CLEAR] > 0, "%s: %s" % [name, seen[name]])
	check(seen.forest[Sort.DUST] == 0 and seen.forest[Sort.ASH] == 0, "ormanda toz ya da kül")
	check(seen.steppe[Sort.DUST] > 0 and seen.volcanic[Sort.ASH] > 0, "bozkırda toz, volkanda kül yok")
	check(seen.swamp[Sort.FOG] > seen.steppe[Sort.FOG] * 3, "bataklık bozkırdan sisli değil")
	# Dağdaki fırtına komşu ormanda açık havaya denk gelmez.
	for spell in spells:
		if climate.kind_in("mountain", spell) == Sort.STORM:
			check(climate.kind_in("forest", spell) != Sort.CLEAR, "komşu biyomda açık hava")


func test_weather_passes_gradually() -> void:
	var climate := Climate.new(balance)
	var last := climate.sky_of("mountain").sight
	for i in 3600:
		climate.advance(120)
		var now := climate.sky_of("mountain").sight
		check(absf(now - last) < 0.04, "hava sıçradı")
		last = now


func test_snow_belongs_to_the_mountains() -> void:
	world.climate.hold(Sort.RAIN)
	world.climate.set_season(Climate.Season.WINTER)
	world.climate.day = 0.0
	check(not world.climate.is_snow(world.layout, WILD), "ormana kar yağdı")
	biome("mountain")
	check(world.climate.is_snow(world.layout, WILD), "dağa kar yağmadı")
	check_eq(world.climate.sky_text(world.layout, WILD), "kar", "ad")
	world.climate.set_season(Climate.Season.SUMMER)
	world.climate.day = 0.5
	check(not world.climate.is_snow(world.layout, WILD), "yaz öğlesinde kar")


func test_rain_soaks_and_puts_out_flames() -> void:
	world.climate.hold(Sort.RAIN)
	a.effects[Effects.Status.BURN] = 6000
	place(B, TOWN)
	run(seconds("exposure.soak_every_s") + 1)
	check(a.effects[Effects.Status.WET] > 0, "yağmur ıslatmadı")
	check_eq(a.effects[Effects.Status.BURN], 0, "yanan sönmedi")
	check_eq(b.effects[Effects.Status.WET], 0, "yerleşimde ıslandı")
	# 9.5: ıslak olana şimşek sersemletir.
	var added: Dictionary[int, int] = {}
	var blocked: Array[int] = []
	Effects.mix(a, "lightning", world.combat.rules, added, blocked)
	check(added.has(Effects.Status.STUN), "ıslaklık elektrikle etkileşmedi")


func test_snow_and_roofs_keep_dry() -> void:
	world.climate.hold(Sort.STORM)
	world.layout.arena.add_box(WILD + Vector3(0, 4, 0), Vector3(3, 0.3, 3))
	run(seconds("exposure.soak_every_s") + 1)
	check_eq(a.effects[Effects.Status.WET], 0, "çatının altında ıslandı")
	check(b.effects[Effects.Status.WET] > 0, "dışarıda ıslanmadı")
	b.effects[Effects.Status.WET] = 0
	biome("mountain")
	world.climate.set_season(Climate.Season.WINTER)
	run(seconds("exposure.soak_every_s") + 1)
	check_eq(b.effects[Effects.Status.WET], 0, "kar ıslattı")


func test_wet_clothes_chill() -> void:
	world.climate.set_season(Climate.Season.WINTER)
	world.climate.day = 0.0
	b.effects[Effects.Status.WET] = 60000
	run(seconds("climate.cool_s") + 10)
	check(a.chill > 0.0 and b.chill > a.chill, "ıslak olan daha çok üşümedi: %.2f, %.2f" % [a.chill, b.chill])


func test_bad_weather_hides_and_muffles() -> void:
	var clear := world.senses.visibility(a)
	for kind: Climate.Kind in [Sort.FOG, Sort.RAIN, Sort.STORM, Sort.DUST]:
		world.climate.hold(kind)
		check(world.senses.visibility(a) < clear * 0.85, "%s gizlemiyor" % Climate.KIND_NAMES[kind])
	# Fırtına ağır zırhın sesini de bastırır.
	var plated := FighterDef.new()
	plated.armor_weight = 1.0
	a.velocity = Vector3(3, 0, 0)
	var noise := func(kind: Climate.Kind) -> float:
		world.climate.hold(kind)
		var sky := world.climate.sky_at(world.layout, WILD)
		return world.senses.measure(a, plated, 0.0, 1.0, sky) - world.senses.measure(a, FighterDef.new(), 0.0, 1.0, sky)
	check(noise.call(Sort.STORM) < noise.call(Sort.CLEAR) * 0.5, "fırtına sesi örtmedi")
	check_near(noise.call(Sort.FOG), noise.call(Sort.CLEAR), "sis sesi örttü")


func test_storm_wears_worn_gear_outdoors() -> void:
	player(A).inventory.fill_with(world.starter_of(player(A)))
	player(B).inventory.fill_with(world.starter_of(player(B)))
	var worn := func(id: int) -> float:
		return player(id).inventory.worn.reduce(func(sum: float, one: Item) -> float: return sum + (one.durability if one else 0.0), 0.0)
	var a_before: float = worn.call(A)
	run(60 * 62)
	check_near(worn.call(A), a_before, "açık havada yıprandı")
	world.climate.hold(Sort.STORM)
	place(B, TOWN)
	var b_before: float = worn.call(B)
	run(60 * 62)
	check(worn.call(A) < a_before, "fırtına yıpratmadı")
	check_near(worn.call(B), b_before, "yerleşimde yıprandı")


func test_mud_slows_the_traveller() -> void:
	biome("swamp")
	var walk := func() -> float:
		place(A, WILD)
		run(61)
		var from := a.position
		run(120, command(0, Vector2(0, -1)))
		return from.distance_to(a.position)
	var dry: float = walk.call()
	world.climate.hold(Sort.STORM)
	var muddy: float = walk.call()
	check(muddy < dry * 0.92 and muddy > dry * 0.75, "kuru %.2f m, çamur %.2f m" % [dry, muddy])
	a.position = TOWN
	run(61)
	check_near(a.footing, 1.0, "yerleşimde çamur")


func test_rain_washes_tracks_away() -> void:
	var tracks := world.tracks
	run(1)
	run(120, command(0, Vector2(0, -1)))
	var one := tracks._order[-1]
	var clear := Tracks.freshness(one, world.combat.tick)
	run(600)
	var dry := clear - Tracks.freshness(one, world.combat.tick)
	world.climate.hold(Sort.STORM)
	var before := Tracks.freshness(one, world.combat.tick)
	run(600)
	var wet := before - Tracks.freshness(one, world.combat.tick)
	check(wet > dry * 4.0, "yağmur izi silmedi: %.3f, %.3f" % [dry, wet])
	# Islak zemine yeni basılan iz daha belirgindir.
	run(120, command(0, Vector2(0, -1)))
	check(tracks._order[-1].clarity > one.clarity, "ıslak zemin izi derinleştirmedi")


func test_rain_eats_the_campfire() -> void:
	var burn := func() -> int:
		var tent := world.camps.pitch(WILD, 0.0, "ada", A, world.risk)
		var before := tent.fuel_ticks
		run(600)
		return before - tent.fuel_ticks
	var dry: int = burn.call()
	world.climate.hold(Sort.STORM)
	check(burn.call() > dry * 2, "ateş yağmurda hızlı bitmedi")


func test_wind_moves_siege_shots_and_only_long_arrows() -> void:
	world.climate.hold(Sort.STORM)
	var wind := world.climate.sky_at(world.layout, WILD).wind.normalized()
	var fly := func(siege: float, ability: int, ticks: int) -> float:
		var shot := Projectile.new()
		shot.siege = siege
		shot.ability = ability
		shot.position = WILD + Vector3.UP * 20
		shot.velocity = Vector3(-wind.y, 0, wind.x) * 30.0
		world.combat.launch(shot)
		world.combat.projectiles.clear()
		for i in ticks:
			shot.fly()
		var off := shot.position - WILD
		return Vector2(off.x, off.z).dot(wind)
	check(fly.call(100.0, 0, 60) > 0.3, "kuşatma mermisi sürüklenmedi")
	check_near(fly.call(0.0, 0, 60), 0.0, "yakın ok sürüklendi", 0.001)
	check(fly.call(0.0, 0, 120) > 0.5, "çok uzun atış sürüklenmedi")
	var spell := AbilityBook.shared(balance).all.filter(func(one: AbilityDef) -> bool: return one != null and one.shape == AbilityDef.Shape.BOLT and not one.with_weapon)
	check_near(fly.call(0.0, spell[0].id, 120), 0.0, "büyü sürüklendi", 0.001)


func test_seasons_move_resources_prices_and_beasts() -> void:
	var climate := world.climate
	var merchant := Merchant.new(balance)
	merchant.climate = climate
	climate.set_season(Climate.Season.SUMMER)
	var summer := merchant.offer_for(item_of("wood", 10), 10)
	climate.set_season(Climate.Season.WINTER)
	check(merchant.offer_for(item_of("wood", 10), 10) > summer, "kışın odun değerlenmedi")
	check(climate.factor("regrow.herb") > 1.5, "kışın bitki yavaşlamadı")
	check_near(climate.factor("regrow.iron"), 1.0, "maden mevsimden etkilendi")
	# Al-sat aynı mevsimde kazandırmaz.
	check(merchant.price_of("wood", 10) > merchant.offer_for(item_of("wood", 10), 10), "al-sat kazandırıyor")
	check(climate.factor("hunger") > 1.0 and climate.factor("respawn") > 1.0, "yaratık kışı bilmiyor")


func test_haze_loses_the_way_and_the_party() -> void:
	world.climate.hold(Sort.CLEAR)
	check(world.climate.murk(world.layout, WILD) < 0.1, "açık öğlede görüş kapalı")
	world.climate.hold(Sort.DUST)
	check(world.climate.murk(world.layout, WILD) > balance.num("navigation.dark"), "toz fırtınasında yön bulunuyor")
	place(B, WILD + Vector3(70, 0, 0))
	check(not world.parties.is_in_touch(world, A, B), "tozda haber alınıyor")
	world.climate.hold(Sort.CLEAR)
	check(world.parties.is_in_touch(world, A, B), "açık havada haber yok")


func test_weather_survives_the_save() -> void:
	world.climate.hold(Climate.FREE)
	world.climate.weather_seed = 4242
	world.climate.days = 400
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var kind := world.climate.kind_in("forest", 1234)
	setup("yellow", 9)
	WorldSave.apply(world, data, balance)
	check_eq(world.climate.weather_seed, 4242, "tohum")
	check_eq(world.climate.season(), Climate.Season.AUTUMN, "mevsim")
	world.climate.hold(Climate.FREE)
	check_eq(world.climate.kind_in("forest", 1234), kind, "hava değişti")


func test_training_ground_has_no_weather() -> void:
	world.layout.biomes.clear()
	world.climate.hold(Sort.STORM)
	check_near(world.climate.sky_at(world.layout, WILD).rain, 0.0, "biyomsuz haritada yağmur")
