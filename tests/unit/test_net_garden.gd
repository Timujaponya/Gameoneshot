extends NetCase
## Ekim yatağı kötü hatta, ekranın kendi düğmeleriyle (B7).

const Op := GameWorld.Op


func _press(ada: MatchClient, text: String) -> void:
	var rows := GardenRows.new(ada.stall.view, ada.belongings, func(op: GameWorld.Op, amount: int, target: int, words: String) -> void:
		ada.request(op, -1, amount, target, words))
	tree.root.add_child(rows)
	var found := rows.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == text and not one.disabled)
	check(not found.is_empty(), "düğme yok: " + text)
	if not found.is_empty():
		found[0].pressed.emit()
	rows.free()
	run(40)


func test_sowing_and_reaping_on_screen() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	check(server.game.layout.stations.size() < NetMessages.Stall.WORKER, "iş yeri numarası pakete sığmıyor")
	var ada := add_client(100.0, 20.0, 2.0)
	run(90)
	var game := server.game
	var player := game.players[ada.id]
	player.inventory.bag.clear()
	player.inventory.take(Item.create(ItemCatalog.shared(balance).by_key("herb"), 1.0, 5), false)
	player.is_changed = true
	check(game._enter_domain(ada.id, ada.id), "girilemedi")
	var bed := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "garden" and s.room == player.room)
	real(ada).position = game.layout.stations[bed].position + game.layout.stations[bed].facing * 1.5
	run(40)
	var job := Interaction.for_interact(ada.shown[ada.id], ada.scene(1.8))
	check_eq([job.kind, job.target], [Interaction.Kind.STATION, bed], "E tuşu yatağı bulmuyor")
	ada.request(Op.OPEN, -1, 0, bed)
	run(30)
	_press(ada, "5 yatağa ek")
	check_eq([ada.belongings.bag.size(), ada.stall.view.plots.filter(func(p: Array) -> bool: return int(p[1]) > 0).size()], [0, 5], "ekilen ekranda yok")
	for plot in player.plots:
		plot.ready_tick = server.world.tick
	run(301)
	_press(ada, "Olgunları topla")
	check_eq(ada.belongings.bag[0].count, 5 * int(balance.num("garden.crops.herb.yield")), "hasat")
