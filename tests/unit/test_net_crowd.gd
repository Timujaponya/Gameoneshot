extends NetCase
## Kalabalık: görüşteki kimse paketten düşmez, uzaktaki seyrek gelir ama kesintisiz görünür (B1, V-124).

const FIRST := 20000


## Halkalar hâlinde duran savaşçılar: metre -> kişi.
func _surround(rings: Dictionary[int, int]) -> void:
	var id := FIRST + server.world.fighters.size()
	var def := FighterDef.load_from(balance, "player")
	var middle := real(clients[0]).position
	for radius in rings:
		for i in rings[radius]:
			var at := middle + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * i / rings[radius])
			server.world.add_fighter(id, def, at)
			id += 1


func _snapshot_of(k: int, events: Array[NetMessages.NumberedEvent] = []) -> NetMessages.Snapshot:
	var sessions: Array[MatchServer.Session] = [server._sessions[k]]
	return NetCodec.read_snapshot(server._composer.compose(sessions, events)[0], ItemCatalog.shared(balance), AbilityBook.shared(balance))


func _ids(states: Array[FighterState]) -> Array:
	return states.map(func(s: FighterState) -> int: return s.id)


func test_everyone_in_view_is_in_every_snapshot() -> void:
	add_client()
	run(30)
	server.world.reset_fighter(clients[0].id, Vector3.ZERO, 0.0)
	_surround({5: 10, 12: 30, 20: 30, 30: 40, 44: 30, 60: 20})
	var here := real(clients[0]).position
	var in_view := server.world.fighters.values().filter(func(s: FighterState) -> bool:
		return s.id != clients[0].id and s.position.distance_to(here) < balance.num("net.view_range")).size()
	check_eq(in_view, 140, "kurulum")
	var full: Dictionary[int, int] = {}
	for i in 40:
		server.world.tick += 2
		var message := _snapshot_of(0)
		var all := _ids(message.others) + Array(message.held)
		var once: Dictionary[int, bool] = {}
		for id: int in all:
			once[id] = true
		check_eq([all.size(), once.size()], [in_view, in_view], "%d. pakette görülenler" % i)
		if i < 30:
			continue
		for s in message.others:
			full[s.id] = full.get(s.id, 0) + 1
			check_eq(s.position, server.world.fighters[s.id].position, "yeri")
	for id: int in full:
		var away := server.world.fighters[id].position.distance_to(here)
		var expected := 10 if away < balance.num("net.near_least") else 5
		# Tam gösterilen alan kalabalığın sınırında gidip gelir; aradakiler bundan sık gelebilir.
		check(full[id] == expected or full[id] > expected and away < balance.num("net.near_range"), "%.0f m uzaktakinin durumu %d kez geldi" % [away, full[id]])
	check_eq(full.size(), in_view, "durumu hiç gelmeyen var")


func test_small_company_is_always_sent_in_full() -> void:
	add_client()
	run(30)
	server.world.reset_fighter(clients[0].id, Vector3.ZERO, 0.0)
	_surround({5: 4, 20: 12})
	for i in 6:
		server.world.tick += 2
		check_eq([_snapshot_of(0).others.size(), _snapshot_of(0).held.size()], [16, 0], "yakındaki az kişi")


func test_far_walker_moves_without_stutter() -> void:
	add_client()
	add_client()
	run(60)
	server.world.reset_fighter(clients[0].id, Vector3.ZERO, 0.0)
	server.world.reset_fighter(clients[1].id, Vector3(30, 0, 0), 0.0)
	_surround({12: 40})
	run(90)
	var id := clients[1].id
	var steps: Array[float] = []
	var last := [Vector3.ZERO]
	run(160, func(k: int) -> CombatInput:
		if k == 0:
			steps.append(clients[0].shown[id].position.distance_to(last[0]))
			last[0] = clients[0].shown[id].position
		return command(0, Vector2(0, -1) if k == 1 else Vector2.ZERO))
	steps = steps.slice(60)
	var speed := real(clients[1]).velocity.length() * CombatRules.DT
	check(speed > 0.03, "yürümüyor")
	check(steps.min() > speed * 0.8 and steps.max() < speed * 1.2, "%.3f yerine %.3f ile %.3f m arasında" % [speed, steps.min(), steps.max()])


