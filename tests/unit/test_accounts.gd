extends NetCase
## Hesap parolası, hesap kodunun yenilenmesi, sunucu parolası ve deneme sınırları (V-41).

const PASSWORD := "uzun bir söz 7"
const Problem := NetMessages.LoginProblem
const Secured := NetMessages.Secured

## İstemci başına gelen LoginProblem'ler ve Secured'lar.
var refusals: Array[Array] = []
var results: Array[Array] = []


func before_each() -> void:
	super()
	# Tur sayısı üretimde yüksektir; sınama hızlı olsun.
	server.accounts = _quick(Accounts.new(balance))


func _quick(accounts: Accounts) -> Accounts:
	accounts.rounds = 500
	accounts._decoy.rounds = 500
	return accounts


func _player(token: PackedByteArray = []) -> MatchClient:
	return _watch(add_client(0.0, 0.0, 0.0, token))


func _watch(client: MatchClient) -> MatchClient:
	var refused: Array = []
	var done: Array = []
	refusals.append(refused)
	results.append(done)
	client.login_refused.connect(func(problem: int, _wait: int) -> void: refused.append(problem))
	client.secured.connect(func(what: int) -> void: done.append(what))
	return client


## Karakter yaratmayan, yalnızca bekleyen istemci.
func _visitor(token: PackedByteArray = []) -> MatchClient:
	var link := hub.connect_client(100 + links.size())
	var client := MatchClient.new(link, balance, token)
	links.append(link)
	clients.append(client)
	seen_events.append([])
	return _watch(client)


## Parola ayrı iş parçacığında hesaplanır; bitene dek yürür.
func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		run(1)
		OS.delay_msec(1)
	check(false, "beklenen olmadı")


func _with_password() -> MatchClient:
	var ada := _player()
	run(10)
	ada.set_password(PASSWORD)
	_until(func() -> bool: return not results[0].is_empty())
	return ada


func test_password_hash_matches_the_standard() -> void:
	# RFC 7914 bölüm 11 ve yaygın PBKDF2-HMAC-SHA256 örnekleri.
	for one: Array in [[1, "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"],
			[2, "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43"],
			[4096, "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a"]]:
		check_eq(PasswordHash.derive("password".to_utf8_buffer(), "salt".to_utf8_buffer(), one[0]).hex_encode(), one[1], "%d tur" % one[0])
	var made := PasswordHash.create(PASSWORD, 50)
	var read := PasswordHash.from_data(JSON.parse_string(JSON.stringify(made.to_data())))
	check(read.matches(PASSWORD) and not read.matches(PASSWORD + " "), "saklanan parola")
	check(not JSON.stringify(made.to_data()).contains(PASSWORD), "parola açık yazılmış")


func test_name_and_password_open_the_character_elsewhere() -> void:
	var ada := _with_password()
	check_eq(results[0], [int(Secured.PASSWORD_SET)], "parola konmadı")
	server.game.players[ada.id].money = 77
	var number := ada.id
	var code := ada.token
	ada.close()
	run(5)
	var elsewhere := _visitor()
	run(5)
	elsewhere.log_in_by_name("deneme a", PASSWORD)
	_until(func() -> bool: return elsewhere.phase == MatchClient.Phase.PLAYING)
	run(10)
	check_eq([elsewhere.id, elsewhere.belongings.money], [number, 77], "karaktere dönemedi")
	check(elsewhere.token.size() == NetCodec.TOKEN_SIZE and elsewhere.token != code, "kendi anahtarını almadı")
	# İki bilgisayarın da anahtarı geçerli kalır.
	var second := elsewhere.token
	elsewhere.close()
	run(5)
	for token: PackedByteArray in [code, second]:
		var back := _player(token)
		run(10)
		check_eq(back.id, number, "anahtar")
		back.close()
		run(5)


func test_wrong_password_is_refused_and_slowed_down() -> void:
	var ada := _with_password()
	ada.close()
	run(5)
	var thief := _visitor()
	run(5)
	var tries := int(balance.num("net.password_tries"))
	for i in tries:
		thief.log_in_by_name("Deneme A" if i % 2 == 0 else "Kimse Yok", "yanlış parola")
		_until(func() -> bool: return refusals[1].size() == i + 1)
	check_eq(refusals[1], range(tries).map(func(_i: int) -> int: return int(Problem.WRONG)), "yanlış parola")
	thief.log_in_by_name("Deneme A", PASSWORD)
	run(5)
	check_eq([refusals[1][-1], thief.phase], [int(Problem.WAIT), MatchClient.Phase.CREATING], "bekletilmedi")
	now += 3.0
	thief.log_in_by_name("Deneme A", PASSWORD)
	_until(func() -> bool: return thief.phase == MatchClient.Phase.PLAYING)


func test_waiting_doubles_and_is_forgotten() -> void:
	var throttle := Throttle.new(balance)
	for i in throttle.free_tries - 1:
		throttle.fail("x", 0.0)
	check_near(throttle.wait_s("x", 0.0), 0.0, "ilk denemeler")
	var waits: Array[float] = []
	for i in 12:
		throttle.fail("x", 0.0)
		waits.append(throttle.wait_s("x", 0.0))
	check_near(waits[1], waits[0] * 2.0, "katlanma")
	check_near(waits[-1], throttle.longest_wait_s, "üst sınır")
	check_near(throttle.wait_s("y", 0.0), 0.0, "başkası")
	throttle.fail("x", Throttle.FORGET_S + 1.0)
	check_near(throttle.wait_s("x", Throttle.FORGET_S + 1.0), 0.0, "unutma")
	for i in Throttle.MAX_KEYS + 50:
		throttle.fail(str(i), 0.0)
	check(throttle._known.size() <= Throttle.MAX_KEYS, "bellek sınırı")


