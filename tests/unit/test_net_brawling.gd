extends NetCase
## Tekme ve boğuşma iki istemciyle, kötü hatta (9.40-9.44): sunucu karar verir, iki ekran da görür.


func _meet() -> void:
	start_server("red")
	for i in 2:
		add_client(100.0, 20.0, 2.0)
	run(60)
	for i in 2:
		var s := real(clients[i])
		s.position = Vector3(0, 0, 1.1 * (1 - i))
		s.velocity = Vector3.ZERO
	run(30, _look)


func _look(i: int) -> CombatInput:
	return command(0, Vector2.ZERO, 0.0 if i == 0 else PI)


## Birinci istemci tuşa kısa basar, sonra beklenir.
func _press(button: int, ticks: int) -> void:
	var left := [6]
	run(ticks, func(i: int) -> CombatInput:
		var input := _look(i)
		if i == 0 and left[0] > 0:
			left[0] -= 1
			input.buttons = button
		return input)


func test_grab_and_toss_between_two_clients() -> void:
	_meet()
	_press(Press.GRAPPLE, 70)
	var holder := real(clients[0])
	var held := real(clients[1])
	check_eq([holder.action, held.action], [FighterState.Action.HOLD, FighterState.Action.HELD], "sunucuda tutmadı")
	check_eq(clients[1].shown[held.id].action, FighterState.Action.HELD, "tutulan kendi ekranında görmüyor")
	check_eq(clients[0].shown[holder.id].action, FighterState.Action.HOLD, "tutan kendi ekranında görmüyor")
	check(clients[1].shown[held.id].position.distance_to(held.position) < 0.3, "tutulanın yeri ayrı düştü")
	_press(Press.HEAVY, 90)
	check(held.health < 100.0, "fırlatma vurmadı")
	check(seen_events[1].any(func(e: CombatEvent) -> bool: return e.type == Type.RELEASED), "çözülme ekrana gelmedi")
	check(clients[1].shown[held.id].position.distance_to(held.position) < 0.3, "fırlatılanın yeri ayrı düştü")


func test_kick_is_judged_once_by_the_server() -> void:
	_meet()
	server_events.clear()
	_press(Press.KICK, 90)
	var hits := server_events.filter(func(e: CombatEvent) -> bool: return e.type == Type.HIT)
	check_eq(hits.size(), 1, "tekme sayısı")
	check_eq(hits[0].ability, CombatEvent.BRAWL, "tekme kodu")
