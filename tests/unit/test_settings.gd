extends TestCase
## Ayarlar ve tuş atamaları (B19 Arayüz dili): kaydedip okuma, bozuk dosya, tuş çakışması, ekran ve Esc menüsü.

const PATH := "user://deneme-ayarlar.cfg"


func before_each() -> void:
	_clean()


func _clean() -> void:
	DirAccess.remove_absolute(PATH)
	Keybinds.reset()
	Settings.current = Settings.new()
	Settings.current.apply(tree.root)


func test_settings_survive_a_restart() -> void:
	var one := Settings.new()
	one.master = 0.35
	one.shadows = 1
	one.is_look_flipped = true
	Keybinds.bind(&"dodge", 0, KEY_J)
	one.save_to(PATH)
	Keybinds.reset()
	var again := Settings.load_from(PATH)
	check_eq([again.master, again.shadows, again.is_look_flipped], [0.35, 1, true], "değerler")
	check_eq(Keybinds.slots_of(&"dodge")[0], KEY_J, "tuş")
	check_eq(Keybinds.slots_of(&"evidence")[0], KEY_SPACE, "değişilen tuş")
	_clean()


func test_a_broken_file_falls_back_to_defaults() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("[ses]\nmaster=\"yüksek\"\neffects=9.0\nvoices=nan\n[goruntu]\nshadows=-4\nui_scale=0.0\n[tuslar]\ndodge=\"a\"\nparry=PackedInt32Array(4194305, 0)\nyok=PackedInt32Array(1, 2)\n")
	file.close()
	var read := Settings.load_from(PATH)
	check_eq([read.master, read.effects, read.voices, read.shadows, read.ui_scale], [0.8, 1.0, 1.0, 0, 0.8], "değerler")
	check(Keybinds.changed().is_empty(), "bozuk tuş alındı")
	_clean()


func test_volumes_reach_the_buses() -> void:
	Settings.current.change(&"voices", 0.5, tree.root)
	Settings.current.change(&"ambience", 0.0, tree.root)
	check_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Voices")), linear_to_db(0.5), "insan sesi", 0.01)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "çevre susmadı")
	Settings.current.is_quiet_away = true
	Settings.current.hear(false)
	check(AudioServer.is_bus_mute(0), "arkadayken susmadı")
	Settings.current.hear(true)
	check(not AudioServer.is_bus_mute(0), "öne gelince duyulmuyor")
	_clean()


func test_a_taken_key_is_swapped() -> void:
	check_eq(Keybinds.bind(&"dodge", 0, KEY_Q), [&"parry"] as Array[StringName], "etkilenen")
	check_eq([Keybinds.key(&"dodge"), Keybinds.key(&"parry")], ["Q", "Space"], "tuşlar")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_Q
	check(press.is_action(&"dodge") and not press.is_action(&"parry"), "girdi haritası")
	_clean()


func test_places_that_never_meet_may_share_a_key() -> void:
	# T dünyada takas, antrenmanda sıfırlamadır.
	check(Keybinds.bind(&"reset_training", 0, KEY_E).is_empty(), "dünyanın tuşu elinden alındı")
	check_eq(Keybinds.key(&"interact"), "E", "dünya tuşu")
	# Her yerde geçen iş ise ikisiyle de çakışır; boşta kalan söylenir.
	var others := Keybinds.bind(&"reset_training", 0, KEY_SPACE)
	check_eq([others, Keybinds.key(&"dodge")], [[&"dodge"] as Array[StringName], "boş"], "değiş tokuş")
	_clean()


func test_escape_is_never_given_away_and_defaults_do_not_clash() -> void:
	Keybinds.bind(&"dodge", 0, KEY_ESCAPE)
	check_eq(Keybinds.key(&"dodge"), "Space", "Esc verildi")
	var actions := Keybinds.actions()
	for i in actions.size():
		for j in range(i + 1, actions.size()):
			if not Keybinds._meets(actions[i], actions[j]):
				continue
			for code in Keybinds.slots_of(actions[i]):
				check(code == Keybinds.NONE or not Keybinds.slots_of(actions[j]).has(code), "%s ile %s aynı tuşta" % [actions[i], actions[j]])
	for action: StringName in PlayerControls.PRESSES:
		check(actions.has(action), "%s listede yok" % action)
	_clean()


func test_texts_name_the_players_own_keys() -> void:
	check_eq(Keybinds.fill("[interact]: al, [walk], [bilinmeyen]"), "E: al, WASD, [bilinmeyen]", "varsayılan")
	Keybinds.bind(&"interact", 0, KEY_F9)
	Keybinds.bind(&"move_forward", 0, KEY_UP)
	check_eq(Keybinds.fill("[interact]: al, [walk]"), "F9: al, Yukarı ok, A, S, D", "değişen")
	for action in ["interact", "finish", "trade"]:
		check(OnlineGame.HELP.contains("[%s]" % action), "yardımda %s yok" % action)
	check(not Keybinds.fill(OnlineGame.HELP + Hud.HELP).contains("["), "yardımda bilinmeyen iş")
	_clean()


func test_the_panel_takes_a_new_key() -> void:
	var panel := SettingsPanel.new()
	panel.path = PATH
	tree.root.add_child(panel)
	panel.open()
	panel._ask(&"parry", 0)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_G
	press.pressed = true
	tree.root.push_input(press)
	check_eq(Keybinds.key(&"parry"), "G", "tuş alınmadı")
	check(panel._note.text.contains("artık: Q"), "öteki iş söylenmedi: %s" % panel._note.text)
	panel._ask(&"parry", 0)
	press.physical_keycode = KEY_ESCAPE
	tree.root.push_input(press)
	check_eq([Keybinds.key(&"parry"), panel.visible], ["G", true], "vazgeçme")
	(panel.find_child("shake", true, false) as HSlider).value = 0.3
	check_near(Settings.current.shake, 0.3, "kaydırak", 0.001)
	tree.root.push_input(press)
	check(not panel.visible and FileAccess.file_exists(PATH), "kapanınca kaydedilmedi")
	panel.queue_free()
	await tree.process_frame
	_clean()


func test_escape_opens_the_menu_and_training_waits() -> void:
	var game: TrainingGround = (load(LaunchOptions.TRAINING_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	await tree.physics_frame
	var press := InputEventKey.new()
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	tree.root.push_input(press)
	check(game._hud.menu.visible and game._hud.has_open_panel(), "menü açılmadı")
	var tick := game.world.tick
	for i in 5:
		await tree.physics_frame
	check_eq(game.world.tick, tick, "antrenman durmadı")
	tree.root.push_input(press)
	check(not game._hud.menu.visible, "menü kapanmadı")
	for i in 3:
		await tree.physics_frame
	check(game.world.tick > tick, "antrenman sürmedi")
	Settings.current.change(&"shadows", 0, tree.root)
	check(not (game.get_node("Sun") as DirectionalLight3D).shadow_enabled, "gölge kapanmadı")
	game.queue_free()
	await tree.process_frame
	_clean()
