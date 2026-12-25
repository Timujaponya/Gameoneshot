class_name CreatureBrain
extends RefCounted
## Yaratığın kararları (B18): fark etme, kovalama, saldırı, yuvaya dönme. Oyuncuyla aynı CombatInput'u
## üretir, kural ayrıcalığı yoktur. Saldırı sırası sabittir ki oyuncu okuyabilsin.

const Action := FighterState.Action
const Press := CombatInput.Press
const PRESSES: Dictionary[String, int] = {"light": Press.LIGHT, "heavy": Press.HEAVY, "special": Press.SPECIAL}
const STRIKES := Press.LIGHT | Press.HEAVY | Press.SPECIAL
const WANDER_RADIUS := 3.0
## Kuşatanların, öndeki arkadaşına göre hedefin çevresindeki yerleri.
const FLANKS: Array[float] = [1.9, -1.9, PI]
## Çevrede bir adımda aranan en geniş açı; kestirmeden hedefin içinden geçmez.
const FLANK_STEP := 0.6
## Kuşatma, hedefe bu kadar yaklaşınca başlar.
const FLANK_FROM := 6.0

class Member:
	## Yaratığın arkadaşlarına görünen yanı. Beyinler birbirini tutmaz; tutsalar bellekte kalırlardı.
	var body: FighterState
	var target_id := -1
	## Hedefine saldırmaya karar verdi; yalnızca bakan değil.
	var is_angry := false

	func is_standing() -> bool:
		return body != null and not body.is_down()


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
## Aynı yuvanın ayaktaki öteki yaratıkları (band).
var mates: Array[Member] = []
var me_as_mate := Member.new()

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

# Türün huyu (B18: tür, açlık, korku, bölgesellik); yazmayan türde işlemez.
## Canı bu payın altına inen yalnız yaratık bir kez kaçar.
var _fear_below := 0.0
var _fear_ticks := 0
var _has_fled := false
## Yaralı ava karşı duraklamasının payı; kan kokusu almayanda 1.
var _blood_pause := 1.0
var _blood_from := 0.0
## Arkadaşının gördüğünü bu uzaklıktan o da öğrenir.
var _call_range := 0.0
var _flanks := false
## Yabancıya önce bakar: bu kadar yaklaşmadan ve süre dolmadan saldırmaz.
var _warn_range := 0.0
var _warn_ticks := 0
var _warned := 0
var _is_angry := false
## Canı bu payın altındayken sırası ve duraklaması değişir.
var _rage_below := 0.0
var _rage_pattern: Array = []
var _rage_pause := 0
var _is_raging := false
## Arkadaşının düştüğünü gören, canı ne olursa olsun öfkeli sırasına geçer.
var _avenges := false
var _is_avenging := false
var _guard_ticks := 0
var _heavy_range := 0.0
## Hareket -> başladığı uzaklık [en az, en çok]; daha yakındaki hedefe o hareketi atlar.
var _ranges: Dictionary[String, Vector2] = {}
## Okçunun durmak istediği uzaklık, [en az, en çok]; yakın dövüşende sıfır.
var _shot_range := Vector2.ZERO
var _aim_ticks := 0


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
	var trait_of := func(key: String, other: float) -> float: return balance.num(path + key) if balance.has_value(path + key) else other
	_fear_below = trait_of.call("fear_below", 0.0)
	_fear_ticks = CombatRules.to_ticks(trait_of.call("fear_s", 0.0))
	_blood_pause = trait_of.call("blood_pause", 1.0)
	_blood_from = trait_of.call("blood_from", 0.0)
	_call_range = trait_of.call("call_range", 0.0)
	_flanks = balance.has_value(path + "flanks")
	_warn_range = trait_of.call("warn_range", 0.0)
	_warn_ticks = CombatRules.to_ticks(trait_of.call("warn_s", 0.0))
	_guard_ticks = CombatRules.to_ticks(trait_of.call("guard_s", 0.0))
	_heavy_range = trait_of.call("heavy_range", _strike_range)
	_aim_ticks = CombatRules.to_ticks(trait_of.call("aim_s", 0.0))
	if balance.has_value(path + "rage_below"):
		_rage_below = balance.num(path + "rage_below")
		_rage_pattern = balance.list(path + "rage_pattern")
		_rage_pause = CombatRules.to_ticks(balance.num(path + "rage_pause_s"))
	_avenges = balance.has_value(path + "avenges")
	if balance.has_value(path + "ranges"):
		for move: String in balance.keys(path + "ranges"):
			_ranges[move] = balance.num_range(path + "ranges." + move)
	if balance.has_value(path + "shot_range"):
		_shot_range = balance.num_range(path + "shot_range")


