extends WorldCase
## Canlı yakalama, ceset sürükleme ve inceleme (B9 Düşme ve yara, Ceset).

const Note := WorldPlayer.Note


func furnish(layout: RegionLayout) -> void:
	layout.add_station("guard", "Muhafız", Vector3(20, 0, 0), "Kasaba")


func tie() -> void:
	knock_down(B)
	run(seconds("custody.tie_s"), command(Press.SEIZE))
	run(1)


func told(id: int, note: Note) -> bool:
	return world.players[id].messages.any(func(message: WorldPlayer.Message) -> bool: return message.note == note)


func test_tying_takes_time_and_stops_the_bleeding() -> void:
	knock_down(B)
	run(seconds("custody.tie_s") - 1, command(Press.SEIZE))
	check_eq(a.tow, 0, "erken bağlandı")
	run(1, command(Press.SEIZE))
	check_eq(a.tow, B, "bağlanmadı")
	check(b.mark & FighterState.Mark.BOUND != 0, "esir işaretlenmedi")
	var blood := b.blood_ticks
	run(seconds("downed.bleed_s") + 30)
	check(not b.is_dead() and b.blood_ticks == blood, "bağlı esir kanadı")


func test_subdued_target_is_tied_faster() -> void:
	b.effects[Effects.Status.STUN] = 60
	knock_down(B)
	# Olay dünyanın adımından geçsin ki bağlama kuralı görsün.
	world._queued.append_array(log)
	run(roundi(seconds("custody.tie_s") * balance.num("custody.subdued_factor")), command(Press.SEIZE))
	check_eq(a.tow, B, "sersemken düşen çabuk bağlanmadı")


func test_captive_cannot_help_itself_and_is_dragged() -> void:
	tie()
	run(seconds("downed.self_help_s") + 10, command(), command(Press.INTERACT, Vector2.ZERO, PI))
	check(b.is_down(), "bağlıyken kendi kalktı")
	run(120, command(0, Vector2(1, 0)))
	check(a.position.x > 1.0, "yakalayan yürüyemedi")
	check(a.position.distance_to(b.position) < balance.num("custody.drag_distance") + 0.5, "esir geride kaldı")


func test_dragging_slows_and_disarms() -> void:
	tie()
	var start := a.position
	run(60, command(Press.SPRINT, Vector2(1, 0)))
	var slow := a.position.distance_to(start)
	run(1, command(Press.LIGHT))
	check(a.action == Action.FREE, "sürüklerken vurdu")
	run(1, command(Press.SEIZE))
	check_eq(a.tow, 0, "bağ çözülmedi")
	start = a.position
	run(60, command(Press.SPRINT, Vector2(1, 0)))
	check(a.position.distance_to(start) > slow * 1.5, "sürüklemek yavaşlatmadı")


func test_release_leaves_the_captive_bleeding_again() -> void:
	tie()
	run(1, command(Press.SEIZE))
	check(b.is_down() and b.mark & FighterState.Mark.BOUND == 0, "bağ kalktı ama durum yanlış")
	run(seconds("downed.bleed_s") + 1)
	check(b.is_dead(), "çözülen yaralı kanamadı")


func test_bond_breaks_on_its_own() -> void:
	tie()
	run(seconds("custody.max_s"))
	check_eq(a.tow, 0, "bağ süresiz kaldı")


func test_captor_falling_frees_the_captive() -> void:
	tie()
	knock_down(A)
	run(1)
	check_eq(a.tow, 0, "yerdeki tutmayı sürdürdü")
	check(b.mark & FighterState.Mark.BOUND == 0, "esir bağlı kaldı")


func test_friend_unties_by_helping() -> void:
	tie()
	var c := world.add_player(3, "can")
	place(3, b.position + Vector3(0.8, 0, 0))
	for i in seconds("downed.help_light_s") + 5:
		world.step({3: command(Press.INTERACT)})
	check(not b.is_down(), "arkadaşı kaldıramadı")
	check_eq(a.tow, 0, "kalkan esir hâlâ bağlı")
	check(c != null, "üçüncü oyuncu yok")


