class_name Steering
extends RefCounted
## Engellerin çevresinden dolanarak bir noktaya yürüme. Yol araması yoktur; yakındaki engeli açık yanından geçer.

const EVERY := 6
const AHEAD := 1.8

var _wait := 0
var _detour := 0.0
var _side := 1.0


## Hedefe yürür; önü kapalıysa engelin açık yanından dolanır.
func walk(input: CombatInput, me: FighterState, goal: Vector3, stop_at: float, pace: float, arena: CombatArena) -> void:
	var flat := Vector2(goal.x - me.position.x, goal.z - me.position.z)
	if flat.length() <= stop_at:
		return
	_wait -= 1
	if _wait <= 0:
		_wait = EVERY
		_detour = _find_detour(me, flat, arena)
	var way := flat.normalized().rotated(_detour)
	input.move = way * pace
	input.aim_yaw = atan2(-way.x, -way.y)


func _find_detour(me: FighterState, flat: Vector2, arena: CombatArena) -> float:
	var ahead := minf(AHEAD, flat.length())
	for turn: float in [0.0, 0.6, 1.1, 1.5, 1.9, -0.6, -1.1, -1.5, -1.9]:
		# Dolanmaya başladığı yanı bitene dek bırakmaz; yoksa engelin önünde gidip gelir.
		var angle := turn * _side
		var way := flat.normalized().rotated(angle)
		var side := Vector3(-way.y, 0, way.x) * BodyZones.RADIUS
		var from := me.position + Vector3.UP * 0.7
		var to := from + Vector3(way.x, 0, way.y) * ahead
		if arena.first_hit(from + side, to + side) == null and arena.first_hit(from - side, to - side) == null:
			if turn < 0.0:
				_side = -_side
			return angle
	_side = -_side
	return PI * 0.5 * _side
