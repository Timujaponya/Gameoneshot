extends EconomyCase
## Rehberlik, grup ve son bilinen konum (B16 10.16, 10.17).

const FAR := Vector3(-30, 0, 30)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.arena.half_extent = 200.0
	layout.add_station("guide", "Rehber", TOWN + Vector3(10, 0, 0), "Kasaba")
	layout.stations[-1].facing = Vector3(-1, 0, 0)
	layout.add_station("board", "Pano", TOWN + Vector3(-10, 0, 0), "Kasaba")
	layout.add_place("Kasaba", TOWN, 15.0)
	layout.add_place("Tepe", TOWN + Vector3(60, 0, 0), 6.0)
	layout.add_place("Uzak Göl", TOWN + Vector3(0, 0, -150), 6.0)
	layout.add_place("Yuva", TOWN + Vector3(0, 0, 100), 11.0)
	layout.add_camp("ghoul", TOWN + Vector3(0, 0, 100), 2, 1.0)
	# Yolun üstünde duvar.
	layout.arena.add_box(TOWN + Vector3(35, 1.5, 0), Vector3(1, 3, 20), 0.0, "wood")


func place_named(text: String) -> int:
	return world.layout.places.find_custom(func(p: RegionLayout.Place) -> bool: return p.name == text)


func guide() -> Guides.Guide:
	return world.guides.all[0]


func hire(text: String) -> bool:
	place(A, TOWN + Vector3(9, 0, 1))
	run(1)
	return act(A, Op.HIRE_GUIDE, 0, 0, place_named(text))


## A rehberi izler; durum değişince ya da süre dolunca durur.
func follow(limit: int = 4000) -> void:
	for i in limit:
		if guide().state != Guides.State.LEADING:
			return
		var g := world.combat.fighters[guide().id]
		if a.position.distance_to(g.position) > 5.0:
			a.position = g.position - g.forward() * 3.0
		run(1)


func test_a_guide_walks_you_there_for_money() -> void:
	player(A).money = 100
	var price := world.guides.price(world, guide(), place_named("Tepe"))
	check(hire("Tepe"), "tutulamadı")
	check_eq(player(A).money, 100 - (price - price / 2), "ilk yarı")
	run(10)
	check(world.combat.fighters[guide().id].position.distance_to(world.layout.places[place_named("Tepe")].position) > 40.0, "ışınlandı")
	follow()
	check(was_told(A, Note.GUIDE_ARRIVED), "varılmadı")
	check_eq(player(A).money, 100 - price, "kalanı")
	place(A, world.combat.fighters[guide().id].position)
	run(Cartography.EVERY_TICKS)
	check(player(A).chart.stages[place_named("Tepe")] == Chart.Stage.REACHED, "yer yürünerek keşfedilmedi")


func test_a_guide_will_not_go_for_nothing() -> void:
	player(A).money = 0
	check(not hire("Tepe"), "parasız tuttu")
	check(was_told(A, Note.TOO_POOR), "neden söylenmedi")
	player(A).money = 500
	check(not hire("Kasaba"), "bulunduğu yere götürdü")
	check(hire("Tepe"), "tutulamadı")
	place(B, TOWN + Vector3(9, 0, 1))
	player(B).money = 500
	check(not act(B, Op.HIRE_GUIDE, 0, 0, place_named("Tepe")), "yoldaki rehber tutuldu")
	check(was_told(B, Note.GUIDE_AWAY), "neden söylenmedi")


func test_a_guide_waits_then_gives_up() -> void:
	player(A).money = 100
	hire("Tepe")
	place(A, TOWN + Vector3(-60, 0, 0))
	run(400)
	check(was_told(A, Note.GUIDE_WAITS), "beklemedi")
	check_eq(guide().state, Guides.State.LEADING, "hemen döndü")
	run(seconds("guides.wait_s"))
	check(was_told(A, Note.GUIDE_LEFT), "dönmedi")
	check_eq(guide().client, 0, "hâlâ onunla")


func test_far_places_are_hearsay_and_may_be_wrong() -> void:
	player(A).money = 200
	var far := place_named("Uzak Göl")
	check_eq(world.guides.knowledge(world, guide(), far), 1, "bilgisi")
	hire("Uzak Göl")
	check(guide().is_unsure, "emin")
	var paid := player(A).money
	follow()
	check(was_told(A, Note.GUIDE_UNSURE), "yanıldığını söylemedi")
	check_eq(player(A).money, paid, "bulamadığı yerin kalanını aldı")


