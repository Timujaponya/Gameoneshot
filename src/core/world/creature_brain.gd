class_name CreatureBrain
extends RefCounted
## Yaratığın kararları (B18): fark etme, kovalama, saldırı, yuvaya dönme. Oyuncuyla aynı CombatInput'u
## üretir, kural ayrıcalığı yoktur. Saldırı sırası sabittir ki oyuncu okuyabilsin.

const Action := FighterState.Action
const Press := CombatInput.Press
const PRESSES: Dictionary[String, int] = {"light": Press.LIGHT, "heavy": Press.HEAVY, "special": Press.SPECIAL}
const STRIKES := Press.LIGHT | Press.HEAVY | Press.SPECIAL
const WANDER_RADIUS := 3.0

var home := Vector3.ZERO
## Kovalanan savaşçı; yoksa -1.
var target_id := -1
var senses: Senses
var steering := Steering.new()
## Fark etme uzaklığının mevsim çarpanı.
var hunger := 1.0
## Yuvası (muhafızda baktığı yer) uzaktaysa oraya koşar adım gider.
var hurries := false
## Göçte: home'un peşinden oyalanmadan yürür.
var marches := false

var _random: RandomNumberGenerator
var _notice_range := 0.0
var _behind_factor := 0.0
var _sprint_factor := 0.0
var _leash := 0.0
var _strike_range := 0.0
var _special_range := 0.0
var _keep_range := 0.0
var _pause_ticks := 0
var _pattern: Array = []

var _place := 0
var _wait := 0
var _health := 0.0
var _is_returning := false
var _wander := Vector3.ZERO
var _wander_wait := 0
## Ulaşamadığı yerden vuran; bir süre ondan kaçar.
var _flee_ticks := 0
var _flee_from := Vector3.ZERO


func _init(balance: Node, creature: String, home_position: Vector3, random: RandomNumberGenerator) -> void:
	home = home_position
	_wander = home
	_random = random
	var path := "creatures.%s." % creature
	_notice_range = balance.num(path + "notice_range")
	_behind_factor = balance.num(path + "behind_factor")
	_sprint_factor = balance.num(path + "sprint_factor")
	_leash = balance.num(path + "leash")
	_strike_range = balance.num(path + "strike_range")
	_special_range = balance.num(path + "special_range")
	_keep_range = balance.num(path + "keep_range")
	_pause_ticks = CombatRules.to_ticks(balance.num(path + "pause_s"))
	_pattern = balance.list(path + "pattern")


func think(me: FighterState, def: FighterDef, players: Array[FighterState], arena: CombatArena,
		may_strike: bool = true) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	if me.is_down():
		return input
	var is_hurt := me.health < _health
	_health = me.health
	var target := _choose_target(me, players, arena, is_hurt)
	if target == null:
		if is_hurt:
			_run_from_perch(me, players, arena)
		if _flee_ticks > 0:
			_flee_ticks -= 1
			var away := (me.position - _flee_from).normalized()
			steering.walk(input, me, me.position + away * 8.0, 0.5, 1.0, arena)
			input.buttons |= Press.SPRINT
			return input
		_stroll(input, me, arena)
		return input
	_fight(input, me, def, target, arena, may_strike)
	return input


func is_away(me: FighterState) -> bool:
	return target_id >= 0 or me.position.distance_to(home) > WANDER_RADIUS + 1.0


func _choose_target(me: FighterState, players: Array[FighterState], arena: CombatArena, is_hurt: bool) -> FighterState:
	if me.position.distance_to(home) > _leash:
		_is_returning = true
	elif is_hurt or me.position.distance_to(home) < WANDER_RADIUS + 1.0:
		_is_returning = false
	var best: FighterState = null
	var best_distance := INF
	for s in players:
		var distance := me.position.distance_to(s.position)
		if s.is_down() or _is_returning or s.position.distance_to(home) > _leash + _strike_range:
			continue
		# Peşine düştüğünü bırakmaz; vurulunca en yakındakine döner.
		var is_known := s.id == target_id or (is_hurt and distance < _notice_range)
		if is_hurt and s.id != target_id:
			distance *= 1.2
		elif s.id == target_id and not is_hurt:
			distance *= 0.5
		if distance < best_distance and not is_perched(s, me, arena) and (is_known or _notices(me, s, arena)):
			best = s
			best_distance = distance
	var new_id := best.id if best else -1
	if new_id != target_id:
		_place = 0
		_wait = 0
	target_id = new_id
	return best


