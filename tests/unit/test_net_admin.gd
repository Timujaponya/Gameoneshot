extends NetCase
## Test dünyasının paneli ağ üzerinden (V-106): yetki yalnızca sunucudadır, sıradan dünyada panel yoktur.

const Order := Admin.Order
const Answer := Admin.Answer
const KEY := "anahtar"

var views: Array[Dictionary] = []


func open_world(with_admin: bool, people: int = 1) -> void:
	start_server("red", false, RegionLayouts.Map.WORLD)
	views.clear()
	if with_admin:
		server.game.admin = Admin.new(balance, KEY)
	for i in people:
		add_client()
		views.append({})
		clients[i].admin_changed.connect(func(view: Dictionary) -> void:
			# Saniyelik haberin yanıtı yoktur; sonuncu yanıt durur.
			views[i] = view.merged({"answer": views[i].get("answer", 0)}, true) if view.answer == 0 else view)
	run(30)


func test_ordinary_world_ignores_the_panel() -> void:
	open_world(false)
	clients[0].command(Order.UNLOCK, 0, 0, KEY)
	clients[0].command(Order.MONEY, 1000)
	run(90)
	check(views[0].is_empty(), "sıradan dünya panele yanıt verdi")
	check_eq(server.game.players[clients[0].id].money, 0, "para")


func test_only_the_key_holder_commands() -> void:
	open_world(true, 2)
	clients[1].command(Order.MONEY, 1000)
	clients[1].command(Order.UNLOCK, 0, 0, "tahmin")
	run(90)
	check_eq(int(views[1].answer), Answer.WRONG_KEY, "yanıt")
	check(not views[1].trusted and not views[1].has("players"), "yetkisize durum gitti")
	check_eq(server.game.players[clients[1].id].money, 0, "para")
	clients[0].command(Order.UNLOCK, 0, 0, KEY)
	run(10)
	check(views[0].trusted, "anahtar geçmedi")
	check_eq(clients[0].belongings.money, int(balance.num("admin.money")), "hazır hesap")
	check_eq(clients[0].steps, FirstSteps.ALL, "hazır hesap ilk adımlarda")
	clients[0].command(Order.MONEY, -Admin.MAX_MONEY)
	clients[0].command(Order.FIRST_STEPS)
	run(10)
	check_eq([clients[0].belongings.money, clients[0].steps & 1 << FirstSteps.Step.BOARD], [0, 0], "sıfırlama")
	clients[0].command(Order.TRUST, 0, clients[1].id)
	run(5)
	clients[1].command(Order.MONEY, 1000)
	run(10)
	check_eq(clients[1].belongings.money, 1000, "paylaşılan yetki")


func test_everyone_sees_the_new_sky_and_place() -> void:
	open_world(true, 2)
	clients[0].command(Order.UNLOCK, 0, 0, KEY)
	run(5)
	clients[0].command(Order.TIME, 23 * 60)
	clients[0].command(Order.SEASON, 0, Climate.Season.WINTER)
	clients[0].command(Order.WEATHER, 0, Climate.Kind.STORM + 1)
	clients[0].command(Order.CHART)
	clients[0].command(Order.GO, 3, Admin.Spot.PLACE)
	run(60)
	for client in clients:
		check_eq(client.climate.season(), Climate.Season.WINTER, "mevsim")
		check_eq(client.climate.held, Climate.Kind.STORM, "hava")
		check_near(client.climate.day, server.game.climate.day, "saat", 0.001)
	check(not clients[0].chart.cells.has(Chart.Cell.UNKNOWN), "harita gelmedi")
	check(clients[1].chart.cells.has(Chart.Cell.UNKNOWN), "başkasının haritası açıldı")
	check_near(clients[0].shown[clients[0].id].position.distance_to(server.world.fighters[clients[0].id].position), 0.0, "yer", 0.1)


func test_bad_packets_are_refused() -> void:
	var good := NetCodec.admin(Order.KIT, 3, 7, "siege")
	check_eq(NetCodec.read_admin(good), [Order.KIT, 3, 7, "siege"], "emir")
	check(NetCodec.read_admin(good.slice(0, 6)).is_empty(), "kesik emir")
	good[1] = 250
	check(NetCodec.read_admin(good).is_empty(), "bilinmeyen emir")
	var dice := RandomNumberGenerator.new()
	for i in 300:
		var junk: PackedByteArray = [NetCodec.Kind.ADMIN]
		for k in dice.randi_range(0, 40):
			junk.append(dice.randi_range(0, 255))
		NetCodec.read_admin(junk)
		NetCodec.read_admin_view(junk)
		NetCodec.read_sky(junk)


func test_test_world_is_kept_apart() -> void:
	var options := LaunchOptions.parse(["--test", "--world=kul-vadisi", "--server", "--map=training"], 24555)
	check_eq([options.world, options.is_host, options.is_server, options.map], [LaunchOptions.TEST_WORLD, true, false, RegionLayouts.Map.WORLD], "test dünyası")
	check(LaunchOptions.parse(["--test", "--world="], 24555).save_path().is_empty(), "boş ad kaydedildi")
	var ordinary := LaunchOptions.parse(["--host"], 24555)
	check(not ordinary.is_test, "sıradan dünya test sayıldı")
	check(Identity.key_for(options) != Identity.key_for(ordinary), "hesap ortak")
