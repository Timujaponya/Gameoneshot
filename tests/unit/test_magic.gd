extends AbilityCase
## Büyünün görüntüsü (B2 Okunabilirlik, B3, B19; S.A1): çizilen yer kuralın yeridir, kalabalıkta süs azalır, iz kalmaz.

const DT := CombatRules.DT

var magic: MagicViews
var views: Dictionary[int, FighterView] = {}


func before_each() -> void:
	super()
	magic = MagicViews.new()
	magic.player_id = A
	magic.arena = world.arena
	tree.root.add_child(magic)
	views = {}
	for id in world.fighters:
		var view := FighterView.for_kind(world.defs[id].kind, Color.WHITE)
		tree.root.add_child(view)
		view.setup(world.defs[id])
		view.global_position = world.fighters[id].position
		view.rotation.y = world.fighters[id].yaw
		views[id] = view


func after_each() -> void:
	magic.free()
	for id in views:
		views[id].free()
	Settings.current = Settings.new()


func _show(delta: float = DT) -> void:
	for id in views:
		views[id].global_position = world.fighters[id].position
		views[id].rotation.y = world.fighters[id].yaw
	magic.show_magic(world.fighters, views, rules, world.projectiles, world.fields, func(id: int) -> bool: return id == A, delta)


## Yeteneği elle başlatır; sınıfı ve silahı sınanan şey değildir.
func _cast(s: FighterState, key: String) -> AbilityDef:
	var ability := book.by_key(key)
	s.start(FighterState.Action.CAST, ability.total())
	s.cast_id = ability.id
	if ability.windup == 0:
		_tell(s, ability)
	return ability


func _tell(s: FighterState, ability: AbilityDef) -> void:
	var event := CombatEvent.create(Type.CAST, s.id, s.position)
	event.ability = ability.id
	_draw_event(event)


## CombatStage._play_events'in büyüyle ilgili kısmı.
func _draw_event(event: CombatEvent) -> void:
	magic.show_event(event, book)
	if event.type == Type.CAST:
		var ability := book.by_id(event.ability)
		if ability.shape == AbilityDef.Shape.AREA and not ability.is_channel():
			magic.show_area(world.fighters[event.source], ability)


func _step(ticks: int) -> void:
	for i in ticks:
		for event in world.step({A: CombatInput.new(), B: CombatInput.new()}):
			_draw_event(event)
		world.summons.clear()
		_show()


