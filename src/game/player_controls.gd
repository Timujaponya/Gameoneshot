class_name PlayerControls
extends Node
## Klavye ve fareyi CombatInput'a çevirir. Tuşlar fiziksel konuma göredir; Q ve F klavyede aynı yerdedir.

const PRESSES: Dictionary[StringName, int] = {
	&"attack_light": CombatInput.Press.LIGHT,
	&"attack_heavy": CombatInput.Press.HEAVY,
	&"dodge": CombatInput.Press.DODGE,
	&"block": CombatInput.Press.BLOCK,
	&"parry": CombatInput.Press.PARRY,
	&"sprint": CombatInput.Press.SPRINT,
	&"jump": CombatInput.Press.JUMP,
	&"interact": CombatInput.Press.INTERACT,
	&"finish": CombatInput.Press.FINISH,
	&"ritual": CombatInput.Press.RITUAL,
	&"skill_1": CombatInput.Press.SKILL_1,
	&"skill_2": CombatInput.Press.SKILL_2,
	&"skill_3": CombatInput.Press.SKILL_3,
	&"skill_4": CombatInput.Press.SKILL_4,
	&"skill_5": CombatInput.Press.SKILL_5,
	&"swap_weapon": CombatInput.Press.SWAP,
	&"focus": CombatInput.Press.FOCUS,
	&"kick": CombatInput.Press.KICK,
	&"grapple": CombatInput.Press.GRAPPLE,
	&"throw_weapon": CombatInput.Press.THROW,
}
const KEYS: Dictionary[StringName, Key] = {
	&"move_forward": KEY_W, &"move_back": KEY_S, &"move_left": KEY_A, &"move_right": KEY_D,
	&"attack_heavy": KEY_R, &"dodge": KEY_SPACE, &"parry": KEY_Q, &"sprint": KEY_SHIFT, &"jump": KEY_F,
	&"toggle_camera": KEY_V, &"reset_training": KEY_T, &"toggle_help": KEY_H, &"release_mouse": KEY_ESCAPE,
	&"interact": KEY_E, &"finish": KEY_G, &"ritual": KEY_B, &"invite": KEY_Y, &"evidence": KEY_J, &"surrender": KEY_U, &"toggle_build": KEY_O, &"build_stuff": KEY_L, &"dismantle": KEY_P,
	&"toggle_bag": KEY_I,
	&"trade": KEY_T, &"craft": KEY_C, &"toggle_map": KEY_M, &"quick_heal": KEY_5, &"quick_stamina": KEY_6,
	&"skill_1": KEY_1, &"skill_2": KEY_2, &"skill_3": KEY_3, &"skill_4": KEY_4, &"skill_5": KEY_X,
	&"swap_weapon": KEY_TAB, &"focus": KEY_Z, &"toggle_path": KEY_K,
	&"dummy_fight": KEY_F1, &"dummy_still": KEY_F2, &"dummy_guard": KEY_F3, &"dummy_swing": KEY_F4,
	&"next_class": KEY_C, &"next_mastery": KEY_M, &"next_weapon": KEY_F5,
	&"kick": KEY_CTRL, &"grapple": KEY_N, &"throw_weapon": KEY_7, &"gait": KEY_8, &"party": KEY_9, &"sign": KEY_0, &"ride": KEY_QUOTELEFT,
}
const MOUSE: Dictionary[StringName, MouseButton] = {
	&"attack_light": MOUSE_BUTTON_LEFT, &"block": MOUSE_BUTTON_RIGHT, &"attack_heavy": MOUSE_BUTTON_MIDDLE,
	&"grapple": MOUSE_BUTTON_XBUTTON1, &"throw_weapon": MOUSE_BUTTON_XBUTTON2,
	&"zoom_in": MOUSE_BUTTON_WHEEL_UP, &"zoom_out": MOUSE_BUTTON_WHEEL_DOWN,
}

## Fizik adımından kısa basışlar kaybolmasın diye bir sonraki adıma kadar tutulur.
var _latched := 0


static func register_actions() -> void:
	for action in KEYS:
		var event := InputEventKey.new()
		event.physical_keycode = KEYS[action]
		_bind(action, event)
	for action in MOUSE:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE[action]
		_bind(action, event)


func _enter_tree() -> void:
	register_actions()


func _unhandled_input(event: InputEvent) -> void:
	for action in PRESSES:
		if event.is_action_pressed(action):
			_latched |= PRESSES[action]


## Hareket ekrana göredir; bakış yönünü kamera düzeneği yalnızca bir açı olarak verir (4.1-4).
func read(screen_yaw: float, aim_yaw: float) -> CombatInput:
	var input := CombatInput.new()
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var move := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, screen_yaw)
	input.move = Vector2(move.x, move.z)
	input.aim_yaw = aim_yaw
	input.buttons = _latched
	_latched = 0
	for action in PRESSES:
		if Input.is_action_pressed(action):
			input.buttons |= PRESSES[action]
	return input


static func _bind(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
