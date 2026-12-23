extends NetCase
## Sunucu ve istemciler birlikte: katılma, tahmin, uzlaşma, isabet, kopma, dönüş.

## [ad, gidiş dönüş ms, dalgalanma ms, kayıp %]
const LINKS: Array[Array] = [
	["yerel", 0.0, 0.0, 0.0], ["iyi", 40.0, 5.0, 0.5], ["orta", 100.0, 20.0, 2.0], ["kötü", 200.0, 40.0, 5.0],
]


func _join(round_trip: float = 0.0, jitter: float = 0.0, loss: float = 0.0, amount: int = 2) -> void:
	for i in amount:
		add_client(round_trip, jitter, loss)
	run(90)


func _face(client: MatchClient, other: MatchClient) -> float:
	var offset := client.shown[other.id].position - client.world.fighters[client.id].position
	return atan2(-offset.x, -offset.z)


## Oyuncuları sunucuda karşı karşıya koyar ve istemcilerin görmesini bekler.
func _face_off(distance: float) -> void:
	server.world.reset_fighter(clients[0].id, Vector3(0, 0, distance), 0.0)
	server.world.reset_fighter(clients[1].id, Vector3.ZERO, PI)
	# Kötü hatta ikinci istemci önce katılabilir; doğduğu yöne değil rakibine baksın.
	run(60, func(k: int) -> CombatInput: return command(0, Vector2.ZERO, 0.0 if k == 0 else PI))


func test_two_clients_join_and_see_each_other() -> void:
	_join(100.0, 20.0, 2.0)
	check_eq(server.player_count(), 2, "oyuncu")
	for client in clients:
		check_eq(client.phase, MatchClient.Phase.PLAYING, "durum")
		check_eq(client.shown.size(), 2, "görülen savaşçı")
	check(clients[0].id != clients[1].id, "aynı karakter")


func test_old_version_and_full_server_are_refused() -> void:
	var reasons: Array = []
	var stranger := hub.connect_client(50)
	stranger.send(NetTransport.SERVER, PackedByteArray([NetCodec.Kind.HELLO, 99, 0]), true)
	run(1)
	check_eq(stranger.poll(now)[0].data, NetCodec.reject(NetMessages.Reject.VERSION), "sürüm")
	_join(0, 0, 0, int(balance.num("net.max_players")))
	add_client().rejected.connect(func(reason: int) -> void: reasons.append(reason))
	run(30)
	check_eq(reasons, [int(NetMessages.Reject.FULL)], "dolu")


func test_own_movement_is_immediate_and_matches_server() -> void:
	for link in LINKS:
		start_server()
		_join(link[1], link[2], link[3], 1)
		var me := clients[0]
		var start := me.shown[me.id].position
		run(1, func(_k: int) -> CombatInput: return command(0, Vector2(1, 0)))
		check(me.shown[me.id].position.x > start.x, "%s: ilk adımda kıpırdamadı" % link[0])
		var worst := [0.0]
		run(240, func(_k: int) -> CombatInput:
			worst[0] = maxf(worst[0], me.correction.length())
			return command(0, Vector2.from_angle(now * 1.5), now))
		check(worst[0] < 0.35, "%s: düzeltme %.2f m" % [link[0], worst[0]])
		run(90)
		check(me.shown[me.id].position.distance_to(real(me).position) < 0.01, "%s: durunca yer farkı" % link[0])


func test_server_decides_health_and_both_sides_agree() -> void:
	for link in LINKS:
		start_server()
		_join(link[1], link[2], link[3])
		_face_off(1.4)
		run(50, func(k: int) -> CombatInput:
			return command(Press.LIGHT if k == 0 else 0, Vector2.ZERO, 0.0 if k == 0 else PI))
		run(60)
		check_eq(count(server_events, Type.HIT), 1, "%s: sunucuda isabet" % link[0])
		check(real(clients[1]).health < 100.0, "%s: hasar" % link[0])
		for client in clients:
			check_near(client.shown[clients[1].id].health, real(clients[1]).health, "%s: can" % link[0], 0.2)
		for k in 2:
			check_eq(count(seen_events[k], Type.HIT), 1, "%s: %d. ekranda isabet" % [link[0], k])
			check_eq(count(seen_events[k], Type.SWING), 1, "%s: %d. ekranda savurma" % [link[0], k])


