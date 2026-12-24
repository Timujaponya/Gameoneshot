extends EconomyCase
## İzler, iz gizleme ve tehlike belirtisi (B16 10.7-10.9).

const WILD := Vector3(-40, 0, -40)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_biome("mountain", 0, 0)
	layout.add_camp("ghoul", Vector3(-80, 0, 60), 2, 1.0)
	layout.add_place("Yuva", Vector3(-80, 0, 60), 11.0)


func set_skill(id: int, level: int) -> void:
	var skill := world.experience.book.by_key("tracking")
	player(id).growth.xp[skill.index] = 8.0 * pow(level, 1.7) + 1.0


## B kuzeye yürür, A izlerin başında durur.
func leave_tracks(leg_wound: float = 0.0) -> void:
	place(A, WILD + Vector3(1.2, 0, -2))
	place(B, WILD)
	b.wounds[BodyZones.Zone.LEGS] = leg_wound
	run(1)
	while b.position.distance_to(WILD) < 14.0:
		run(10, command(), command(0, Vector2(0, -1), 0.0))


func seen(id: int) -> Array[Tracks.Print]:
	player(id).prints = world.tracks.seen_by(world, id)
	return player(id).prints


func read_nearest(id: int) -> int:
	player(id).messages.clear()
	check(world.tracks.read(world, id, seen(id)[0].id), "iz okunamadı")
	return player(id).messages.filter(func(m: WorldPlayer.Message) -> bool: return m.note == Note.TRACK_READ)[0].amount


func test_soft_ground_keeps_tracks_and_towns_do_not() -> void:
	leave_tracks()
	var prints := seen(A)
	check(prints.size() >= 5, "iz yok: %d" % prints.size())
	check_near(prints[0].yaw, 0.0, "yön kuzey", 0.05)
	check(seen(B).all(func(one: Tracks.Print) -> bool: return one.owner != B), "kendi izi gösterildi")
	var count := world.tracks._order.size()
	place(B, TOWN)
	run(120, command(), command(0, Vector2(0, -1), 0.0))
	check_eq(world.tracks._order.size(), count, "yerleşimde iz çıktı")


func test_biomes_hold_tracks_differently() -> void:
	leave_tracks()
	var snow := world.tracks._order[0]
	world.layout.biomes[0].kind = "forest"
	place(B, WILD + Vector3(10, 0, 0))
	run(60, command(), command(0, Vector2(0, -1), 0.0))
	var soil := world.tracks._order[-1]
	check(snow.clarity > soil.clarity and snow.life > soil.life, "kar toprakla aynı izi tuttu")


func test_old_tracks_need_skill_and_vanish() -> void:
	leave_tracks()
	var fresh := seen(A).size()
	world.combat.tick += CombatRules.to_ticks(400.0)
	check(seen(A).is_empty(), "acemi eski izi gördü")
	set_skill(A, 40)
	check_eq(seen(A).size(), fresh, "usta eski izi göremedi")
	world.combat.tick += CombatRules.to_ticks(250.0)
	check(seen(A).is_empty(), "iz silinmedi")
	world.tracks._forget(world)
	check(world.tracks._order.is_empty(), "eski iz bellekte kaldı")


func test_reading_tells_more_to_the_skilled() -> void:
	leave_tracks(0.9)
	var code := read_nearest(A)
	check_eq(code & 31, 0, "acemi fazla şey bildi")
	check_eq([code >> 16, code >> 8 & 7], [0, 0], "tür ve yön herkese")
	check_eq(News.track_text(code), "İz: insan, kuzey yönüne", "metin")
	set_skill(A, 15)
	code = read_nearest(A)
	check(code & Tracks.Known.AGE and code & Tracks.Known.STATE and not code & Tracks.Known.TRICK, "bildikleri")
	check(News.track_text(code).ends_with("çok taze, yaralıydı"), News.track_text(code))


func test_each_trail_teaches_once_and_is_followed() -> void:
	leave_tracks()
	var skill := world.experience.book.by_key("tracking")
	read_nearest(A)
	var xp := player(A).growth.xp[skill.index]
	check(xp > 0.0, "iz öğretmedi")
	read_nearest(A)
	check_eq(player(A).growth.xp[skill.index], xp, "aynı izden yine XP")
	check_eq(player(A).followed_trail, seen(A)[0].trail, "izleme")


func test_interact_key_reads_the_track() -> void:
	leave_tracks()
	place(A, WILD + Vector3(0.3, 0, -5))
	seen(A)
	run(seconds("tracks.read_s") + 2, command(Press.INTERACT))
	check(was_told(A, Note.TRACK_READ), "E izi okumadı")


func test_hiding_needs_the_kit_and_costs_speed() -> void:
	check(not act(B, Op.GAIT, 0, 0, 1), "takımsız gizledi")
	check(was_told(B, Note.NEEDS_TRAIL_KIT), "neden söylenmedi")
	give(B, item("trail_kit"))
	check(act(B, Op.GAIT, 0, 0, Tracks.Gait.SWEEPING), "gizleyemedi")
	place(B, WILD)
	b.gait = Tracks.Gait.SWEEPING
	run(60, command(), command(Press.SPRINT, Vector2(0, -1), 0.0))
	check(not b.sprinting and b.position.distance_to(WILD) < 2.4, "gizlerken hızlı: %s" % b.position.distance_to(WILD))
	b.combat_ticks = 60
	run(1)
	check_eq(b.gait, 0, "dövüşte sürdü")
	act(B, Op.GAIT, 0, 0, Tracks.Gait.SWEEPING)
	b.combat_ticks = 0
	check(act(B, Op.GAIT, 0, 0, Tracks.Gait.REVERSED), "ters basamadı")
	world.act(B, Op.DROP, player(B).inventory.find_in_bag(func(one: Item) -> bool: return one.def.hides_trail))
	check_eq(b.gait, 0, "takımı bırakınca sürdü")


