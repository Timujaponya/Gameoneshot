class_name DummyBrain
extends RefCounted
## Antrenman kuklasının kararları. Oyuncuyla aynı CombatInput'u üretir, kural ayrıcalığı yoktur.
## Hareket sırası sabittir: oyuncu öğrenip okuyabilsin diye rastgelelik kullanılmaz.

enum Mode { FIGHT, STILL, GUARD, SWING }

const Action := FighterState.Action
const Press := CombatInput.Press
const FIGHT_PATTERN: Array[StringName] = [&"light", &"light", &"pause", &"heavy", &"pause", &"guard",
		&"light", &"light", &"light", &"pause", &"pause", &"heavy", &"guard", &"parry", &"pause"]

var mode := Mode.FIGHT
var home := Vector3.ZERO
var _place := 0
var _wait := 0
var _notice_range := 0.0
var _strike_range := 0.0
var _keep_range := 0.0
var _pause_ticks := 0
var _guard_ticks := 0


func _init(balance: Node, home_position: Vector3) -> void:
	home = home_position
	_notice_range = balance.num("dummy_brain.notice_range")
	_strike_range = balance.num("dummy_brain.strike_range")
	_keep_range = balance.num("dummy_brain.keep_range")
	_pause_ticks = CombatRules.to_ticks(balance.num("dummy_brain.pause_s"))
	_guard_ticks = CombatRules.to_ticks(balance.num("dummy_brain.guard_s"))


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_place = 0
	_wait = _pause_ticks


func think(me: FighterState, foe: FighterState) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	if me.is_down():
		return input
	var active := mode != Mode.STILL and not foe.is_down() \
			and foe.position.distance_to(home) <= _notice_range
	if not active:
		_walk_to(input, me, home, 0.15)
		return input
	var offset := BodyShape.nearest(foe, me.position) - me.position
	input.aim_yaw = atan2(-offset.x, -offset.z)
	if mode == Mode.GUARD:
		input.buttons = Press.BLOCK
		return input
	_walk_to(input, me, foe.position, _strike_range)
	input.aim_yaw = atan2(-offset.x, -offset.z)
	var flat := Vector2(offset.x, offset.z)
	if flat.length() < _keep_range:
		input.move = -flat.normalized()
	if me.action == Action.STAGGER:
		_wait = _pause_ticks / 2
		return input
	if _wait > 0:
		_wait -= 1
		if mode == Mode.FIGHT and _current() == &"guard":
			input.buttons = Press.BLOCK
		if _wait == 0:
			_place += 1
		return input
	if flat.length() > _strike_range + 0.25:
		return input
	_act(input, me)
	return input


func _act(input: CombatInput, me: FighterState) -> void:
	var move := _current()
	match move:
		&"pause":
			_wait = _pause_ticks
		&"guard":
			_wait = _guard_ticks
		_:
			# Önceki eylem bitmeden (zincirde toparlanma açılmadan) sıradaki tuşa basılmaz.
			if me.action != Action.FREE or me.held_buttons != 0:
				return
			var buttons: Dictionary[StringName, int] = {
				&"light": Press.LIGHT, &"heavy": Press.HEAVY, &"parry": Press.PARRY,
			}
			input.buttons = buttons[move]
			_place += 1


func _current() -> StringName:
	if mode == Mode.SWING:
		return &"light" if _place % 2 == 0 else &"pause"
	return FIGHT_PATTERN[_place % FIGHT_PATTERN.size()]


func _walk_to(input: CombatInput, me: FighterState, goal: Vector3, stop_at: float) -> void:
	var offset := goal - me.position
	var flat := Vector2(offset.x, offset.z)
	if flat.length() > stop_at:
		input.move = flat.normalized() * minf(1.0, (flat.length() - stop_at) * 4.0)
		input.aim_yaw = atan2(-offset.x, -offset.z)