func test_client_cannot_move_faster_by_sending_more() -> void:
	_join(0, 0, 0, 1)
	var me := clients[0]
	var start := real(me).position
	# Her adımda on girdi yollayan hileli istemci.
	for i in 60:
		var commands: Array[NetMessages.Command] = []
		for k in 10:
			var one := NetMessages.Command.new()
			one.number = 1000 + i * 10 + k
			one.input = command(0, Vector2(1, 0))
			commands.append(one)
		links[0].send(NetTransport.SERVER, NetCodec.input_batch(0, commands), false)
		now += CombatRules.DT
		server.tick(now)
	check(real(me).position.distance_to(start) <= server.world.rules.walk_speed * 1.05, "hız sınırı aşıldı")


func test_garbage_does_not_disturb_the_server() -> void:
	_join()
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for i in 200:
		var junk: PackedByteArray = [random.randi_range(0, 6)]
		for k in random.randi_range(0, 60):
			junk.append(random.randi_range(0, 255))
		if junk[0] == NetCodec.Kind.INPUT:
			junk.resize(5)
		links[0].send(NetTransport.SERVER, junk, false)
		run(1)
	check_eq(server.player_count(), 2, "oyuncu")
	check(real(clients[0]).position.is_finite(), "yer")


func test_dodge_works_on_the_screen_of_the_defender_side() -> void:
	# Savunan, kendi ekranında kılıç gelirken kaçar; 100 ms gecikmede de isabet almamalı (B3 Kaçış).
	_join(100.0)
	_face_off(1.4)
	var me := clients[1]
	var foe := clients[0]
	run(90, func(k: int) -> CombatInput:
		if k == 0:
			return command(Press.HEAVY)
		var s := me.shown[foe.id]
		var ready := s.action == Action.ATTACK and s.action_tick >= server.world.defs[foe.id].attacks[s.attack_index].windup - 11
		return command(Press.DODGE if ready else 0, Vector2(1, 0), PI))
	check_eq(count(server_events, Type.DODGED), 1, "kaçış")
	check_eq(count(server_events, Type.HIT), 0, "kaçarken isabet")


func test_party_uses_zone_multiplier() -> void:
	var damage: Array[float] = []
	for setup: Array in [["red", false], ["yellow", true]]:
		start_server(setup[0], setup[1])
		_join()
		_face_off(1.4)
		run(60, func(k: int) -> CombatInput: return command(Press.LIGHT if k == 0 else 0, Vector2.ZERO, 0.0 if k == 0 else PI))
		damage.append(100.0 - real(clients[1]).health)
	check_near(damage[1], damage[0] * balance.num("friendly_fire.yellow"), "sarı bölge partisi", 0.6)


func test_leaving_out_of_combat_is_immediate() -> void:
	_join()
	clients[1].close()
	run(3)
	check_eq(server.world.fighters.size(), 1, "savaş dışında kalan karakter")
	run(30)
	check_eq(clients[0].shown.size(), 1, "ekranda kalan karakter")


func test_leaving_in_combat_leaves_a_blocking_body() -> void:
	# B9: savaşta güvenli çıkış yok; karakter kısa süre kalır ve pasif savunur.
	_join()
	_face_off(1.4)
	server.world.fighters[clients[1].id].combat_ticks = 100
	var body := real(clients[1])
	clients[1].close()
	run(30)
	check_eq(body.action, Action.BLOCK, "pasif savunma")
	run(60, func(_k: int) -> CombatInput: return command(Press.LIGHT))
	check(count(server_events, Type.BLOCKED) >= 1, "kopan karakter blokla karşılamadı")
	run(CombatRules.to_ticks(balance.num("net.linger_s")))
	check_eq(server.world.fighters.size(), 1, "süre dolunca ayrılmalı")


