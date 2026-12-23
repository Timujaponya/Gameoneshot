extends TestCase
## Aynı mantık gerçek UDP üzerinden (127.0.0.1): bağlanma, girdi, kopma.

const PORT := 24999


func test_two_clients_over_udp() -> void:
	var balance := tree.root.get_node("Balance")
	var host := EnetTransport.host(PORT, 4, 2.0)
	check(host != null, "sunucu %d kapısını açamadı" % PORT)
	if host == null:
		return
	var server := MatchServer.new(host, balance, RegionLayouts.Map.TRAINING)
	var dice := RandomNumberGenerator.new()
	var clients: Array[MatchClient] = []
	for i in 2:
		clients.append(MatchClient.new(EnetTransport.join("127.0.0.1", PORT, 2.0), balance))
		clients[i].character_needed.connect(func(_problem: int) -> void: clients[i].create(CharacterSheet.random(balance, dice)))
	var step := func(amount: int, move: Vector2) -> void:
		for i in amount:
			await tree.physics_frame
			var now := Time.get_ticks_msec() / 1000.0
			server.tick(now)
			for client in clients:
				if client.receive(now):
					var input := CombatInput.new()
					input.move = move
					client.advance(input, now)
	for i in 300:
		await step.call(1, Vector2.ZERO)
		if clients.all(func(c: MatchClient) -> bool: return c.shown.size() == 2):
			break
	check_eq(server.player_count(), 2, "bağlanan oyuncu")
	check_eq(clients[0].shown.size(), 2, "görülen savaşçı")
	var before := clients[0].shown[clients[0].id].position
	await step.call(40, Vector2(1, 0))
	await step.call(40, Vector2.ZERO)
	var me := clients[0].shown[clients[0].id].position
	check(me.distance_to(before) > 1.0, "yürümedi")
	check(me.distance_to(server.world.fighters[clients[0].id].position) < 0.05, "sunucuyla yer farkı")
	check(me.distance_to(clients[1].shown[clients[0].id].position) < 0.05, "diğer ekranla yer farkı")

	clients.pop_back().close()
	await step.call(30, Vector2.ZERO)
	check_eq(server.player_count(), 1, "ayrılınca oyuncu")
	var closed := [false]
	clients[0].disconnected.connect(func() -> void: closed[0] = true)
	server.close()
	for i in 60:
		await tree.physics_frame
		clients[0].receive(0.0)
	check(closed[0], "sunucu kapanınca istemciye haber gelmedi")