func _seals(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.material_override is ShaderMaterial and (part.material_override as ShaderMaterial).shader == MagicKit.SEAL:
			found.append(part)
	return found


func test_every_ability_plays_and_leaves_nothing_behind() -> void:
	for id in range(1, 100):
		var ability := book.by_id(id)
		if ability == null:
			continue
		world.reset_fighter(A, Vector3.ZERO, 0.0)
		world.reset_fighter(B, Vector3(0, 0, -2.5), PI)
		check(MagicLook.of(ability) != null, "%s görünüşsüz" % ability.key)
		_cast(world.fighters[A], ability.key)
		_step(ability.total() + 5)
		world.projectiles.clear()
		world.fields.clear()
		for s: FighterState in world.fighters.values():
			s.effects = Effects.none()
		for i in 40:
			_show(0.05)
		await tree.process_frame
		check_eq(magic._parts.size(), 0, "%s: biten parça" % ability.key)
		# Yalnızca süreli etkilerin ve kabarmaların kökü kalır.
		check_eq(magic.get_child_count(), 2, "%s: kalan düğüm" % ability.key)
		check_eq(magic._eruptions.get_child_count(), 0, "%s: yerde kalan" % ability.key)
		check_eq(magic._lights, 0, "%s: yanan ışık" % ability.key)


func test_erupted_pieces_rise_at_the_rule_spot_and_sink_away() -> void:
	for key: String in LookBook.section("effects", "eruptions"):
		var ability := book.by_key(key)
		var event := CombatEvent.create(CombatEvent.Type.BURST, A, Vector3(3, 0, 2))
		event.ability = ability.id
		event.power = ability.radius
		_draw_event(event)
		check_eq(magic._eruptions.get_child_count(), 1, "%s görünmedi" % key)
		var root := magic._eruptions.get_child(0) as Node3D
		check_near(root.position.distance_to(event.position), 0.0, key, 0.01)
		for stand: Node3D in root.get_children():
			check(Vector2(stand.position.x, stand.position.z).length() <= ability.radius, "%s alanının dışında" % key)
		for i in 30:
			_show(0.05)
		await tree.process_frame
		check_eq(magic._eruptions.get_child_count(), 0, "%s yerde kaldı" % key)


func test_drawn_ground_is_the_rule_area() -> void:
	# Dairenin merkezi ve yarıçapı Caster'ınkidir (9.23).
	for key: String in ["frost_nova", "earthsplitter", "thunderfall", "gale_leap", "life_wave"]:
		var s := world.fighters[A]
		world.reset_fighter(A, Vector3(1, 0, 2), 0.7)
		_show()
		var ability := book.by_key(key)
		var before := _seals(magic).size()
		magic.show_area(s, ability)
		var seals := _seals(magic)
		check_eq(seals.size(), before + 1, "%s: tek iz" % key)
		var seal: MeshInstance3D = seals[-1]
		check_near(seal.scale.x, ability.radius, "%s: yarıçap" % key, 0.01)
		var center := s.position + s.forward() * ability.offset
		check(Vector2(seal.global_position.x - center.x, seal.global_position.z - center.z).length() < 0.01, "%s: merkez" % key)
		check_near(seal.get_instance_shader_parameter(&"half_arc"), ability.half_arc, "%s: dilim" % key, 0.001)


func test_field_ring_tells_friend_from_foe_by_shape_too() -> void:
	for id: int in [A, B]:
		var field := Field.new()
		field.id = id
		field.source = id
		field.ability = book.by_key("sanctuary")
		field.position = Vector3(id * 8.0, 0, 0)
		field.left = 100
		world.fields[id] = field
	_show()
	var rings: Array[MeshInstance3D] = [magic._fields[A].get_node("Ring"), magic._fields[B].get_node("Ring")]
	check_eq([rings[0].get_instance_shader_parameter(&"is_foe"), rings[1].get_instance_shader_parameter(&"is_foe")], [0.0, 1.0], "dişli halka düşmanın")
	check(rings[0].get_instance_shader_parameter(&"edge") != rings[1].get_instance_shader_parameter(&"edge"), "renk ayrı")
	world.fields.clear()


func test_others_effects_thin_out_in_a_crowd_but_keep_their_area() -> void:
	var nova := book.by_key("frost_nova")
	var amounts: Array[float] = []
	for crowd: int in [0, MagicViews.CROWD]:
		for i in crowd:
			world.add_fighter(50 + i, world.defs[B], Vector3(3 + i, 0, 5))
		for id: int in [A, B]:
			_show()
			var old := magic.get_child_count()
			magic.show_area(world.fighters[id], nova)
			var total := 0.0
			for part in magic.get_children().slice(old):
				if part is MeshInstance3D and (part.material_override as ShaderMaterial).shader == MagicKit.MOTES:
					total += part.get_instance_shader_parameter(&"amount")
			amounts.append(total)
			check(_seals(magic).size() >= 1, "alan hep çizilir")
	check_near(amounts[0], amounts[1], "tenhada ikisi de tam", 0.1)
	check_near(amounts[2], amounts[0], "kendi efekti kalabalıkta da tam", 0.1)
	check(amounts[3] < amounts[1] * 0.5, "başkasınınki sadeleşir (B19)")


func test_beam_ends_where_the_rule_stops_it() -> void:
	var tether := book.by_key("life_tether")
	world.reset_fighter(A, Vector3.ZERO, 0.0)
	world.reset_fighter(B, Vector3(0, 0, -5), PI)
	_show()
	var end := magic._beam_end(world.fighters[A], tether, world.fighters, rules)
	check(absf(end.z + 5.0) < 0.8, "ilk savaşçıda biter: %s" % end)
	world.fighters[B].position.x = 4.0
	end = magic._beam_end(world.fighters[A], tether, world.fighters, rules)
	check_near(end.z, -tether.length, "boşta tam boy", 0.05)


func test_telegraphs_stay_on_top() -> void:
	for kind: StringName in [&"seal", &"motes", &"ribbon", &"sweep", &"shell"]:
		check(MagicKit._paint_of(kind).render_priority < 10, "%s telegraph'ın altında (B19)" % kind)


func test_low_quality_has_no_lights() -> void:
	Settings.current.quality = 0
	_show()
	magic.show_area(world.fighters[A], book.by_key("thunderfall"))
	check_eq(magic.find_children("*", "OmniLight3D", true, false).size(), 0, "sade kalitede ışık yok")


func test_status_swarms_follow_the_effects() -> void:
	var s := world.fighters[B]
	_show()
	check_eq(magic._status._shown.size(), 0, "etkisiz savaşçıda öbek yok")
	for status: Status in StatusViews.SWARMS.keys() + StatusViews.SHELLS.keys() + [Status.ROOT]:
		s.effects = Effects.none()
		s.effects[status] = 30
		_show()
		check(magic._status._shown.has(B), "%s görünmüyor" % Effects.NAMES[status])
	s.effects.fill(30)
	_show()
	var swarms := magic._status._shown[B].get_children().filter(func(part: MeshInstance3D) -> bool:
		return (part.material_override as ShaderMaterial).shader == MagicKit.MOTES)
	check_eq(swarms.size(), StatusViews.MOST_SWARMS, "üst üste yığılmaz")
	s.effects = Effects.none()
	_show()
	check_eq(magic._status._shown.size(), 0, "biten etki kalkar")