func test_a_guide_stops_short_of_a_nest_and_flees_when_hurt() -> void:
	player(A).money = 200
	hire("Yuva")
	var last := guide().path[-1]
	check(last.distance_to(Vector2(TOWN.x, TOWN.z + 100)) >= balance.num("guides.nest_gap") - 2.0, "yuvaya girdi: %s" % last)
	run(60)
	var hit := CombatEvent.create(CombatEvent.Type.HIT, A, Vector3.ZERO, guide().id)
	world.guides.after_step(world, [hit] as Array[CombatEvent])
	check(was_told(A, Note.GUIDE_FLED), "kaçmadı")


func test_a_dead_guide_is_replaced_later() -> void:
	player(A).money = 200
	hire("Tepe")
	world._queued.append(world.combat.kill(guide().id, -1))
	run(2)
	check(was_told(A, Note.GUIDE_DIED), "ölümü söylenmedi")
	check_eq(guide().state, Guides.State.DEAD, "durum")
	run(seconds("guides.respawn_s") + 2)
	check_eq(guide().state, Guides.State.HOME, "yenisi gelmedi")


func test_no_guide_enters_the_lawless_zone() -> void:
	world.risk = RiskZones.new(balance, PackedInt32Array([3]))
	check(world.guides.heard_of(world, "Kasaba").is_empty(), "siyah bölgeye götürüyor")


func test_news_is_this_mornings_hearsay() -> void:
	player(A).money = 50
	place(A, TOWN + Vector3(9, 0, 1))
	run(1)
	for spot in world.creatures.spots:
		world.creatures.keep_dead(world.creatures.spots.find(spot), 999999)
	check(act(A, Op.ASK_NEWS), "haber alınmadı")
	var sight: MapInk.Sight = player(A).ink.sights.values()[0]
	check(sight.is_hearsay and not sight.is_quiet, "sabahki hâli değil")
	check_eq(player(A).money, 50 - int(balance.num("guides.news_price")), "ücret")


func test_a_guide_job_pays_when_both_arrive() -> void:
	player(A).money = 100
	place(A, TOWN + Vector3(-10, 0, 1))
	place(B, TOWN + Vector3(-10, 0, 2))
	var hill := place_named("Tepe")
	check(not act(A, Op.POST_JOB, 0, 30, JobBoard.Kind.GUIDE | place_named("Kasaba") << 8), "bulunduğu yere rehber")
	check(act(A, Op.POST_JOB, 0, 30, JobBoard.Kind.GUIDE | hill << 8), "ilan")
	var job := world.society.board.all[0]
	check_eq(world.society.describe(job), "Rehberlik: Tepe", "adı")
	check(act(B, Op.TAKE_JOB, 0, 0, job.id), "üstlenme")
	check(not act(B, Op.HAND_IN, 0, 0, job.id), "yürümeden teslim")
	var before := player(B).money
	place(A, world.layout.places[hill].position)
	run(60)
	check_eq(job.state, JobBoard.State.TAKEN, "rehbersiz ödendi")
	place(B, world.layout.places[hill].position + Vector3(3, 0, 0))
	run(60)
	check_eq([job.state, player(B).money], [JobBoard.State.PAID, before + 30], "ödeme")


func team() -> void:
	place(A, FAR)
	place(B, FAR + Vector3(2, 0, 0))
	run(1)
	check(act(A, Op.PARTY_ASK, 0, 0, B), "çağıramadı")
	check(act(B, Op.PARTY_ASK, 0, 0, A), "kabul edemedi")


func test_a_party_needs_both_sides_and_peace() -> void:
	place(A, FAR)
	place(B, FAR + Vector3(2, 0, 0))
	act(A, Op.PARTY_ASK, 0, 0, B)
	check_eq([a.party, b.party], [0, 0], "sormadan kurdu")
	a.combat_ticks = 60
	check(not act(B, Op.PARTY_ASK, 0, 0, A), "dövüşte kuruldu")
	a.combat_ticks = 0
	check(act(B, Op.PARTY_ASK, 0, 0, A), "kabul")
	check(a.party != 0 and a.party == b.party, "aynı grup değil")
	b.combat_ticks = 60
	check(not act(B, Op.PARTY_LEAVE), "dövüşürken ayrıldı")
	b.combat_ticks = 0
	check(not act(B, Op.PARTY_DROP, 0, 0, A), "öncü olmayan çıkardı")
	check(act(A, Op.PARTY_DROP, 0, 0, B), "öncü çıkaramadı")
	check_eq([a.party, b.party, world.parties.all.size()], [0, 0, 0], "grup kaldı")


