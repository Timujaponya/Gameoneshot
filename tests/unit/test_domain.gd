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
			check(absf(out.x - layout.rooms[i].x) <= CombatArena.ROOM_HALF, "odadan çıkılıyor")
		check(layout.rooms.size() >= int(balance.num("net.max_players")), "herkese oda yetmiyor")
		check(layout.stations.size() < NetMessages.Stall.CAMP, "iş yeri numarası pakete sığmıyor")
	check(RegionLayouts.world().stations.any(func(s: RegionLayout.Station) -> bool: return s.kind == "depot" and s.town == "Akçapınar"), "şehirde banka yok")
