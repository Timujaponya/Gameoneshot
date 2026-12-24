extends NetCase
## Karakter yaratımı, ad ve hesap (B8 Tek karakter, Karakter yaratımı; V-41, V-62).

const Refusal := CharacterSheet.Refusal
const Trait := CharacterSheet.Trait
const PATH := "user://test/karakter_deposu.kayit"


func _sheet(name: String) -> CharacterSheet:
	var sheet := CharacterSheet.new()
	sheet.name = name
	return sheet


## Karakteri kendiliğinden yaratmayan istemci; geri çevrilme nedenleri problems'a yazılır.
func _stranger(problems: Array, token: PackedByteArray = []) -> MatchClient:
	var link := hub.connect_client(100 + links.size())
	var client := MatchClient.new(link, balance, token)
	client.character_needed.connect(func(problem: int) -> void: problems.append(problem))
	links.append(link)
	clients.append(client)
	seen_events.append([])
	return client


func test_names_are_tidied_and_bad_ones_refused() -> void:
	var good := {"ilgaz": "İlgaz", "ISIK": "Isık", "  kara   murat ": "Kara Murat", "şule": "Şule", "o'BREN": "O'Bren", "ırmak": "Irmak"}
	for text: String in good:
		check_eq(CharacterSheet.clean_name(text), good[text], text)
	for text: String in ["", "  ", "Ada1", "Ada--Su", "-Ada", "Ada-", "A\nda", "Аda", "Ada\u200b", "a b c d", "<b>ada", "Ada\u202e"]:
		check_eq(CharacterSheet.clean_name(text), "", "geçersiz ad: %s" % text)


func test_sheet_limits() -> void:
	check_eq(_sheet("Ada").problem(balance), Refusal.NONE, "en kısa")
	check_eq(_sheet("Al").problem(balance), Refusal.BAD_NAME, "kısa")
	check_eq(_sheet("Abcdefghijklmnop").problem(balance), Refusal.NONE, "en uzun")
	check_eq(_sheet("Abcdefghijklmnopr").problem(balance), Refusal.BAD_NAME, "uzun")
	check_eq(_sheet("ada").problem(balance), Refusal.BAD_NAME, "düzeltilmemiş ad")
	check_eq(_sheet("Yönetici").problem(balance), Refusal.NAME_TAKEN, "ayrılmış ad")
	check_eq(_sheet("Yone-Tici").problem(balance), Refusal.NAME_TAKEN, "ayrılmış adın benzeri")
	var sheet := _sheet("Ada")
	sheet.look[Trait.HAIR] = 200
	check_eq(sheet.problem(balance), Refusal.BAD_LOOK, "olmayan saç")
	var dice := RandomNumberGenerator.new()
	for i in 200:
		dice.seed = i
		check_eq(CharacterSheet.random(balance, dice).problem(balance), Refusal.NONE, "rastgele karakter %d" % i)


func test_look_changes_no_rule() -> void:
	# Vücut tipi isabet kutusunu, hızı ve canı değiştirmez.
	var bulky := _sheet("Bora")
	bulky.look[Trait.BODY] = 1
	var problems: Array = []
	var first := _stranger(problems)
	var second := _stranger(problems)
	run(5)
	first.create(_sheet("Ada"))
	second.create(bulky)
	run(10)
	check(server.world.defs[first.id] == server.world.defs[second.id], "görünüş kural tanımını değiştirdi")


func test_nobody_enters_without_a_character() -> void:
	var problems: Array = []
	var client := _stranger(problems)
	run(200)
	check_eq([problems, client.phase], [[int(Refusal.NONE)], MatchClient.Phase.CREATING], "yaratım istenmeli")
	check_eq([server.player_count(), server.game.players.size()], [0, 0], "karaktersiz girdi")
	client.create(_sheet("Ada"))
	run(10)
	check_eq(client.phase, MatchClient.Phase.PLAYING, "giremedi")
	check_eq(server.game.players[client.id].sheet.name, "Ada", "ad")
	check_eq(client.people[client.id].name, "Ada", "kendi adını bilmiyor")


