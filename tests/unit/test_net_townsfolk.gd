extends NetCase
## Sakinle konuşma, olay panosu ve ortak yapı kötü hatta, panellerin kendi düğmeleriyle (B18).

const Op := GameWorld.Op


func _press(rows: Node, text: String) -> void:
	for button: Button in rows.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled:
			button.pressed.emit()
			rows.free()
			return
	check(false, "düğme yok: %s" % text)
	rows.free()


func test_talk_give_and_raise_over_a_bad_link() -> void:
	start_server("yellow", true, RegionLayouts.Map.WORLD)
	var one := add_client(100.0, 20.0, 2.0)
	run(60)
	var game := server.game
	game.climate.day = 0.5
	game.climate.hold(Climate.Kind.CLEAR)
	var town := "Akçapınar"
	var board := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "board" and s.town == town)
	real(one).position = game.layout.stations[board].position + game.layout.stations[board].facing * 1.2
	var healer: Townsfolk.Person = game.folk.all.filter(func(p: Townsfolk.Person) -> bool: return p.town == town and p.trade == "healer")[0]
	run(900)
	check(one.shown.has(healer.id), "sakin istemcide görünmüyor")
	check(game.combat.fighters.has(healer.id) and game.combat.fighters[healer.id].position.distance_to(healer.work) < 1.5, "işinin başına varamadı")
	real(one).position = game.combat.fighters[healer.id].position + Vector3(0, 0, 1.0)
	game.give(one.id, Item.create(ItemCatalog.shared(balance).by_key("hide"), 1.0, 5))
	run(30)
	one.request(Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + healer.id)
	run(30)
	check_eq(one.stall.kind, "person", "konuşma paneli gelmedi")
	healer.warm_at.clear()
	game.players[one.id].is_stall_changed = true
	run(30)
	var rows := FolkRows.new(one.stall.view, one.story, one.belongings.bag, one.request)
	_press(rows, "Ver")
	run(30)
	check(healer.bonds.values().any(func(bond: float) -> bool: return bond > 1.0), "hediye ulaşmadı")
	game.world_events.start(game, WorldEvents.Kind.TOWER, town)
	game.world_events.now.needed = 6
	game.give(one.id, Item.create(ItemCatalog.shared(balance).by_key("wood"), 1.0, 2))
	real(one).position = game.layout.stations[board].position + game.layout.stations[board].facing * 1.2
	run(30)
	one.request(Op.OPEN, -1, 0, board)
	run(30)
	check_eq(one.stall.kind, "board", "pano gelmedi")
	var before := one.layout.arena.boxes.size()
	_press(EventRows.new(one.stall.view.events, one.belongings.bag, one.request), "Hepsini ver")
	run(120)
	check(game.world_events.has_tower(town), "kule yükselmedi")
	check_eq(one.layout.arena.boxes.size(), before + 1, "istemci kuleyi dikmedi")
	check_eq(one.stall.view.events.history.size(), 1, "tarih panoda yok")
	var late := add_client(100.0, 20.0, 2.0)
	run(90)
	check(late.layout.works.any(func(work: RegionLayout.Work) -> bool: return work.is_raised), "sonradan gelen kuleyi görmüyor")
