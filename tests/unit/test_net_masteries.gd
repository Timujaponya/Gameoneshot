extends NetCase
## Mastery yetenekleri iki istemciyle, kötü hatta: sunucu kullandırır, sahibi ve karşısındaki görür.


func test_every_mastery_is_used_between_two_clients() -> void:
	start_server("red")
	for i in 2:
		add_client(100.0, 20.0, 2.0)
	run(60)
	var book := server.world.rules.book
	for mastery: AbilityBook.Mastery in book.masteries.slice(1):
		if mastery.ability.needs_body > 0.0:
			continue
		var growth := server.game.players[clients[0].id].growth
		growth.path = mastery.path
		growth.mastery = mastery.id
		server.game.sync_growth(clients[0].id)
		for i in 2:
			var s := real(clients[i])
			s.position = Vector3(0, 0, 1.9 * (1 - i))
			s.velocity = Vector3.ZERO
			s.health = 90.0
			s.stamina = 100.0
			s.essence = 100.0
			s.cooldowns.fill(0)
		run(30, func(i: int) -> CombatInput: return command(0, Vector2.ZERO, 0.0 if i == 0 else PI))
		server_events.clear()
		seen_events[1].clear()
		var ticks := [0]
		run(mastery.ability.total() + 60, func(i: int) -> CombatInput:
			ticks[0] += i
			return command(Press.SKILL_3 if i == 0 and ticks[0] < 6 else 0, Vector2.ZERO, 0.0 if i == 0 else PI))
		var is_cast := func(e: CombatEvent) -> bool: return e.type == Type.CAST and e.ability == mastery.ability.id
		check_eq(server_events.filter(is_cast).size(), 1, "%s: sunucu bir kez kullandırmalı" % mastery.key)
		check(seen_events[1].any(is_cast), "%s: karşı ekranda görünmeli" % mastery.key)
		check_eq(clients[0].shown[clients[0].id].mastery, mastery.id, "%s: dal kendi ekranında" % mastery.key)
		check(clients[0].shown[clients[0].id].position.distance_to(real(clients[0]).position) < 0.3, "%s: tahmin ayrı düştü" % mastery.key)
