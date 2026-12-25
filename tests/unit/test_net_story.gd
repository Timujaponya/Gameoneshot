extends NetCase
## Büyüyen Inner Domain ve kişisel hikâye kötü hatta: istemci odayı sunucuyla aynı kurar, hikâye yalnızca sahibine gider (B7, B18).

const Op := GameWorld.Op


func _press(rows: Control, text: String) -> void:
	for button: Button in rows.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled:
			button.pressed.emit()
			rows.free()
			return
	check(false, "düğme yok: %s" % text)
	rows.free()


func _echo(client: MatchClient) -> VBoxContainer:
	var rows := VBoxContainer.new()
	StoryRows.show_echo(rows, client.story, client.tale, client.belongings.bag, func(op: Op, index: int, amount: int, target: int) -> void:
		client.request(op, index, amount, target))
	return rows


func test_grown_home_and_story_over_a_bad_link() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	var one := add_client(100.0, 20.0, 2.0)
	var two := add_client(100.0, 20.0, 2.0)
	run(90)
	var game := server.game
	var me := game.players[one.id]
	while me.growth.general_level(game.experience.book, 0) < 40:
		me.growth.general += 1000.0
	var gate := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "gate")
	var before := game.layout.stations[gate].position + game.layout.stations[gate].facing * 1.4
	real(one).position = before
	real(two).position = before + Vector3(0.8, 0, 0)
	run(30)
	one.request(Op.INVITE, -1, 0, two.id)
	run(30)
	one.request(Op.ENTER)
	run(60)
	check(me.room >= 0 and game.players[two.id].room == me.room, "alana girilmedi")
	for client: MatchClient in [one, two]:
		check_eq([client.home.get("room"), client.home.get("tier"), client.home.get("owner")], [me.room, 2, one.id], "oda istemciye bildirilmedi")
		check_eq(client.layout.arena.haven_half[me.room], 16.0, "istemci odayı büyütmedi")
		check_eq(client.layout.boxes_of(me.room).size(), game.layout.boxes_of(me.room).size(), "istemcinin kutuları farklı")
	# Eski sınırın ötesine tahminle yürünür; sunucu geri çekmez.
	real(one).position = game.layout.rooms[me.room] + Vector3(10.5, 0, 0)
	run(60)
	run(40, func(k: int) -> CombatInput: return command(0, Vector2(0, -1) if k == 0 else Vector2.ZERO, 0.0))
	check(one.correction.length() < 0.05 and real(one).position.distance_to(one.shown[one.id].position) < 0.6, "istemci başka bir odada yürüyor")
	real(one).position = game.layout.rooms[me.room] + Vector3(0, 0, 1.0)
	real(two).position = game.layout.rooms[me.room] + Vector3(0, 0, -1.0)
	run(60)
	var echo := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "echo" and s.room == me.room)
	one.request(Op.OPEN, -1, 0, echo)
	two.request(Op.OPEN, -1, 0, echo)
	run(40)
	check_eq([one.stall.kind, two.stall.kind], ["echo", ""], "Yankı yalnızca sahibine açılmalı")
	_press(_echo(one), "Dinle")
	run(40)
	check_eq([one.tale.at, two.tale.at], [1, 0], "adım istemciye gelmedi")
	var trace := one.trace()
	check(trace != Vector3.INF and two.trace() == Vector3.INF, "izi yalnızca sahibi görmeli")
	check(one.story.trace_of(one.tale, 0.0, Vector3.ZERO).is_equal_approx(game.story.trace_of(me.tale, 0.0, Vector3.ZERO)), "iz iki tarafta başka yerde")
	one.request(Op.LEAVE)
	real(one).position = trace
	me.room = -1
	run(2)
	for spot in game.creatures.spots:
		# Yuva önce temizlenir; vurulan izi okuyamaz.
		if spot.is_alive and spot.home.distance_to(trace) < 60.0:
			game._queued.append(game.combat.kill(spot.id, one.id))
	run(60)
	check_eq(Interaction.for_interact(one.shown[one.id], one.scene(balance.num("world_objects.reach"))).kind, Interaction.Kind.TRACE, "ekran ipucu iz demiyor")
	run(300, func(k: int) -> CombatInput: return command(Press.INTERACT if k == 0 else 0))
	check_eq(one.story.current(one.tale).id, "ask_town", "iz okunmadı")


