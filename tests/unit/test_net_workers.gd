extends NetCase
## NPC işçi iki istemciyle, kötü hatta, ekranın kendi düğmeleriyle; işçi yerleri gerçek haritada (B12 NPC emeği).

const Op := GameWorld.Op
const Note := WorldPlayer.Note

var told: Dictionary[int, Array] = {}


func _put(client: MatchClient, at: Vector3) -> void:
	at.y = server.world.arena.ground_height(at + Vector3.UP * 2.0)
	real(client).position = at


## Kabın içindeki adı bu olan düğmeye basar ve yanıtı bekler.
func _press(rows: Control, text: String, nth: int = 0) -> void:
	tree.root.add_child(rows)
	var found := rows.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == text)
	check(found.size() > nth, "düğme yok: " + text)
	if found.size() > nth:
		found[nth].pressed.emit()
	rows.free()
	run(40)


func test_worker_from_hiring_to_the_finished_item() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	var ada := add_client(100.0, 20.0, 2.0)
	var bora := add_client(100.0, 20.0, 2.0)
	run(90)
	ada.told.connect(func(m: WorldPlayer.Message) -> void: told.get_or_add(ada.id, []).append(m.note))
	var game := server.game
	var player := game.players[ada.id]
	player.money = 500
	game.climate.day = 0.4
	var send := func(op: GameWorld.Op, amount: int, target: int, text: String) -> void: ada.request(op, -1, amount, target, text)
	var desk := game.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "registry")
	_put(ada, game.layout.stations[desk].position + game.layout.stations[desk].facing * 1.6)
	run(20)
	ada.request(Op.OPEN, -1, 0, desk)
	run(30)
	_press(GuildRows.new(ada.stall.view, {"page": 3}, send, 500), "Dericilik")
	check(told.get(ada.id, []).has(Note.WORKER_HIRED), "tutulamadı")
	var one: Workers.Worker = game.workers.all.values()[0]
	var at := server.world.fighters[one.id].position
	_put(ada, at + Vector3.FORWARD.rotated(Vector3.UP, one.yaw) * 1.0)
	_put(bora, at + Vector3.FORWARD.rotated(Vector3.UP, one.yaw) * 1.5)
	run(30)
	check_eq(Interaction.for_interact(ada.shown[ada.id], ada.scene(1.8)).target, one.id, "E tuşu işçiyi bulmuyor")
	check(Interaction.for_interact(bora.shown[bora.id], bora.scene(1.8)).kind != Interaction.Kind.WORKER, "başkasının işçisi")
	ada.request(Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + one.id)
	run(30)
	check_eq(ada.stall.kind, "worker", "panel açılmadı")
	player.inventory.bag.clear()
	player.inventory.take(Item.create(ItemCatalog.shared(balance).by_key("hide"), 1.0, 2), false)
	player.is_changed = true
	run(30)
	ada.request(Op.STORE, 0, 2)
	run(30)
	var rows := func() -> Control: return WorkerRows.working(ada.stall.view, ada.belongings, ada.stall.chest, send)
	_press(rows.call(), "+20")
	var before := one.recipe
	_press(rows.call(), "Bunu yap", RecipeBook.shared(balance).all.filter(func(r: RecipeBook.Recipe) -> bool:
		return Workers.can_make(Workers.TRADES.find("leatherwork"), r, balance)).find(RecipeBook.shared(balance).for_item("leather_hood")))
	check(before != one.recipe, "iş verilmedi")
	check_eq(int(ada.stall.view.state), Workers.State.WORKING, "ekranda çalışmıyor")
	one.done = CombatRules.to_ticks(Workers.seconds_for(RecipeBook.shared(balance).by_id(one.recipe), balance))
	run(120)
	check(ada.stall.chest.any(func(item: Item) -> bool: return item.def.key == "leather_hood"), "biten iş ekranda yok")
	check(told[ada.id].has(Note.WORKER_STOPPED), "malzeme bitti haberi gelmedi")


func test_every_town_has_room_for_its_workers() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	var game := server.game
	for desk: RegionLayout.Station in game.layout.stations.filter(func(one: RegionLayout.Station) -> bool: return one.kind == "registry"):
		for trade in Workers.TRADES.size():
			for i in int(balance.num("workers.per_place")):
				var one := Workers.Worker.new()
				one.account = "x"
				one.town = desk.town
				one.trade = trade
				one.spot = game.workers._free_spot(one)
				check_eq(one.spot, i, "yer")
				one.box = game.new_chest("workers.chest")
				game.workers._settle(game, one)
	var states := game.workers.states(game)
	for i in states.size():
		for k in range(i + 1, states.size()):
			check(states[i].position.distance_to(states[k].position) > 0.7, "iki işçi iç içe: %s" % states[i].position)
		var station := game.layout.station_near(states[i].position, 3.4, ["forge", "bench", "cauldron"])
		check(station >= 0, "işçi iş yerinden uzak")
		check(absf(states[i].position.y - game.layout.arena.base_height(states[i].position.x, states[i].position.z)) < 0.5, "işçi çatıda")