func test_name_is_unique_even_when_owner_is_away() -> void:
	var first := add_client()
	run(10)
	var taken := server.game.players[first.id].sheet.name
	first.close()
	run(5)
	check(server.game.players.is_empty(), "ayrılmadı")
	var problems: Array = []
	var client := _stranger(problems)
	run(5)
	for name: String in [taken, "Dénemea", "Denemea", "Sistem"]:
		client.create(_sheet(name))
		run(3)
	check_eq(problems, [0, 2, 1, 2, 2].map(func(n: int) -> int: return n), "geri çevrilenler")
	check_eq(server.player_count(), 0, "alınmış adla girdi")
	client.create(_sheet("Bora"))
	run(5)
	check_eq(client.phase, MatchClient.Phase.PLAYING, "yeni adla giremedi")


func test_character_is_created_once() -> void:
	# B8: ad ve görünüş sonradan değişmez, aynı hesap ikinci karakter açamaz.
	var client := add_client()
	run(10)
	var name := server.game.players[client.id].sheet.name
	links[0].send(NetTransport.SERVER, NetCodec.create(client.token, _sheet("Yeni Ad")), true)
	run(5)
	check_eq(server.game.players[client.id].sheet.name, name, "oynarken ad değişti")
	var number := client.id
	var token := client.token
	client.close()
	run(5)
	var problems: Array = []
	var back := _stranger(problems, token)
	links[-1].send(NetTransport.SERVER, NetCodec.create(token, _sheet("Yeni Ad")), true)
	run(10)
	check_eq([problems, back.id, server.game.players[number].sheet.name], [[], number, name], "dönen karakter")


func test_create_without_greeting_is_ignored() -> void:
	var stranger := hub.connect_client(70)
	stranger.send(NetTransport.SERVER, NetCodec.create(Crypto.new().generate_random_bytes(16), _sheet("Ada")), true)
	run(5)
	check_eq(server.player_count(), 0, "selamsız girdi")


func test_account_code_opens_the_same_character_elsewhere() -> void:
	var first := add_client()
	run(10)
	server.game.players[first.id].money = 77
	var number := first.id
	var code := AccountCode.write(first.token)
	first.close()
	run(5)
	# Başka bir bilgisayar: anahtarı yok, yaratım ekranında kodu yazar.
	var problems: Array = []
	var elsewhere := _stranger(problems)
	run(5)
	elsewhere.log_in(AccountCode.read(code.to_lower().replace("-", " ")))
	run(10)
	check_eq([elsewhere.id, elsewhere.belongings.money], [number, 77], "karaktere dönemedi")
	check_eq(server.game.players.size(), 1, "ikinci karakter doğdu")
	# Kod bilinmiyorsa yaratıma geri dönülür.
	var lost := _stranger(problems)
	run(5)
	problems.clear()
	lost.log_in(Crypto.new().generate_random_bytes(16))
	run(10)
	check_eq([problems, lost.phase], [[0], MatchClient.Phase.CREATING], "bilinmeyen kod")


func test_account_code_catches_typing_errors() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for i in 60:
		var token := PackedByteArray()
		for k in 16:
			token.append(random.randi_range(0, 255))
		var code := AccountCode.write(token)
		check_eq(code.length(), 34, "uzunluk")
		check_eq(AccountCode.read(code), token, "gidip gelme")
		check_eq(AccountCode.read(" " + code.replace("0", "o").replace("1", "l") + "\n"), token, "karışan harfler")
		var at := random.randi_range(0, 33)
		if code[at] != "-":
			var wrong := code.left(at) + ("7" if code[at] != "7" else "8") + code.substr(at + 1)
			check(AccountCode.read(wrong) != token, "yanlış harf fark edilmedi")
	for text: String in ["", "ABCD", "ABCD-".repeat(7), "çok yanlış", "0".repeat(40)]:
		check_eq(AccountCode.read(text), PackedByteArray(), "bozuk kod: %s" % text)


