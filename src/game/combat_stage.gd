class_name CombatStage
extends Node3D
## Savaşın çizildiği sahnenin ortak kısmı: savaşçı görünümleri, kamera, ses, arayüz.
## Antrenman ve çevrimiçi oyun bundan türer; durumun nereden geldiği onların işidir.

## Antrenman alanının karanlığı (LookAir.light).
const STILL_DARK := 0.62
## Mağarada kalan ortam ışığı ve gözün alışma süresi, sn.
const CAVE_LIGHT := 0.7
## Evde gözün alıştığı loşluk.
const ROOM_LIGHT := 1.7
const EYE_S := 0.8

## Kendi karakterinin numarası.
var player_id := 0

var _views: Dictionary[int, FighterView] = {}
var _previous: Dictionary[int, Array] = {}
var _step_travel := 0.0
var _region: RegionView
var _look := RichLook.new()
## Sahnenin kendi göğü; sade görünümde kullanılır.
var _plain_air: Environment
var _magic := MagicViews.new()
var _glow := 1.0
var _mood: MusicMood
var _has_mourned := false

@onready var _controls: PlayerControls = $Controls
@onready var _camera: CameraRig = $CameraRig
@onready var _feedback: CombatFeedback = $Feedback
@onready var _hud: Hud = $Hud
@onready var _facing: Node3D = $Facing


func _ready() -> void:
	_plain_air = $WorldEnvironment.environment
	add_child(_look)
	Settings.current.changed.connect(_apply_settings)
	_apply_settings()
	_hud.menu.resumed.connect(_open_menu.bind(false))
	_hud.menu.left.connect(func() -> void: get_tree().change_scene_to_file(LaunchOptions.MENU_SCENE))
	_hud.menu.help_asked.connect(func() -> void:
		_open_menu(false)
		_hud.show_help(true))


func _apply_settings() -> void:
	_look.set_quality(Settings.current.quality, $Sun)
	$WorldEnvironment.environment = _look.air.environment if _look.quality > 0 else _plain_air
	Settings.current.apply_to_stage($Sun, $WorldEnvironment.environment)
	for id in _views:
		LookPaint.touch_up(_views[id])
	_light_stage()


## Saati ve havası olmayan alanın ışığı: ateşlerin aydınlattığı alacakaranlık.
func _light_stage() -> void:
	if _look.quality > 0:
		_look.air.light($Sun, STILL_DARK, Climate.Air.new())


## O yerin ışığı ve havası; kalite seçeneği hangisini istiyorsa. Mağarada ortam ışığı kısılır, evde göz loşluğa alışır.
func _light_world(climate: Climate, sky: Climate.Air, at: Vector3, is_snowing: bool, delta: float) -> void:
	var shell := _camera.arena.enclosure_at(at)
	_glow = move_toward(_glow, 1.0 if shell == null else (CAVE_LIGHT if shell.is_cave() else ROOM_LIGHT), delta / EYE_S)
	var environment: Environment = $WorldEnvironment.environment
	if _look.quality == 0:
		DaySky.apply($Sun, environment, climate, sky)
		environment.ambient_light_energy *= _glow
		return
	_look.air.light($Sun, climate.darkness(), sky)
	environment.ambient_light_energy *= _glow
	_look.air.set_season(climate.seasonal(LookAir.DRY), minf(1.0, climate.seasonal(LookAir.SNOW) + (0.35 * sky.rain if is_snowing else 0.0)))
	_look.follow(at, sky.wind, false, delta)


func _light_room(at: Vector3, delta: float) -> void:
	if _look.quality == 0:
		DaySky.apply_inside($Sun, $WorldEnvironment.environment)
		return
	_look.air.light_inside($Sun)
	_look.follow(at, Vector2.ZERO, true, delta)