func test_reconnecting_returns_to_the_same_fighter() -> void:
	_join(60.0)
	server.world.fighters[clients[1].id].combat_ticks = 300
	server.world.fighters[clients[1].id].health = 41.0
	var id := clients[1].id
	var token := clients[1].token
	clients[1].close()
	run(60)
	var back := add_client(60.0, 0.0, 0.0, token)
	run(60)
	check_eq(back.id, id, "karakter")
	check_eq(server.world.fighters.size(), 2, "savaşçı sayısı")
	check(back.shown[id].health < 45.0, "can yenilenmiş")
	var before := real(back).position
	run(30, func(k: int) -> CombatInput: return command(0, Vector2(1, 0)))
	check(real(back).position.distance_to(before) > 0.5, "dönünce hareket edemiyor")


func test_silent_player_stops_running() -> void:
	# Bağlantı sessizleşince son girdi sonsuza dek yinelenmez.
	_join()
	run(20, func(_k: int) -> CombatInput: return command(0, Vector2(1, 0)))
	for i in 60:
		now += CombatRules.DT
		server.tick(now)
	check_eq(real(clients[0]).action, Action.BLOCK, "pasif savunma")
	check(real(clients[0]).velocity.length() < 0.1, "hâlâ yürüyor")


func test_fallen_player_bleeds_dies_and_starts_again() -> void:
	_join()
	var id := clients[1].id
	server.world._lose_health(server.world.fighters[id], 1000.0, clients[0].id, [])
	run(30)
	check(clients[1].shown[id].is_down() and not clients[1].shown[id].is_dead(), "kendi ekranında kanamıyor")
	run(CombatRules.to_ticks(balance.num("downed.give_up_s")) + 5, func(k: int) -> CombatInput: return command(Press.FINISH if k == 1 else 0))
	run(10)
	check(clients[1].shown[id].is_dead(), "vazgeçince ölmedi")
	check_eq(clients[0].objects.size(), 1, "ceset rakibin ekranında yok")
	run(CombatRules.to_ticks(balance.num("downed.respawn_s")) + 30)
	check(not clients[1].shown[id].is_down(), "kendi ekranında kalkmadı")
	check(clients[1].shown[id].fatigue_ticks > 0, "yorgunluk görünmüyor")


func test_looting_and_wearing_over_the_network() -> void:
	_join(100.0, 20.0, 2.0)
	var me := clients[0]
	var sword := Item.create(ItemCatalog.shared(balance).by_key("warden_blade"), 0.8)
	server.game.objects.drop_item(sword, real(me).position + Vector3(0, 0, 1), server.world.tick)
	run(30)
	check_eq(me.objects.size(), 1, "yerdeki eşya görünmüyor")
	run(5, func(k: int) -> CombatInput: return command(Press.INTERACT if k == 0 else 0))
	run(30)
	check_eq([me.objects.size(), me.belongings.bag.size()], [0, 1], "alınan eşya")
	me.request(GameWorld.Op.WEAR, 0)
	run(30)
	check_eq(me.belongings.worn[0].def.key, "warden_blade", "kuşanılan")
	check_eq(me.def_of(me.id).weapon, "greatsword", "kendi ekranı")
	check_eq(clients[1].def_of(me.id).weapon, "greatsword", "rakibin ekranı")


func test_dropping_in_combat_leaves_loot_when_time_runs_out() -> void:
	# Yerdeyken bağlantıyı kesmek ölümden kaçırmaz (B9 Bağlantı kopması).
	_join()
	server.world._lose_health(real(clients[1]), 1000.0, -1, [])
	clients[1].close()
	run(CombatRules.to_ticks(balance.num("net.linger_s")) + 5)
	check_eq(server.world.fighters.size(), 1, "karakter kaldı")
	check_eq(server.game.objects.all.size(), 1, "ceset kalmadı")