func test_renewed_code_ends_the_old_one() -> void:
	var ada := _player()
	run(10)
	var number := ada.id
	var old := ada.token
	ada.token_given.connect(ada.keep_token)
	ada.renew_code()
	run(5)
	check_eq(results[0], [int(Secured.RENEWED)], "yenilenmedi")
	ada.renew_code()
	run(5)
	check_eq(results[0][-1], int(Secured.BUSY), "arka arkaya yenileme")
	var fresh := ada.token
	ada.close()
	run(5)
	var thief := _visitor(old)
	run(10)
	check_eq([refusals[1], thief.phase, thief.token.size()], [[int(Problem.REVOKED)], MatchClient.Phase.CREATING, 0], "eski kod")
	# Eski kodla karakter de yaratılamaz: hesabın adı hâlâ onun özetidir.
	var sheet := CharacterSheet.new()
	sheet.name = "Hirsiz"
	links[1].send(NetTransport.SERVER, NetCodec.create(old, sheet), true)
	run(5)
	check_eq(server.game.players.size(), 0, "eski kodla girildi")
	var back := _player(fresh)
	run(10)
	check_eq(back.id, number, "yeni kod")


func test_cut_during_renewal_loses_nothing() -> void:
	var ada := _player()
	run(10)
	var given: Array = []
	ada.token_given.connect(func(token: PackedByteArray) -> void: given.append(token))
	ada.renew_code()
	run(5)
	var old := ada.token
	ada.close()
	run(5)
	for token: PackedByteArray in [old, given[0]]:
		var back := _player(token)
		run(10)
		check_eq(back.id, ada.id, "yarım kalan yenileme")
		back.close()
		run(5)


func test_accounts_survive_the_save() -> void:
	var ada := _with_password()
	var account := server.accounts.account_of(ada.token)
	var extra := server.accounts.issue_key(account)
	var rows: Dictionary = JSON.parse_string(JSON.stringify(server.accounts.to_data()))
	var read := _quick(Accounts.new(balance))
	read.apply_data(rows)
	check_eq([read.account_of(ada.token), read.account_of(extra), read.has_password(account)], [account, account, true], "okunan hesap")
	# Parola gelmeden önceki kayıtta hesap bölümü yoktur; anahtar kendi hesabıdır.
	check_eq(Accounts.new(balance).account_of(ada.token), Accounts.digest_of(ada.token), "eski hesap")


func test_keys_are_limited_but_the_code_stays() -> void:
	var accounts := Accounts.new(balance)
	var code := Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
	var account := accounts.account_of(code)
	var first := accounts.issue_key(account)
	for i in Accounts.MAX_KEYS:
		accounts.issue_key(account)
	check_eq(accounts.account_of(code), account, "hesap kodu düştü")
	check(accounts.account_of(first) != account, "en eski anahtar kalmış")


func test_short_password_is_refused() -> void:
	var ada := _player()
	run(10)
	ada.set_password("kısa")
	run(5)
	check_eq(results[0], [int(Secured.BAD_PASSWORD)], "kısa parola")
	check(not server.accounts.has_password(server.accounts.account_of(ada.token)), "yine de kondu")


func test_server_password() -> void:
	server.password = "kale"
	var reasons: Array = []
	var stranger := _player()
	stranger.rejected.connect(func(reason: int) -> void: reasons.append(reason))
	run(10)
	check_eq([reasons, server.game.players.size()], [[int(NetMessages.Reject.PASSWORD)], 0], "parolasız giriş")
	var friend := _player()
	friend.server_password = "kale"
	run(10)
	check_eq(friend.phase, MatchClient.Phase.PLAYING, "parolayla giriş")


func test_silent_and_refused_connections_are_dropped() -> void:
	var left: Array = []
	hub.peer_left.connect(func(peer: int) -> void: left.append(peer))
	hub.connect_client(70)
	var old := hub.connect_client(71)
	old.send(NetTransport.SERVER, PackedByteArray([NetCodec.Kind.HELLO, 1, 0]), true)
	_player()
	run(10)
	now += balance.num("net.greet_wait_s") + 1.0
	run(3)
	left.sort()
	check_eq([left, server.player_count()], [[70, 71], 1], "bekleyen bağlantılar")


func test_flood_before_login_is_ignored() -> void:
	var noisy := hub.connect_client(70)
	for i in 500:
		noisy.send(NetTransport.SERVER, NetCodec.hello([]), true)
	run(1)
	check(noisy.poll(now).size() <= MatchServer.PACKETS_PER_TICK, "her selama yanıt verildi")


func test_new_packets_survive_garbage() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for kind: NetCodec.Kind in [NetCodec.Kind.HELLO, NetCodec.Kind.LOGIN, NetCodec.Kind.SECURE, NetCodec.Kind.LOGIN_REFUSED, NetCodec.Kind.SECURED]:
		for i in 200:
			var junk: PackedByteArray = [kind]
			for k in random.randi_range(0, 50):
				junk.append(random.randi_range(0, 255))
			for reader: Callable in [NetCodec.read_hello, NetCodec.read_login, NetCodec.read_secure, NetCodec.read_login_refused, NetCodec.read_secured]:
				reader.call(junk)
	check_eq(NetCodec.read_login(NetCodec.login("Ada Çınar", "gizli")), ["Ada Çınar", "gizli"], "giriş paketi")
	var token := Crypto.new().generate_random_bytes(16)
	check_eq(NetCodec.read_hello(NetCodec.hello(token, "kale", token)), [NetCodec.VERSION, token, "kale", token], "selam")
	check_eq(NetCodec.read_secure(NetCodec.secure(NetMessages.Secure.CONFIRM, "", token)), [2, "", token], "hesap isteği")
