extends WorldCase
## Girilebilen yapılar (docs/WORLD.md D.3, V-123): eğri duvar ve dam, kapı, tavan, barınma, içeriyi saklayan bakış, mağara.

## Duvarı kesilmeden denenen yürüyüş süresi, adım.
const WALK := 240

static var _layout: RegionLayout


func setup(_zone: String, _random_seed: int = 1) -> void:
	if _layout == null:
		_layout = AtlasLayout.build()
	world = GameWorld.new(balance, _layout, "yellow", 1)
	world.climate.hold(Climate.Kind.CLEAR)
	a = world.add_player(A, "ada")
	b = world.add_player(B, "bora")
	log.clear()


func shells() -> Array[Enclosure]:
	return _layout.arena.enclosures


func named(kind: String) -> Enclosure:
	return shells().filter(func(one: Enclosure) -> bool: return one.kind == kind)[0]


## Kapının içeri bakan yönü.
func inward(shell: Enclosure, door: Enclosure.Door) -> Vector3:
	var way := door.side().cross(Vector3.UP)
	var at := door.position + way * 1.5
	return way if shell.covers(Vector2(at.x, at.z)) else -way


## Yapının içinde, duvar ve eşyadan uzak noktalar.
func inner_points(shell: Enclosure) -> Array[Vector3]:
	var made: Array[Vector3] = []
	var step := 3.0 if shell.is_cave() else 1.5
	for i in ceili(shell.bounds.size.x / step):
		for j in ceili(shell.bounds.size.y / step):
			var at := shell.bounds.position + Vector2(i + 0.5, j + 0.5) * step
			var point := Vector3(at.x, shell.level, at.y)
			if shell.covers(at) and _layout.arena.push_out(point, 0.6, 1.8).distance_to(point) < 0.01:
				made.append(point)
	return made


func test_the_atlas_has_houses_an_inn_and_a_cave() -> void:
	var kinds: Array[String] = []
	for shell in shells():
		kinds.append(shell.kind)
		check(shell.doors.size() > 0, "%s kapısız" % shell.name)
		check(shell.rings[0].size() > 6, "%s dümdüz dikdörtgen" % shell.name)
		var turns: Dictionary[int, bool] = {}
		for box in shell.boxes:
			if not box.is_overhead:
				turns[roundi(rad_to_deg(box.yaw)) % 90] = true
		check(turns.size() > 4, "%s: duvarları %d yöne bakıyor" % [shell.name, turns.size()])
	for kind: String in ["house", "shop", "inn", "hall", "cave"]:
		check(kind in kinds, "%s yok" % kind)
	check_eq(named("cave").doors.size(), 2, "mağara ağzı")


func test_walls_and_roof_leave_no_gap() -> void:
	for shell in shells():
		var points := inner_points(shell)
		check(points.size() > 5, "%s: içeride yer yok" % shell.name)
		var leaks := 0
		var open := 0
		for point in points:
			open += int(_layout.arena.ceiling(point) > shell.ceiling() + 0.01)
			var eye := point + Vector3.UP * 1.4
			for i in 24:
				var out := eye + Vector3(cos(i * TAU / 24), 0, sin(i * TAU / 24)) * 80.0
				leaks += int(not shell.is_through_door(eye, out) and not shell.is_blocked(eye, out))
		check_eq(open, 0, "%s: damı açık yer" % shell.name)
		check_eq(leaks, 0, "%s: duvarında delik" % shell.name)


func test_doors_let_people_through_and_walls_do_not() -> void:
	for shell in shells():
		for door in shell.doors:
			var way := inward(shell, door)
			var start := door.position - way * 3.0
			start.y = _layout.arena.base_height(start.x, start.z)
			place(A, start)
			place(B, Vector3(0, 0, 500))
			check(_layout.arena.enclosure_at(a.position) == null, "%s: kapının önü içeride sayılıyor" % shell.name)
			var yaw := atan2(-way.x, -way.z)
			for i in WALK:
				if _layout.arena.enclosure_at(a.position) != shell or (a.position - door.position).dot(way) < 1.0:
					run(1, command(0, Vector2(way.x, way.z), yaw))
			check(_layout.arena.enclosure_at(a.position) == shell, "%s: kapısından girilmedi" % shell.name)
			check_near(a.position.y, shell.level, "%s: zemini" % shell.name, 0.35)
	var house := named("house")
	for box in house.boxes:
		if box.is_overhead or box.size.x < 2.0:
			continue
		var across := Vector3.BACK.rotated(Vector3.UP, box.yaw)
		var from := Vector3(box.center.x, house.level, box.center.z)
		if house.covers(Vector2(from.x + across.x * 1.5, from.z + across.z * 1.5)):
			across = -across
		place(A, from + across * 1.5)
		for i in 90:
			run(1, command(Press.SPRINT, Vector2(-across.x, -across.z)))
		check((a.position - from).dot(across) > 0.0, "duvardan geçti: %s" % box.center)


