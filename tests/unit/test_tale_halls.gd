extends EconomyCase
## Kişisel hikâyenin kapalı mekânları (B7, B18 Zindanlar): kendi kopyası olan, en çok iki kişilik Kör Kuyu ve Sönük Tapınak.

const WELL := "Kör Kuyu"
const TEMPLE := "Sönük Tapınak"
const WELL_AT := Vector3(-60, 0, 0)
const TEMPLE_AT := Vector3(60, 0, -60)

var story: Story


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	story = world.story
	world.climate.day = 0.5
	run(70)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("gate", "gate", TOWN, "Kasaba")
	RegionLayouts._dig_rooms(layout)
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AtlasLayout.PATH))
	for site: Dictionary in atlas.sites:
		if site.kind == "story":
			var at := WELL_AT if site.name == WELL else TEMPLE_AT
			site.x = at.x
			site.z = at.z
			layout.add_place(site.name, at, 14.0)
			AtlasLayout._dig_tale(layout, site, atlas.plans.filter(func(plan: Dictionary) -> bool: return plan.id == site.id + AtlasLayout.TALE_PLAN)[0], true)


func at_step(id: String, who: int = A) -> bool:
	var step := story.current(player(who).tale)
	return step != null and step.id == id


func skip_to(id: String, answer: int = 0, who: int = A) -> void:
	while not at_step(id, who):
		if not story.skip(world, who, answer):
			check(false, "adım yok: " + id)
			return


func descend(name: String, who: int = A) -> bool:
	place(who, (WELL_AT if name == WELL else TEMPLE_AT) + Vector3(0, 0, 0.8))
	return act(who, Op.ENTER_DUNGEON)


func hall(who: int = A) -> int:
	return world.dungeons.tale_around(player(who))


func alive(who: int = A) -> Array:
	return world.creatures.spots.filter(func(spot: Creatures.Spot) -> bool: return spot.lair == hall(who) and spot.is_alive)


## Yerdeki eşya; haritanın kendi taşları sayılmaz.
func things() -> Array:
	return world.objects.all.values().filter(func(one: WorldObject) -> bool: return one.kind != WorldObject.Kind.PROP)


func slay_all(who: int = A) -> void:
	for spot: Creatures.Spot in alive(who):
		world._queued.append(world.combat.kill(spot.id, who))
	run(1)


func read_here(who: int = A) -> void:
	var at := story.trace_of(player(who).tale, 1.0, world.combat.fighters[who].position)
	check(at != Vector3.INF, "iz görünmüyor")
	if at != Vector3.INF:
		place(who, at)
		run(seconds("story.trace_s") + 2, command(Press.INTERACT) if who == A else command(), command(Press.INTERACT) if who == B else command())


func go_out(who: int = A) -> void:
	place(who, world.layout.lairs[hall(who)].door + Vector3(0, 0, 0.8))
	check(act(who, Op.LEAVE), "çıkılamadı")


func listen(answer: int = 0) -> void:
	place(A, TOWN)
	check(act(A, Op.ENTER, 0, 0, A), "alana girilemedi")
	place(A, world.layout.rooms[player(A).room])
	check(act(A, Op.LIVE_STORY, 0, 0, answer), "Yankı dinlenmedi")
	world.domains.leave(A, world)


func befriend() -> void:
	world.parties.join_everyone(world, A)
	world.parties.join_everyone(world, B)


