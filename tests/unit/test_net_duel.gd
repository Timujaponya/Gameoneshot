extends NetCase
## İki bot, dört bağlantı kalitesinde baştan sona dövüşür; iki ekran da aynı olayları görür.

## [ad, gidiş dönüş ms, dalgalanma ms, kayıp %]
const LINKS: Array[Array] = [
	["yerel", 0.0, 0.0, 0.0], ["iyi", 40.0, 5.0, 0.5], ["orta", 100.0, 20.0, 2.0], ["kötü", 180.0, 30.0, 5.0],
]


func test_bots_fight_to_the_end_on_every_link() -> void:
	for link in LINKS:
		start_server()
		var brains: Array[DummyBrain] = []
		for mode: DummyBrain.Mode in [DummyBrain.Mode.FIGHT, DummyBrain.Mode.SWING]:
			add_client(link[1], link[2], link[3])
			var brain := DummyBrain.new(balance, Vector3.ZERO)
			brain.set_mode(mode)
			brains.append(brain)
		var worst := 0.0
		var seconds := 0
		while count(server_events, Type.DOWNED) == 0 and seconds < 180:
			seconds += 1
			run(60, func(k: int) -> CombatInput:
				var me := clients[k]
				var foe := clients[1 - k]
				if not me.shown.has(foe.id):
					return still(me)
				return brains[k].think(me.world.fighters[me.id], me.shown[foe.id]))
			for client in clients:
				worst = maxf(worst, client.correction.length())
		print("         %s: %d sn, %d isabet, %d blok, %d parry, tepki %d ms, en büyük düzeltme %.2f m" % [link[0], seconds,
				count(server_events, Type.HIT), count(server_events, Type.BLOCKED), count(server_events, Type.PARRIED),
				roundi(clients[0].response_time * 1000.0), worst])
		check_eq(count(server_events, Type.DOWNED), 1, "%s: dövüş bitmedi" % link[0])
		run(60)
		for k in 2:
			for type: CombatEvent.Type in [Type.HIT, Type.BLOCKED, Type.PARRIED, Type.STAGGERED, Type.DOWNED]:
				check_eq(count(seen_events[k], type), count(server_events, type), "%s: %d. ekranda olay %d" % [link[0], k, type])
