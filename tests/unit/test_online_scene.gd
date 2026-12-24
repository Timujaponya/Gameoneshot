extends TestCase
## Bağlantı ekranı ve çevrimiçi sahne: kurma, katılma, kopma, menüye dönüş. Gerçek UDP kullanır.

const PORT := 24998

var games: Array[OnlineGame] = []


func _open(connect_to: String, map: RegionLayouts.Map = RegionLayouts.Map.TRAINING, is_bot: bool = true) -> OnlineGame:
	var options := LaunchOptions.new()
	options.port = PORT
	options.is_host = connect_to.is_empty()
	options.address = connect_to
	options.is_bot = is_bot
	options.map = map
	LaunchOptions.current = options
	var game: OnlineGame = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	games.append(game)
	return game


func _wait(condition: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()


func _close() -> void:
	for game in games:
		if is_instance_valid(game):
			game.queue_free()
	await tree.process_frame
	LaunchOptions.current = LaunchOptions.new()


func test_options_are_parsed() -> void:
	var options := LaunchOptions.parse(["--connect=10.0.0.5:3000", "--lag=100", "--loss=2.5", "--zone=yellow", "--party"], 24555)
	check_eq([options.address, options.port, options.zone, options.same_party], ["10.0.0.5", 3000, "yellow", true], "adres")
	check_eq([options.lag_ms, options.loss_percent, options.is_server], [100.0, 2.5, false], "hat")
	check_eq(LaunchOptions.parse([], 24555).port, 24555, "varsayılan kapı")


func test_menu_opens_and_asks_for_address() -> void:
	check_eq(ProjectSettings.get_setting("application/run/main_scene"), LaunchOptions.MENU_SCENE, "ilk sahne")
	var menu: Menu = (load(LaunchOptions.MENU_SCENE) as PackedScene).instantiate()
	Menu._started = true
	tree.root.add_child(menu)
	menu.join()
	check(menu._notice.text.contains("adres"), "boş adres uyarısı yok")
	menu.queue_free()
	await tree.process_frame


func test_host_and_guest_fight_and_guest_can_return() -> void:
	var host := _open("")
	var guest := _open("127.0.0.1")
	var both := func() -> bool: return host._views.size() == 2 and guest._views.size() == 2
	check(await _wait(both, 5.0), "iki taraf birbirini görmedi")
	var server: MatchServer = host.find_children("*", "ServerHost", true, false)[0].server
	var hurt := func() -> bool:
		return server.world.fighters.values().any(func(s: FighterState) -> bool: return s.health < 100.0)
	check(await _wait(hurt, 20.0), "botlar dövüşmedi")

	# Sunucu bağlantıyı keser: oyuncu kendiliğinden aynı karaktere döner (B9).
	var id := guest.player_id
	server._transport.drop(server._sessions[1].peer)
	check(await _wait(func() -> bool: return guest.client == null, 3.0), "kopma fark edilmedi")
	check(await _wait(func() -> bool: return guest.client != null and guest.client.shown.has(id), 8.0), "geri bağlanmadı")
	check_eq(guest.player_id, id, "karakter")
	check_eq(server.world.fighters.size(), 2, "savaşçı")
	await _close()


func test_player_creates_a_character_and_returns_with_the_code() -> void:
	# B8 Karakter yaratımı ve V-41: ekrandaki adımların kendisi.
	var game := _open("", RegionLayouts.Map.TRAINING, false)
	check(await _wait(func() -> bool: return game._creator != null, 5.0), "yaratım ekranı açılmadı")
	var panel := game._creator
	var server: MatchServer = game.find_children("*", "ServerHost", true, false)[0].server
	panel._name.text = "x1"
	panel._confirm()
	check(panel._problem.text.contains("harf"), "ad kuralı söylenmedi")
	panel._name.text = "sistem"
	panel._confirm()
	check(panel._problem.text.contains("alınmış"), "ayrılmış ad")
	for which in CharacterPanel.ORDER:
		for i in 9:
			panel._step(which, 1)
	panel._name.text = "ılgın"
	panel._confirm()
	await _wait(func() -> bool: return false, 0.2)
	check_eq(server.player_count(), 0, "ilk basışta girdi")
	panel._confirm()
	check(await _wait(func() -> bool: return game._views.has(game.player_id), 5.0), "giremedi")
	check_eq([game._creator, People.name_of(game.player_id), game._views[game.player_id].look], [null, "Ilgın", panel.sheet.look if is_instance_valid(panel) else game.client.people[game.player_id].look], "karakter")
	check_eq([People.find("ILGIN"), People.find("ilgin"), People.find("kimse")], [game.player_id, game.player_id, 0], "adla bulma")

	var second := _open("127.0.0.1", RegionLayouts.Map.TRAINING, false)
	check(await _wait(func() -> bool: return second._creator != null, 5.0), "ikinci yaratım ekranı")
	second._creator._name.text = "Ilgın"
	second._creator._confirm()
	second._creator._confirm()
	check(await _wait(func() -> bool: return second._creator._problem.text.contains("alınmış"), 3.0), "aynı ad kabul edildi")
	second._try_code(Crypto.new().generate_random_bytes(16))
	check(await _wait(func() -> bool: return second._creator._problem.text.contains("kodun"), 3.0), "bilinmeyen kod")
	check(second.client.token.is_empty(), "yanlış kod saklandı")
	second._creator._name.text = "Bora"
	second._creator._confirm()
	second._creator._confirm()
	check(await _wait(func() -> bool: return second._views.size() == 2 and game._views.has(second.player_id), 5.0), "ikinci oyuncu giremedi")
	server.world.reset_fighter(second.player_id, server.world.fighters[game.player_id].position + Vector3(0, 0, 3), 0.0)
	check(await _wait(func() -> bool: return game._views[second.player_id]._sign.text == "Bora", 3.0), "ad başının üstünde değil")
	server.world.reset_fighter(second.player_id, server.world.fighters[game.player_id].position + Vector3(0, 0, -20), 0.0)
	check(await _wait(func() -> bool: return game._views[second.player_id]._sign.text == "", 3.0), "ad uzaktan okunuyor")
	await _close()


func test_the_link_lives_while_the_world_is_drawn() -> void:
	# Dünya tek karede kurulunca yavaş bilgisayarda net.timeout_s aşılıyor, oyuncu girişte düşüyordu.
	var game := _open("", RegionLayouts.Map.WORLD)
	check(await _wait(func() -> bool: return game._is_entering, 5.0), "katılmadı")
	var server: MatchServer = game.find_children("*", "ServerHost", true, false)[0].server
	check(not game._region.visible and game._views.is_empty(), "yarım dünya görünüyor")
	var before := server.world.tick
	check(await _wait(func() -> bool: return game._views.has(game.player_id), 30.0), "dünya açılmadı")
	check(server.world.tick - before > 5, "kurulum sırasında oyun durdu: %d adım" % (server.world.tick - before))
	check_eq([game._retries, server.player_count()], [0, 1], "bağlantı koptu")
	check(game._region.visible and game._region.map_image != null and game._hud.has_map(), "zemin ya da harita yok")
	await _close()


func test_leaving_while_the_world_is_drawn_is_safe() -> void:
	var game := _open("", RegionLayouts.Map.WORLD)
	check(await _wait(func() -> bool: return game._is_entering, 5.0), "katılmadı")
	await _close()
	check(not is_instance_valid(game), "kapanmadı")


func test_vale_opens_with_creatures_loot_and_bag() -> void:
	var game := _open("", RegionLayouts.Map.VALE)
	check(await _wait(func() -> bool: return game._views.has(game.player_id), 5.0), "oyuncu görünmedi")
	var server: MatchServer = game.find_children("*", "ServerHost", true, false)[0].server
	var me := server.world.fighters[game.player_id]
	me.position = server.game.creatures.spots[0].home + Vector3(5, 0, 0)
	me.position.y = server.world.arena.ground_height(me.position + Vector3.UP * 3.0)
	check(await _wait(func() -> bool: return game._views.has(Creatures.FIRST_ID), 3.0), "gulyabani görünmedi")
	var helm := Item.create(ItemCatalog.shared(tree.root.get_node("Balance")).by_key("warden_helm"))
	var player := server.game.players[game.player_id]
	player.inventory.take(helm, false)
	player.is_changed = true
	check(await _wait(func() -> bool: return game.client.belongings.bag.size() > 0, 3.0), "çanta gelmedi")
	me.combat_ticks = 0
	me.position = server.game.layout.bind_points[0].spawns[0].origin
	await _wait(func() -> bool: return game.client.shown[game.player_id].position.distance_to(me.position) < 1.0, 2.0)
	me.combat_ticks = 0
	game._hud.bag.asked.emit(GameWorld.Op.WEAR, 0, 0, 0)
	check(await _wait(func() -> bool: return game._views[game.player_id].def.armor[BodyZones.Zone.HEAD] > 0.0, 3.0), "miğfer görünmedi")
	check(game._hud._region.text.contains("Sarı Bölge"), "bölge şeridi: %s" % game._hud._region.text)
	await _close()


func test_fallen_fighter_lies_down() -> void:
	# Aşama 1'de sayaç durduğu için düşen karakter ayakta çiziliyordu.
	var game: TrainingGround = (load(LaunchOptions.TRAINING_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	game.world._lose_health(game.world.fighters[TrainingGround.DUMMY], 1000.0, TrainingGround.PLAYER, [])
	for i in 60:
		await tree.physics_frame
	check(game._views[TrainingGround.DUMMY]._body.rotation.x > 1.4, "gövde yatmadı")
	check(game.world.fighters[TrainingGround.DUMMY].is_down(), "kendiliğinden kalktı")
	game.queue_free()
	await tree.process_frame