func test_the_well_and_both_endings_can_be_lived() -> void:
	for answer: int in [0, 1]:
		setup("yellow")
		skip_to("keep_or_light")
		story.skip(world, A, answer)
		story.skip(world, A)
		check(descend(WELL), "kuyuya inilemedi")
		check(world.layout.arena.is_in_room(a.position) and not world.layout.arena.is_haven(a.position), "kuyunun içinde değil")
		check_eq([world.layout.place_name_at(a.position), alive().size()], [WELL, 4], "kuyunun adı ve uyuyanları")
		world.admin = null
		for spot: Creatures.Spot in alive():
			world.combat.fighters[spot.id].position = spot.home
		read_quietly()
		check(at_step("well_sleepers"), "basamaklar sayılmadı")
		slay_all()
		check(at_step("inner_door"), "uyuyanlar sayılmadı")
		read_here()
		check(at_step("well_end"), "kapı okunmadı")
		go_out()
		check(a.position.distance_to(WELL_AT) < 3.0, "kuyunun başına dönmedi")
		listen()
		check_eq(story.chapters_done(player(A).tale), 4, "kuyu bölümü bitmedi")
		story.skip(world, A)
		check(descend(TEMPLE), "tapınağa girilemedi")
		check_eq(alive().map(func(spot: Creatures.Spot) -> String: return spot.creature), ["ash_soldier", "ash_soldier", "ash_soldier"], "tapınakta yalnızca nöbetçiler olmalı")
		slay_all()
		read_here()
		check(at_step("shut_door" if answer == 0 else "relight"), "seçimin kolu açılmadı")
		check(not story.is_lit(player(A).tale, TEMPLE), "yanmadan aydınlandı")
		read_here()
		if answer == 1:
			check(story.is_lit(player(A).tale, TEMPLE), "tapınak aydınlanmadı")
			check_eq(alive().map(func(spot: Creatures.Spot) -> String: return spot.creature), ["stair_shade"], "ışığı gören gelmedi")
			slay_all()
		else:
			check(alive().is_empty(), "karanlıkta kalanın üstüne geldi")
		go_out()
		listen()
		check_eq([story.chapters_done(player(A).tale), story.current(player(A).tale)], [5, null], "hikâye bitmedi")
		check(world.profiles.is_unlocked(world, player(A), Profiles.catalog(balance, Profiles.Kind.TITLE).filter(
				func(one: Dictionary) -> bool: return one.id == "son_bekci")[0]), "unvan açılmadı")
		check(things().is_empty(), "hikâyenin yaratığı ganimet bıraktı")


## Yaratıklar yerinde dururken okur; dövüşerek okumayı test_story sınar.
func read_quietly() -> void:
	for spot: Creatures.Spot in alive():
		spot.brain.home = spot.home
	world.combat.undying[A] = true
	story.read_trace(world, A)


func test_nobody_enters_before_or_after_their_story() -> void:
	skip_to("the_well")
	check(not descend(WELL), "hikâyesi gelmeden indi")
	check(was_told(A, Note.HALL_SHUT), "nedeni söylenmedi")
	skip_to("seventeen")
	check(not descend(TEMPLE), "sırası gelmeden tapınağa girdi")
	skip_to("well_end")
	check(not descend(WELL), "işi bitince yeniden indi")


func test_only_one_friend_comes_along_and_strangers_get_their_own_copy() -> void:
	skip_to("seventeen")
	skip_to("seventeen", 0, B)
	check(descend(WELL) and descend(WELL, B), "inilemedi")
	check(player(A).room != player(B).room, "yabancı aynı kopyaya indi")
	setup("yellow")
	skip_to("seventeen")
	befriend()
	place(B, WELL_AT + Vector3(1.5, 0, 0.8))
	var third := world.add_player(3, "üçüncü")
	world.parties.join_everyone(world, 3)
	third.position = WELL_AT + Vector3(3.0, 0, 0.8)
	check(descend(WELL), "inilemedi")
	check_eq([player(B).room, player(3).room], [player(A).room, -1], "yalnızca en yakındaki arkadaş inmeli")
	go_out(B)
	check(descend(WELL, B) and player(B).room == player(A).room, "çağrılan geri dönemedi")


func test_friend_on_the_same_step_lives_it_too() -> void:
	skip_to("well_sleepers")
	skip_to("seventeen", 0, B)
	befriend()
	place(B, WELL_AT + Vector3(1.5, 0, 0.8))
	check(descend(WELL), "inilemedi")
	slay_all()
	check(at_step("inner_door") and at_step("seventeen", B), "adımlar karıştı")
	check(story.trace_of(player(B).tale, 1.0, b.position) != story.trace_of(player(A).tale, 1.0, a.position), "izler karıştı")
	# Uyuyanlar o okumadan önce düştü; geride kalan yine de takılmaz.
	read_here(B)
	check(at_step("inner_door", B), "önceden devrilenler sayılmadı")