## Kayanın ya da duvarın tepesine çıkmış olana yerden ulaşılmaz (10.10).
static func is_perched(s: FighterState, me: FighterState, arena: CombatArena) -> bool:
	return s.position.y > arena.base_height(s.position.x, s.position.z) + 1.5 and s.position.y > me.position.y + 1.5 \
			and (s.grounded or s.action == Action.CLIMB)


## Tepeden oklanan yaratık orada durup ölmez, atanın görüşünden uzaklaşır.
func _run_from_perch(me: FighterState, players: Array[FighterState], arena: CombatArena) -> void:
	var nearest := INF
	for s in players:
		if not s.is_down() and is_perched(s, me, arena) and s.position.distance_to(me.position) < nearest:
			nearest = s.position.distance_to(me.position)
			_flee_from = Vector3(s.position.x, me.position.y, s.position.z)
			_flee_ticks = 240


## Dünyanın dışında (tek başına sınanan yaratık) ışık ve ses yoktur.
func _notices(me: FighterState, s: FighterState, arena: CombatArena) -> bool:
	if senses:
		return senses.notices(me, s, _notice_range * hunger, _behind_factor, _sprint_factor)
	var reach := _notice_range
	if me.angle_to_point(s.position) > deg_to_rad(100.0):
		reach *= _behind_factor
	if s.sprinting:
		reach *= _sprint_factor
	if me.position.distance_to(s.position) > reach:
		return false
	var eye := Vector3.UP * BodyZones.EYE_HEIGHT
	return arena.first_hit(me.position + eye, s.position + eye, true) == null


func _stroll(input: CombatInput, me: FighterState, arena: CombatArena) -> void:
	if _is_returning:
		steering.walk(input, me, home, 0.5, 1.0, arena)
		return
	if marches:
		steering.walk(input, me, home, 0.5, 0.55, arena)
		return
	_wander_wait -= 1
	if _wander_wait <= 0:
		_wander_wait = _random.randi_range(150, 360)
		var angle := _random.randf_range(0.0, TAU)
		_wander = home + Vector3(cos(angle), 0, sin(angle)) * _random.randf_range(0.0, WANDER_RADIUS)
	if hurries and me.position.distance_to(home) > WANDER_RADIUS * 2.0:
		steering.walk(input, me, home, 0.5, 1.0, arena)
		return
	steering.walk(input, me, _wander, 0.5, 0.4, arena)


func _fight(input: CombatInput, me: FighterState, def: FighterDef, target: FighterState, arena: CombatArena,
		may_strike: bool) -> void:
	var offset := target.position - me.position
	var distance := Vector2(offset.x, offset.z).length()
	var move: String = _pattern[_place % _pattern.size()]
	var wanted := _special_range if move == "special" else _strike_range
	if me.action == Action.STAGGER:
		_wait = maxi(_wait, _pause_ticks / 2)
	elif distance > wanted:
		steering.walk(input, me, target.position, wanted * 0.9, 1.0, arena)
		if distance > _strike_range * 2.5 and me.stamina > def.stamina * 0.4:
			input.buttons |= Press.SPRINT
	elif distance < _keep_range:
		input.move = -Vector2(offset.x, offset.z).normalized() * 0.6
	# Dolanarak koşarken bile rakibe değil gittiği yere bakar; yaklaşınca döner.
	if distance <= wanted or not input.holds(Press.SPRINT):
		input.aim_yaw = atan2(-offset.x, -offset.z)
	if _wait > 0:
		_wait -= 1
		if _wait == 0 and move == "pause":
			_place += 1
		return
	if move == "pause":
		_wait = _pause_ticks
		return
	if distance > wanted + 0.2 or me.held_buttons & STRIKES:
		return
	if absf(angle_difference(me.yaw, atan2(-offset.x, -offset.z))) > 0.6:
		return
	var can_chain := me.action == Action.ATTACK and move == "light" \
			and me.action_tick >= def.attacks[me.attack_index].cancel_recovery_tick
	if (me.action != Action.FREE or not may_strike) and not can_chain:
		return
	input.buttons = PRESSES[move]
	_place += 1
