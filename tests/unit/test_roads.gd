extends WorldCase
## Yol araması büyük haritada (10.16 rehberler, B17 arabalar; docs/WORLD.md D.2).

const HALF_WAGON := 1.9
const SQUARE_PROPS: Array[String] = ["monument", "core", "planter", "seat", "lamp", "flag", "trough", "cargo", "cart"]


func setup(_zone: String, _random_seed: int = 1) -> void:
	pass


func atlas(stage: int = AtlasLayout.OPEN_STAGE) -> void:
	world = GameWorld.new(balance, AtlasLayout.build(stage), "yellow", 1)


func wagon() -> Roads.Wish:
	var wish := Roads.Wish.new()
	wish.margin = HALF_WAGON
	wish.climb = 0.84
	return wish


func guide() -> Roads.Wish:
	var wish := Roads.Wish.new()
	wish.nest_gap = 24.0
	wish.zones = [1.0, 1.0, 1.0, 0.0]
	return wish


## Yolun kendisi: uçlara varıyor, kopmuyor, engelden geçmiyor.
func check_way(way: PackedVector2Array, from: Vector3, to: Vector3, wish: Roads.Wish, what: String) -> void:
	check(way.size() > 1, "%s: yol yok" % what)
	if way.size() < 2:
		return
	check(way[0].distance_to(Vector2(from.x, from.z)) < 18.0, "%s: başı uzakta" % what)
	check(way[-1].distance_to(Vector2(to.x, to.z)) < 18.0, "%s: sonu uzakta" % what)
	var gap := 0.0
	var blocked := 0
	for i in range(1, way.size()):
		gap = maxf(gap, way[i].distance_to(way[i - 1]))
		var ground := world.layout.arena.base_height(way[i].x, way[i].y)
		if world.layout.arena.is_taken(Vector3(way[i].x, ground + 1.4, way[i].y), Vector3(0.7, 2.0, 0.7), 0.0, wish.except):
			blocked += 1
	check(gap < 8.0, "%s: yol %.1f m kopuk" % [what, gap])
	check_eq(blocked, 0, "%s: engelin içindeki nokta" % what)


func test_every_settlement_is_on_the_net() -> void:
	atlas()
	var slowest := 0
	var towns := world.layout.bind_points
	for wish: Roads.Wish in [wagon(), Roads.Wish.new()]:
		for town in towns.slice(1):
			var began := Time.get_ticks_usec()
			var way := Roads.path(world, towns[0].position, town.position, wish)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			check_way(way, towns[0].position, town.position, wish, town.name)
	print("         en yavaş arama %.1f ms" % (slowest / 1000.0))
	check(slowest < 200000, "arama %d µs" % slowest)


## Yolun üstüne kurulan yapı dolanılır; yıkılınca yol eski yerinden geçer.
## Meydan süsü arabanın yolunu uzatmaz (B17, V-139): süsler kalkınca yol kısalmıyor.
func test_square_props_do_not_send_wagons_around() -> void:
	atlas()
	var towns := world.layout.bind_points
	var ways := func() -> Array:
		return towns.slice(1).map(func(town: Variant) -> float: return length(Roads.path(world, towns[0].position, town.position, wagon())))
	var with_props: Array = ways.call()
	var arena := world.layout.arena
	for box in arena.boxes.duplicate():
		if box.look in SQUARE_PROPS:
			arena.remove_box(box)
	var without: Array = ways.call()
	for i in without.size():
		check(with_props[i] < without[i] + 8.0, "%s: araba %.0f m yerine %.0f m gidiyor" % [towns[i + 1].name, without[i], with_props[i]])


func length(way: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, way.size()):
		sum += way[i].distance_to(way[i - 1])
	return sum


func test_a_building_on_the_road_is_walked_around() -> void:
	atlas()
	var wish := wagon()
	var from := world.layout.bind_points[0].position
	var to := world.layout.bind_points[3].position
	var before := Roads.path(world, from, to, wish)
	var at := before[before.size() / 2]
	var arena := world.layout.arena
	var wall := arena.add_box(Vector3(at.x, arena.base_height(at.x, at.y) + 2.0, at.y), Vector3(24, 5, 24))
	var after := Roads.path(world, from, to, wish)
	check_way(after, from, to, wish, "duvarlı yol")
	check(not Array(after).any(func(p: Vector2) -> bool: return p.distance_to(at) < 10.0), "duvarın içinden geçti")
	arena.remove_box(wall)
	check_eq(Roads.path(world, from, to, wish), before, "duvar kalkınca yol")


