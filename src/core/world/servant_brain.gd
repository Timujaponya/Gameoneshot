class_name ServantBrain
extends RefCounted
## Çağrının kararları: efendisinin yanında durur, ona yaklaşan düşmana saldırır. Taret yerinden ok atar.
## Yaratıklarla aynı CombatInput'u üretir; kural ayrıcalığı yoktur.

const Action := FighterState.Action
const Press := CombatInput.Press
const REACH := 1.4

## Efendinin gösterdiği düşman; yoksa 0.
var order := 0

var _guard_range := 0.0
var _follow := 0.0
var _blows := 0
var _wait := 0
var _steering := Steering.new()


func _init(balance: Node) -> void:
	_guard_range = balance.num("servants.guard_range")
	_follow = balance.num("servants.follow")


func think(me: FighterState, master: FighterState, foes: Array[FighterState], world: CombatWorld) -> CombatInput:
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	var def := world.defs[me.id]
	if def.attacks.is_empty():
		if not def.is_fixed:
			_steering.walk(input, me, master.position, _follow, 1.0, world.arena)
		return input
	var around := me.position if def.is_fixed else master.position
	var foe: FighterState = world.fighters.get(order)
	if foe == null or foe.is_down() or foe.position.distance_to(master.position) > _guard_range * 2.0:
		order = 0
		foe = null
	for s in foes:
		if order != 0 or s.position.distance_to(around) > _guard_range or world.is_hidden(s) or not _sees(me, s, world.arena):
			continue
		if foe == null or s.position.distance_to(me.position) < foe.position.distance_to(me.position):
			foe = s
	if foe == null:
		if not def.is_fixed:
			_steering.walk(input, me, master.position, _follow, 1.0, world.arena)
			if me.position.distance_to(master.position) > _follow * 2.0:
				input.buttons = Press.SPRINT
		return input
	var offset := foe.position - me.position
	var aim := atan2(-offset.x, -offset.z)
	if def.shot:
		input.aim_yaw = aim
		var is_drawn := me.action == Action.DRAW and me.action_tick >= world.rules.draw_full_ticks
		var is_aimed := absf(angle_difference(me.yaw, aim)) < 0.08
		input.buttons = 0 if is_drawn and is_aimed else Press.LIGHT
		return input
	var distance := Vector2(offset.x, offset.z).length()
	var wanted := REACH + (world.defs[foe.id].scale - 1.0) * 0.6
	_steering.walk(input, me, foe.position, wanted * 0.9, 1.0, world.arena)
	if distance > wanted * 2.5:
		input.buttons = Press.SPRINT
		return input
	input.aim_yaw = aim
	_wait = maxi(0, _wait - 1)
	if distance <= wanted + 0.2 and me.action == Action.FREE and me.held_buttons & Press.LIGHT == 0 and _wait == 0 \
			and absf(angle_difference(me.yaw, aim)) < 0.5:
		_blows += 1
		# Üç vuruşta bir soluklanır ki karşısındaki okuyabilsin (B2 Okunabilirlik).
		_wait = 50 if _blows % 3 == 0 else 6
		input.buttons = Press.LIGHT
	return input


func _sees(me: FighterState, s: FighterState, arena: CombatArena) -> bool:
	var eye := Vector3.UP * 1.2
	return arena.first_hit(me.position + eye, s.position + eye, true) == null