## Verilenleri birbirine tanıtır; bir yuvanın ya da akının ayaktakileri.
static func band(brains: Array[CreatureBrain]) -> void:
	for one in brains:
		one._mourn()
		one.mates.clear()
		for other in brains:
			if other != one:
				one.mates.append(other.me_as_mate)


func _mourn() -> void:
	if _avenges and mates.any(func(mate: Member) -> bool: return mate.body != null and mate.body.is_down()):
		_is_avenging = true


func think(me: FighterState, def: FighterDef, players: Array[FighterState], arena: CombatArena,
		may_strike: bool = true) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	me_as_mate.body = me
	me_as_mate.target_id = -1
	me_as_mate.is_angry = false
	if me.is_down():
		return input
	var is_hurt := me.health < _health
	_health = me.health
	if is_hurt:
		_is_angry = true
		_lose_heart(me, def, players)
	if _flee_ticks > 0 and _has_fled:
		_flee(input, me, arena)
		return input
	var target := _choose_target(me, players, arena, is_hurt)
	if target == null:
		if is_hurt:
			_run_from_perch(me, players, arena)
		if _flee_ticks > 0:
			_flee(input, me, arena)
			return input
		_stroll(input, me, arena)
		return input
	me_as_mate.target_id = target.id
	me_as_mate.is_angry = not _is_warning(me, target)
	if not me_as_mate.is_angry:
		var gap := target.position - me.position
		input.aim_yaw = atan2(-gap.x, -gap.z)
	elif _shot_range != Vector2.ZERO:
		_shoot(input, me, def, target, arena, may_strike)
	else:
		_fight(input, me, def, target, arena, may_strike)
	return input


func _flee(input: CombatInput, me: FighterState, arena: CombatArena) -> void:
	_flee_ticks -= 1
	var away := (me.position - _flee_from).normalized()
	steering.walk(input, me, me.position + away * 8.0, 0.5, 1.0, arena)
	input.buttons |= Press.SPRINT


## Korku (B18): ağır yaralı ve yanında arkadaşı kalmamış ürkek yaratık bir süre kaçar, sonra döner. Bir canında bir kez olur.
func _lose_heart(me: FighterState, def: FighterDef, players: Array[FighterState]) -> void:
	if _has_fled or me.health > def.health * _fear_below or _has_friend(me):
		return
	var nearest := INF
	for s in players:
		if not s.is_down() and s.position.distance_to(me.position) < nearest:
			nearest = s.position.distance_to(me.position)
			_flee_from = Vector3(s.position.x, me.position.y, s.position.z)
	if nearest < INF:
		_has_fled = true
		_flee_ticks = _fear_ticks
		target_id = -1


func _has_friend(me: FighterState) -> bool:
	return mates.any(func(mate: Member) -> bool: return mate.is_standing() \
			and mate.body.position.distance_to(me.position) < _notice_range)


## Bölgesellik (B18): yerinden kıpırdamadan yabancıya döner. Uzaklaşanı unutur; yaklaşana, vurana ve oyalanana saldırır.
func _is_warning(me: FighterState, target: FighterState) -> bool:
	if _is_angry or _warn_ticks == 0:
		return false
	_warned += 1
	if _warned >= _warn_ticks or me.position.distance_to(target.position) < _warn_range or _is_called(me, target):
		_is_angry = true
	return not _is_angry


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
		var is_known := (s.id == target_id and (_warn_ticks == 0 or _is_angry)) or (is_hurt and distance < _notice_range) \
				or _is_called(me, s)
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
	if best == null:
		_warned = 0
		_is_angry = false
	return best