func test_giving_up_counts_for_the_captor() -> void:
	knock_down(B)
	world.society.bounties.place("bora", "can", 50)
	var money := world.players[A].money
	run(seconds("custody.tie_s"), command(Press.SEIZE))
	run(seconds("downed.give_up_s") + 1, command(), command(Press.FINISH, Vector2.ZERO, PI))
	check(b.is_dead(), "vazgeçemedi")
	check_eq(world.players[A].money, money + 50, "ödül bağlayana gitmedi")


func test_wanted_captive_is_delivered_to_the_guard() -> void:
	tie()
	world.society.justice.law.witness("Kasaba", Law.Crime.MURDER, "bora", "can", "yol", 1, world.combat.tick)
	world.society.bounties.place("bora", "can", 80)
	var money := world.players[A].money
	world.combat.fighters[A].position = Vector3(19, 0, 0)
	world.combat.fighters[B].position = Vector3(18, 0, 0)
	run(seconds("custody.deliver_s") + 1, command(Press.SEIZE))
	check(told(A, Note.CAPTIVE_DELIVERED), "teslim edilmedi")
	check_eq(world.players[A].money, money + 80, "ödül ödenmedi")
	check(world.society.justice.law.sentences.has("bora"), "yargılanmadı")
	check(not b.is_down() and a.tow == 0, "teslim edilen hâlâ bağlı")


func test_guard_refuses_the_unwanted() -> void:
	tie()
	world.combat.fighters[A].position = Vector3(19, 0, 0)
	world.combat.fighters[B].position = Vector3(18, 0, 0)
	run(seconds("custody.deliver_s") + 1, command(Press.SEIZE))
	check(told(A, Note.CAPTIVE_UNWANTED), "uyarı yok")
	check_eq(a.tow, B, "aranmayan teslim alındı")


func test_leaving_while_captive_is_death() -> void:
	tie()
	world.remove_player(B)
	run(1)
	check_eq(a.tow, 0, "kopanın bağı sürdü")
	check(world.away["bora"].respawn_ticks == 0 and world.away["bora"].is_dead_away, "kopmak ölümden kaçırdı")


func corpse_of_b() -> WorldObject:
	knock_down(B)
	run(seconds("downed.finish_s") + 1, command(Press.FINISH))
	for object: WorldObject in world.objects.all.values():
		if object.kind == WorldObject.Kind.CORPSE:
			return object
	return null


func test_corpse_is_dragged_and_dropped() -> void:
	var body := corpse_of_b()
	check(body != null, "ceset yok")
	run(1)
	run(seconds("custody.carry_s"), command(Press.SEIZE))
	check_eq(a.haul, body.id, "ceset alınmadı")
	run(120, command(Press.SEIZE, Vector2(1, 0)))
	check(body.position.distance_to(a.position) < balance.num("custody.drag_distance") + 0.5, "ceset gelmedi")
	run(1)
	run(1, command(Press.SEIZE))
	var left := body.position
	run(60, command(0, Vector2(1, 0)))
	check_eq(a.haul, 0, "bırakılmadı")
	check_eq(body.position, left, "bırakılan ceset yürüdü")


func test_inspection_tells_how_but_not_who() -> void:
	var body := corpse_of_b()
	check_eq(body.manner, WorldObject.Manner.FINISHED, "ölüm biçimi")
	run(1)
	run(seconds("custody.inspect_s"), command(Press.FINISH))
	check(told(A, Note.BODY_WHOSE) and told(A, Note.BODY_FINISHED) and told(A, Note.BODY_AGE), "inceleme sonucu yok")
	check(world.custody.has_proof("ada", world.combat.tick), "delil sayılmadı")