func test_own_events_survive_a_noisy_fight() -> void:
	add_client()
	run(30)
	var id := clients[0].id
	var here := real(clients[0]).position
	var events: Array[NetMessages.NumberedEvent] = []
	for i in 200:
		var one := NetMessages.NumberedEvent.new()
		one.number = server._event_number + 1 + i
		one.tick = server.world.tick
		one.event = CombatEvent.create(Type.HIT, FIRST, here + Vector3(20.0 if i % 2 else 3.0, 0, 0))
		one.event.target = id if i in [3, 50, 199] else FIRST + 1
		events.append(one)
	var got := _snapshot_of(0, events).events
	check_eq(got.size(), NetCodec.MAX_EVENTS, "paketteki olay")
	check_eq(got.filter(func(one: NetMessages.NumberedEvent) -> bool: return one.event.target == id).size(), 3, "kendi olayları")
	for i in range(1, got.size()):
		check(got[i].number > got[i - 1].number, "olaylar sıralı değil")


func test_world_holds_more_than_a_thousand_characters() -> void:
	var game := server.game
	for number in range(1, Creatures.FIRST_ID):
		var player := WorldPlayer.new()
		player.number = number
		player.account = "hesap%d" % number
		game.away[player.account] = player
	add_client()
	run(60)
	check_eq(clients[0].id, Census.HIGH_FIRST, "bininci karakterin numarası")
	add_client()
	run(60)
	check_eq(clients[1].id, Census.HIGH_FIRST + 1, "sonraki")
	server.world.reset_fighter(clients[0].id, Vector3(0, 0, 1.4), 0.0)
	server.world.reset_fighter(clients[1].id, Vector3.ZERO, PI)
	run(60)
	run(60, func(k: int) -> CombatInput: return command(Press.LIGHT if k == 0 else 0, Vector2.ZERO, 0.0 if k == 0 else PI))
	run(20)
	var hits := seen_events[1].filter(func(e: CombatEvent) -> bool: return e.type == Type.HIT)
	check(hits.size() > 0 and hits[0].source == clients[0].id and hits[0].target == clients[1].id, "vuruş büyük numarayla ulaşmadı")


func test_player_numbers_never_meet_creature_numbers() -> void:
	for id: int in [1, 999, 10000, 32767]:
		check(Census.is_player(id), "%d oyuncu" % id)
	for id: int in [-1, 0, 1000, Wildlife.FIRST_ID, Guards.FIRST_ID, Servants.LAST_ID, Soldiers.LAST_ID, 9999, 32768]:
		check(not Census.is_player(id), "%d oyuncu değil" % id)
	var code := Notary.pack(Census.HIGH_LAST, Notary.Kind.CRAFT, true, 2, 200)
	check_eq([code & 0xffff, code >> 16 & 3, code >> 18 & 1, code >> 19 & 3, code >> 21], [Census.HIGH_LAST, int(Notary.Kind.CRAFT), 1, 2, 200], "sözleşme teklifi")
	check(code < 1 << 32, "teklif pakete sığmıyor")


func test_nearest_station_matches_full_search() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var layout := RegionLayouts.world()
	for i in 400:
		var station := layout.stations[dice.randi() % layout.stations.size()]
		var at := station.position + Vector3(dice.randf_range(-12, 12), 0, dice.randf_range(-12, 12))
		var kinds: Array[String] = []
		if i % 2:
			kinds.append(station.kind)
		for reach: float in [3.4, 30.0]:
			check_eq(layout.station_near(at, reach, kinds), layout._nearest_of(range(layout.stations.size()), at, reach, kinds), "en yakın iş yeri")


func test_rooms_and_halls_do_not_touch() -> void:
	var rooms := RegionLayouts.world().arena.rooms
	check(rooms.size() > RegionLayouts.ROOMS, "kapalı zindan yok")
	for i in rooms.size():
		for k in range(i + 1, rooms.size()):
			check(rooms[i].distance_to(rooms[k]) > balance.num("net.view_range") * 2.0, "%d ve %d. oda iç içe" % [i, k])
	# Eski kayıttaki zindan eşyası yerinde kalsın.
	check_eq(rooms[RegionLayouts.ROOMS], Vector3(CombatArena.ROOMS_AT + 32 * 120.0, 0, 0), "ilk kapalı zindan")


func test_rewound_place_is_the_sampled_place() -> void:
	var history := CombatHistory.new(60)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for tick in range(2, 40, 2):
		var states: Array[FighterState] = []
		for id in 3:
			# İkinci savaşçı seyrek gelir.
			if id == 1 and tick % 4 == 0:
				continue
			var s := FighterState.new()
			s.id = id
			s.position = Vector3(tick * 0.1 * id, 0, 40.0 if id == 2 and tick > 20 else 0.0)
			s.action_tick = tick % 7
			states.append(s)
		history.record(tick, states)
	for i in 200:
		var at := dice.randf_range(0.0, 45.0)
		for id in 3:
			check(history.place(id, at, Vector3.INF).distance_to(history.sample(id, at).position) < 0.0001, "%d, %.1f" % [id, at])
	check_eq(history.place(9, 10.0, Vector3.ONE), Vector3.ONE, "kaydı olmayan")
