extends NetCase
## Binek ve araba kötü hatta, ahır masasının kendi düğmeleriyle (B17).

const Op := GameWorld.Op


func _press(rows: Node, text: String) -> void:
	for button: Button in rows.find_children("*", "Button", true, false):
		if button.text.begins_with(text) and not button.disabled:
			button.pressed.emit()
			rows.free()
			return
	check(false, "düğme yok: %s" % text)
	rows.free()


func _rows(one: MatchClient) -> StableRows:
	return StableRows.new(one.stall.view, one.belongings, func(op: Op, amount: int, target: int, text: String) -> void:
		one.request(op, -1, amount, target, text))


func test_buy_ride_and_drive_over_a_bad_link() -> void:
	start_server("yellow", true, RegionLayouts.Map.WORLD)
	var one := add_client(100.0, 20.0, 2.0)
	var other := add_client(100.0, 20.0, 2.0)
	run(60)
	var game := server.game
	game.climate.hold(Climate.Kind.CLEAR)
	var desk := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "stable" and s.town == "Akçapınar")
	var station := game.layout.stations[desk]
	real(one).position = station.position + station.facing * 1.8
	real(other).position = station.position + station.facing * 6.0
	game.players[one.id].money = 1000
	game.players[one.id].is_changed = true
	run(30)
	one.request(Op.OPEN, -1, 0, desk)
	run(30)
	check_eq(one.stall.kind, "stable", "ahır açılmadı")
	_press(_rows(one), "Al: %d" % int(balance.num("mounts.kinds.horse.price")))
	run(30)
	_press(_rows(one), "Çıkar")
	run(30)
	var beast: Mounts.Beast = game.mounts.all.values()[0]
	check(other.shown.has(beast.body), "ötekinde at görünmüyor")
	check_eq(one.shown[beast.body].master, one.id, "sahibi belli değil")
	one.request(Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + beast.body)
	run(30)
	check_eq(one.stall.kind, "bags", "heybe açılmadı")
	one.request(Op.CLOSE)
	one.request(Op.RIDE)
	run(40)
	check_eq([one.shown[one.id].mount, other.shown[one.id].mount], [1, 1], "binici görünmüyor")
	check(not one.shown.has(beast.body), "binilen at yerde de çiziliyor")
	game.players[one.id].inventory.bag.clear()
	game.give(one.id, Item.create(ItemCatalog.shared(balance).by_key("wagon_kit")))
	one.request(Op.RIDE)
	run(20)
	check_eq(one.shown[one.id].mount, 0, "inmedi")
	var clearing := game.engines
	var found := false
	for i in 24:
		var at := station.position + Vector3(cos(i * 0.26), 0, sin(i * 0.26)) * 11.0
		at.y = game.layout.arena.base_height(at.x, at.z)
		if clearing.has_room(at, real(one).yaw, SiegeEngine.Kind.WAGON):
			real(one).position = at - real(one).forward() * 3.1
			found = true
			break
	check(found, "boş yer yok")
	run(10)
	one.request(Op.USE, 0)
	run(30)
	check_eq(one.engines.all.size(), 1, "araba istemcide yok")
	var wagon: SiegeEngine = one.engines.all.values()[0]
	check(wagon.is_mine and other.engines.all.has(wagon.id), "araba ötekinde yok")
	one.request(Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + Wagons.BED_PLACE + wagon.id)
	run(30)
	check_eq(one.stall.kind, "wagon", "kasa açılmadı")
	check(one.stall.view.places.size() >= 2, "gidilecek yer yok")
	one.request(Op.SEND_WAGON, -1, 0, int(one.stall.view.places[0]))
	run(300)
	check_eq(one.shown[one.id].crew, wagon.id, "sürücü değil")
	check(one.engines.all[wagon.id].position.distance_to(wagon.position) > 3.0, "araba istemcide yürümedi")