func test_the_fallen_stay_down_and_return_only_with_a_new_copy() -> void:
	skip_to("well_sleepers")
	check(descend(WELL), "inilemedi")
	world._queued.append(world.combat.kill(alive()[0].id, A))
	run(1)
	check(at_step("well_sleepers") and alive().size() == 3, "tek yaratık yetti")
	go_out()
	check(descend(WELL) and alive().size() == 3, "açık kopyaya dönülmedi")
	var room := hall()
	go_out()
	run(seconds("dungeon.empty_s") + 2)
	check_eq(world.dungeons.halls[room].left, 0, "boş kopya kapanmadı")
	check(descend(WELL) and alive().size() == 4, "yeni kopya dolmadı")
	slay_all()
	go_out()
	run(seconds("dungeon.empty_s") + 2)
	check(descend(WELL) and alive().is_empty(), "yaşanmış adımın yaratığı döndü")


func test_full_copies_are_said_and_nothing_is_lost_inside() -> void:
	skip_to("seventeen")
	for i in world.layout.lairs.size():
		if world.layout.lairs[i].name == WELL:
			world.dungeons.halls[i].left = 100000
	check(not descend(WELL) and was_told(A, Note.HALL_BUSY), "dolu olduğu söylenmedi")
	for one in world.dungeons.halls:
		one.left = 0
	check(descend(WELL), "inilemedi")
	world.objects.drop_item(item("steel_sword"), a.position, world.combat.tick)
	world.dungeons.halls[hall()].left = 2
	run(3)
	check_eq(player(A).room, -1, "süre bitince içeride kaldı")
	check(things().size() == 1 and things()[0].position.distance_to(WELL_AT) < 6.0, "eşya kuyunun başına çıkmadı")


func test_hall_teaches_nothing_but_the_chapter() -> void:
	skip_to("well_sleepers")
	descend(WELL)
	var before := player(A).growth.general
	slay_all()
	check_eq(player(A).growth.general, before, "hikâyenin yaratığı XP verdi")


func test_test_world_goes_straight_inside() -> void:
	check(story.go_inside(world, A), "kuyuya inilemedi")
	check(at_step("seventeen") and world.layout.lairs[hall()].name == WELL, "kuyuda değil")
	check(not story.go_inside(world, A), "içerideyken yeniden indi")
	world.domains.leave(A, world)
	skip_to("well_end")
	check(story.go_inside(world, A) and world.layout.lairs[hall()].name == TEMPLE, "tapınağa inilemedi")


func test_halls_are_whole_in_every_opening() -> void:
	for stage: int in [AtlasLayout.OPEN_STAGE, AtlasLayout.LAST_STAGE]:
		var layout := AtlasLayout.build(stage)
		var tale := Story.new(balance, layout)
		for name: String in [WELL, TEMPLE]:
			var copies := layout.lairs.filter(func(one: RegionLayout.Lair) -> bool: return one.is_tale and one.name == name)
			check_eq(copies.size(), AtlasLayout.TALE_COPIES, name + " kopyaları")
			var mouths := layout.stations.filter(func(one: RegionLayout.Station) -> bool: return one.kind == "descent" and one.name == name)
			check_eq(mouths.size(), int(stage == AtlasLayout.LAST_STAGE), "%s ağzı, açılış %d" % [name, stage])
			for step in tale.steps:
				if step.hall != name:
					continue
				check_eq(tale.is_open(step), stage == AtlasLayout.LAST_STAGE, step.id + " açıklığı")
				for lair: RegionLayout.Lair in copies:
					if step.kind == "visit":
						check(lair.spots.has(step.spot), "%s: planda %s yok" % [step.id, step.spot])
						var at: Vector3 = lair.center + lair.spots.get(step.spot, Vector3.ZERO)
						check(layout.arena.push_out(at, 0.4, 1.8).distance_to(at) < 0.01, step.id + " izi duvarda")
					elif step.kind == "slay":
						check(lair.camps.any(func(camp: RegionLayout.Camp) -> bool: return camp.creature == step.creature), step.id + " yaratığı yok")
			for lair: RegionLayout.Lair in copies:
				check(layout.arena.push_out(lair.door, 0.4, 1.8).distance_to(lair.door) < 0.01, name + " girişi dolu")
		if stage == AtlasLayout.LAST_STAGE:
			for step in tale.steps:
				if step.kind == "visit" and step.hall.is_empty():
					check(tale._traces[step.index] != Vector3.INF, step.id + " izinin yeri yok")
				check(step.kind in Story.KINDS and step.goal and step.text, step.id + " eksik")