func _unhandled_input(event: InputEvent) -> void:
	if _hud.menu.visible:
		# Ayarlar açıksa Esc'yi o yakalar ve menüye döner.
		if event.is_action_pressed(&"release_mouse"):
			_open_menu(false)
		return
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_grab_mouse()
	if event.is_action_pressed(&"release_mouse"):
		_open_menu(true)
	elif event.is_action_pressed(&"toggle_camera"):
		if _views.has(player_id):
			_camera.toggle(_views[player_id].body_position())
			_grab_mouse()
	elif event.is_action_pressed(&"toggle_help"):
		_hud.toggle_help()
	_camera.handle_mouse(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Settings.current.hear(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Settings.current.hear(true)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Esc menüsü; açıkken fare onundur.
func _open_menu(is_open: bool) -> void:
	if is_open:
		_hud.menu.open(_leave_warning())
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_hud.menu.close()
		_grab_mouse()
	_hud.refresh_help()


## Şimdi çıkmanın bedeli; yoksa boş.
func _leave_warning() -> String:
	return ""


func _set_up_stage(layout: RegionLayout, is_waiting: bool = true) -> void:
	if not _magic.is_inside_tree():
		add_child(_magic)
	_magic.player_id = player_id
	_magic.arena = layout.arena
	_mood = MusicMood.new(Balance, layout)
	_camera.arena = layout.arena
	_feedback.views = _views
	_feedback.camera = _camera
	_feedback.listener_id = player_id
	if _region:
		_region.queue_free()
	_region = RegionView.new()
	$Obstacles.add_child(_region)
	_region.build(layout, is_waiting)
	_region.enclosures.lit.connect(_look.tune_lamps)
	_look.build(layout, _region, is_waiting)
	if layout.arena.terrain:
		# Antrenman alanının düz zemini ve ateşleri araziye uymaz.
		for part: Node3D in [$Ground, $FireLeft, $FireRight]:
			part.visible = false


func _add_view(s: FighterState, def: FighterDef, view: FighterView) -> void:
	add_child(view)
	view.setup(def)
	view.global_position = s.position
	_views[s.id] = view
	LookPaint.touch_up(view)
	_previous[s.id] = s.to_array()


func _remove_view(id: int) -> void:
	_views[id].queue_free()
	_views.erase(id)
	_previous.erase(id)


func _remember(states: Dictionary[int, FighterState]) -> void:
	for id in states:
		_previous[id] = states[id].to_array()


func _play_events(events: Array[CombatEvent], states: Dictionary[int, FighterState],
		defs: Dictionary[int, FighterDef]) -> void:
	var book := AbilityBook.shared(Balance)
	for event in events:
		_hud.show_event(event, player_id)
		_mood.hear(event, player_id, defs)
		_magic.show_event(event, book)
		# Olayın taraflarından biri ayrılmış olabilir; tuzağın ve merminin sahibi görünmeyebilir.
		var has_source := states.has(event.source) and defs.has(event.source)
		if event.type == CombatEvent.Type.CAST and has_source:
			var ability := book.by_id(event.ability)
			if ability.shape == AbilityDef.Shape.AREA and not ability.is_channel():
				_magic.show_area(states[event.source], ability)
		if event.type == CombatEvent.Type.SWING and has_source and states[event.source].attack_index >= 0:
			_magic.show_slam(states[event.source], defs[event.source].attacks[states[event.source].attack_index])
		_feedback.show_event(event, has_source and states[event.source].attack_index == defs[event.source].heavy_index)


## Müzik oyuncunun hâlini izler; yere düşünce ağıt bir kez çalar.
func _play_music(me: FighterState, climate: Climate = null) -> void:
	if me.is_down() and not _has_mourned:
		Music.mourn()
	_has_mourned = me.is_down()
	Music.ask(_mood.piece_for(me, climate))


func _play_footsteps(s: FighterState) -> void:
	if s.grounded and s.action != FighterState.Action.DODGE:
		_step_travel += Vector2(s.velocity.x, s.velocity.z).length() * CombatRules.DT
		if _step_travel > 1.25:
			_step_travel = 0.0
			_feedback.play_step(s.position)


## Kural adımları arasını doldurarak çizer; kamera ve çubuklar kendi karakterini izler.
func _draw_fighters(states: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef], rules: CombatRules,
		delta: float) -> void:
	var alpha := Engine.get_physics_interpolation_fraction()
	for id in _views:
		if states.has(id):
			_views[id].show_state(_previous[id], states[id], defs[id], rules, alpha, delta)
	var body := _views[player_id].body_position()
	_camera.follow(body, delta)
	if _region:
		_region.follow(body)
		_region.enclosures.show_from(_camera.eye(), body, _camera.mode == CameraRig.Mode.ISOMETRIC, delta)
		if _region.home:
			_region.home.show_from(_camera.eye(), body, delta)
	_facing.global_position = body + Vector3.UP * 0.03
	_facing.rotation.y = _views[player_id].rotation.y
	# Yayda ok, işaretin gösterdiği yere gider (9.33).
	if states[player_id].action == FighterState.Action.DRAW:
		_facing.rotation.y += Archery.sway(states[player_id], defs[player_id], rules)
	_facing.scale.z = 3.0 if states[player_id].action == FighterState.Action.DRAW else 1.0
	_facing.visible = not states[player_id].is_down()
	_hud.show_fighter(states[player_id], defs[player_id], rules, delta)


func _grab_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if _camera.mode == CameraRig.Mode.ISOMETRIC else Input.MOUSE_MODE_CAPTURED
