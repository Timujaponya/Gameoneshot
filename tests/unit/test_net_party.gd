extends NetCase
## Grup ve rehber ağ üzerinden (B16 10.16, 10.17).

const Op := GameWorld.Op


func test_players_form_a_party_and_see_each_other_far_away() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	var ada := add_client()
	var can := add_client()
	run(20)
	var at := real(ada).position
	real(can).position = at + Vector3(1.5, 0, 0)
	run(10)
	ada.request(Op.PARTY_ASK, -1, 0, can.id)
	run(10)
	can.request(Op.PARTY_ASK, -1, 0, ada.id)
	run(60)
	check(ada.party != 0 and ada.party == can.party, "grup kurulmadı")
	check_eq(ada.companions.size(), 2, "üyeler")
	server.game.climate.day = 0.5
	real(can).position = server.world.arena.push_out(at + Vector3(70, 0, 0), 0.4, 1.8)
	run(60)
	check(not ada.shown.has(can.id), "görüş dışında değil")
	var one: Parties.Companion = ada.companions[ada.companions.find_custom(func(c: Parties.Companion) -> bool: return c.number == can.id)]
	check(one.is_live, "uzaktaki üyenin yeri gelmedi")
	can.request(Op.PARTY_LEAVE)
	run(60)
	check_eq([ada.party, ada.companions.size()], [0, 0], "grup bitmedi")


func test_the_guide_desk_opens_over_the_net() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	var ada := add_client()
	run(20)
	var layout := server.game.layout
	var desk := layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "guide")
	real(ada).position = layout.stations[desk].position + layout.stations[desk].facing * 1.2
	server.game.players[ada.id].money = 300
	run(20)
	ada.request(Op.OPEN, -1, 0, desk)
	run(20)
	check_eq(ada.stall.kind, "guide", "masa açılmadı")
	check(ada.stall.view.places.size() > 3, "yer yok")
	ada.request(Op.HIRE_GUIDE, -1, 0, int(ada.stall.view.places[0].id))
	run(20)
	check(ada.stall.view.mine, "rehber tutulmadı")


func test_guild_mates_show_on_the_map_until_they_are_far_or_out() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	for i in 3:
		add_client()
	run(20)
	var ada := clients[0]
	var can := clients[1]
	var stranger := clients[2]
	var at := real(ada).position
	server.game.climate.day = 0.5
	real(can).position = server.world.arena.push_out(at + Vector3(70, 0, 0), 0.4, 1.8)
	real(stranger).position = server.world.arena.push_out(at + Vector3(3, 0, 0), 0.4, 1.8)
	var guilds := server.game.society.hall.guilds
	var account := func(client: MatchClient) -> String: return server.game.players[client.id].account
	var guild := guilds.found("Kül Bekçileri", account.call(ada), 0)
	guilds.join(guild, account.call(can))
	run(60)
	check_eq(ada.guild_mates.keys(), [can.id], "yalnızca lonca arkadaşı")
	check_near(ada.guild_mates[can.id].distance_to(Vector2(real(can).position.x, real(can).position.z)), 0.0, "yeri", 1.0)
	check(stranger.guild_mates.is_empty(), "üyelik yabancıya sızdı (12.6)")

	server.game.parties.join_everyone(server.game, ada.id)
	server.game.parties.join_everyone(server.game, can.id)
	run(60)
	check(ada.guild_mates.is_empty(), "gruptaki iki kez görünüyor")
	server.game.parties.leave(server.game, can.id)
	run(60)
	check_eq(ada.guild_mates.keys(), [can.id], "gruptan ayrılan lonca arkadaşı")
	guilds.leave(guild, account.call(can))
	run(60)
	check(ada.guild_mates.is_empty() and can.guild_mates.is_empty(), "loncadan ayrılan görünüyor")


func test_mates_packet() -> void:
	var near: Dictionary[int, Vector2] = {7: Vector2(-120, 44), 9: Vector2(3, -200)}
	var sent := NetCodec.mates(near)
	check_eq(NetCodec.read_mates(sent), near, "içerik")
	check(NetCodec.read_mates(sent.slice(0, sent.size() - 1)) == null, "kesik paket okundu")
