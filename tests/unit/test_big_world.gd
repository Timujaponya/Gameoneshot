extends WorldCase
## Büyük haritanın yükü (docs/WORLD.md D.2): 2,5 km'lik zeminin son hâline benzer yoğunluk. Yuvalar, muhafızlar ve
## sakinler burada uydurulur.

const NESTS := 93
const PLAYERS := 8
const TOWNS: Array[String] = ["city", "town", "village", "outpost", "hub"]


func setup(_zone: String, _random_seed: int = 1) -> void:
	pass


## Atlasın 105 yerinden kurulan kalabalık dünya.
func crowded() -> RegionLayout:
	var layout := AtlasLayout.build(AtlasLayout.LAST_STAGE)
	layout.camps.clear()
	layout.residents.clear()
	layout.posts.clear()
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AtlasLayout.PATH))
	var wilds: Array[Vector3] = []
	for site: Dictionary in atlas.sites:
		var at := Vector3(site.x, 0, site.z)
		if site.kind in TOWNS:
			layout.add_station("terminal", site.name, at + Vector3(6, 0, 0), site.name)
			layout.stations[-1].facing = Vector3.LEFT
			layout.add_station("stable", site.name, at + Vector3(-9, 0, 0), site.name)
			layout.stations[-1].facing = Vector3.RIGHT
			for i in 4:
				var one := RegionLayout.Resident.new()
				one.town = site.name
				one.trade = Townsfolk.TRADES[i]
				one.home = at + Vector3(16, 0, 8).rotated(Vector3.UP, TAU * i / 4)
				one.work = at + Vector3(9, 0, 6).rotated(Vector3.UP, TAU * i / 4)
				one.square = at + Vector3(4, 0, 4).rotated(Vector3.UP, TAU * i / 4)
				for place: StringName in [&"home", &"work", &"square"]:
					one.set(place, one.get(place) + Vector3.UP * layout.arena.base_height(one.get(place).x, one.get(place).z))
				layout.residents.append(one)
				layout.add_post(site.name, at + Vector3(12, 0, 0).rotated(Vector3.UP, TAU * i / 4))
		else:
			wilds.append(at)
	while wilds.size() < NESTS:
		var at := Vector3(random.randf_range(-1200, 1200), 0, random.randf_range(-1200, 1200))
		if wilds.all(func(other: Vector3) -> bool: return other.distance_to(at) > 60.0):
			wilds.append(at)
	for at in wilds.slice(0, NESTS):
		layout.add_camp("ghoul", at, 4, 4.0)
	return layout


func test_a_step_of_the_big_world_fits_its_budget() -> void:
	var began := Time.get_ticks_msec()
	world = GameWorld.new(balance, crowded(), "yellow", 1)
	var built := Time.get_ticks_msec() - began
	world.combat.history = CombatHistory.new(16)
	for id in range(1, PLAYERS + 1):
		world.add_player(id, "oyuncu%d" % id)
		# Yarısı yuva kenarında, yarısı yerleşimde.
		var spot := world.layout.camps[id * 11].spots[0] + Vector3(25, 0, 0) if id % 2 else world.layout.bind_points[id].spawns[0].origin
		spot.y = world.layout.arena.ground_height(Vector3(spot.x, 100, spot.z))
		world.combat.reset_fighter(id, spot, 0.0)
	var took: PackedFloat32Array = []
	for i in 600:
		var from := Time.get_ticks_usec()
		world.step({})
		took.append((Time.get_ticks_usec() - from) / 1000.0)
	took.sort()
	print("         kurulum %d ms, adım ortanca %.2f ms, %%99 %.2f ms, savaşçı %d" % [built, took[300], took[594], world.combat.fighters.size()])
	check(world.combat.fighters.size() < 80, "%d savaşçı ayakta" % world.combat.fighters.size())
	# Ölçüt tek başına koşarken 8 ms'dir (docs/PROGRESS.md D.2); süit paralel koştuğu için burada adım bütçesine bakılır.
	check(took[300] < 1000.0 / 60.0, "adım %.1f ms" % took[300])