func test_a_distant_member_leaves_a_last_known_place() -> void:
	team()
	run(Parties.EVERY_TICKS)
	var seen: Parties.Companion = player(A).companions[B]
	check(seen.is_live, "yakındaki bilinmiyor")
	var last := seen.at
	place(B, FAR + Vector3(170, 0, 0))
	run(120)
	check(not seen.is_live and seen.at == last, "uzaktakinin yeri biliniyor")
	place(B, FAR + Vector3(60, 0, 0))
	run(Parties.EVERY_TICKS)
	check(seen.is_live, "yaklaşınca bilinmedi")


func test_land_and_night_shorten_the_reach() -> void:
	team()
	world.climate.day = 0.5
	b.position = FAR + Vector3(80, 0, 0)
	world.layout.biomes.clear()
	world.layout.add_biome("steppe", 0, 0)
	check(world.parties.is_in_touch(world, A, B), "bozkırda")
	world.layout.biomes[0].kind = "mountain"
	check(not world.parties.is_in_touch(world, A, B), "dağda")
	world.layout.biomes[0].kind = "forest"
	check(world.parties.is_in_touch(world, A, B), "gündüz ormanda")
	world.climate.day = 0.0
	check(not world.parties.is_in_touch(world, A, B), "gece ormanda")


func test_a_lost_connection_keeps_the_seat_for_a_while() -> void:
	team()
	run(Parties.EVERY_TICKS)
	world.remove_player(B)
	run(Parties.EVERY_TICKS * 2)
	check(not player(A).companions[B].is_live, "kopan görünüyor")
	b = world.add_player(B, "bora")
	check_eq(b.party, a.party, "dönünce grubunda değil")
	world.remove_player(B)
	run(Parties.EVERY_TICKS)
	world.combat.tick += CombatRules.to_ticks(balance.num("party.absent_s"))
	run(Parties.EVERY_TICKS * 2)
	check_eq(a.party, 0, "gelmeyen beklendi")


func test_signs_are_physical_and_anyone_can_scatter_them() -> void:
	place(A, FAR)
	a.yaw = PI / 2
	check(act(A, Op.SIGN), "taş konmadı")
	var sign: Rigs.Rig = world.rigs.all.values()[0]
	check_eq(Navigation.heading(Vector2.ZERO, Vector2(sign.forward().x, sign.forward().z)), "batı", "yönü")
	place(B, sign.position)
	run(seconds("rigs.take_s") + 2, command(), command(Press.INTERACT))
	check(world.rigs.all.is_empty(), "dağıtılamadı")
	for i in 7:
		place(A, FAR - Vector3(i * 4, 0, 0))
		act(A, Op.SIGN)
	check_eq(world.rigs.all.size(), int(balance.num("rigs.signs")), "sınır")
	place(A, TOWN)
	check(not act(A, Op.SIGN), "yerleşime kondu")


func test_party_packets() -> void:
	team()
	run(Parties.EVERY_TICKS)
	var sent := NetCodec.party(world.parties.of(A).members, player(A).companions, world.combat.tick)
	var got := NetCodec.read_party(sent)
	check_eq([got[1][0].number, got[1][0].seen_tick, got[1][1].number, got[1][1].is_live], [A, -1, B, true], "üyeler")
	check_eq(got[1][1].at, player(A).companions[B].at, "yer")
	check(NetCodec.read_party(sent.slice(0, sent.size() - 1)).is_empty(), "kesik paket okundu")


func test_world_guides_find_their_way() -> void:
	world = GameWorld.new(balance, RegionLayouts.world(), "red", 3)
	a = world.add_player(A, "ada")
	check_eq(world.guides.all.size(), 3, "rehber sayısı")
	for one in world.guides.all:
		for i in world.layout.places.size():
			if world.guides.knowledge(world, one, i) == 2:
				var goal := world.layout.places[i].position
				check(not world.guides._path(world, one.post, goal).is_empty(), "%s rehberi %s yolunu bulamadı" % [one.town, world.layout.places[i].name])
