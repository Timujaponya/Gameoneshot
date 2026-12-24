class_name LookLab
extends CombatStage
## Grafik denemesi: Kül Vadisi'nin kasabası, oyunun bugünkü görünümüyle ve RichLook ile yan yana. Oyunun kendisi bu
## sahneyi açmaz; "look" özelliğiyle dışa aktarılan paket doğrudan buradan başlar (project.godot).

const PLAYER := 1
const TOWN := Vector3(-52, 0, 52)
## Saat adı ve Climate.day değeri.
const HOURS: Array[Array] = [["Akşam", 0.735], ["Gündüz", 0.5], ["Gece", 0.98]]
## Yerinde duran kişiler: tür, kasabanın ortasına göre yeri, yönü (derece).
const CROWD: Array[Array] = [
	["guard", Vector3(12.0, 0, 5.4), -60.0], ["townsman", Vector3(4.0, 0, -4.6), -130.0], ["laborer", Vector3(7.4, 0, -4.7), 60.0],
	["townsman", Vector3(-1.6, 0, 6.2), 180.0], ["ghoul", Vector3(27.0, 0, -12.0), 150.0], ["ghoul", Vector3(30.5, 0, -8.5), 130.0],
]
## Karşılaştırma kareleri: adı, oyuncunun yeri, bakışı (derece), kamera, saat sırası.
const SHOTS: Array[Array] = [
	["meydan-aksam", Vector3(1.6, 0, 1.6), -35.0, CameraRig.Mode.THIRD_PERSON, 0],
	["meydan-ustten", Vector3(3.2, 0, -2.6), -40.0, CameraRig.Mode.ISOMETRIC, 0],
	["orman-gunduz", Vector3(21.0, 0, 1.0), -25.0, CameraRig.Mode.THIRD_PERSON, 1],
	["meydan-gece", Vector3(1.6, 0, 1.6), -35.0, CameraRig.Mode.THIRD_PERSON, 2],
]
const HELP := """
# Grafik denemesi
F1 | bugünkü ya da yeni görünüm
F2 | saat: akşam, gündüz, gece
F3 | yazıları gizle, göster
# Hareket
[walk] | yürü, fareyle bakış yönü
[sprint] | koş
[toggle_camera] | kamera değiştir
[zoom_in] | yakınlaştır, uzaklaştır
[attack_light] | saldırı
[toggle_help] | bu listeyi aç, kapat
[release_mouse] | menü, ayarlar"""

var rules: CombatRules
var world: CombatWorld

var _rich := RichLook.new()
var _plain: Environment
var _climate := Climate.new(Balance)
var _hour := 0
var _is_rich := true
var _is_posing := false


