class_name MagicViews
extends Node3D
## Yeteneklerin görüntüsü: mermiler, kurulu alanlar, ışınlar, alev ve patlamalar. Kuralın kullandığı ölçüler
## çizilir. Hepsi geçici şekildir (ASSETS_TODO.md).

const SNARE := preload("res://assets/models/prop_snare.glb")
const MINE := preload("res://assets/models/prop_mine.glb")
## Kendi modeli olan mermiler.
const SHOTS: Dictionary[String, PackedScene] = {
	"javelin": preload("res://assets/models/wpn_spear_hunting.glb"), "pinning_bolt": preload("res://assets/models/wpn_bolt.glb"),
	"ice_lance": preload("res://assets/models/prop_ice_lance.glb"), "firebomb": preload("res://assets/models/prop_fire_pot.glb"),
	"elixir_flask": preload("res://assets/models/prop_potion.glb"),
}
## Havada dönen kaplar.
const LOBBED: Array[String] = ["firebomb", "elixir_flask"]
const SIEGE_BOLT := preload("res://assets/models/prop_siege_bolt.glb")
const SIEGE_STONE := preload("res://assets/models/prop_siege_stone.glb")
const COLORS: Dictionary[String, Color] = {
	"slash": Color(0.8, 0.8, 0.78), "pierce": Color(0.75, 0.68, 0.5), "blunt": Color(0.62, 0.5, 0.36),
	"fire": Color(1.0, 0.45, 0.12), "cold": Color(0.55, 0.82, 1.0), "lightning": Color(0.85, 0.8, 1.0),
	"wind": Color(0.7, 0.88, 0.78), "essence": Color(0.62, 0.45, 0.9),
}
const HEAL := Color(0.45, 0.85, 0.5)
const FRIEND := Color(0.35, 0.65, 0.95)
const FOE := Color(0.85, 0.16, 0.1)
const NAMED: Dictionary[String, Color] = {
	"shadow_step": Color(0.35, 0.3, 0.5), "smoke": Color(0.5, 0.5, 0.52), "turret": Color(0.62, 0.5, 0.36),
	"call_wraith": Color(0.62, 0.45, 0.9), "raise_dead": Color(0.5, 0.7, 0.4), "sanctuary": HEAL, "life_wave": HEAL,
	"life_tether": HEAL, "riposte": Color(1.0, 0.86, 0.55), "venom_cut": Color(0.5, 0.75, 0.25), "break_free": Color(0.9, 0.85, 0.7),
	"shield_call": Color(0.9, 0.8, 0.45), "call_hound": Color(0.6, 0.45, 0.3), "renewal": HEAL, "plague_bolt": Color(0.45, 0.6, 0.15),
	"hush": Color(0.45, 0.25, 0.6), "shadow_gate": Color(0.35, 0.3, 0.5), "call_herald": Color(0.95, 0.88, 0.6),
	"call_demon": Color(0.75, 0.15, 0.1), "barricade": Color(0.62, 0.5, 0.36), "elixir_flask": Color(0.35, 0.75, 0.65),
}

class Puff:
	## Büyüyüp sönen halka ya da küre.
	var view: MeshInstance3D
	var age := 0.0
	var life := 0.4
	var radius := 1.0


var _shots: Dictionary[int, Node3D] = {}
var _fields: Dictionary[int, Node3D] = {}
var _streams: Dictionary[int, Node3D] = {}
var _puffs: Array[Puff] = []
var _time := 0.0


static func color_of(ability: AbilityDef) -> Color:
	if ability == null:
		return COLORS.pierce
	if NAMED.has(ability.key):
		return NAMED[ability.key]
	return COLORS[ability.hit.damage_type] if ability.hit else COLORS.essence


## is_friend: savaşçı numarası -> dost mu.
func show_magic(states: Dictionary[int, FighterState], rules: CombatRules, shots: Dictionary[int, Projectile],
		fields: Dictionary[int, Field], is_friend: Callable, delta: float) -> void:
	_time += delta
	_show_shots(shots, rules.book)
	_show_fields(fields, is_friend)
	_show_streams(states, rules)
	for puff: Puff in _puffs.duplicate():
		puff.age += delta
		var part := puff.age / puff.life
		if part >= 1.0:
			puff.view.queue_free()
			_puffs.erase(puff)
			continue
		puff.view.scale = Vector3.ONE * puff.radius * ease(part, 0.4)
		puff.view.transparency = part


