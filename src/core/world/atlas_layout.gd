class_name AtlasLayout
extends RefCounted
## Yaban atlasının bölgesi (docs/WORLD.md): zemin GroundGrid'den, yerler data/world/atlas.json'dan gelir. Koda yer
## yazılmaz; atlas yeniden kurulunca harita kendiliğinden değişir. Şimdilik yalnızca zemin, su, yol ağı, ağaç, kaya,
## ruh taşları ve yer adları vardır; yapı, yaratık ve iş yeri sonraki adımdadır.

const PATH := "res://data/world/atlas.json"
const LAST_STAGE := 3
## Yolun sınıfı: 1 taş, 2 toprak, 3 patika.
const TRAIL := 3
## Ruh taşı olan türler; ilk açılışın şehri başa gelir, yeni oyuncu orada uyanır.
const BINDING: Array[String] = ["city", "town", "village", "outpost", "hub", "stone"]
## Ağaç ve kayanın tür dairesinin tamamında bitmediği yerler; ötekilerin yalnızca ortası boştur.
const BARE: Array[String] = ["city", "town", "village", "outpost", "hub", "stone", "fort", "boss", "dungeon", "raid", "cave", "mine", "vault", "lake"]
const WILD_CLEAR := 8.0
## Ağaçlar kareye göre serpilir ki dünya büyüyünce eskilerin yeri değişmesin.
const PLOT := 64.0
const TRIES := 20
## Yolun kenarında ağaçsız kalan pay.
const VERGE := 1.5


## stage: dünyanın açıldığı büyüklük (1: 1,2 km, 2: 1,8 km, 3: 2,5 km). Zemin dosyası okunamazsa null.
static func build(stage: int = LAST_STAGE) -> RegionLayout:
	var ground := GroundGrid.shared()
	if ground == null:
		return null
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var layout := RegionLayout.new()
	layout.key = "atlas"
	layout.name = "Yaban"
	layout.ground = ground
	var arena := CombatArena.new()
	layout.arena = arena
	arena.half_extent = atlas.half[str(stage)]
	arena.terrain = Terrain.new()
	arena.terrain.grid = ground
	var clear := RegionLayouts.Clear.new()
	var sites: Array = atlas.sites.filter(func(site: Dictionary) -> bool: return int(site.stage) <= stage)
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kind == "city" and b.kind != "city")
	for site: Dictionary in sites:
		var at := Vector3(site.x, ground.height(site.x, site.z), site.z)
		var radius := float(site.r)
		clear.keep(at, radius if site.kind in BARE else minf(radius, WILD_CLEAR))
		layout.add_place(site.name, at, radius)
		layout.places[-1].is_lookout = site.kind == "lookout"
		if site.kind in BINDING:
			arena.add_on_ground(at.x, at.z, RegionLayouts.STONE_SIZE, 0.6, "bind")
			layout.add_bind_point(site.name, at, 6, 3.2)
		elif site.kind == "lake":
			var pond := RegionLayout.Pond.new()
			pond.radius = radius
			pond.level = ground.height(at.x + radius, at.z) - 0.3
			pond.position = Vector3(at.x, pond.level, at.z)
			layout.ponds.append(pond)
	for entry: Dictionary in atlas.streams:
		if entry.water:
			var stream := RegionLayout.Stream.new()
			stream.width = entry.width
			for point: Array in entry.points:
				stream.points.append(Vector3(point[0], point[2], point[1]))
			layout.streams.append(stream)
	layout.roads = RoadNet.new()
	for road: Dictionary in atlas.roads:
		if int(road.stage) <= stage:
			var line: PackedVector3Array = []
			for point: Array in road.points:
				line.append(Vector3(point[0], point[2], point[1]))
			layout.roads.add_road(line, int(road["class"]) < TRAIL)
	_scatter(layout, clear)
	RegionLayouts._dig_rooms(layout)
	return layout


## RegionLayouts._scatter'ın kareli hâli; sıklık ve ölçüler aynıdır.
static func _scatter(layout: RegionLayout, clear: RegionLayouts.Clear) -> void:
	var arena := layout.arena
	var inner := arena.half_extent - 4.0
	var last := ceili(arena.half_extent / PLOT)
	var random := RandomNumberGenerator.new()
	for z in range(-last, last):
		for x in range(-last, last):
			random.seed = (x + 512) * 1024 + z + 512
			for i in TRIES:
				var at := Vector3((x + random.randf()) * PLOT, 0, (z + random.randf()) * PLOT)
				var yaw := random.randf_range(0.0, PI)
				var size := random.randf()
				if maxf(absf(at.x), absf(at.z)) > inner or not clear.is_free(Vector2(at.x, at.z)) \
						or layout.ground.worn_at(at.x, at.z) > -VERGE:
					continue
				var biome := layout.ground.biome_at(at)
				if biome == "steppe" and i % 4 != 0 and i % 5 != 0:
					continue
				clear.keep(at, 3.2, false)
				if i % 4 == 0 or (i % 4 == 1 and (biome == "mountain" or biome == "volcanic")):
					arena.add_on_ground(at.x, at.z, Vector3(1.6 + size * 2.4, 1.6 + size * 2.0, 1.4 + size * 1.6), yaw, "rock")
				else:
					arena.add_on_ground(at.x, at.z, Vector3(0.5, 5.0 + size * 3.0, 0.5), yaw, "tree")
