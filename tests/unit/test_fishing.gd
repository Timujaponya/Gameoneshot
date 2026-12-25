extends WorldCase
## Balıkçılık ve göletler (B12 Toplama).

const POND := Vector3(0, 0, -20)
const Line := Fishing.Line


func furnish(layout: RegionLayout) -> void:
	for i in 8:
		layout.add_site("fish", POND.x + 3.0 * i, POND.z)


func _site() -> int:
	return world.nodes.active.keys()[0]


func _cast(with_rod: bool = true) -> int:
	var site := _site()
	place(A, world.layout.sites[site].position)
	place(B, Vector3(80, 0, 80))
	if with_rod:
		give(A, item("fishing_rod"))
	world.sync_gear(A)
	run(1, command(Press.INTERACT))
	run(1)
	return site


func _bite() -> void:
	for i in 3000:
		if a.line == Line.BITING:
			return
		run(1)


func test_needs_a_rod() -> void:
	_cast(false)
	check_eq(a.line, Line.IN, "oltasız atıldı")
	check(world.players[A].messages.any(func(m: WorldPlayer.Message) -> bool: return m.note == WorldPlayer.Note.NEEDS_ROD), "söylenmedi")


func test_pulling_in_time_catches() -> void:
	var site := _cast()
	check_eq(a.line, Line.WAITING, "olta suda değil")
	var left := world.nodes.active[site].left
	_bite()
	check_eq(a.line, Line.BITING, "balık vurmadı")
	run(1, command(Press.INTERACT))
	check_eq(a.line, Line.IN, "olta toplanmadı")
	check(bag(A).size() == 2, "balık yok")
	check(not world.nodes.active.has(site) or world.nodes.active[site].left == left - 1, "yer eksilmedi")
	check(world.players[A].growth.xp[world.experience.book.by_key("fishing").index] > 0.0, "beceri gelişmedi")


func test_early_or_late_pull_catches_nothing() -> void:
	_cast()
	run(20)
	run(1, command(Press.INTERACT))
	check_eq([a.line, bag(A).size()], [Line.IN, 1], "erken çekince")
	run(1)
	run(1, command(Press.INTERACT))
	run(1)
	_bite()
	run(roundi(balance.num("fishing.window_s") * 60.0) + 2)
	check_eq([a.line, bag(A).size()], [Line.IN, 1], "geç kalınca")


func test_walking_or_a_blow_ends_it() -> void:
	_cast()
	run(20, command(0, Vector2(0, 1)))
	check_eq(a.line, Line.IN, "yürürken sürdü")
	run(60)
	run(1, command(Press.INTERACT))
	check_eq(a.line, Line.WAITING, "yeniden atılmadı")
	var hit := CombatEvent.create(Type.HIT, B, a.position)
	hit.target = A
	world.announce(hit)
	run(1)
	check_eq(a.line, Line.IN, "darbeye rağmen sürdü")


func test_night_and_season_change_the_catch() -> void:
	for row: Array in balance.list("fishing.catches"):
		check(ItemCatalog.shared(balance).has_key(row[0]) and (row[3] == "" or Climate.SEASONS.has(row[3])), "satır: %s" % [row])
	world.climate.day = 0.5
	for i in 200:
		check(world.fishing._pick(world, A).def.key == "fish", "gündüz acemiye pul çıktı")
	world.climate.day = 0.0
	check(range(400).any(func(_i: int) -> bool: return world.fishing._pick(world, A).def.key == "moon_scale"), "gece pulu hiç çıkmadı")


func test_ponds_lie_in_open_reachable_ground() -> void:
	for map: RegionLayouts.Map in [RegionLayouts.Map.VALE, RegionLayouts.Map.WORLD]:
		var layout := RegionLayouts.build(map)
		check(not layout.ponds.is_empty(), "gölet yok")
		for pond in layout.ponds:
			var at := pond.position
			var terrain := layout.arena.terrain
			check(terrain.height(at.x, at.z) < pond.level - 0.8, "sığ: %s" % at)
			for i in 12:
				var rim := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * (pond.radius + 0.6)
				check(terrain.height(rim.x, rim.z) > pond.level, "su taşıyor: %s" % rim)
				check(layout.arena.push_out(rim, 0.4, 1.8).distance_to(rim) < 0.01, "kıyısı kapalı: %s" % rim)
			for point in layout.bind_points:
				check(point.position.distance_to(at) > pond.radius + 8.0, "yerleşimin içinde")


func test_the_float_lands_where_the_fish_are() -> void:
	# Kural sırtı dönük atmaya izin verir; görüntüde beden suya döner, şamandıra halkaya iner.
	var rules := CombatRules.load_from(balance)
	var def := FighterDef.load_from(balance, "player")
	var view := FighterView.for_kind(def.kind, Color.WHITE)
	tree.root.add_child(view)
	view.setup(def)
	var s := FighterState.new()
	s.line = Line.WAITING
	var spot := Vector3(2.4, -0.3, 0.5)
	view.water_at = spot
	for i in 90:
		view.show_state(s.to_array(), s, def, rules, 1.0, 1.0 / 60.0)
	check(view._float.global_position.distance_to(spot) < 0.1, "şamandıra %s" % view._float.global_position)
	check((-view.global_basis.z).dot(Vector3(spot.x, 0, spot.z).normalized()) > 0.99, "beden suya dönmedi")
	s.line = Line.IN
	view.show_state(s.to_array(), s, def, rules, 1.0, 1.0 / 60.0)
	check(view._rod == null and not view._line.visible, "olta elde kaldı")
	view.queue_free()
