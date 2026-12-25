extends EconomyCase
## Inner Domain (B7, 10.36) ve kişisel depolar (B17 banka).

const WILD := Vector3(-60, 0, -60)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("gate", "gate", TOWN, "Kasaba")
	layout.add_station("depot", "depot", TOWN, "Kasaba")
	RegionLayouts._dig_rooms(layout)


func station(kind: String, room: int = -1) -> int:
	return world.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == kind and s.room == room)


func go_to(id: int, index: int) -> void:
	world.combat.fighters[id].position = world.layout.stations[index].position + Vector3(0, 0, 1.6)


func enter(id: int = A) -> void:
	go_to(id, station("gate"))
	check(act(id, Op.ENTER), "alana girilemedi")


func leave(id: int) -> void:
	go_to(id, station("door", world.players[id].room))
	check(act(id, Op.LEAVE), "alandan çıkılamadı")


func test_gate_leads_in_and_the_way_out_is_where_you_came_from() -> void:
	go_to(A, station("gate"))
	var door := a.position
	enter()
	check(world.layout.arena.is_in_room(a.position), "odaya geçmedi")
	leave(A)
	check(a.position.distance_to(door) < 0.01, "girdiği yere dönmedi (10.36)")
	check_eq(world.domains.owners.count(0), RegionLayouts.ROOMS, "oda boşalmadı")


func test_ritual_in_the_wild_is_long_and_breaks_when_hit() -> void:
	place(A, WILD)
	place(B, WILD + Vector3(0, 0, -1.4))
	run(seconds("domain.ritual_s") / 2, command(Press.RITUAL))
	check(a.channel_tick > 100, "ritüel başlamadı")
	for i in 40:
		run(1, command(Press.RITUAL), command(Press.LIGHT if i == 0 else 0, Vector2.ZERO, PI))
	check(count(Type.HIT) > 0, "vuruş isabet etmedi")
	run(seconds("domain.ritual_s") / 2, command(Press.RITUAL))
	check_eq(world.players[A].room, -1, "vurulan ritüel sürdü ya da savaşta girildi")
	a.combat_ticks = 0
	place(B, TOWN)
	run(seconds("domain.ritual_s") + 1, command(Press.RITUAL))
	check(world.players[A].room >= 0, "ritüel bitince girilmedi")


func test_no_entry_from_combat() -> void:
	go_to(A, station("gate"))
	a.combat_ticks = 100
	check(not act(A, Op.ENTER), "savaştan kaçıp girdi")


func test_visitors_need_an_invitation_and_leave_with_the_owner() -> void:
	enter()
	go_to(B, station("gate"))
	check(not act(B, Op.ENTER, 0, 0, A), "davetsiz girildi")
	leave(A)
	place(A, TOWN)
	place(B, TOWN + Vector3(0, 0, 2))
	check(act(A, Op.INVITE, 0, 0, B), "davet edilemedi")
	go_to(A, station("gate"))
	enter()
	check_eq(world.players[B].room, world.players[A].room, "yanındaki davetli birlikte girmedi")
	leave(B)
	check(b.position.distance_to(TOWN + Vector3(0, 0, 2)) < 0.01, "konuk girdiği yere dönmedi")
	go_to(B, station("gate"))
	check(act(B, Op.ENTER, 0, 0, A), "davetli kapıdan giremedi")
	leave(A)
	check_eq(world.players[B].room, -1, "sahibi çıkınca konuk içeride kaldı")


func test_owner_can_expel_a_guest() -> void:
	act(A, Op.INVITE, 0, 0, B)
	enter()
	go_to(B, station("gate"))
	if world.players[B].room < 0:
		act(B, Op.ENTER, 0, 0, A)
	check(act(A, Op.EXPEL, 0, 0, B), "konuk çıkarılamadı")
	check_eq(world.players[B].room, -1, "çıkarılan içeride")
	go_to(B, station("gate"))
	check(not act(B, Op.ENTER, 0, 0, A), "çıkarılan yeniden girdi")