func test_swept_tracks_escape_novices_and_reversed_ones_mislead_them() -> void:
	give(B, item("trail_kit"))
	place(B, WILD)
	place(A, WILD + Vector3(1, 0, -2))
	b.gait = Tracks.Gait.SWEEPING
	run(200, command(), command(0, Vector2(0, -1), 0.0))
	check(seen(A).is_empty(), "silinen izi acemi gördü")
	set_skill(A, 25)
	var code := read_nearest(A)
	check(code & Tracks.Known.SWEPT, "uzman silmeyi anlamadı")
	b.gait = Tracks.Gait.REVERSED
	place(B, WILD + Vector3(30, 0, 0))
	place(A, WILD + Vector3(31, 0, -2))
	b.gait = Tracks.Gait.REVERSED
	run(200, command(), command(0, Vector2(0, -1), 0.0))
	code = read_nearest(A)
	check(code & Tracks.Known.REVERSED and code >> 8 & 7 == 0, "uzman gerçek yönü bulamadı: %s" % News.track_text(code))
	check(world.tracks.is_trick_seen(world, A, player(A).prints[0]), "tutarsızlık işaretlenmedi")
	set_skill(A, 0)
	code = read_nearest(A)
	check(not code & Tracks.Known.REVERSED and code >> 8 & 7 == 4, "acemi yanılmadı: %s" % News.track_text(code))


func test_fights_and_camps_leave_signs() -> void:
	place(A, WILD)
	place(B, WILD + Vector3(0, 0, -1.4))
	run(100, command(Press.LIGHT))
	run(60, command(Press.HEAVY))
	var marks := world.tracks._order.map(func(one: Tracks.Print) -> int: return one.mark)
	check(marks.has(Tracks.Mark.BLOOD), "kan izi yok")
	a.combat_ticks = 0
	place(A, WILD + Vector3(30, 0, 0))
	var kit := give(A, item("camp_kit"))
	check(act(A, Op.USE, kit), "kamp kurulamadı")
	run(1)
	world.camps.all.clear()
	run(1)
	check_eq(world.tracks._order[-1].mark, Tracks.Mark.ASHES, "kampın külü yok")


func test_danger_is_vague_until_experience_sharpens_it() -> void:
	place(A, Vector3(-80, 0, 32))
	run(Danger.EVERY_TICKS)
	var told := player(A).messages.filter(func(m: WorldPlayer.Message) -> bool: return m.note == Note.DANGER_NEAR)
	check_eq(told.size(), 1, "belirti")
	check_eq(told[0].amount & 0x1fff, 0, "acemiye fazla bilgi")
	run(Danger.EVERY_TICKS * 2)
	check_eq(player(A).messages.filter(func(m: WorldPlayer.Message) -> bool: return m.note == Note.DANGER_NEAR).size(), 1, "yinelendi")
	place(A, Vector3(20, 0, -60))
	run(Danger.EVERY_TICKS)
	player(A).messages.clear()
	player(A).chart.stages[0] = Chart.Stage.REACHED
	place(A, Vector3(-80, 0, 32))
	run(Danger.EVERY_TICKS)
	told = player(A).messages.filter(func(m: WorldPlayer.Message) -> bool: return m.note == Note.DANGER_NEAR)
	check(News.danger_text(told[0].amount).ends_with("gulyabani yuvası olmalı, güney yönünde"), News.danger_text(told[0].amount))


func test_foreign_traps_show_only_up_close() -> void:
	var field := Field.new()
	for ability in world.combat.rules.book.all:
		if ability and ability.triggers:
			field.ability = ability
	field.source = B
	place(B, WILD)
	field.position = WILD
	place(A, WILD + Vector3(6, 0, 0))
	check(world.danger.is_field_seen(world, B, field), "kendi tuzağı")
	check(not world.danger.is_field_seen(world, A, field), "uzaktan görüldü")
	a.focusing = true
	set_skill(A, 10)
	check(world.danger.is_field_seen(world, A, field), "odaklanan usta görmedi")
	a.focusing = false
	place(A, WILD + Vector3(2, 0, 0))
	check(world.danger.is_field_seen(world, A, field), "yanındayken görmedi")


func test_track_packets_hide_the_owner() -> void:
	leave_tracks()
	var sent := NetCodec.tracks(seen(A), world.combat.tick, a.position, 0, func(_one: Tracks.Print) -> bool: return false)
	var got := NetCodec.read_tracks(sent)
	check_eq(got[0], world.combat.tick, "adım")
	var first: Tracks.Print = got[1][0]
	check_eq([got[1].size(), first.id, first.owner, first.trail, first.gait], [player(A).prints.size(), player(A).prints[0].id, 0, 0, 0], "iz")
	check(first.at.distance_to(player(A).prints[0].at) < 0.05, "yer")
	check(NetCodec.read_tracks(sent.slice(0, sent.size() - 1)).is_empty(), "kesik paket okundu")


## Yer bakana göre yazılır: 2,5 km'lik haritanın ucunda da santimetrelerle doğrudur (docs/WORLD.md D.2).
func test_track_packets_reach_the_edge_of_the_big_world() -> void:
	leave_tracks()
	var prints := seen(A)
	var viewer := Vector3(1240, 0, -1236)
	prints[0].at = Vector2(viewer.x + 7.31, viewer.z - 5.77)
	var got := NetCodec.read_tracks(NetCodec.tracks(prints.slice(0, 1), world.combat.tick, viewer, 0, func(_one: Tracks.Print) -> bool: return false))
	check(got[1][0].at.distance_to(prints[0].at) < 0.05, "yer %s" % got[1][0].at)