## Kasaba tümden kapansa bile arama sunucuyu bekletmez.
func test_a_walled_goal_ends_quickly_without_a_way() -> void:
	atlas()
	var goal := world.layout.bind_points[5].position
	for i in 4:
		var side := Vector3(30, 0, 0).rotated(Vector3.UP, i * PI / 2)
		world.layout.arena.add_box(goal + side, Vector3(1, 30, 62), i * PI / 2)
	var began := Time.get_ticks_usec()
	check(Roads.path(world, world.layout.bind_points[0].position, goal, wagon()).is_empty(), "duvardan geçti")
	var took := (Time.get_ticks_usec() - began) / 1000.0
	print("         yolsuz arama %.1f ms" % took)
	check(took < 400.0, "arama %.0f ms" % took)


## Rehber yasasız bölgeye girmez (10.16). Yolu yalnızca oradan geçen dört yere götürmez (V-122).
func test_guides_keep_out_of_closed_zones() -> void:
	atlas(AtlasLayout.LAST_STAGE)
	var wish := guide()
	var town := world.layout.bind_points[0].position
	var found := 0
	var slowest := 0
	for place in world.layout.places:
		var began := Time.get_ticks_usec()
		var way := Roads.path(world, town, place.position, wish)
		slowest = maxi(slowest, Time.get_ticks_usec() - began)
		if world.risk.at(place.position) == 3:
			continue
		found += int(way.size() > 1)
		check(not Array(way).any(func(p: Vector2) -> bool: return not wish.is_open(world.risk, p)), "%s: yasasız bölgeden geçti" % place.name)
	print("         rehberin bulduğu %d, en yavaş %.1f ms" % [found, slowest / 1000.0])
	check(found >= 75, "rehber yalnızca %d yere gidebiliyor" % found)


## Atlasın taş ve toprak yolu arabanın çıkacağı eğimdedir (B17). Üç toprak yolda birkaç nokta sınırı az aşar (docs/PROGRESS.md D.2).
func test_wagons_can_roll_along_their_way() -> void:
	atlas()
	var engine := SiegeEngine.new()
	engine.kind = SiegeEngine.Kind.WAGON
	var arena := world.layout.arena
	var steps := 0
	var stuck := 0
	for goal in world.layout.bind_points.slice(1, 8):
		var way := Roads.path(world, world.layout.bind_points[0].position, goal.position, wagon())
		for i in range(1, way.size()):
			var at := (way[i] + way[i - 1]) * 0.5
			var step := way[i] - way[i - 1]
			if step.length() > 0.1:
				steps += 1
				stuck += int(not world.engines._may_roll(world, engine, Vector3(at.x, arena.base_height(at.x, at.y), at.y), atan2(-step.x, -step.y)))
	check(steps > 1000, "yol kısa")
	check(stuck * 200 < steps, "%d adımın %d tanesinde takılıyor" % [steps, stuck])


## Yuvanın içinden geçen yol yerine biraz uzunu seçilir (10.16).
func test_the_way_keeps_off_nests() -> void:
	var layout := RegionLayout.new()
	layout.arena = CombatArena.new()
	layout.arena.half_extent = 400.0
	layout.add_bind_point("Köy", Vector3(-300, 0, 0), 1, 1.0)
	layout.roads = RoadNet.new()
	for bend: float in [0.0, 100.0]:
		var line: PackedVector3Array = []
		for i in 61:
			line.append(Vector3(-300 + i * 10, 0, bend * sin(PI * i / 60)))
		layout.roads.add_road(line, true)
	world = GameWorld.new(balance, layout, "yellow", 1)
	var from := Vector3(-300, 0, 5)
	var to := Vector3(300, 0, 5)
	check(Array(Roads.path(world, from, to, guide())).any(func(p: Vector2) -> bool: return p.length() < 5.0), "kısa yol seçilmedi")
	layout.add_camp("ghoul", Vector3.ZERO, 1, 1.0)
	layout.roads._graphs.clear()
	var way := Roads.path(world, from, to, guide())
	check(way.size() > 1 and not Array(way).any(func(p: Vector2) -> bool: return p.length() < 24.0), "yuvanın içinden geçti")


## Eski haritalarda yol ağı yoktur, bütün ızgara aranır.
func test_maps_without_a_net_search_the_grid() -> void:
	world = GameWorld.new(balance, RegionLayouts.vale(), "yellow", 1)
	var places := world.layout.places
	check_way(Roads.path(world, places[0].position, places[-1].position, Roads.Wish.new()), places[0].position, places[-1].position, Roads.Wish.new(), "vadi")
