extends TestCase
## Kapı süreçleri (TECH.md Süreçler): dünya ile kapılar arasındaki hat, dağıtma, kapının ölmesi. Kapılar burada aynı
## süreçte ama gerçek hat ve gerçek şifreli bağlantı üzerinden çalışır; ayrı süreçlerle deneme tools/crowd_try.sh'dedir.

const PORT := 25010

var balance: Node
var hub: GateHub
var server: MatchServer
var keepers: Array[GateKeeper] = []
var clients: Array[MatchClient] = []
var key: ServerKey


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	key = ServerKey.open("user://test/kapi")
	hub = GateHub.open()
	server = MatchServer.new(hub, balance, RegionLayouts.Map.TRAINING, "red")


## Kapılar numaralarını bıraksın diye her testin sonunda çağrılır.
func _close() -> void:
	for client in clients:
		client.close()
	for keeper in keepers:
		keeper.close()
	server.close()


func _add_gate(port: int, secret: PackedByteArray = hub.secret) -> GateKeeper:
	var stream := StreamPeerTCP.new()
	check_eq(stream.connect_to_host(GateHub.HOST, hub.link_port()), OK, "yerel hat")
	var keeper := GateKeeper.new(EnetTransport.host(port, 8, 2.0, key), GateLink.new(stream), port, secret)
	keepers.append(keeper)
	return keeper


func _add_client(port: int, pin: ServerPin = ServerPin.new(key.text)) -> MatchClient:
	var client := MatchClient.new(PinnedTransport.join("127.0.0.1", port, 2.0, pin), balance)
	var dice := RandomNumberGenerator.new()
	client.character_needed.connect(func(_problem: int) -> void: client.create(CharacterSheet.random(balance, dice)))
	clients.append(client)
	return client


func _run(ticks: int, until: Callable = Callable()) -> void:
	for i in ticks:
		await tree.physics_frame
		var now := Time.get_ticks_msec() / 1000.0
		for keeper in keepers:
			keeper.step(now)
		server.tick(now)
		server.flush()
		for client in clients:
			if client.receive(now):
				client.advance(CombatInput.new(), now)
		if until.is_valid() and until.call():
			return


func _all_play() -> bool:
	return clients.all(func(c: MatchClient) -> bool: return c.shown.size() == clients.size())


func test_players_of_all_gates_share_one_world() -> void:
	_add_gate(PORT)
	_add_gate(PORT + 1)
	await _run(60, func() -> bool: return hub.open_ports().size() == 2)
	check_eq(Array(hub.open_ports()), [PORT, PORT + 1], "açık kapılar")
	# Herkes ilk kapıyı çalar; kalabalıklaşınca yeni gelen ötekine geçer.
	for i in 4:
		_add_client(PORT)
		await _run(240, _all_play)
	check(_all_play(), "herkes birbirini görmüyor")
	check_eq(server.player_count(), 4, "oyuncu")
	check(hub.crowd_of(PORT + 1) >= 1, "ikinci kapıya geçen yok")
	check_eq(hub.crowd_of(PORT) + hub.crowd_of(PORT + 1), 4, "kapılardaki oyuncu")
	check_eq(hub.address_of(hub.guests()[0]), "127.0.0.1", "oyuncunun adresi")
	_close()


func test_dead_gate_only_drops_its_own_players() -> void:
	_add_gate(PORT)
	var second := _add_gate(PORT + 1)
	await _run(60, func() -> bool: return hub.open_ports().size() == 2)
	var stays := _add_client(PORT)
	var falls := _add_client(PORT + 1)
	await _run(300, _all_play)
	check(_all_play(), "bağlanamadılar")
	# Savaş dışındaki karakter hemen ayrılırdı.
	server.world.fighters[falls.id].combat_ticks = 6000
	second.close()
	keepers.erase(second)
	await _run(60)
	check_eq([stays.phase, falls.phase], [MatchClient.Phase.PLAYING, MatchClient.Phase.CLOSED], "kopanlar")
	check_eq(server.player_count(), 1, "kalan oyuncu")
	check(server.world.fighters.has(falls.id), "kopan karakter dünyada kalmadı (B9)")
	# Aynı hesapla öteki kapıdan karakterine döner.
	var back := _add_client(PORT)
	back.token = falls.token
	clients.erase(falls)
	await _run(300, _all_play)
	check_eq(back.id, falls.id, "aynı karakter")
	_close()