func show_event(event: CombatEvent, book: AbilityBook) -> void:
	var ability := book.by_id(event.ability) if event.ability < CombatEvent.SIEGE else null
	match event.type:
		CombatEvent.Type.BURST:
			_puff(event.position + Vector3.UP * 0.3, maxf(0.6, event.power), color_of(ability), 0.45)
		CombatEvent.Type.HEALED:
			_puff(event.position + Vector3.UP * 1.0, 0.7, HEAL, 0.5)
		CombatEvent.Type.DISPELLED:
			_puff(event.position + Vector3.UP * 0.6, 0.9, color_of(ability).lerp(Color.GRAY, 0.5), 0.5)
		CombatEvent.Type.CAST:
			if ability.shape == AbilityDef.Shape.SUMMON:
				_puff(event.position + Vector3.UP * 0.2, 1.3, color_of(ability), 0.7)
			elif ability.shape == AbilityDef.Shape.SELF:
				_puff(event.position + Vector3.UP * 1.0, maxf(1.0, ability.radius), color_of(ability), 0.35)


## Tek seferlik alan yeteneğinin vurduğu yer.
func show_area(s: FighterState, ability: AbilityDef) -> void:
	var at := s.position + s.forward() * ability.offset + Vector3.UP * 0.08
	var view := _mesh(self, slice(ability.half_arc), color_of(ability), 0.55)
	view.global_position = at
	view.rotation.y = s.yaw
	_track(view, ability.radius, 0.35)
	if ability.remote:
		var bolt := CylinderMesh.new()
		bolt.top_radius = 0.05
		bolt.bottom_radius = 0.16
		bolt.height = 18.0
		var flash := _mesh(self, bolt, color_of(ability), 0.9)
		flash.global_position = at + Vector3.UP * 9.0
		_track(flash, 1.0, 0.25)


func _show_shots(shots: Dictionary[int, Projectile], book: AbilityBook) -> void:
	for id: int in _shots.keys():
		if not shots.has(id):
			_shots[id].queue_free()
			_shots.erase(id)
	for id in shots:
		var shot := shots[id]
		if not _shots.has(id):
			_shots[id] = _build_shot_of(shot, book)
		_shots[id].global_position = shot.position
		if shot.velocity.length() > 0.1:
			var up := Vector3.UP if absf(shot.velocity.normalized().y) < 0.99 else Vector3.RIGHT
			_shots[id].global_basis = Basis.looking_at(shot.velocity, up)
			if shot.item or _shots[id].has_meta(&"spins"):
				# Fırlatılan silah ve kap öne takla atar.
				_shots[id].get_child(0).rotation.x = -Time.get_ticks_msec() * 0.016


func _build_shot_of(shot: Projectile, book: AbilityBook) -> Node3D:
	if shot.item:
		var root := Node3D.new()
		add_child(root)
		var spin := Node3D.new()
		root.add_child(spin)
		var model := WeaponProps.weapon(ItemCatalog.shared(Balance).by_id(shot.item).weapon)
		if model:
			model.position.z = 0.25
			spin.add_child(model)
		return root
	return _build_siege_shot(shot.engine) if shot.engine else _build_shot(book.by_id(shot.ability))


