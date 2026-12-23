extends CombatCase
## Paket biçimi: gidip gelen değer korunur, bozuk paket sessizce reddedilir.


func _snapshot() -> NetMessages.Snapshot:
	run(25, command(Press.LIGHT, Vector2(0.3, -1)))
	var message := NetMessages.Snapshot.new()
	message.tick = 1234
	message.last_command = 77
	message.own = a
	message.others = [b]
	var numbered := NetMessages.NumberedEvent.new()
	numbered.number = 9
	numbered.tick = 1230
	numbered.event = first(Type.HIT)
	message.events = [numbered]
	return message


func _batch() -> PackedByteArray:
	var commands: Array[NetMessages.Command] = []
	for i in 3:
		var one := NetMessages.Command.new()
		one.number = 50 + i
		one.seen_tick = 40.25 + i
		one.input = command(Press.LIGHT | Press.SPRINT, Vector2(0.6, -0.5), 1.25)
		commands.append(one)
	return NetCodec.input_batch(8, commands)


func test_every_field_has_a_format() -> void:
	check_eq(NetCodec.OWN.keys(), Array(FighterState.FIELDS), "OWN ile FIELDS")


func test_snapshot_round_trip() -> void:
	var sent := _snapshot()
	var got := NetCodec.read_snapshot(NetCodec.snapshot(sent))
	check_eq([got.tick, got.last_command], [1234, 77], "başlık")
	for field in FighterState.FIELDS:
		var expected: Variant = a.get(field)
		if expected is float:
			check_near(got.own.get(field), expected, field, 0.001)
		else:
			check_eq(got.own.get(field), expected, field)
	check_eq(got.others[0].position, b.position, "rakibin yeri")
	check_eq(got.events[0].event.zone, sent.events[0].event.zone, "olay bölgesi")
	check_near(got.events[0].event.damage, sent.events[0].event.damage, "olay hasarı", 0.001)


func test_opponent_stamina_is_not_sent() -> void:
	b.stamina = 12.0
	b.poise_taken = 30.0
	var got := NetCodec.read_snapshot(NetCodec.snapshot(_snapshot()))
	check_eq([got.others[0].stamina, got.others[0].poise_taken], [0.0, 0.0], "gizli değerler")


func test_input_round_trip_equals_prediction_input() -> void:
	var got := NetCodec.read_input_batch(_batch())
	var local := NetCodec.quantized(command(Press.LIGHT | Press.SPRINT, Vector2(0.6, -0.5), 1.25))
	check_eq(got.commands.size(), 3, "girdi sayısı")
	check_eq([got.last_event, got.commands[2].number], [8, 52], "numaralar")
	check_near(got.commands[1].seen_tick, 41.25, "görülen adım")
	check_eq(got.commands[0].input.move, local.move, "hareket")
	check_eq(got.commands[0].input.aim_yaw, local.aim_yaw, "bakış")
	check_near(local.aim_yaw, 1.25, "yuvarlama", 0.0001)


func test_truncated_and_random_packets_are_refused() -> void:
	var snapshot := NetCodec.snapshot(_snapshot())
	for size in snapshot.size():
		check(NetCodec.read_snapshot(snapshot.slice(0, size)) == null, "kesik durum kabul edildi: %d" % size)
	var batch := _batch()
	for size in batch.size():
		var got := NetCodec.read_input_batch(batch.slice(0, size))
		check(got == null or got.commands.size() < 3, "kesik girdi kabul edildi: %d" % size)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 300:
		var junk: PackedByteArray = []
		for k in random.randi_range(0, 200):
			junk.append(random.randi_range(0, 255))
		NetCodec.read_snapshot(junk)
		NetCodec.read_welcome(junk)
		NetCodec.read_hello(junk)
		var got := NetCodec.read_input_batch(junk)
		if got:
			for one in got.commands:
				check(one.input.move.is_finite() and is_finite(one.input.aim_yaw), "sonlu olmayan girdi")
