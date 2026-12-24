extends CombatCase
## Durumun aktarılabilirliği ve adımın belirlenimciliği (PLAN 1.1, TECH.md).


func test_fields_cover_every_state_variable() -> void:
	for property: Dictionary in a.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			check(FighterState.FIELDS.has(StringName(property.name)), "FIELDS içinde yok: %s" % property.name)


func test_array_round_trip_does_not_share_data() -> void:
	a.hit_ids.append(7)
	var saved := a.to_array()
	a.hit_ids.append(8)
	var other := FighterState.new()
	other.apply_array(saved)
	check_eq(other.hit_ids, PackedInt32Array([7]), "vurulanlar")


func test_copy_takes_everything_and_shares_nothing() -> void:
	# copy() hız için alan alan yazılıdır; unutulan alan burada yakalanır.
	var filled := FighterState.new()
	for field: StringName in FighterState.FIELDS:
		var value: Variant = filled.get(field)
		match typeof(value):
			TYPE_BOOL: filled.set(field, not value)
			TYPE_INT: filled.set(field, value + 1)
			TYPE_FLOAT: filled.set(field, value + 0.5)
			TYPE_VECTOR2: filled.set(field, value + Vector2.ONE)
			TYPE_VECTOR3: filled.set(field, value + Vector3.ONE)
			_:
				value.resize(value.size() + 1)
				filled.set(field, value)
	var copied := filled.copy()
	for field: StringName in FighterState.FIELDS:
		check_eq(copied.get(field), filled.get(field), "kopyalanmayan alan: %s" % field)
		var value: Variant = filled.get(field)
		if typeof(value) >= TYPE_ARRAY:
			value.resize(value.size() + 1)
			filled.set(field, value)
			check(copied.get(field).size() != filled.get(field).size(), "paylaşılan alan: %s" % field)


func test_same_inputs_give_same_result() -> void:
	var results: Array = []
	for attempt in 2:
		setup(1.6)
		for i in 600:
			# Her türden eylemi karıştıran ama iki koşuda aynı olan girdi.
			var pick := 1 << ((i / 40) % 7)
			var input := command(pick if i % 40 < 4 else 0, Vector2.from_angle(i * 0.1) * 0.3, sin(i * 0.05) * 0.3)
			run(1, input, command(Press.LIGHT if i % 50 == 0 else 0, Vector2.ZERO, PI))
		results.append([a.to_array(), b.to_array()])
	check_eq(results[0], results[1], "iki koşu")
	check(count(Type.HIT) > 0, "karşılaştırma dövüş içermiyor")


func test_replay_from_saved_state_matches() -> void:
	run(12, command(Press.LIGHT, Vector2(0, -1)))
	var saved := [a.to_array(), b.to_array()]
	run(60, command(Press.BLOCK, Vector2(1, 0), 0.4))
	var expected := [a.to_array(), b.to_array()]
	a.apply_array(saved[0])
	b.apply_array(saved[1])
	run(60, command(Press.BLOCK, Vector2(1, 0), 0.4))
	check_eq([a.to_array(), b.to_array()], expected, "geri sarılan durum")