func test_the_ceiling_stops_a_leap() -> void:
	var shell := named("house")
	place(A, inner_points(shell)[0])
	a.velocity.y = 20.0
	a.grounded = false
	var top := 0.0
	for i in 60:
		run(1)
		top = maxf(top, a.position.y)
	check(top + 1.8 <= shell.ceiling() + 0.01, "tavandan geçti: %.2f" % top)
	check_near(a.position.y, shell.level, "yere indi", 0.05)


func test_a_cave_can_be_walked_over() -> void:
	var cave := named("cave")
	var inside := inner_points(cave)[0]
	var over := Vector3(inside.x, cave.ceiling() + Enclosure.ROOF, inside.z)
	check(_layout.arena.enclosure_at(inside) == cave and _layout.arena.enclosure_at(over) == null, "üstü de içeri sayıldı")
	place(A, over)
	place(B, inside)
	run(30)
	check_near(a.position.y, over.y, "mağaranın üstünde duruyor", 0.3)
	check_near(b.position.y, cave.level, "mağaranın içinde duruyor", 0.3)
	check(not Sightlines.new(_layout.arena, 0).is_open(a.position, b.position), "tavandan görünüyor")
	# Mağaranın çevresinde, tümsekle dam arasında düşülecek çukur kalmaz.
	var roof := cave.roofed()
	var pits := 0
	for i in 60:
		for j in 60:
			var at := cave.bounds.position + cave.bounds.size * Vector2(i, j) / 59.0
			if not Geometry2D.is_point_in_polygon(at, roof[0]):
				continue
			var near_mouth := cave.doors.any(func(door: Enclosure.Door) -> bool: return Vector2(door.position.x, door.position.z).distance_to(at) < 12.0)
			var top := _layout.arena.ground_height(Vector3(at.x, 100.0, at.y))
			pits += int(not near_mouth and top < cave.ceiling() - 0.5)
	check_eq(pits, 0, "damda çukur")


func test_indoors_is_dry_and_warmer() -> void:
	world.climate.hold(Climate.Kind.STORM)
	world.climate.set_season(Climate.Season.WINTER)
	world.climate.day = 0.0
	var house := shells().filter(func(one: Enclosure) -> bool: return one.kind == "house" and one.has_hearth)[0] as Enclosure
	var shop := shells().filter(func(one: Enclosure) -> bool: return one.kind == "shop" and not one.has_hearth)[0] as Enclosure
	var cave := named("cave")
	# Yerleşimin ocakları karışmasın: yalnızca yapının kendisi ölçülür.
	for station in _layout.stations:
		station.position.y += 1000.0
	var outside := house.doors[0].position - inward(house, house.doors[0]) * 4.0
	place(B, outside)
	check(world.climate.sky_at(_layout, outside).rain > 0.9, "atlasta hava yok")
	check(world.weathering.is_exposed(world, b), "dışarısı kapalı sayıldı")
	for shell: Enclosure in [house, shop, cave]:
		place(A, inner_points(shell)[0])
		check(not world.weathering.is_exposed(world, a), "%s: yağmur giriyor" % shell.name)
		check_eq(world.climate.sky_at(_layout, a.position).rain, 0.0, "%s: içeride yağmur" % shell.name)
		check(not world.tracks.is_soft(world, a), "%s: döşemede iz" % shell.name)
		check_eq(world.camps.refusal_at(a.position, _layout, world.risk), Campsites.Refusal.BAD_GROUND, "%s: içeride kamp" % shell.name)
	# Çıplak ve ıslak gelen: ocak başında hiç üşümez, ocaksız damın altında dışarıdakinden az üşür.
	var chills: Array[float] = []
	for id: int in [A, B]:
		world.players[id].inventory.worn.fill(null)
	for shell: Enclosure in [house, shop]:
		place(A, inner_points(shell)[0])
		place(B, outside)
		for one: FighterState in [a, b]:
			one.chill = 0.0
			one.effects[Effects.Status.WET] = 60000
		run(CombatRules.to_ticks(balance.num("climate.cool_s")) + 10)
		chills.append(a.chill)
	check_eq(chills[0], 0.0, "ocak başında üşüdü")
	check(chills[1] > 0.0 and chills[1] < b.chill, "dam soğuğu kırmadı: %.3f, dışarıda %.3f" % [chills[1], b.chill])
	for station in _layout.stations:
		station.position.y -= 1000.0