## Kuyuya sahibi ile yanındaki tek arkadaşı iner; iz yalnızca sahibine, yaratık ikisine de görünür.
func test_well_over_a_bad_link() -> void:
	start_server("yellow", false, RegionLayouts.Map.ATLAS)
	var one := add_client(100.0, 20.0, 2.0)
	var two := add_client(100.0, 20.0, 2.0)
	run(90)
	var game := server.game
	real(two).position = real(one).position + Vector3(0.8, 0, 0)
	run(30)
	for client: MatchClient in [one, two]:
		game.parties.join_everyone(game, client.id)
	check(game.story.go_inside(game, one.id), "kuyuya inilemedi")
	run(60)
	var lair := game.dungeons.tale_around(game.players[one.id])
	check(lair >= 0 and game.dungeons.tale_around(game.players[two.id]) == lair, "arkadaşı yanında değil")
	check_eq([one.story.current(one.tale).id, one.layout.lairs[lair].name], ["seventeen", "Kör Kuyu"], "istemci başka yerde")
	var trace := one.trace()
	check(trace != Vector3.INF and two.trace() == Vector3.INF, "izi yalnızca sahibi görmeli")
	check(trace.is_equal_approx(game.story.trace_of(game.players[one.id].tale, 0.0, real(one).position)), "iz iki tarafta başka yerde")
	real(one).position = trace
	run(60)
	run(300, func(k: int) -> CombatInput: return command(Press.INTERACT if k == 0 else 0))
	check_eq(one.story.current(one.tale).id, "well_sleepers", "iz okunmadı")
	for client: MatchClient in [one, two]:
		check(client.shown.keys().any(func(id: int) -> bool: return id >= Creatures.FIRST_ID and client.shown[id].position.distance_to(one.layout.lairs[lair].center) < 30.0), "yaratık istemciye gelmedi")
	one.request(Op.LEAVE)
	two.request(Op.LEAVE)
	run(60)


func test_wall_is_read_by_the_guest() -> void:
	start_server("yellow", false, RegionLayouts.Map.WORLD)
	var one := add_client()
	run(30)
	var game := server.game
	var me := game.players[one.id]
	while me.growth.general_level(game.experience.book, 0) < 20:
		me.growth.general += 500.0
	game._enter_domain(one.id, one.id)
	var first := Cartography.First.new()
	first.accounts.append(me.account)
	game.maps.firsts[0] = first
	var wall := game.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "memory" and s.room == me.room)
	real(one).position = game.layout.stations[wall].position
	run(10)
	one.request(Op.OPEN, -1, 0, wall)
	run(10)
	check_eq(one.stall.view.get("firsts", []).size(), 1, "ilk keşif duvarda yok (V-117)")
	var rows := VBoxContainer.new()
	StoryRows.show_wall(rows, one.story, one.layout, one.stall.view)
	check(rows.get_child_count() > 3, "duvar çizilmedi")
	rows.free()


func test_broken_packets_are_refused() -> void:
	var layout := RegionLayouts.world()
	check(NetCodec.read_home(NetCodec.home({"room": 3, "tier": 1, "owner": 1, "path": 2}), layout).size() == 4, "sağlam paket")
	check(NetCodec.read_home(NetCodec.home({"room": 900, "tier": 1, "owner": 1, "path": 2}), layout).is_empty(), "olmayan oda")
	check(NetCodec.read_home(NetCodec.home({"room": 3, "tier": 9, "owner": 1, "path": 2}), layout).is_empty(), "olmayan basamak")
	check(NetCodec.read_home(NetCodec.home({"room": 3, "tier": 1, "owner": 1, "path": 2}).slice(0, 4), layout).is_empty(), "yarım paket")
	check(NetCodec.read_story(NetCodec.story({"at": "x"}).slice(0, 5)).is_empty(), "yarım hikâye")
