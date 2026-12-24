extends TestCase
## Test dünyasının paneli ve menüden girişi (V-106): yetki, düğmeler, sahnede açılıp kapanma.

const PORT := 24997
## Dünya tek karede kurulur; yavaş makinede bu kare net.timeout_s'yi aşınca oyuncu düşer. Burada denenen o değil.
const PATIENT_S := 60.0
const Order := Admin.Order

var game: OnlineGame


func _open(is_test: bool) -> MatchServer:
	var options := LaunchOptions.new()
	options.port = PORT
	if is_test:
		options.be_test(true)
	else:
		options.is_host = true
		options.character_name = "Sıradan"
	LaunchOptions.current = options
	Balance._values.net.timeout_s = PATIENT_S
	game = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	check(await _wait(func() -> bool: return game._views.has(game.player_id), 10.0), "oyuncu dünyaya girmedi")
	return game.find_children("*", "ServerHost", true, false)[0].server


func _wait(condition: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()


func _close() -> void:
	game.queue_free()
	await tree.process_frame
	LaunchOptions.current = LaunchOptions.new()
	Balance.reload()


func _press_admin_key() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_F10
	press.pressed = true
	game._unhandled_input(press)


func test_the_menu_has_a_test_world_beside_the_others() -> void:
	var menu: Menu = (load(LaunchOptions.MENU_SCENE) as PackedScene).instantiate()
	Menu._started = true
	tree.root.add_child(menu)
	var texts := menu.find_children("*", "Button", true, false).map(func(one: Button) -> String: return one.text)
	check(texts.has("Test dünyası") and texts.has("Baştan kur"), "menüde yok")
	var fresh: Button = menu.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == "Baştan kur")[0]
	fresh.pressed.emit()
	check_eq([fresh.text, LaunchOptions.current.is_test], [Menu.SURE, false], "tek basışta silindi")
	menu.queue_free()
	await tree.process_frame


func test_the_test_account_is_ready_and_the_panel_works() -> void:
	var server := await _open(true)
	var id := game.player_id
	var panel := game._hud.admin
	check(await _wait(func() -> bool: return panel.visible, 5.0), "panel kendini göstermedi")
	check(await _wait(func() -> bool: return server.world.fighters[id].path != 0, 3.0), "sınıf seçili gelmedi")
	check_eq(server.game.players[id].money, int(Balance.num("admin.money")), "para")
	check(not game._is_first_fall, "hazır hesabın ilk adımları haber oldu")
	panel.asked.emit(Order.GOD, 0, 0, "")
	check(await _wait(func() -> bool: return panel.view.get("god", false), 3.0), "ölümsüzlük açılmadı")
	check(panel._switches.god[0].text.ends_with("açık"), "düğme durumu göstermiyor")
	check_eq(panel._answer.text, "Yapıldı.", "yanıt")
	panel.asked.emit(Order.SPAWN, 2, 0, Admin.DUMMY)
	check(await _wait(func() -> bool: return server.game.admin.foes.size() == 2, 3.0), "kukla gelmedi")
	panel.asked.emit(Order.EVENT, 0, WorldEvents.Kind.RAID, "")
	check(await _wait(func() -> bool: return panel._event.text.contains("Yağmacı akını"), 3.0), "olay yazılmadı: %s" % panel._event.text)
	_press_admin_key()
	check(not panel.visible and not game._hud.has_open_panel(), "F10 kapatmadı")
	_press_admin_key()
	check(panel.visible, "F10 açmadı")
	server.game.admin.trusted.clear()
	panel.asked.emit(Order.HEAL, 0, 0, "")
	check(await _wait(func() -> bool: return not panel.visible, 3.0), "yetki alınınca kapanmadı")
	_press_admin_key()
	check(not panel.visible, "yetkisiz açıldı")
	await _close()


func test_an_ordinary_world_has_no_panel() -> void:
	var server := await _open(false)
	check(server.game.admin == null, "sıradan dünyada panel kuruldu")
	game.client.command(Order.MONEY, 5000)
	await _wait(func() -> bool: return false, 0.5)
	_press_admin_key()
	check(not game._hud.admin.visible, "panel açıldı")
	check(server.game.players[game.player_id].money < 5000, "para verildi")
	await _close()


func test_every_button_asks_for_something_real() -> void:
	var panel := AdminPanel.new()
	tree.root.add_child(panel)
	panel.set_up(RegionLayouts.build(RegionLayouts.Map.WORLD), 1)
	var seen: Dictionary[int, bool] = {}
	panel.asked.connect(func(order: Order, _amount: int, _target: int, _text: String) -> void: seen[order] = true)
	panel.show_view({"answer": Admin.Answer.DONE, "trusted": true, "god": false, "free": false, "still": false, "foes": 0, "held": -1,
			"players": [[1, true], [2, false]]})
	for button: Button in panel.find_children("*", "Button", true, false):
		if is_instance_valid(button) and not button is OptionButton:
			button.pressed.emit()
	var missing := Order.values().filter(func(order: int) -> bool: return order != Order.UNLOCK and not seen.has(order))
	check_eq(missing.map(func(order: int) -> String: return Order.find_key(order)), [], "paneli olmayan emir")
	check_eq(AdminPanel.ANSWERS.size(), Admin.Answer.size(), "yanıt yazıları")
	for creature in Admin.creatures(Balance):
		check(AdminPanel.CREATURES.has(creature), "adı yok: %s" % creature)
	panel.queue_free()
	await tree.process_frame