func test_a_cave_is_dark_at_noon_and_a_hearth_lights_the_night() -> void:
	world.climate.day = 0.5
	var cave := inner_points(named("cave"))[0]
	check(world.senses.gloom(_layout, world.climate, cave) > 0.5, "mağara gündüz aydınlık")
	world.climate.day = 0.0
	check_eq(world.senses.gloom(_layout, world.climate, inner_points(shells().filter(func(one: Enclosure) -> bool: return one.has_hearth)[0])[0]), 0.0, "ocaklı ev karanlık")


func test_sight_passes_only_through_the_door_and_is_mutual() -> void:
	var sight := Sightlines.new(_layout.arena, 0)
	for shell in shells():
		var door := shell.doors[0]
		var way := inward(shell, door)
		check(sight.is_open(door.position - way * 4.0, door.position + way * 1.5), "%s: açık kapıdan görünmüyor" % shell.name)
		var points := inner_points(shell)
		var seen := 0
		var tried := 0
		for i in 32:
			var out := shell.bounds.get_center() + Vector2.from_angle(i * TAU / 32) * (shell.bounds.size.length() * 0.5 + 5.0)
			var there := Vector3(out.x, shell.level, out.y)
			if _layout.arena.enclosure_at(there):
				continue
			for k in range(0, points.size(), maxi(1, points.size() / 8)):
				tried += 1
				var is_seen := sight.is_open(there, points[k])
				seen += int(is_seen)
				check(is_seen == sight.is_open(points[k], there), "%s: bakış tek yönlü" % shell.name)
		check(seen < tried * 0.4, "%s: dışarıdan %d/%d görünüyor" % [shell.name, seen, tried])
	check(sight.is_open(Vector3(0, 0, 0), Vector3(20, 5, 0)), "dışarıda bakış kısıtlandı")


func test_the_guide_finds_the_door() -> void:
	var inn := _layout.arena.enclosures.filter(func(one: Enclosure) -> bool: return one.kind == "inn")[0] as Enclosure
	var door := inn.doors[0]
	var way := inward(inn, door)
	var goal := door.position + way * 3.0
	var behind := inn.bounds.get_center() + Vector2(way.x, way.z) * (inn.bounds.size.length() * 0.5 + 4.0)
	var wish := Roads.Wish.new()
	var path := Roads.path(world, Vector3(behind.x, 0, behind.y), goal, wish)
	check(path.size() > 2, "içeri yol yok")
	if path.size() > 2:
		var last := path[-1]
		check(last.distance_to(Vector2(goal.x, goal.z)) < 3.0, "yol içeride bitmedi: %s" % last)
		var crossed := false
		for i in range(1, path.size()):
			crossed = crossed or inn.doors.any(func(one: Enclosure.Door) -> bool:
				return Vector2(one.position.x, one.position.z).distance_to(path[i]) < 2.6)
		check(crossed, "yol kapıdan geçmedi")


func test_strips_cover_every_shape() -> void:
	# Hilal ve delikli bir şekil: dam dikdörtgen varsaymaz.
	var moon: PackedVector2Array = []
	for i in 13:
		moon.append(Vector2.from_angle(PI * i / 12.0) * 10.0)
	for i in 13:
		moon.append(Vector2.from_angle(PI * (12 - i) / 12.0) * 6.0)
	var hole: PackedVector2Array = [Vector2(-1, 7.5), Vector2(1, 7.5), Vector2(1, 8.5), Vector2(-1, 8.5)]
	var lines: Array[PackedVector2Array] = [moon, hole]
	var made := Enclosure.strips(lines, 0.4, 1.0)
	var bare := 0
	var spill := 0
	for i in 60:
		for j in 40:
			var at := Vector2(-11 + i * 22 / 59.0, -1 + j * 12 / 39.0)
			var is_in := Geometry2D.is_point_in_polygon(at, moon)
			var is_covered := made.any(func(strip: Rect2) -> bool: return strip.grow(0.002).has_point(at.rotated(-0.4)))
			bare += int(is_in and not Geometry2D.is_point_in_polygon(at, hole) and not is_covered)
			spill += int(is_covered and not is_in and Vector2(at).length() < 3.0)
	check_eq(bare, 0, "açık kalan yer")
	check_eq(spill, 0, "hilalin ortası da örtüldü")
