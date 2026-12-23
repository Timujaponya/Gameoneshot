class_name CombatStage
extends Node3D
## Savaşın çizildiği sahnenin ortak kısmı: savaşçı görünümleri, kamera, ses, arayüz.
## Antrenman ve çevrimiçi oyun bundan türer; durumun nereden geldiği onların işidir.

## Kendi karakterinin numarası.
var player_id := 0

var _views: Dictionary[int, FighterView] = {}
var _previous: Dictionary[int, Array] = {}
var _step_travel := 0.0

@onready var _controls: PlayerControls = $Controls
@onready var _camera: CameraRig = $CameraRig
@onready var _feedback: CombatFeedback = $Feedback
@onready var _hud: Hud = $Hud
@onready var _facing: Node3D = $Facing


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_grab_mouse()
	if event.is_action_pressed(&"release_mouse"):
		_release_pressed()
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


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## İlk Esc fareyi bırakır, fare zaten serbestse menüye döner.
func _release_pressed() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		get_tree().change_scene_to_file(LaunchOptions.MENU_SCENE)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_up_stage(arena: CombatArena) -> void:
	_camera.arena = arena
	_feedback.views = _views
	_feedback.camera = _camera
	_feedback.listener_id = player_id
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.25, 0.26, 0.26)
	stone.roughness = 0.95
	for box in arena.boxes:
		var part := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box.size
		part.mesh = mesh
		part.material_override = stone
		part.position = box.center
		part.rotation.y = box.yaw
		$Obstacles.add_child(part)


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


func _play_events(events: Array[CombatEvent], states: Dictionary[int, FighterState], def: FighterDef) -> void:
	for event in events:
		# Olayın taraflarından biri ayrılmış olabilir.
		if not states.has(event.source) or not _views.has(event.source) \
				or (event.target >= 0 and not _views.has(event.target)):
			continue
		_feedback.show_event(event, states[event.source].attack_index == def.heavy_index)
		_hud.show_event(event, player_id)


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
	_facing.visible = not states[player_id].is_down()
	_hud.show_fighter(states[player_id], defs[player_id], rules, delta)


func _grab_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if _camera.mode == CameraRig.Mode.ISOMETRIC else Input.MOUSE_MODE_CAPTURED