func _build_siege_shot(engine: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	if engine - 1 == SiegeEngine.Kind.RAM:
		# Darbeyi koçbaşının kendisi gösterir.
		return root
	root.add_child((SIEGE_BOLT if engine - 1 == SiegeEngine.Kind.BALLISTA else SIEGE_STONE).instantiate())
	return root


func _build_shot(ability: AbilityDef) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var color := color_of(ability)
	if ability and SHOTS.has(ability.key):
		var model: Node3D = SHOTS[ability.key].instantiate()
		root.add_child(model)
		if ability.key == "elixir_flask":
			model.scale = Vector3.ONE * 2.2
			ModelPaint.paint(model, "mat_liquid", color)
		elif ability.key == "pinning_bolt":
			model.scale = Vector3.ONE * 1.6
		if ability.key == "ice_lance" or ability.key == "firebomb":
			ModelPaint.light_up(model, "mat_glow", 1.6)
		if ability.key in LOBBED:
			root.set_meta(&"spins", true)
			return root
		var wake := BoxMesh.new()
		wake.size = Vector3(0.02, 0.02, 1.6)
		_mesh(root, wake, color.lightened(0.4), 0.25).position.z = 1.3
		return root
	if ability == null or ability.hit.damage_type == "pierce":
		var length := 0.75 if ability == null or ability.with_weapon else 1.5
		var arrow: Node3D = ObjectViews.ARROW.instantiate()
		arrow.scale = Vector3.ONE * length / WeaponProps.ARROW_LENGTH
		root.add_child(arrow)
		var tail := BoxMesh.new()
		tail.size = Vector3(0.02, 0.02, length * 1.6)
		_mesh(root, tail, Color(0.9, 0.88, 0.8), 0.25).position.z = length * 1.2
		return root
	var core := SphereMesh.new()
	core.radius = maxf(0.13, ability.radius)
	core.height = core.radius * 2.0
	_mesh(root, core, color, 1.0)
	var trail := CylinderMesh.new()
	trail.top_radius = 0.0
	trail.bottom_radius = core.radius * 0.8
	trail.height = 1.1
	var tail := _mesh(root, trail, color, 0.4)
	tail.rotation.x = PI / 2
	tail.position.z = 0.55
	return root


func _show_fields(fields: Dictionary[int, Field], is_friend: Callable) -> void:
	for id: int in _fields.keys():
		if not fields.has(id):
			_fields[id].queue_free()
			_fields.erase(id)
	for id in fields:
		var field := fields[id]
		if not _fields.has(id):
			_fields[id] = _build_field(field.ability, is_friend.call(field.source))
			_fields[id].position = field.position
		if field.ability.hides:
			_fields[id].rotation.y = _time * 0.3
		elif field.ability.triggers:
			# Kurulmakta olan tuzak sönük durur.
			_fields[id].get_node("Ring").transparency = 0.7 if field.arm_left > 0 else 0.1 + 0.2 * sin(_time * 5.0)


func _build_field(ability: AbilityDef, is_friend: bool) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	if ability.hides:
		for i in 9:
			var angle := i * TAU / 8.0
			var away := ability.radius * 0.62 if i < 8 else 0.0
			for high: float in [0.7, 1.9]:
				var cloud := QuadMesh.new()
				cloud.size = Vector2.ONE * ability.radius * (1.5 if high < 1.0 else 1.25)
				var part := _mesh(root, cloud, Color.WHITE, 1.0)
				part.material_override = Blaze.puff(Color(color_of(ability), 0.8))
				part.position = Vector3(cos(angle) * away, high + 0.25 * (i % 3), sin(angle) * away)
		return root
	# Dost ve düşman alanı renkle ayrılır (B19).
	var ring := TorusMesh.new()
	ring.inner_radius = ability.radius - 0.08
	ring.outer_radius = ability.radius
	var edge := _mesh(root, ring, FRIEND if is_friend else FOE, 0.9)
	edge.name = "Ring"
	edge.position.y = 0.06
	if ability.hit and ability.hit.damage_type == "fire" and not ability.triggers:
		root.add_child(Blaze.over(Vector3.UP * 0.35, Vector3(ability.radius * 1.5, 0.5, ability.radius * 1.4), true))
	if ability.returns:
		# Geride kalan gölge.
		var shade := CapsuleMesh.new()
		shade.radius = 0.24
		shade.height = 1.7
		_mesh(root, shade, color_of(ability), 0.4).position.y = 0.9
	if ability.triggers:
		var trap: Node3D = (SNARE if ability.burst <= 0.0 else MINE).instantiate()
		ModelPaint.light_up(trap, "mat_glow", 1.2)
		root.add_child(trap)
	else:
		var floor_mark := _mesh(root, slice(PI), color_of(ability), 0.16)
		floor_mark.scale = Vector3.ONE * ability.radius
		floor_mark.position.y = 0.05
		(floor_mark.material_override as StandardMaterial3D).no_depth_test = true
	return root


## Süren kanalizeler: alev dilimi ve can bağı.
func _show_streams(states: Dictionary[int, FighterState], rules: CombatRules) -> void:
	for id: int in _streams.keys():
		if not states.has(id) or not _is_streaming(states[id], rules) or int(_streams[id].get_meta(&"ability")) != states[id].cast_id:
			_streams[id].queue_free()
			_streams.erase(id)
	for id in states:
		var s := states[id]
		if not _is_streaming(s, rules):
			continue
		var ability := rules.book.by_id(s.cast_id)
		if not _streams.has(id):
			_streams[id] = _build_stream(ability)
			_streams[id].set_meta(&"ability", ability.id)
		_streams[id].global_position = s.position + Vector3.UP * 1.1
		_streams[id].rotation.y = s.yaw
		if ability.shape == AbilityDef.Shape.AREA and ability.half_arc >= 1.5:
			var beat := fposmod(float(s.action_tick - ability.windup) / ability.every, 1.0)
			_streams[id].global_position = s.position + Vector3.UP * 0.1
			_streams[id].scale = Vector3.ONE * ability.radius * lerpf(0.35, 1.0, ease(beat, 0.4))
			continue
		var length := maxf(ability.length, ability.radius)
		if ability.shape == AbilityDef.Shape.BEAM:
			length = _beam_end(s, ability, states)
		for i in _streams[id].get_child_count():
			var part: Node3D = _streams[id].get_child(i)
			var along := fposmod(_time * 2.2 + i * 0.137, 1.0)
			var reach := maxf(0.0, length - 0.4) * along
			var side := (fposmod(i * 0.618, 1.0) * 2.0 - 1.0) * (reach * tan(ability.half_arc) if ability.half_arc < 1.5 else 0.08)
			part.position = Vector3(side, 0.15 * sin(i * 2.4) * along, -0.4 - reach)
			part.scale = Vector3.ONE * (0.35 + along if ability.half_arc < 1.5 else 0.8)
			if ability.hit and ability.hit.damage_type == "fire":
				(part as MeshInstance3D).material_override = Blaze.frame_at(_time, i)


## Işın ilk değdiği savaşçıda biter.
func _beam_end(s: FighterState, ability: AbilityDef, states: Dictionary[int, FighterState]) -> float:
	var end := ability.length
	for other: FighterState in states.values():
		var offset := other.position - s.position
		var along := offset.dot(s.forward())
		if other != s and not other.is_down() and along > 0.0 and (offset - s.forward() * along).length() < ability.radius + 0.35:
			end = minf(end, along)
	return end


func _is_streaming(s: FighterState, rules: CombatRules) -> bool:
	var ability := FighterStep.casting(s, rules)
	return ability != null and ability.is_channel() and ability.shape in [AbilityDef.Shape.AREA, AbilityDef.Shape.BEAM] \
			and ability.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE


func _build_stream(ability: AbilityDef) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	if ability.shape == AbilityDef.Shape.AREA and ability.half_arc >= 1.5:
		# Çevreye işleyen kanalize: her vuruşta açılan halka.
		_mesh(root, slice(PI), color_of(ability), 0.2)
		return root
	if ability.hit and ability.hit.damage_type == "fire":
		for i in 26:
			var flame := QuadMesh.new()
			flame.size = Vector2(0.9, 1.1)
			_mesh(root, flame, Color.WHITE, 1.0)
		return root
	for i in 26:
		var ball := SphereMesh.new()
		ball.radius = 0.32 if ability.half_arc < 1.5 else 0.13
		ball.height = ball.radius * 2.0
		ball.radial_segments = 10
		ball.rings = 5
		_mesh(root, ball, color_of(ability).lightened(0.25 * (i % 3) / 2.0), 0.55)
	return root


func _puff(at: Vector3, radius: float, color: Color, life: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	var view := _mesh(self, ball, color, 0.5)
	view.global_position = at
	_track(view, radius, life)


func _track(view: MeshInstance3D, radius: float, life: float) -> void:
	var puff := Puff.new()
	puff.view = view
	puff.radius = radius
	puff.life = life
	view.scale = Vector3.ONE * 0.05
	_puffs.append(puff)


## Yarıçapı 1 olan, -Z'ye bakan yatay dilim.
static func slice(half_arc: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(6, ceili(half_arc * 16.0))
	for i in steps:
		var from := lerpf(-half_arc, half_arc, float(i) / steps)
		var to := lerpf(-half_arc, half_arc, float(i + 1) / steps)
		tool.add_vertex(Vector3.ZERO)
		tool.add_vertex(Vector3(sin(from), 0, -cos(from)))
		tool.add_vertex(Vector3(sin(to), 0, -cos(to)))
	return tool.commit()


static func _mesh(parent: Node, mesh: Mesh, color: Color, alpha: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color, alpha)
	part.material_override = material
	parent.add_child(part)
	return part
