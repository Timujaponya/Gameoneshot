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
	message.objects = [_corpse()]
	return message


func _corpse() -> WorldObject:
	var catalog := ItemCatalog.shared(balance)
	var corpse := WorldObject.new()
	corpse.id = 40000
	corpse.kind = WorldObject.Kind.CORPSE
	corpse.owner_id = B
	corpse.position = Vector3(1, 2, 3)
	corpse.items = [Item.create(catalog.by_key("steel_sword"), 0.6), Item.create(catalog.by_key("bandage"))]
	return corpse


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
	var got := NetCodec.read_snapshot(NetCodec.snapshot(sent), ItemCatalog.shared(balance), AbilityBook.shared(balance))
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


func test_objects_and_belongings_round_trip() -> void:
	var catalog := ItemCatalog.shared(balance)
	var object := NetCodec.read_snapshot(NetCodec.snapshot(_snapshot()), catalog, AbilityBook.shared(balance)).objects[0]
	check_eq([object.id, object.kind, object.owner_id, object.position], [40000, WorldObject.Kind.CORPSE, B, Vector3(1, 2, 3)], "nesne")
	check_eq([object.items.size(), object.items[0].def.key], [2, "steel_sword"], "içindekiler")
	var player := WorldPlayer.new()
	player.bound = 1
	player.money = 123456
	player.inventory = Inventory.new(Vector2i(8, 6))
	player.inventory.fill_with(FighterDef.starter_gear(balance, "player"))
	var helm := Item.create(catalog.by_key("warden_helm"), 0.4)
	helm.quality = 2
	helm.is_insured = true
	helm.cell = Vector2i(5, 3)
	player.inventory.bag.append(helm)
	var bytes := NetCodec.belongings(player)
	var got := NetCodec.read_belongings(bytes, catalog)
	check_eq([got.bound, got.worn[0].def.key, got.worn[1], got.bag[0].def.key], [1, "worn_sword", null, "warden_helm"], "envanter")
	check_near(got.bag[0].durability, 0.4, "sağlamlık", 0.01)
	check_eq([got.money, got.bag[0].quality, got.bag[0].is_insured, got.bag[0].is_starter, got.bag[0].cell],
			[123456, 2, true, false, Vector2i(5, 3)], "eşyanın gerisi")
	check(got.worn[0].is_starter, "başlangıç takımı işareti")
	for size in bytes.size():
		check(NetCodec.read_belongings(bytes.slice(0, size), catalog) == null, "kesik envanter: %d" % size)
	check(NetCodec.read_action(PackedByteArray([NetCodec.Kind.ACTION, 255, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0])) == null, "bilinmeyen iş")


func test_opponent_stamina_is_not_sent() -> void:
	b.stamina = 12.0
	b.poise_taken = 30.0
	var got := NetCodec.read_snapshot(NetCodec.snapshot(_snapshot()), ItemCatalog.shared(balance), AbilityBook.shared(balance))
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
		check(NetCodec.read_snapshot(snapshot.slice(0, size), ItemCatalog.shared(balance), AbilityBook.shared(balance)) == null, "kesik durum kabul edildi: %d" % size)
	var batch := _batch()
	for size in batch.size():
		var got := NetCodec.read_input_batch(batch.slice(0, size))
		check(got == null or got.commands.size() < 3, "kesik girdi kabul edildi: %d" % size)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var layout := RegionLayouts.vale()
	for i in 300:
		var junk: PackedByteArray = []
		for k in random.randi_range(0, 200):
			junk.append(random.randi_range(0, 255))
		NetCodec.read_snapshot(junk, ItemCatalog.shared(balance), AbilityBook.shared(balance))
		NetCodec.read_welcome(junk)
		NetCodec.read_hello(junk)
		NetCodec.read_action(junk)
		NetCodec.read_belongings(junk, ItemCatalog.shared(balance))
		NetCodec.read_stall(junk, layout, ItemCatalog.shared(balance))
		NetCodec.read_trade(junk, ItemCatalog.shared(balance))
		NetCodec.read_notes(junk)
		var got := NetCodec.read_input_batch(junk)
		if got:
			for one in got.commands:
				check(one.input.move.is_finite() and is_finite(one.input.aim_yaw), "sonlu olmayan girdi")
