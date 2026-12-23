class_name TrainingGround
extends Node3D
## Antrenman alanı: savaş dünyasını sabit adımla ilerletir, oyuncuyu ve kuklayı bağlar.

const PLAYER := 1
const DUMMY := 2
const PLAYER_START := Vector3(0, 0, 7)
const DUMMY_START := Vector3(0, 0, -1)
const PLAYER_RESET_TICKS := 180
const DUMMY_RESET_TICKS := 240
const MODES: Dictionary[StringName, DummyBrain.Mode] = {
	&"dummy_fight": DummyBrain.Mode.FIGHT, &"dummy_still": DummyBrain.Mode.STILL,
	&"dummy_guard": DummyBrain.Mode.GUARD, &"dummy_swing": DummyBrain.Mode.SWING,
}
const MODE_NAMES: Array[String] = ["1 Dövüş", "2 Durur", "3 Bloklar", "4 Düzenli saldırır"]

var rules: CombatRules
var world: CombatWorld
var brain: DummyBrain

var _previous: Dictionary[int, Array] = {}
var _views: Dictionary[int, FighterView] = {}
var _step_travel := 0.0
var _down_ticks: Dictionary[int, int] = {}

@onready var _controls: PlayerControls = $Controls
@onready var _camera: CameraRig = $CameraRig
@onready var _feedback: CombatFeedback = $Feedback
@onready var _hud: Hud = $Hud
@onready var _facing: Node3D = $Facing


func _ready() -> void:
	rules = CombatRules.load_from(Balance)
	world = CombatWorld.new(rules, _build_arena())
	brain = DummyBrain.new(Balance, DUMMY_START)
	_add_fighter(PLAYER, "player", PLAYER_START, 0.0, FighterView.new())
	var dummy_view := FighterView.new()
	dummy_view.is_wooden = true
	dummy_view.cloth = Color(0.36, 0.27, 0.17)
	dummy_view.skin = Color(0.46, 0.35, 0.22)
	dummy_view.plate = Color(0.3, 0.2, 0.13)
	dummy_view.accent = Color(0.5, 0.16, 0.1)
	_add_fighter(DUMMY, "dummy", DUMMY_START, PI, dummy_view)
	_camera.arena = world.arena
	_camera.snap_to(PLAYER_START, 0.0)
	_feedback.views = _views
	_feedback.camera = _camera
	_feedback.listener_id = PLAYER
	_show_mode()
	_grab_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_grab_mouse()
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed(&"toggle_camera"):
		_camera.toggle(world.fighters[PLAYER].position)
		_grab_mouse()
	elif event.is_action_pressed(&"toggle_help"):
		_hud.toggle_help()
	elif event.is_action_pressed(&"reset_training"):
		_reset(PLAYER)
		_reset(DUMMY)
	for action in MODES:
		if event.is_action_pressed(action):
			brain.set_mode(MODES[action])
			_show_mode()
	_camera.handle_mouse(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(_delta: float) -> void:
	var player := world.fighters[PLAYER]
	var dummy := world.fighters[DUMMY]
	advance({
		PLAYER: _controls.read(_camera.screen_yaw(), _camera.aim_yaw),
		DUMMY: brain.think(dummy, player),
	})
	for id: int in [PLAYER, DUMMY]:
		_down_ticks[id] = _down_ticks.get(id, 0) + 1 if world.fighters[id].is_down() else 0
		if _down_ticks[id] >= (PLAYER_RESET_TICKS if id == PLAYER else DUMMY_RESET_TICKS):
			_reset(id)


## Dünyayı bir adım ilerletir ve olayları görünüme dağıtır.
func advance(inputs: Dictionary[int, CombatInput]) -> void:
	for id in world.fighters:
		_previous[id] = world.fighters[id].to_array()
	for event in world.step(inputs):
		var source := world.fighters[event.source]
		_feedback.show_event(event, source.attack_index == world.defs[event.source].heavy_index)
		_hud.show_event(event, PLAYER)
	var player := world.fighters[PLAYER]
	if player.grounded and player.action != FighterState.Action.DODGE:
		_step_travel += Vector2(player.velocity.x, player.velocity.z).length() * CombatRules.DT
		if _step_travel > 1.25:
			_step_travel = 0.0
			_feedback.play_step(player.position)


func _process(delta: float) -> void:
	var alpha := Engine.get_physics_interpolation_fraction()
	for id in _views:
		if _previous.has(id):
			_views[id].show_state(_previous[id], world.fighters[id], world.defs[id], rules, alpha, delta)
	var body := _views[PLAYER].body_position()
	_camera.follow(body, delta)
	_facing.global_position = body + Vector3.UP * 0.03
	_facing.rotation.y = _views[PLAYER].rotation.y
	_facing.visible = not world.fighters[PLAYER].is_down()
	_hud.show_fighter(world.fighters[PLAYER], world.defs[PLAYER], rules, delta)


func _add_fighter(id: int, def_name: String, at: Vector3, yaw: float, view: FighterView) -> void:
	var def := FighterDef.load_from(Balance, def_name)
	_previous[id] = world.add_fighter(id, def, at, yaw).to_array()
	add_child(view)
	view.setup(def)
	view.global_position = at
	_views[id] = view


func _reset(id: int) -> void:
	if id == PLAYER:
		world.reset_fighter(PLAYER, PLAYER_START, 0.0)
		_camera.snap_to(PLAYER_START, 0.0)
	else:
		world.reset_fighter(DUMMY, DUMMY_START, PI)
		brain.set_mode(brain.mode)
	_previous[id] = world.fighters[id].to_array()


func _show_mode() -> void:
	_hud.show_mode("Kukla kipi: %s" % MODE_NAMES[brain.mode])


func _grab_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if _camera.mode == CameraRig.Mode.ISOMETRIC else Input.MOUSE_MODE_CAPTURED


## Engeller hem kurala hem görünüme aynı listeden girer.
func _build_arena() -> CombatArena:
	var arena := CombatArena.new()
	arena.half_extent = 16.0
	arena.add_box(Vector3(-6, 1.5, -5), Vector3(5, 3, 0.7), 0.35)
	arena.add_box(Vector3(6.5, 1.1, -4), Vector3(0.8, 2.2, 5), 0.2)
	arena.add_box(Vector3(-5.5, 1.6, 3), Vector3(0.9, 3.2, 0.9), 0.4)
	arena.add_box(Vector3(5.5, 1.6, 3.5), Vector3(0.9, 3.2, 0.9), -0.2)
	arena.add_box(Vector3(0, 0.12, -9), Vector3(7, 0.24, 4))
	arena.add_box(Vector3(3, 0.35, 8.5), Vector3(1.2, 0.7, 1.2), 0.5)
	for side: float in [-1.0, 1.0]:
		arena.add_box(Vector3(side * 16.2, 1.0, 0), Vector3(0.8, 2.0, 33))
		arena.add_box(Vector3(0, 1.0, side * 16.2), Vector3(33, 2.0, 0.8))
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
	return arena