func test_nobody_is_hurt_inside() -> void:
	act(A, Op.INVITE, 0, 0, B)
	enter()
	go_to(B, station("gate"))
	act(B, Op.ENTER, 0, 0, A)
	b.position = world.layout.rooms[world.players[A].room]
	a.position = b.position + Vector3(0, 0, 1.4)
	a.yaw = 0.0
	var health := b.health
	for i in 60:
		run(1, command(Press.LIGHT if i == 0 else 0))
	check(count(Type.SWING) > 0, "vuruş denenmedi")
	check_eq([b.health, count(Type.HIT)], [health, 0], "Inner Domain'de hasar işledi")


func test_vault_is_safe_and_only_for_the_owner() -> void:
	give(A, item_of("iron_ingot", 5))
	act(A, Op.INVITE, 0, 0, B)
	enter()
	go_to(B, station("gate"))
	act(B, Op.ENTER, 0, 0, A)
	var vault := station("vault", world.players[A].room)
	go_to(A, vault)
	go_to(B, vault)
	check(act(A, Op.OPEN, 0, 0, vault) and act(A, Op.STORE, 0, 5), "depoya konmadı")
	check(not act(B, Op.OPEN, 0, 0, vault), "konuk depoyu açtı")
	check(not act(A, Op.DROP, 0, 1), "odada yere eşya bırakıldı")
	leave(A)
	place(A, WILD)
	knock_down(A)
	log.append(world.combat.kill(A, -1))
	world._die(A)
	check_eq(world.players[A].vault.bag[0].count, 5, "ölüm depoyu boşalttı")


func test_inside_offers_personal_crafting() -> void:
	give(A, item_of("hide", 5))
	enter()
	go_to(A, station("bench", world.players[A].room))
	check(act(A, Op.CRAFT, 0, 0, recipe("leather_hood")), "alanda üretim yapılamadı")


func test_depot_belongs_to_its_town_and_owner() -> void:
	give(A, item_of("iron_ingot", 5))
	go_to(A, station("depot"))
	check(act(A, Op.OPEN, 0, 0, station("depot")) and act(A, Op.STORE, 0, 2), "bankaya konmadı")
	check_eq(world.players[A].depots["Kasaba"].bag[0].count, 2, "banka")
	go_to(B, station("depot"))
	act(B, Op.OPEN, 0, 0, station("depot"))
	check(not act(B, Op.FETCH, 0, item("iron_ingot").def.id, 0), "başkasının bankasından alındı")


func test_leaving_the_game_inside_returns_outside_and_goods_survive() -> void:
	give(A, item_of("iron_ingot", 5))
	go_to(A, station("gate"))
	var door := a.position
	enter()
	var vault := station("vault", world.players[A].room)
	go_to(A, vault)
	act(A, Op.OPEN, 0, 0, vault)
	act(A, Op.STORE, 0, 5)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	world.remove_player(A)
	check_eq(world.domains.owners.count(0), RegionLayouts.ROOMS, "ayrılanın odası kapanmadı")
	a = world.add_player(A, "ada")
	check(a.position.distance_to(door) < 0.5, "dönünce dışarıda değil")
	setup("yellow")
	for id: int in world.players.keys():
		world.players.erase(id)
		world.combat.remove_fighter(id)
	WorldSave.apply(world, data, balance)
	a = world.add_player(A, "ada")
	check(a.position.distance_to(door) < 0.5, "kayıttan sonra dışarıda değil")
	check_eq(world.players[A].vault.bag[0].count, 5, "depo kayda girmedi")


func test_every_room_fits_and_is_sealed() -> void:
	for layout: RegionLayout in [RegionLayouts.world(), RegionLayouts.vale()]:
		for i in layout.rooms.size():
			var out := layout.arena.push_out(layout.rooms[i] + Vector3(30, 0, 0), 0.4, 1.8)
			check(absf(out.x - layout.rooms[i].x) <= HomePlan.of(0).half, "odadan çıkılıyor")
		check(layout.rooms.size() >= int(balance.num("net.max_players")), "herkese oda yetmiyor")
		check(layout.stations.size() < NetMessages.Stall.CAMP, "iş yeri numarası pakete sığmıyor")
	check(RegionLayouts.world().stations.any(func(s: RegionLayout.Station) -> bool: return s.kind == "depot" and s.town == "Akçapınar"), "şehirde banka yok")


