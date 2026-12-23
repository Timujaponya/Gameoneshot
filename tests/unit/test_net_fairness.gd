extends NetCase
## Gecikme telafisi: saldıranın ekranında değen kılıç sunucuda da isabet eder (9.11, TECH.md).

## [ad, gidiş dönüş ms, dalgalanma ms, kayıp %]
const LINKS: Array[Array] = [
	["yerel", 0.0, 0.0, 0.0], ["iyi", 40.0, 5.0, 0.5], ["orta", 100.0, 20.0, 2.0], ["kötü", 180.0, 30.0, 5.0],
]


## 0. oyuncu, yanından geçip duran 1. oyuncuya saldırır. Saldıranın ekranında kılıcın değdiği
## saldırılar ile sunucunun isabet saydıkları: [ekranda, sunucuda, ikisinde aynı, toplam].
func _swing_at_strafing_target(link: Array) -> Array[int]:
	start_server()
	add_client(link[1], link[2], link[3])
	add_client(link[1], link[2], link[3])
	run(90)
	var me := clients[0]
	var foe := clients[1]
	server.world.reset_fighter(me.id, Vector3(0, 0, 1.75), 0.0)
	server.world.reset_fighter(foe.id, Vector3(-1.5, 0, 0), PI)
	run(60)
	var seen: Dictionary[int, bool] = {}
	var landed: Dictionary[int, bool] = {}
	# [ekrandaki, sunucudaki] kaçıncı saldırı
	var state := [0, 0]
	for i in 60 * 30:
		var before := me.world.fighters[me.id].copy()
		var logged := server_events.size()
		run(1, func(k: int) -> CombatInput:
			if k == 0:
				return command(Press.LIGHT if i % 80 < 3 else 0, Vector2(0, 1.75 - me.world.fighters[me.id].position.z))
			# İtilse de aynı iki nokta arasında gidip gelir.
			var goal := Vector3(1.5 if (i / 50) % 2 == 0 else -1.5, 0, 0) - foe.world.fighters[foe.id].position
			return command(0, Vector2(goal.x, goal.z) * 4.0, PI))
		# Can ve stamina bitmesin, poise sendeletmesin: yalnızca isabet ölçülüyor.
		for s: FighterState in server.world.fighters.values():
			s.health = 100.0
			s.stamina = 100.0
			s.poise_taken = 0.0
		for event: CombatEvent in server_events.slice(logged):
			if event.type == Type.ATTACK_STARTED:
				state[1] += 1
			elif event.type == Type.HIT:
				landed[state[1]] = true
		var s := me.world.fighters[me.id]
		if s.action != Action.ATTACK:
			continue
		if before.action != Action.ATTACK or before.attack_index != s.attack_index:
			state[0] += 1
		var attack := me.def_of(me.id).attacks[s.attack_index]
		if attack.phase_at(s.action_tick) == AttackDef.Phase.ACTIVE:
			var mine := s.copy()
			mine.hit_ids.clear()
			var t0 := float(s.action_tick - attack.windup) / attack.active
			var swept := BladeSweep.sweep(mine, before.position, before.yaw, me.def_of(me.id), t0,
					t0 + 1.0 / attack.active, [me.shown[foe.id]], me.world.arena)
			if not swept.contacts.is_empty():
				seen[state[0]] = true
	var same := 0
	for number in range(1, state[1] + 1):
		same += int(seen.has(number) == landed.has(number))
	return [seen.size(), landed.size(), same, state[1]]


func test_what_the_attacker_sees_is_what_lands() -> void:
	for link in LINKS:
		# Kötü hatta tek ölçüm (23 saldırı) paketlerin sırasına göre 17 ile 23 arasında oynar; üç ayrı hattın toplamına bakılır.
		var result: Array[int] = [0, 0, 0, 0]
		for one: int in ([7, 20, 40] if link[0] == "kötü" else [7]):
			link_seed = one
			var measured := _swing_at_strafing_target(link)
			for i in 4:
				result[i] += measured[i]
		print("         %s: ekranda %d, sunucuda %d, uyuşan %d/%d" % ([link[0]] + result))
		check(result[3] >= 20 and result[0] >= 5, "%s: ölçüm yetersiz %s" % [link[0], result])
		# "kötü" hatta gereken geri sarma net.max_rewind_s sınırını aşar; fark oradan gelir.
		check(result[2] >= result[3] * (0.8 if link[0] == "kötü" else 0.95), "%s: ekran ile sunucu uyuşmuyor %s" % [link[0], result])