func _ready() -> void:
	Settings.current = Settings.load_from()
	Settings.current.apply(get_window())
	super()
	player_id = PLAYER
	rules = CombatRules.load_from(Balance)
	var layout := RegionLayouts.vale()
	world = CombatWorld.new(rules, layout.arena)
	_set_up_stage(layout)
	_plain = $WorldEnvironment.environment
	add_child(_rich)
	var from := Time.get_ticks_msec()
	_rich.build(layout)
	print("Zengin görünüm %d ms'de kuruldu" % (Time.get_ticks_msec() - from))
	_add_fighter(PLAYER, "player", Vector3(1.6, 0, 1.6), -35.0)
	for i in CROWD.size():
		_add_fighter(PLAYER + 1 + i, CROWD[i][0], CROWD[i][1], CROWD[i][2])
	_camera.mode = CameraRig.Mode.THIRD_PERSON
	_camera.snap_to(world.fighters[PLAYER].position, world.fighters[PLAYER].yaw)
	_hud.set_texts(HELP, "Rakip", "Rakibin")
	_show()
	var folder := ""
	var only: PackedStringArray = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			folder = argument.trim_prefix("--shots=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	if folder:
		_take_shots.call_deferred(folder, only, "--new" in OS.get_cmdline_user_args())
		return
	_hud.show_help(true)
	_grab_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if _is_posing:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_F1:
				_is_rich = not _is_rich
				_show()
			KEY_F2:
				_hour = (_hour + 1) % HOURS.size()
				_show()
			KEY_F3:
				_hud.visible = not _hud.visible
	super(event)


func _physics_process(_delta: float) -> void:
	if _hud.menu.visible or _is_posing:
		return
	_remember(world.fighters)
	var inputs: Dictionary[int, CombatInput] = {}
	for id in world.fighters:
		inputs[id] = CombatInput.new()
		inputs[id].aim_yaw = world.fighters[id].yaw
	inputs[PLAYER] = _controls.read(_camera.screen_yaw(), _camera.aim_yaw)
	_play_events(world.step(inputs), world.fighters, world.defs)
	_play_footsteps(world.fighters[PLAYER])


func _process(delta: float) -> void:
	_draw_fighters(world.fighters, world.defs, rules, delta)
	_hud.show_mode("%s görünüm, %s, %d kare/sn" % ["Yeni" if _is_rich else "Bugünkü", (HOURS[_hour][0] as String).to_lower(),
			Engine.get_frames_per_second()])


func _apply_settings() -> void:
	super()
	_rich.apply_settings()


func _add_fighter(id: int, kind: String, out: Vector3, yaw_deg: float) -> void:
	var def := FighterDef.load_from(Balance, kind)
	var view := FighterView.for_kind(def.kind, Color(0.42, 0.2, 0.13))
	_add_view(world.add_fighter(id, def, _ground(out), deg_to_rad(yaw_deg)), def, view)


func _ground(out: Vector3) -> Vector3:
	var at := TOWN + out
	at.y = world.arena.base_height(at.x, at.z)
	return at


## İki görünüm de kurulu durur; yalnızca biri çizilir.
func _show() -> void:
	_climate.day = HOURS[_hour][1]
	_region.visible = not _is_rich
	_rich.visible = _is_rich
	$WorldEnvironment.environment = _rich.environment if _is_rich else _plain
	# İnce ot ve dallar daha çok kenar yumuşatma ister.
	get_viewport().msaa_3d = maxi(Settings.current.smoothing, Viewport.MSAA_4X if _is_rich else 0) as Viewport.MSAA
	for id in _views:
		_rich.touch_up(_views[id], _is_rich)
	if _is_rich:
		_rich.light($Sun, _climate.darkness())
	else:
		_rich.dull($Sun)
		DaySky.apply($Sun, _plain, _climate, Climate.Air.new())


## Aynı kameradan iki görünümün karesi ve ekran kartındaki süresi.
func _take_shots(folder: String, only: PackedStringArray, is_new_only: bool) -> void:
	_is_posing = true
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	$Facing.scale = Vector3.ZERO
	_hud.visible = false
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var is_software := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	var lines: PackedStringArray = ["%s, %s" % [RenderingServer.get_video_adapter_name(), get_window().size]]
	for shot in SHOTS:
		if not only.is_empty() and not shot[0] in only:
			continue
		var me := world.fighters[PLAYER]
		me.position = _ground(shot[1])
		me.yaw = deg_to_rad(shot[2])
		_previous[PLAYER] = me.to_array()
		_camera.mode = shot[3]
		_camera.snap_to(me.position, me.yaw)
		_hour = shot[4]
		for is_rich: bool in ([true] if is_new_only else [false, true]):
			_is_rich = is_rich
			_show()
			# Sis ve ortam ışığı birkaç karede oturur.
			for i in 4 if is_software else 240:
				await get_tree().process_frame
			var count := 1 if is_software else 600
			var spent := 0.0
			var from := Time.get_ticks_usec()
			for i in count:
				await get_tree().process_frame
				spent += RenderingServer.viewport_get_measured_render_time_gpu(screen)
			var seconds := (Time.get_ticks_usec() - from) / 1000000.0
			lines.append("%s %s: %.0f kare/sn, ekran kartı %.2f ms" % [shot[0], "yeni" if is_rich else "eski", count / seconds, spent / count])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join("%s-%s.png" % [shot[0], "yeni" if is_rich else "eski"]))
	var report := FileAccess.open(folder.path_join("olcum.txt"), FileAccess.WRITE)
	report.store_string("\n".join(lines) + "\n")
	print("\n".join(lines))
	get_tree().quit()
