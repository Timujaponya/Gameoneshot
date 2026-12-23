extends NetCase
## Kapalı zindanın kapısı ve içi kötü hatta, kapının kendi düğmeleriyle (B18).

const Op := GameWorld.Op


func test_a_party_opens_a_dungeon_over_a_bad_link() -> void:
	start_server("yellow", true, RegionLayouts.Map.WORLD)
	var opener := add_client(100.0, 20.0, 2.0)
	var friend := add_client(100.0, 20.0, 2.0)
	run(90)
	var game := server.game
	var lair: RegionLayout.Lair = game.layout.lairs[1]
	var gate := game.layout.station_near(lair.position, 3.0, Dungeons.GATE)
	game.give(opener.id, Item.create(ItemCatalog.shared(balance).by_key("dungeon_essence")))
	real(opener).position = lair.position + lair.facing
	real(friend).position = lair.position + lair.facing * 2.5
	run(40)
	opener.request(Op.OPEN, -1, 0, gate)
	run(30)
	check_eq(opener.stall.kind, "rift", "kapının paneli gelmedi")
	var rows := DungeonRows.new(opener.stall.view, opener.belongings.bag, opener.request)
	var buttons := rows.find_children("*", "Button", true, false)
	check_eq(buttons.size(), 1, "açma düğmesi yok")
	if buttons.size() == 1:
		(buttons[0] as Button).pressed.emit()
	rows.free()
	run(60)
	for client: MatchClient in [opener, friend]:
		var mine := client.shown[client.id]
		check(client.layout.arena.is_in_room(mine.position) and not client.layout.arena.is_haven(mine.position), "istemci kendini zindanda görmüyor")
		check(mine.position.distance_to(real(client).position) < 0.3, "yer uyuşmuyor")
		check_eq(client.layout.place_name_at(mine.position), lair.name, "yerin adı")
		check(client.shown.keys().any(func(id: int) -> bool: return id >= Creatures.FIRST_ID), "yaratıklar görünmüyor")
