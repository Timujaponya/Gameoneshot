class_name CombatStage
extends Node3D
## Savaşın çizildiği sahnenin ortak kısmı: savaşçı görünümleri, kamera, ses, arayüz.
## Antrenman ve çevrimiçi oyun bundan türer; durumun nereden geldiği onların işidir.

## Kendi karakterinin numarası.
var player_id := 0

var _views: Dictionary[int, FighterView] = {}
var _previous: Dictionary[int, Array] = {}
var _step_travel := 0.0
var _region: RegionView
var _magic := MagicViews.new()

@onready var _controls: PlayerControls = $Controls
@onready var _camera: CameraRig = $CameraRig
@onready var _feedback: CombatFeedback = $Feedback
@onready var _hud: Hud = $Hud
@onready var _facing: Node3D = $Facing


func _ready() -> void:
	Settings.current.changed.connect(_apply_settings)
	_apply_settings()
	_hud.menu.resumed.connect(_open_menu.bind(false))
	_hud.menu.left.connect(func() -> void: get_tree().change_scene_to_file(LaunchOptions.MENU_SCENE))
	_hud.menu.help_asked.connect(func() -> void:
		_open_menu(false)
		_hud.show_help(true))


func _apply_settings() -> void:
	Settings.current.apply_to_stage($Sun, $WorldEnvironment.environment)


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
	_camera.arena = layout.arena
	_feedback.views = _views
	_feedback.camera = _camera
	_feedback.listener_id = player_id
	if _region:
		_region.queue_free()
	_region = RegionView.new()
	$Obstacles.add_child(_region)
	_region.build(layout, is_waiting)
	if layout.arena.terrain:
		# Antrenman alanının düz zemini ve ateşleri araziye uymaz.
		for part: Node3D in [$Ground, $FireLeft, $FireRight]:
			part.visible = false


func _add_view(s: FighterState, def: FighterDef, view: FighterView) -> void:
	add_child(view)
	view.setup(def)
	view.global_position = s.position
	_views[s.id] = view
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
		_magic.show_event(event, book)
		# Olayın taraflarından biri ayrılmış olabilir; tuzağın ve merminin sahibi görünmeyebilir.
		var has_source := states.has(event.source) and defs.has(event.source)
		if event.type == CombatEvent.Type.CAST and has_source:
			var ability := book.by_id(event.ability)
			if ability.shape == AbilityDef.Shape.AREA and not ability.is_channel():
				_magic.show_area(states[event.source], ability)
		_feedback.show_event(event, has_source and states[event.source].attack_index == defs[event.source].heavy_index)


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
