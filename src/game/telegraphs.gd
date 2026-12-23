class_name Telegraphs
extends Node3D
## Alan saldırılarının yer işareti (9.23): kural hangi daireye vuracaksa o çizilir, her zaman en üst katmandadır (B19).

const ENEMY := Color(0.85, 0.16, 0.1)

const MARK := preload("res://assets/textures/tex_slam_mark_albedo.png")
## Görselin kenar boşluğu: halkanın dış çizgisi gerçek alanın sınırına denk gelir.
const MARK_SCALE := 1.058

var _marks: Dictionary[int, Node3D] = {}


func show_attacks(states: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef]) -> void:
	for id: int in _marks.keys():
		if not states.has(id) or not _is_winding_up(states[id], defs.get(id)):
			_marks[id].queue_free()
			_marks.erase(id)
	for id in states:
		var s := states[id]
		if not _is_winding_up(s, defs.get(id)):
			continue
		var attack := defs[id].attacks[s.attack_index]
		if not _marks.has(id):
			_marks[id] = _build(attack.area_radius)
		_marks[id].global_position = attack.area_center(s) + Vector3.UP * 0.05
		var part := clampf(float(s.action_tick) / attack.windup, 0.02, 1.0)
		_marks[id].get_node("Fill").scale = Vector3(part, 1, part)


func _is_winding_up(s: FighterState, def: FighterDef) -> bool:
	return def != null and s.action == FighterState.Action.ATTACK and s.attack_index >= 0 \
			and def.attacks[s.attack_index].is_area() and s.action_tick <= def.attacks[s.attack_index].windup


## Dış halka vurulacak alanı, içeriden büyüyen daire kalan süreyi gösterir.
func _build(radius: float) -> Node3D:
	var mark := Node3D.new()
	add_child(mark)
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE * radius * 2.0 * MARK_SCALE
	var look: StandardMaterial3D = _add(mark, ring, "Ring", 0.95).material_override
	look.albedo_texture = MARK
	look.albedo_color = Color.WHITE
	var fill := CylinderMesh.new()
	fill.top_radius = radius
	fill.bottom_radius = radius
	fill.height = 0.01
	fill.radial_segments = 48
	_add(mark, fill, "Fill", 0.3)
	return mark


func _add(parent: Node3D, mesh: Mesh, part_name: String, alpha: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = 10
	material.disable_fog = true
	material.albedo_color = Color(ENEMY, alpha)
	part.material_override = material
	parent.add_child(part)
	return part