func level_up(level: int) -> void:
	while world.players[A].growth.general_level(world.experience.book, 0) < level:
		world.players[A].growth.general += 500.0


func test_home_grows_with_general_level_only_when_it_opens() -> void:
	enter()
	var room := world.players[A].room
	level_up(20)
	check_eq(world.layout.arena.haven_half[room], 8.0, "içerideyken büyüdü")
	leave(A)
	for tier: int in [1, 2]:
		level_up(20 * tier)
		enter()
		check_eq([world.domains.tiers[room], world.layout.arena.haven_half[room]], [tier, [8.0, 12.0, 16.0][tier]], "basamak (V-117)")
		leave(A)
	enter(B)
	check_eq(world.layout.arena.haven_half[world.players[B].room], 8.0, "yeni sahibin odası önceki sahibinki gibi kaldı")


func test_growth_is_announced_once() -> void:
	level_up(20)
	for i in 2:
		enter()
		leave(A)
	check_eq(world.players[A].messages.filter(func(one: WorldPlayer.Message) -> bool: return one.note == Note.DOMAIN_GROWN).size(), 1, "haber")


func test_growth_gives_room_but_no_power() -> void:
	var vault := world.players[A].vault.grid
	var plots := world.players[A].plots.size()
	level_up(40)
	enter()
	check_eq([world.players[A].vault.grid, world.players[A].plots.size()], [vault, plots], "depo ya da yatak büyüdü (V-117)")
	for kind: String in ["vault", "bench", "cauldron", "forge", "garden", "door", "echo", "memory"]:
		go_to(A, station(kind, world.players[A].room))
		check(act(A, Op.OPEN, 0, 0, station(kind, world.players[A].room)), kind + " açılmadı")


func test_guests_arrive_at_their_circle_and_read_the_wall() -> void:
	level_up(20)
	act(A, Op.INVITE, 0, 0, B)
	place(B, WILD)
	enter()
	go_to(B, station("gate"))
	check(act(B, Op.ENTER, 0, 0, A), "konuk giremedi")
	var room := world.players[A].room
	check(b.position.distance_to(world.layout.rooms[room] + HomePlan.of(1).guests) < 3.0, "konuk çemberinde değil")
	var wall := station("memory", room)
	go_to(B, wall)
	check(act(B, Op.OPEN, 0, 0, wall), "konuk duvarı okuyamadı")
	check_eq(world.domains.memories(world, world.players[B]).owner, world.players[A].number, "duvar sahibini anlatmalı")


func test_small_home_has_no_wall() -> void:
	enter()
	go_to(A, station("bench", world.players[A].room))
	check(not act(A, Op.OPEN, 0, 0, station("memory", world.players[A].room)), "ilk odada Anı Duvarı var")


func test_every_tier_can_be_walked() -> void:
	var layout := RegionLayouts.vale()
	for tier in HomePlan.TIERS:
		layout.furnish(3, tier)
		var plan := HomePlan.of(tier)
		for spot: Vector3 in [plan.entry, plan.guests]:
			for i in 4:
				var at := layout.rooms[3] + spot + Vector3(-1.5 + i, 0, 0)
				check(layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT).distance_to(at) < 0.01, "varış yeri dolu, basamak %d" % tier)
		for one in layout.stations:
			if one.room == 3 and one.position.y > -1.0 and one.kind != "echo":
				var front := layout.arena.push_out(one.position + one.facing * 1.5, BodyZones.RADIUS, BodyZones.HEIGHT)
				check(layout.station_near(front, 2.6, [one.kind]) >= 0, "%s önünden uzanılmıyor, basamak %d" % [one.kind, tier])
	layout.furnish(3, 0)
	var count := layout.arena.boxes_in(Rect2(layout.rooms[3].x - 20, layout.rooms[3].z - 20, 40, 40)).size()
	check_eq(count, layout.arena.boxes_in(Rect2(layout.rooms[4].x - 20, layout.rooms[4].z - 20, 40, 40)).size(), "küçülünce kutular kaldı")