func test_unreachable_gate_is_not_insisted_on() -> void:
	_add_gate(PORT)
	# İkinci kapı dünyaya açık görünüyor ama dışarıdan ulaşılamıyor (güvenlik duvarı).
	var stream := StreamPeerTCP.new()
	stream.connect_to_host(GateHub.HOST, hub.link_port())
	var ghost := GateLink.new(stream)
	ghost.put(GateLink.Op.SECRET, 0, hub.secret)
	ghost.put(GateLink.Op.READY, PORT + 5)
	for i in 60:
		await _run(1)
		ghost.exchange()
	check_eq(hub.open_ports().size(), 2, "açık kapılar")
	var pin := ServerPin.new(key.text)
	for i in 3:
		_add_client(PORT, pin if i == 2 else ServerPin.new(key.text))
		await _run(500, _all_play)
	check(_all_play(), "ulaşılamayan kapıda takılı kaldı")
	check(pin.is_staying, "yeniden denenecek")
	ghost.close()
	_close()


func test_strangers_cannot_pose_as_a_gate() -> void:
	var wrong := hub.secret.duplicate()
	wrong[0] ^= 1
	for secret: PackedByteArray in [wrong, PackedByteArray(), PackedByteArray([1, 2])]:
		var keeper := _add_gate(PORT, secret)
		await _run(30)
		check(not keeper.link.is_open(), "yabancı hat açık kaldı")
		keeper.close()
		keepers.erase(keeper)
	check(hub.open_ports().is_empty(), "yabancı kapı sayıldı")
	_close()


func test_one_address_is_limited_over_all_gates() -> void:
	server.close()
	hub = GateHub.open(1)
	server = MatchServer.new(hub, balance, RegionLayouts.Map.TRAINING, "red")
	_add_gate(PORT)
	_add_gate(PORT + 1)
	await _run(60, func() -> bool: return hub.open_ports().size() == 2)
	_add_client(PORT)
	await _run(200, _all_play)
	_add_client(PORT + 1)
	await _run(90)
	check_eq(server.player_count(), 1, "aynı adresten fazla bağlantı")
	_close()


func test_frames_survive_being_cut_anywhere() -> void:
	var listener := TCPServer.new()
	listener.listen(0, GateHub.HOST)
	var near := StreamPeerTCP.new()
	near.connect_to_host(GateHub.HOST, listener.get_local_port())
	var sender := GateLink.new(near)
	var big := Crypto.new().generate_random_bytes(3000000)
	sender.put(GateLink.Op.DATA, 7, PackedByteArray([1, 2, 3]))
	sender.put(GateLink.Op.SEND, 4000000000, big)
	sender.put(GateLink.Op.LEFT, 9)
	var frames: Array[GateLink.Frame] = []
	var receiver: GateLink = null
	for i in 300:
		await tree.physics_frame
		sender.exchange()
		if receiver == null and listener.is_connection_available():
			receiver = GateLink.new(listener.take_connection())
		if receiver:
			frames.append_array(receiver.exchange())
		if frames.size() == 3:
			break
	check_eq(frames.map(func(f: GateLink.Frame) -> Array: return [f.op, f.peer, f.body.size()]),
			[[GateLink.Op.DATA, 7, 3], [GateLink.Op.SEND, 4000000000, big.size()], [GateLink.Op.LEFT, 9, 0]], "çerçeveler")
	check(frames.size() == 3 and frames[1].body == big, "içerik bozuldu")
	sender.close()
	receiver.close()


func test_flooding_and_oversized_packets_stop_at_the_gate() -> void:
	_add_gate(PORT)
	await _run(60, func() -> bool: return hub.open_ports().size() == 1)
	var got := [0, 0]
	var outside := EnetTransport.join("127.0.0.1", PORT, 2.0, key.certificate)
	outside.peer_joined.connect(func(_peer: int) -> void:
		outside.send(NetTransport.SERVER, PackedByteArray([250]) + Crypto.new().generate_random_bytes(GateKeeper.MAX_PACKET), true)
		for i in 1000:
			outside.send(NetTransport.SERVER, PackedByteArray([251]), true))
	for i in 90:
		await tree.physics_frame
		outside.poll(0.0)
		# Saat duruyor: hepsi aynı saniyenin payından düşer.
		keepers[0].step(0.0)
		for packet in hub.poll(0.0):
			got[packet.data[0] - 250] += 1
	check_eq(got, [0, GateKeeper.PACKETS_PER_S - 1], "geçen paketler")
	outside.close()
	_close()


func test_options_reach_the_gate() -> void:
	var options := LaunchOptions.parse(["--server", "--gates=3", "--max-players=20", "--per-address=5"], PORT)
	check_eq([options.gates, options.link_port, ServerHost.max_players(options), ServerHost.per_address(options)], [3, 0, 20, 5], "dünya")
	options = LaunchOptions.parse(["--server", "--link=4000"], PORT)
	check_eq([options.link_port, ServerHost.max_players(options)], [4000, int(balance.num("net.max_players"))], "kapı")
