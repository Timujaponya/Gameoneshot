extends NetCase
## Global profil ağda: anahtar HELLO ile gelir, kozmetiği sunucu takar ve herkese tanıtır (V-120).

const Op := GameWorld.Op


func join_with_profiles() -> void:
	var first := add_client()
	first.profile_key = Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
	add_client()
	run(60)


func test_profile_key_names_the_profile_but_is_not_kept() -> void:
	join_with_profiles()
	var mine := server.game.players[clients[0].id]
	check_eq(mine.profile, Accounts.digest_of(clients[0].profile_key))
	check_eq(server.game.players[clients[1].id].profile, "", "anahtarsız istemcinin profili yok")


func test_earned_title_reaches_everyone() -> void:
	join_with_profiles()
	var number := Profiles.number_of(balance, Profiles.Kind.TITLE, "usta_eller")
	clients[0].request(Op.WEAR_COSMETIC, -1, number, Profiles.Kind.TITLE)
	run(30)
	check_eq(clients[1].people[clients[0].id].worn[Profiles.Kind.TITLE], 0, "kazanmadan takılmaz")
	server.game.players[clients[0].id].practice = {"demirci": 100}
	clients[0].request(Op.WEAR_COSMETIC, -1, number, Profiles.Kind.TITLE)
	run(30)
	check_eq(clients[1].people[clients[0].id].worn[Profiles.Kind.TITLE], number)
	check_eq(clients[0].people[clients[0].id].worn[Profiles.Kind.TITLE], number)


func test_profile_view_goes_to_its_owner() -> void:
	join_with_profiles()
	clients[0].request(Op.PROFILE)
	run(30)
	check(clients[0].profile.has("worlds"), "sahibine gider")
	check(clients[1].profile.is_empty(), "başkasına gitmez")


func test_created_character_wears_nothing() -> void:
	var client := add_client()
	var sheet := CharacterSheet.new()
	sheet.name = "Hileci"
	sheet.worn = PackedByteArray([3, 2, 1, 1, 1])
	for connection: Dictionary in client.character_needed.get_connections():
		client.character_needed.disconnect(connection.callable)
	client.character_needed.connect(func(_problem: int) -> void: client.create(sheet))
	run(60)
	var made := server.game.players[client.id].sheet
	check_eq(made.worn, CharacterSheet.bare())
