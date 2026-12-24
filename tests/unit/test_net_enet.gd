extends TestCase
## Aynı mantık gerçek UDP ve şifreleme üzerinden (127.0.0.1): bağlanma, girdi, kopma, sunucunun kimliği (V-41).

const PORT := 24999
const KEYS := "user://test/sunucu"


func _key(name: String = "a") -> ServerKey:
	return ServerKey.open(KEYS.path_join(name))


## Taşıyıcıyı bağlanana ya da geri çevrilene dek yürütür; [bağlandı mı, geri çevrildi mi].
func _knock(host: EnetTransport, pin: ServerPin) -> Array:
	var transport := PinnedTransport.join("127.0.0.1", PORT, 2.0, pin)
	var seen := [false, false]
	transport.peer_joined.connect(func(_peer: int) -> void: seen[0] = true)
	transport.refused.connect(func() -> void: seen[1] = true)
	for i in 300:
		await tree.physics_frame
		host.poll(0.0)
		transport.poll(0.0)
		if seen[0] or seen[1]:
			break
	transport.close()
	return seen


func test_server_identity_is_checked() -> void:
	var mine := _key()
	check_eq(ServerKey.open(KEYS.path_join("a")).code(), mine.code(), "kimlik kalıcı değil")
	var host := EnetTransport.host(PORT, 8, 2.0, mine)
	# İlk bağlanışta öğrenilen sertifika sonra aranır.
	var pin := ServerPin.new()
	check_eq(await _knock(host, pin), [true, false], "ilk bağlanış")
	check_eq(ServerKey.code_of(pin.text), mine.code(), "öğrenilen kimlik")
	check_eq(await _knock(host, ServerPin.new(pin.text)), [true, false], "bilinen sunucu")
	var other := _key("b")
	check_eq(await _knock(host, ServerPin.new("", mine.code())), [true, false], "doğru sunucu kodu")
	check_eq(await _knock(host, ServerPin.new("", other.code())), [false, true], "yanlış sunucu kodu")
	check_eq(await _knock(host, ServerPin.new(other.text, mine.code())), [true, false], "yazılan kod eskisinden üstün")
	# Bilinen sunucunun yerine geçen başka bir sunucu.
	check_eq(await _knock(host, ServerPin.new(other.text)), [false, true], "yerine geçen sunucu")
	host.close()


func test_wrong_server_codes_are_noticed() -> void:
	var code := _key().code()
	check_eq(ServerPin.clean_code(" " + code.to_lower().replace("-", "")), code, "yazım")
	var options := LaunchOptions.new()
	options.set_address("10.0.0.5:3000#" + code)
	check_eq([options.address, options.port, options.server_code, options.is_code_wrong], ["10.0.0.5", 3000, code, false], "adres")
	options.set_address("10.0.0.5#" + code.left(20))
	check(options.is_code_wrong, "eksik kod")
	for junk: String in ["", "-----BEGIN CERTIFICATE-----", "çöp", "AAA", "A===", "-----x\n@@@@\n-----y"]:
		check_eq(ServerKey.code_of(junk), "", "bozuk sertifika")


func test_one_address_cannot_take_every_seat() -> void:
	var mine := _key()
	var host := EnetTransport.host(PORT, 8, 2.0, mine, 2)
	var left := [0]
	host.peer_left.connect(func(_peer: int) -> void: left[0] += 1)
	var links: Array[PinnedTransport] = []
	for i in 3:
		links.append(PinnedTransport.join("127.0.0.1", PORT, 2.0, ServerPin.new(mine.text)))
	for i in 150:
		await tree.physics_frame
		host.poll(0.0)
		for link in links:
			link.poll(0.0)
	check_eq(left[0], 1, "fazla bağlantı")
	host.close()


func test_two_clients_over_udp() -> void:
	var balance := tree.root.get_node("Balance")
	var host := EnetTransport.host(PORT, 8, 2.0, _key())
	check(host != null, "sunucu %d kapısını açamadı" % PORT)
	if host == null:
		return
	var server := MatchServer.new(host, balance, RegionLayouts.Map.TRAINING)
	var dice := RandomNumberGenerator.new()
	var clients: Array[MatchClient] = []
	for i in 2:
		clients.append(MatchClient.new(PinnedTransport.join("127.0.0.1", PORT, 2.0, ServerPin.new()), balance))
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
