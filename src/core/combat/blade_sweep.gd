class_name BladeSweep
extends RefCounted
## Kılıcın bir adımda süpürdüğü alanın vücut bölgeleriyle kesişimi (9.11, B2 Fiziksel isabet).

const SUBSTEPS := 6
## Kılıcın engele bu kadar girmesi sıyırma sayılır, saldırıyı durdurmaz.
const WALL_TOLERANCE := 0.08

class Contact:
	var target: FighterState
	var zone: int
	var point: Vector3
	## Vuruş yönü ile yüzeyin iç dikmesi arasındaki açının kosinüsü (9.27 açı bandı).
	var facing_cos: float


class Result:
	var contacts: Array[Contact] = []
	var wall_point: Variant = null


## Yerel uzayda kılıcın kabza ve uç noktası.
static func blade_points(pose: Vector4, length: float) -> PackedVector3Array:
	var flat := Vector3(-sin(pose.x), 0, -cos(pose.x))
	var hand := flat * pose.w + Vector3.UP * pose.z
	return [hand, hand + (flat * cos(pose.y) + Vector3.UP * sin(pose.y)) * length]


## Saldıranın önceki ve şimdiki yeri arasında, aktif evrenin [t0, t1] dilimini tarar.
static func sweep(attacker: FighterState, from_position: Vector3, from_yaw: float, def: FighterDef,
		t0: float, t1: float, targets: Array[FighterState], arena: CombatArena,
		scales: Dictionary[int, float] = {}) -> Result:
	var result := Result.new()
	var attack := def.attacks[attacker.attack_index]
	var near: Array[FighterState] = []
	for target in targets:
		var reach := def.blade_length * def.scale + 2.0 * maxf(def.scale, scales.get(target.id, 1.0))
		if target.id != attacker.id and not target.is_down() and not attacker.hit_ids.has(target.id) \
				and target.position.distance_to(attacker.position) < reach:
			near.append(target)

	var deepest: Dictionary[int, float] = {}
	var entry_cos: Dictionary[Vector2i, float] = {}
	var found: Dictionary[int, Contact] = {}
	# Hedef tarama boyunca kıpırdamaz; bölgelerinin dünyadaki yeri bir kez hesaplanır.
	var bodies: Array[PackedVector3Array] = []
	for target in near:
		bodies.append(_body(target, scales.get(target.id, 1.0)))
	var previous: PackedVector3Array = []
	for i in SUBSTEPS + 1:
		var part := float(i) / SUBSTEPS
		var origin := from_position.lerp(attacker.position, part)
		var yaw := lerp_angle(from_yaw, attacker.yaw, part)
		var blade := blade_points(attack.pose_at(lerpf(t0, t1, part)), def.blade_length)
		for k in 2:
			blade[k] = origin + (blade[k] * def.scale).rotated(Vector3.UP, yaw)
		# Gövdeden kabzaya ve uca: ince duvarın arkasından vurulamaz.
		var chest := Vector3(origin.x, blade[0].y, origin.z)
		for segment: PackedVector3Array in [PackedVector3Array([chest, blade[0]]), blade]:
			var wall: Variant = arena.first_hit(segment[0], segment[1])
			if wall != null and segment[1].distance_to(wall) > WALL_TOLERANCE:
				result.wall_point = wall
				break
		if result.wall_point != null:
			break
		if not previous.is_empty():
			for k in near.size():
				_test_target(near[k], bodies[k], blade, previous, def.blade_radius * def.scale, scales.get(near[k].id, 1.0), deepest, entry_cos, found)
		previous = blade
	result.contacts.assign(found.values())
	return result


## Bölge kapsüllerinin alt ve üst uçları, BodyShape.zones_of sırasıyla ikişer ikişer.
static func _body(target: FighterState, scale: float) -> PackedVector3Array:
	var ends: PackedVector3Array = []
	var perch := target.perch()
	for capsule in BodyShape.zones_of(target):
		ends.append(target.to_world(capsule[1] * scale) + perch)
		ends.append(target.to_world(capsule[2] * scale) + perch)
	return ends


static func _test_target(target: FighterState, body: PackedVector3Array, blade: PackedVector3Array, previous: PackedVector3Array,
		blade_radius: float, scale: float, deepest: Dictionary[int, float],
		entry_cos: Dictionary[Vector2i, float], found: Dictionary[int, Contact]) -> void:
	var zones := BodyShape.zones_of(target)
	for index in zones.size():
		var capsule := zones[index]
		var near := Geometry3D.get_closest_points_between_segments(blade[0], blade[1], body[index * 2], body[index * 2 + 1])
		var depth: float = capsule[3] * scale + blade_radius - near[0].distance_to(near[1])
		if depth <= 0.0:
			continue
		# Açı ilk değme anında, bölge en derin kesişimde belirlenir.
		var key := Vector2i(target.id, index)
		if not entry_cos.has(key):
			var along := clampf(blade[0].distance_to(near[0]) / blade[0].distance_to(blade[1]), 0.0, 1.0)
			entry_cos[key] = _facing_cos(near[0], near[1], near[0] - previous[0].lerp(previous[1], along))
		if depth <= deepest.get(target.id, 0.0):
			continue
		deepest[target.id] = depth
		var contact := Contact.new()
		contact.target = target
		contact.zone = capsule[0]
		contact.point = near[0]
		contact.facing_cos = entry_cos[key]
		found[target.id] = contact


## Kılıç kapsülün eksenine değiyorsa dikme belirsizdir; vuruş dik sayılır.
static func _facing_cos(on_blade: Vector3, on_axis: Vector3, motion: Vector3) -> float:
	var inward := on_axis - on_blade
	if inward.length() < 0.01 or motion.is_zero_approx():
		return 1.0
	return motion.normalized().dot(inward.normalized())
