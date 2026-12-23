class_name TrainingGround
extends CombatStage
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

var _down_ticks: Dictionary[int, int] = {}


func _ready() -> void:
	player_id = PLAYER
	rules = CombatRules.load_from(Balance)
	var layout := RegionLayouts.training()
	world = CombatWorld.new(rules, layout.arena)
	brain = DummyBrain.new(Balance, DUMMY_START)
	_set_up_stage(layout)
	_add_fighter(PLAYER, "player", PLAYER_START, 0.0, FighterView.new())
	var dummy_view := FighterView.new()
	dummy_view.is_wooden = true
	dummy_view.cloth = Color(0.36, 0.27, 0.17)
	dummy_view.skin = Color(0.46, 0.35, 0.22)
	dummy_view.plate = Color(0.3, 0.2, 0.13)
	dummy_view.accent = Color(0.5, 0.16, 0.1)
	_add_fighter(DUMMY, "dummy", DUMMY_START, PI, dummy_view)
	_camera.snap_to(PLAYER_START, 0.0)
	_show_mode()
	_grab_mouse()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed(&"reset_training"):
		_reset(PLAYER)
		_reset(DUMMY)
	for action in MODES:
		if event.is_action_pressed(action):
			brain.set_mode(MODES[action])
			_show_mode()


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
	_remember(world.fighters)
	_play_events(world.step(inputs), world.fighters, world.defs)
	_play_footsteps(world.fighters[PLAYER])


func _process(delta: float) -> void:
	_draw_fighters(world.fighters, world.defs, rules, delta)


func _add_fighter(id: int, def_name: String, at: Vector3, yaw: float, view: FighterView) -> void:
	var def := FighterDef.load_from(Balance, def_name)
	_add_view(world.add_fighter(id, def, at, yaw), def, view)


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