func test_newcomer_is_introduced_to_players() -> void:
	var ada := add_client()
	run(10)
	var told := [0]
	ada.people_changed.connect(func() -> void: told[0] += 1)
	var bora := add_client()
	run(10)
	check_eq([ada.people[bora.id].name, bora.people[ada.id].name, told[0]], ["Deneme B", "Deneme A", 1], "tanışma")


func test_waiting_too_long_is_refused() -> void:
	var problems: Array = []
	var reasons: Array = []
	var client := _stranger(problems)
	client.rejected.connect(func(reason: int) -> void: reasons.append(reason))
	run(5)
	now += balance.num("character.create_wait_s") + 1.0
	run(5)
	check_eq([reasons, client.phase], [[int(NetMessages.Reject.SLOW)], MatchClient.Phase.CLOSED], "süre")


func test_full_server_refuses_before_creation() -> void:
	for i in int(balance.num("net.max_players")):
		add_client()
	run(10)
	var problems: Array = []
	var reasons: Array = []
	_stranger(problems).rejected.connect(func(reason: int) -> void: reasons.append(reason))
	run(5)
	check_eq([problems, reasons], [[], [int(NetMessages.Reject.FULL)]], "dolu sunucu")


func test_names_and_looks_are_saved_and_old_characters_choose_one() -> void:
	var ada := add_client()
	var eski := add_client()
	run(10)
	server.game.players[ada.id].sheet.look[Trait.BEARD] = 3
	server.game.players[eski.id].money = 55
	# Sürüm 10 kaydında ad ve görünüş yoktu.
	server.game.players[eski.id].sheet = null
	var tokens := [ada.token, eski.token]
	var numbers := [ada.id, eski.id]
	DirAccess.remove_absolute(PATH)
	var save := WorldStore.new(PATH)
	check(save.write(WorldSave.write(server.game)), "yazılamadı")
	check_eq(save.read(), WorldStore.Load.OK, "okunamadı")
	hub.close()
	hub = LoopbackTransport.new()
	server = MatchServer.new(hub, balance, RegionLayouts.Map.TRAINING, "red", false, 1, save)
	clients.clear()
	links.clear()
	seen_events.clear()
	var problems: Array = []
	var back := _stranger(problems, tokens[0])
	run(10)
	check_eq([problems, back.id, back.people[back.id].name, back.people[back.id].look[Trait.BEARD]], [[], numbers[0], "Deneme A", 3], "kayıtlı ad")
	var old := _stranger(problems, tokens[1])
	run(10)
	check_eq([problems, old.phase], [[0], MatchClient.Phase.CREATING], "adsız karakter seçmeli")
	old.create(_sheet("Eski Dost"))
	run(10)
	check_eq([old.id, old.belongings.money, back.people[old.id].name], [numbers[1], 55, "Eski Dost"], "eski karakterin eşyası")


func test_broken_sheets_are_refused() -> void:
	var whole := NetCodec.create(Crypto.new().generate_random_bytes(16), _sheet("Çağrı"))
	check_eq((NetCodec.read_create(whole)[1] as CharacterSheet).name, "Çağrı", "gidip gelme")
	for size in whole.size():
		check(NetCodec.read_create(whole.slice(0, size)).is_empty(), "kesik paket kabul edildi: %d" % size)
	var player := WorldPlayer.new()
	player.number = 7
	player.sheet = _sheet("Ada")
	var people := NetCodec.people([player])
	check_eq(NetCodec.read_people(people)[7].name, "Ada", "kişiler")
	for size in people.size():
		check(NetCodec.read_people(people.slice(0, size)).is_empty(), "kesik liste kabul edildi: %d" % size)
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for i in 300:
		var junk: PackedByteArray = [NetCodec.Kind.CREATE]
		for k in random.randi_range(0, 80):
			junk.append(random.randi_range(0, 255))
		NetCodec.read_create(junk)
		NetCodec.read_people(junk)
