extends TestCase
## Antrenman sahnesi: açılır, iki kamera arasında geçilir, gerçek tuşlarla kukla yenilir.

const PLAYER := TrainingGround.PLAYER
const DUMMY := TrainingGround.DUMMY

var game: TrainingGround


func before_each() -> void:
	game = (load(LaunchOptions.TRAINING_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	await tree.process_frame


func _close() -> void:
	for action in PlayerControls.KEYS.keys() + PlayerControls.MOUSE.keys():
		Input.action_release(action)
	game.queue_free()
	await tree.process_frame


func test_main_scene_opens() -> void:
	check(tree.root.get_camera_3d() != null, "etkin kamera yok")
	check_eq(game.world.fighters.size(), 2, "savaşçı sayısı")
	await _close()


func test_camera_switch_does_not_change_combat() -> void:
	# Aynı girdiler, biri saldırı ortasında kamera değiştirerek: durumlar birebir aynı kalmalı (4.1-4).
	game.set_physics_process(false)
	var results: Array = []
	for switches: bool in [false, true]:
		game.world.reset_fighter(PLAYER, Vector3(0, 0, 0.5), 0.0)
		game.world.reset_fighter(DUMMY, Vector3(0, 0, -1), PI)
		game._camera.snap_to(Vector3(0, 0, 0.5), 0.0)
		for i in 90:
			if switches and i % 11 == 5:
				game._camera.toggle(game.world.fighters[PLAYER].position)
			var input := CombatInput.new()
			input.aim_yaw = game._camera.aim_yaw
			input.buttons = CombatInput.Press.LIGHT if i % 30 == 0 else 0
			game.advance({PLAYER: input})
			game._process(CombatRules.DT)
		results.append([game.world.fighters[PLAYER].to_array(), game.world.fighters[DUMMY].to_array()])
	check(game.world.fighters[DUMMY].health < game.world.defs[DUMMY].health, "karşılaştırmada isabet yok")
	check_eq(results[1], results[0], "kamera değişince durum")
	await _close()


func test_dummy_can_be_beaten_with_real_keys() -> void:
	# Basit bir oyuncu: yaklaş, kukla saldırırsa blokla, fırsat bulunca vur.
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	var beaten := false
	for i in 60 * 120:
		await tree.physics_frame
		var player := game.world.fighters[PLAYER]
		var dummy := game.world.fighters[DUMMY]
		if dummy.is_down():
			beaten = true
			break
		var offset := dummy.position - player.position
		game._camera.aim_yaw = atan2(-offset.x, -offset.z)
		var threatened := dummy.action == FighterState.Action.ATTACK
		_hold(&"block", threatened)
		_hold(&"attack_light", not threatened and player.stamina > 45.0 and offset.length() < 1.8 and i % 6 < 3)
		# İzometrikte ekran yukarısı 45 derece dönüktür; hedefe giden tuşlar buna göre seçilir.
		var screen := offset.rotated(Vector3.UP, -game._camera.screen_yaw())
		_hold(&"move_forward", offset.length() > 1.5 and screen.z < -0.3)
		_hold(&"move_left", offset.length() > 1.5 and screen.x < -0.3)
		_hold(&"move_right", offset.length() > 1.5 and screen.x > 0.3)
		_hold(&"move_back", offset.length() > 1.5 and screen.z > 0.3)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = CombatRules.TICK_RATE
	check(beaten, "kukla 2 dakikada yenilemedi, canı %f" % game.world.fighters[DUMMY].health)
	await _close()


func _hold(action: StringName, held: bool) -> void:
	if held:
		Input.action_press(action)
	else:
		Input.action_release(action)


func test_every_class_plays_and_draws_in_training() -> void:
	# Bütün sınıflar, mastery yetenekleri ve silahlar çizilirken motor hatası çıkmamalı.
	game.set_physics_process(false)
	var book := game.rules.book
	for mastery in range(1, book.masteries.size()):
		var path := book.masteries[mastery].path
		game._take_weapons(path % TrainingGround.WEAPONS.size())
		for slot in range(0 if mastery % 3 == 1 else 2, 4):
			game.choose(path, mastery)
			game._reset(PLAYER)
			game._reset(DUMMY)
			game.world.fighters[PLAYER].position = Vector3(0, 0, 2)
			var ability := book.in_slot(game.world.fighters[PLAYER], game.world.defs[PLAYER], slot)
			if ability == null:
				# Yumruğun kendi yeteneği yok.
				continue
			var was_cast := false
			for i in ability.total() + 30:
				var input := CombatInput.new()
				input.buttons = CombatInput.SKILLS[slot] if i < 3 else 0
				var inputs: Dictionary[int, CombatInput] = {PLAYER: input, DUMMY: CombatInput.new()}
				game.servants.think(inputs)
				game.advance(inputs)
				was_cast = was_cast or ability.needs_body > 0.0 or game.world.fighters[PLAYER].cast_id == ability.id
				if i % 6 == 0:
					game._process(0.1)
			check(was_cast, "%s kullanılamadı" % ability.name)
	await _close()


func test_path_panel_shows_every_class() -> void:
	var panel := game._hud.path
	panel.visible = true
	var s := game.world.fighters[PLAYER]
	var skills := SkillBook.shared(tree.root.get_node("Balance"))
	var growth := Growth.new(skills)
	growth.general = 100000.0
	for path in range(1, game.rules.book.paths.size()):
		s.path = path
		growth.xp[path] = 1000000.0
		panel.show_growth(growth, 0, s)
		check(panel._column.get_child_count() > 8, "panel boş")
	await _close()
