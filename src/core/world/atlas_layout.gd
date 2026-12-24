class_name AtlasLayout
extends RefCounted
## Yaban atlasının bölgesi (docs/WORLD.md): zemin GroundGrid'den, yerler data/world/atlas.json'dan gelir. Koda yer
## yazılmaz; atlas yeniden kurulunca harita kendiliğinden değişir. Şimdilik zemin, su, yol ağı, ağaç, kaya, ruh taşları,
## yer adları ve TRIALS'taki girilebilen yapılar vardır; şehirler, yaratık ve iş yeri sonraki adımdadır.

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
## Planındaki girilebilen yapıları kurulan yerler (D.3): plan -> yeri olan site ve ondan kayması. ev_icleri plan kitabının
## örnek sokağıdır, şehirler kurulana dek (D.4) Akçapınar'da durur.
const TRIALS: Dictionary[String, Array] = {"dortyol": ["dortyol", Vector2.ZERO], "kacakci": ["kacakci", Vector2.ZERO], "ev_icleri": ["akcapinar", Vector2(0, -28)]}
const FURNITURE: Array[String] = ["counter", "hearth", "bed", "shed", "wall"]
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
	for id in TRIALS:
		var trial := TRIALS[id]
		var plan: Dictionary = atlas.plans.filter(func(one: Dictionary) -> bool: return one.id == id)[0]
		for site: Dictionary in sites:
			if site.id == trial[0]:
				build_shells(arena, plan, Vector2(site.x, site.z) + trial[1])
	for shell in arena.enclosures:
		if shell.is_cave():
			# Mağaranın yeri ağzıdır: ortası kaya olabilir, rehber kapıya götürür.
			layout.places[layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == shell.name)].position = shell.doors[0].position
		var middle := shell.bounds.get_center()
		clear.keep(Vector3(middle.x, 0, middle.y), shell.bounds.size.length() * 0.5 + 2.0)
	_scatter(layout, clear)
	RegionLayouts._dig_rooms(layout)
	return layout


## Planın girilebilen yerlerini at'e kurar.
static func build_shells(arena: CombatArena, plan: Dictionary, at: Vector2) -> void:
	if plan.has("cave"):
		_raise(arena, _shell_of(arena, at, Enclosure.CAVE, plan.title, plan.cave, plan.floor, plan.mouths), plan.boxes, at)
	for area: Dictionary in plan.areas:
		if area.has("shell"):
			var shell := _shell_of(arena, at, area.shell.kind, area.label, area.shell.h, [area.points], area.shell.doors)
			if area.shell.has("hearth"):
				shell.has_hearth = true
				shell.hearth = Vector3(area.shell.hearth[0] + at.x, shell.level, area.shell.hearth[1] + at.y)
			_raise(arena, shell, plan.boxes.filter(func(box: Dictionary) -> bool: return box.get("of", -1) == plan.areas.find(area)), at)
			for box: Dictionary in plan.boxes:
				var spot := Vector2(box.x, box.z) + at
				if not box.has("of") and box.kind in FURNITURE and shell.covers(spot):
					var size := Vector3(box.w, box.h, box.d)
					shell.furniture.append(arena.add_box(Vector3(spot.x, shell.level + size.y * 0.5, spot.y), size, deg_to_rad(box.rot),
							"wall" if box.kind == "wall" else String(box.kind)))


static func _shell_of(arena: CombatArena, at: Vector2, kind: String, name: String, height: float, rings: Array, doors: Array) -> Enclosure:
	var shell := Enclosure.new()
	shell.kind = kind
	shell.name = name
	shell.height = height
	for ring: Array in rings:
		var line: PackedVector2Array = []
		for point: Array in ring:
			line.append(Vector2(point[0], point[1]) + at)
		shell.rings.append(line)
	# Yapıların yeri düzlenmiştir; zemin kapıda ölçülür.
	var first := Vector2(doors[0].x, doors[0].z) + at
	shell.level = arena.base_height(first.x, first.y)
	for entry: Dictionary in doors:
		var door := Enclosure.Door.new()
		door.position = Vector3(entry.x + at.x, shell.level, entry.z + at.y)
		door.width = entry.w
		door.yaw = deg_to_rad(entry.rot)
		shell.doors.append(door)
	return shell


static func _raise(arena: CombatArena, shell: Enclosure, boxes: Array, at: Vector2) -> void:
	var walls: Array[Dictionary] = []
	for box: Dictionary in boxes:
		walls.append({"at": Vector2(box.x, box.z) + at, "size": Vector2(box.w, box.d), "yaw": deg_to_rad(box.rot)})
	shell.raise(arena, walls)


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