## Sürü: yanındaki arkadaşının peşinde olduğunu o da bilir.
func _is_called(me: FighterState, s: FighterState) -> bool:
	return _call_range > 0.0 and mates.any(func(mate: Member) -> bool: return mate.is_angry and mate.target_id == s.id and mate.is_standing() \
			and mate.body.position.distance_to(me.position) < _call_range)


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
	var offset := BodyShape.nearest(target, me.position) - me.position
	var distance := Vector2(offset.x, offset.z).length()
	var pattern := _pattern
	var pause := _pause_ticks
	_mourn()
	if me.health < def.health * _rage_below or _is_avenging:
		if not _is_raging:
			_is_raging = true
			_place = 0
			_wait = 0
		pattern = _rage_pattern
		pause = _rage_pause
	elif _blood_pause < 1.0 and target.worst_wound() >= _blood_from:
		pause = roundi(pause * _blood_pause)
	var move: String = pattern[_place % pattern.size()]
	var wanted := _strike_range
	if move == "special":
		wanted = _special_range
	elif move == "heavy":
		wanted = _heavy_range
	if _ranges.has(move):
		wanted = _ranges[move].y
		if distance < _ranges[move].x and me.action == Action.FREE:
			_place += 1
			return
	var flank := _flank_goal(me, target, distance) if _flanks else Vector3.INF
	if me.action == Action.STAGGER:
		_wait = maxi(_wait, pause / 2)
	elif flank != Vector3.INF:
		steering.walk(input, me, flank, 0.3, 1.0, arena)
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
		if move == "block" and not me.exhausted and me.action in [Action.FREE, Action.BLOCK]:
			input.buttons |= Press.BLOCK
		if _wait == 0 and move in ["pause", "block"]:
			_place += 1
		return
	if move == "pause":
		_wait = pause
		return
	if move == "block":
		# Kılıcı ancak menzile girince kaldırır; açık veren odur, çevresinden dolanılır ya da tekmelenir.
		if distance <= _strike_range * 1.5:
			_wait = _guard_ticks
		return
	if distance > wanted + 0.2 or me.held_buttons & STRIKES:
		return
	if absf(angle_difference(me.yaw, atan2(-offset.x, -offset.z))) > 0.6:
		return
	var can_chain := me.action == Action.ATTACK and move == "light" \
			and me.action_tick >= def.attacks[me.attack_index].cancel_recovery_tick
	if (me.action != Action.FREE or not may_strike) and not can_chain:
		return
	input.buttons = PRESSES.get(move, Press.SPECIAL)
	input.choice = def.moves.get(move, -1)
	_place += 1


## Kuşatma: önde dövüşen arkadaşı varsa hedefin yanına ya da arkasına giden yol; öndekiyse, yalnızsa ya da yerine vardıysa INF.
func _flank_goal(me: FighterState, target: FighterState, distance: float) -> Vector3:
	if me.action != Action.FREE or distance > FLANK_FROM:
		return Vector3.INF
	# Sıra savaşçı numarasıyladır ki her adımda yer değiştirmesinler.
	var ids: PackedInt32Array = [me.id]
	var lead := me
	for mate in mates:
		if mate.target_id == target.id and mate.is_standing() and mate.body.position.distance_to(target.position) < FLANK_FROM:
			ids.append(mate.body.id)
			if mate.body.id < lead.id:
				lead = mate.body
	if lead == me:
		return Vector3.INF
	ids.sort()
	var front := lead.position - target.position
	var now := me.position - target.position
	var bearing := atan2(now.x, now.z)
	var turn := angle_difference(bearing, atan2(front.x, front.z) + FLANKS[(ids.find(me.id) - 1) % FLANKS.size()])
	if absf(turn) < 0.45:
		return Vector3.INF
	bearing += clampf(turn, -FLANK_STEP, FLANK_STEP)
	return target.position + Vector3(sin(bearing), 0, cos(bearing)) * maxf(_strike_range, minf(distance, _strike_range * 1.6))


## Okçu: uzak durur, gerer, oyuncunun durduğu yere atar. Önünü almaz ve düşey nişanı düzeltmez; yana yürüyen kurtulur (9.10).
## Dibine girene yayıyla vurup geri çekilir.
func _shoot(input: CombatInput, me: FighterState, def: FighterDef, target: FighterState, arena: CombatArena, may_strike: bool) -> void:
	var offset := target.position - me.position
	var distance := Vector2(offset.x, offset.z).length()
	var eye := Vector3.UP * BodyZones.EYE_HEIGHT
	var is_open := arena.first_hit(me.position + eye, target.position + eye, true) == null
	if me.action != Action.DRAW and distance < _shot_range.x:
		steering.walk(input, me, me.position - offset.normalized() * 4.0, 0.5, 1.0, arena)
	elif distance > _shot_range.y or not is_open:
		steering.walk(input, me, target.position, _strike_range, 1.0, arena)
		if distance > _shot_range.y * 1.5:
			return
	if is_open:
		input.aim_yaw = atan2(-offset.x, -offset.z)
	if me.action == Action.DRAW:
		if me.action_tick < _aim_ticks:
			input.buttons |= Press.LIGHT
		else:
			_wait = _pause_ticks
		return
	if _wait > 0:
		_wait -= 1
		return
	if me.action != Action.FREE or not may_strike or me.held_buttons & STRIKES or not is_open \
			or absf(angle_difference(me.yaw, input.aim_yaw)) > 0.3:
		return
	if distance <= _strike_range:
		input.buttons = Press.HEAVY
		_wait = _pause_ticks
	elif distance <= _shot_range.y:
		input.buttons = Press.LIGHT
