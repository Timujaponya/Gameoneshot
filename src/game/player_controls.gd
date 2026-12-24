class_name PlayerControls
extends Node
## Klavye ve fareyi CombatInput'a çevirir. Hangi tuşun hangi iş olduğunu Keybinds bilir.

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
	&"seize": CombatInput.Press.SEIZE,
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

## Fizik adımından kısa basışlar kaybolmasın diye bir sonraki adıma kadar tutulur.
var _latched := 0


func _enter_tree() -> void:
	Keybinds.apply()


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
