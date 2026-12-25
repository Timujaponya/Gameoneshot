class_name Telegraphs
extends Node3D
## Alan saldırılarının yer işareti (9.23): kural hangi daireye vuracaksa o çizilir, her zaman en üst katmandadır (B19).

const ENEMY := Color(0.85, 0.16, 0.1)
const FRIEND := Color(0.35, 0.65, 0.95)

const MARK := preload("res://assets/textures/tex_slam_mark_albedo.png")
## Görselin kenar boşluğu: halkanın dış çizgisi gerçek alanın sınırına denk gelir.
const MARK_SCALE := 1.058

var _marks: Dictionary[int, Node3D] = {}
## Kabarmak üzere olan yerler (AbilityDef.erupts), alan numarasıyla.
var _spots: Dictionary[int, Node3D] = {}

class Threat:
	var center := Vector3.ZERO
	var radius := 0.0
	var half_arc := PI
	var part := 0.0
	## Hücumun yolu (AttackDef.lane); alan saldırısında sıfır.
	var lane := Vector2.ZERO


## is_friend: savaşçı numarası -> dost mu. Dost işareti mavi ve sönüktür (B19).
func show_attacks(states: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef], rules: CombatRules,
		is_friend: Callable) -> void:
	var threats: Dictionary[int, Threat] = {}
	for id in states:
		var threat := _threat_of(states[id], defs.get(id), rules)
		if threat:
			threats[id] = threat
	for id: int in _marks.keys():
		if not threats.has(id) or not is_equal_approx(_marks[id].get_meta(&"radius"), threats[id].radius):
			_marks[id].queue_free()
			_marks.erase(id)
	for id in threats:
		var threat := threats[id]
		if not _marks.has(id):
			var color := FRIEND if is_friend.call(id) else ENEMY
			_marks[id] = _build(threat.radius, threat.half_arc, color) if threat.lane == Vector2.ZERO else _build_lane(threat.lane, color)
		_marks[id].global_position = threat.center + Vector3.UP * 0.05
		_marks[id].rotation.y = states[id].yaw
		if threat.lane == Vector2.ZERO:
			_marks[id].get_node("Fill").scale = Vector3(threat.part, 1, threat.part) * threat.radius
		else:
			# Dolgu hücumun gideceği yöne doğru uzar.
			_marks[id].get_node("Fill").scale = Vector3(threat.lane.x * 2.0, 1, threat.lane.y * threat.part)
			_marks[id].get_node("Fill").position.z = -threat.lane.y * threat.part * 0.5


## Kabaracak yerlerin işareti: hepsi baştan görünür, sırası gelen dolar (9.23).
func show_eruptions(fields: Dictionary[int, Field], is_friend: Callable) -> void:
	for id: int in _spots.keys():
		if not fields.has(id):
			_spots[id].queue_free()
			_spots.erase(id)
	for id in fields:
		var field := fields[id]
		if not field.ability.erupts:
			continue
		if not _spots.has(id):
			_spots[id] = _build(field.ability.burst, PI, FRIEND if is_friend.call(field.source) else ENEMY)
			_spots[id].global_position = field.position + Vector3.UP * 0.05
		var part := clampf(1.0 - float(field.arm_left) / maxf(1.0, field.ability.arm), 0.02, 1.0)
		_spots[id].get_node("Fill").scale = Vector3(part, 1, part) * field.ability.burst


## Hazırlanan alan saldırısı ya da alan yeteneği; yoksa null.
func _threat_of(s: FighterState, def: FighterDef, rules: CombatRules) -> Threat:
	var threat := Threat.new()
	if def == null:
		return null
	if s.action == FighterState.Action.ATTACK and s.attack_index >= 0:
		var attack := def.attacks[s.attack_index]
		if not (attack.is_area() or attack.crash > 0) or def.is_brawl(s.attack_index) or s.action_tick > attack.windup:
			return null
		threat.center = attack.area_center(s)
		threat.radius = attack.area_radius
		threat.part = clampf(float(s.action_tick) / attack.windup, 0.02, 1.0)
		if attack.crash > 0:
			threat.lane = attack.lane(def)
		return threat
	var ability := FighterStep.casting(s, rules)
	if ability == null or ability.shape != AbilityDef.Shape.AREA or ability.dash != 0.0 or s.action_tick > ability.windup or ability.windup == 0:
		return null
	threat.center = s.position + s.forward() * ability.offset
	threat.radius = ability.radius
	threat.half_arc = ability.half_arc
	threat.part = clampf(float(s.action_tick) / ability.windup, 0.02, 1.0)
	return threat


## Dış halka vurulacak alanı, içeriden büyüyen daire kalan süreyi gösterir.
func _build(radius: float, half_arc: float, color: Color) -> Node3D:
	var mark := Node3D.new()
	add_child(mark)
	mark.set_meta(&"radius", radius)
	var slice := MagicViews.slice(half_arc)
	if half_arc < PI or color == FRIEND:
		var alpha := 0.25 if color == ENEMY else 0.12
		_add(mark, slice, "Edge", alpha, color).scale = Vector3.ONE * radius
		_add(mark, slice, "Fill", alpha, color)
		return mark
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE * radius * 2.0 * MARK_SCALE
	var look: StandardMaterial3D = _add(mark, ring, "Ring", 0.95, color).material_override
	look.albedo_texture = MARK
	look.albedo_color = Color.WHITE if color == ENEMY else Color(FRIEND, 0.6)
	_add(mark, slice, "Fill", 0.3 if color == ENEMY else 0.15, color)
	return mark


func _build_lane(lane: Vector2, color: Color) -> Node3D:
	var mark := Node3D.new()
	add_child(mark)
	mark.set_meta(&"radius", 0.0)
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	var edge := _add(mark, strip, "Edge", 0.22 if color == ENEMY else 0.12, color)
	edge.scale = Vector3(lane.x * 2.0, 1, lane.y)
	edge.position.z = -lane.y * 0.5
	_add(mark, strip, "Fill", 0.3 if color == ENEMY else 0.15, color)
	return mark


func _add(parent: Node3D, mesh: Mesh, part_name: String, alpha: float, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 10
	material.disable_fog = true
	material.albedo_color = Color(color, alpha)
	part.material_override = material
	parent.add_child(part)
	return part
