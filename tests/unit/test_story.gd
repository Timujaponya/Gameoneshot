extends EconomyCase
## Kişisel hikâye (B18): Yankı, izler, konuşmalar, seçimler, bölüm ödülü. Tek seferlik ve süresizdir (B8).

const GRAVE := Vector3(-60, 0, -60)
const WILLOWS := Vector3(-60, 0, 0)
const DEEP := Vector3(60, 0, -60)
const INNS: Dictionary[String, Vector3] = {"Akçapınar": Vector3(0, 0, 40), "Değirmenli": Vector3(20, 0, 20), "Dörtyol Hanı": Vector3(-20, 0, 20)}

var story: Story


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	story = world.story
	world.climate.day = 0.5
	run(70)


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_place("Unutulmuş Mezarlık", GRAVE, 20.0)
	layout.add_place("Ağlayan Söğütler", WILLOWS, 20.0)
	layout.add_place("Kör Dehliz", DEEP, 20.0)
	for town in INNS:
		var one := RegionLayout.Resident.new()
		one.town = town
		one.trade = "elder" if town == "Değirmenli" else "innkeeper"
		one.home = INNS[town] + Vector3(4, 0, 0)
		one.work = INNS[town]
		one.square = INNS[town] + Vector3(2, 0, 0)
		layout.residents.append(one)
	layout.add_station("gate", "gate", TOWN, "Kasaba")
	RegionLayouts._dig_rooms(layout)


func at_step(id: String) -> bool:
	var step := story.current(player(A).tale)
	return step != null and step.id == id


func skip_to(id: String) -> void:
	while not at_step(id):
		if not story.skip(world, A):
			return


func go_home(id: int = A, owner: int = A) -> void:
	if player(id).room < 0:
		place(id, TOWN)
		check(act(id, Op.ENTER, 0, 0, owner), "alana girilemedi")
	var room := player(id).room
	place(id, world.layout.rooms[room])


func live(answer: int = 0) -> bool:
	return act(A, Op.LIVE_STORY, 0, 0, answer)


func read_at(at: Vector3) -> void:
	if player(A).room >= 0:
		world.domains.leave(A, world)
	place(A, at)
	run(seconds("story.trace_s") + 2, command(Press.INTERACT))


func talk_in(town: String) -> bool:
	if player(A).room >= 0:
		world.domains.leave(A, world)
	place(A, INNS[town])
	run(70)
	var one: Townsfolk.Person = world.folk.all.filter(func(person: Townsfolk.Person) -> bool: return person.town == town)[0]
	place(A, world.combat.fighters[one.id].position + Vector3(0, 0, 1.2))
	check(act(A, Op.OPEN, 0, 0, GameWorld.WORKER_PLACE + one.id), "konuşulamadı: " + town)
	return live()


func test_whole_story_can_be_lived_in_order() -> void:
	player(A).growth.path = 3
	go_home()
	check(live(), "Yankı dinlenmedi")
	check_eq(player(A).tale.path, 3, "başlangıçtaki sınıf")
	read_at(GRAVE)
	check(at_step("ask_town"), "mezardaki iz okunmadı")
	check(talk_in("Akçapınar"), "hancı cevap vermedi")
	go_home()
	check(live(1), "seçim yapılamadı")
	check(at_step("the_lamp"), "fenerin kolu açılmadı")
	world.climate.day = 0.0
	read_at(WILLOWS)
	world.climate.day = 0.5
	check(at_step("last_guest"), "gece izi okunmadı")
	check(talk_in("Dörtyol Hanı"), "defter açılmadı")
	give(A, item_of("herb", 6))
	go_home()
	check(live(), "ot verilmedi")
	check_eq(amount_of(A, "herb"), 1, "beş ot gitmeli")
	read_at(story._traces[story._index_of("last_steps")])
	check(at_step("the_keeper"), "dehlizdeki iz okunmadı")
	var keeper := world.combat.add_fighter(900, FighterDef.load_from(balance, "crypt_keeper"), DEEP + Vector3(0, 0, 3), 0.0)
	world._queued.append(world.combat.kill(keeper.id, A))
	run(1)
	check(at_step("keep_or_light"), "bekçi sayılmadı")
	go_home()
	check(live(0), "son seçim")
	check_eq(story.chapters_done(player(A).tale), 3, "üç bölüm bitmeli")
	check(world.profiles.is_unlocked(world, player(A), Profiles.catalog(balance, Profiles.Kind.TITLE).filter(
			func(one: Dictionary) -> bool: return one.stat == "chapters")[0]), "unvan açılmadı")


func test_story_waits_where_the_map_is_not_open_yet() -> void:
	skip_to("the_well")
	check(at_step("the_well"), "son adıma gelinmedi")
	check(not story.is_open(story.current(player(A).tale)), "olmayan yer açık sayıldı")
	check_eq(story.trace_of(player(A).tale, 1.0, a.position), Vector3.INF, "olmayan yerde iz")
	check(story.current(player(A).tale).wait != "", "beklediği söylenmiyor")
	check(not live(), "bekleyen adım yaşandı")


func test_only_the_owner_hears_the_echo() -> void:
	act(A, Op.INVITE, 0, 0, B)
	go_home()
	go_home(B, A)
	check(not act(B, Op.LIVE_STORY), "konuk Yankı'yı duydu")
	var echo := world.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "echo" and one.room == player(A).room)
	check(not act(B, Op.OPEN, 0, 0, echo) and act(A, Op.OPEN, 0, 0, echo), "Yankı ekranı yalnızca sahibine açılmalı")
	world.domains.leave(A, world)
	place(A, TOWN)
	check(not live(), "alanın dışında dinlendi")


func test_choice_must_be_made_and_opens_only_its_own_branch() -> void:
	skip_to("name_or_lamp")
	go_home()
	check(not live(2) and not live(-1), "olmayan cevap kabul edildi")
	check(live(0), "cevap")
	check(at_step("the_name"), "adın kolu")
	check(talk_in("Değirmenli"), "muhtar")
	check(at_step("last_guest"), "öteki kol atlanmadı")
	check(not story.lived(player(A).tale).any(func(one: Story.Step) -> bool: return one.id == "the_lamp"), "yaşanmayan kol günlükte")


func test_wrong_person_and_wrong_hour_do_not_count() -> void:
	skip_to("ask_town")
	check(not talk_in("Dörtyol Hanı"), "başka yerin hancısı sayıldı")
	skip_to("name_or_lamp")
	player(A).tale.choices["seek"] = 1
	story._go_on(player(A).tale, story._index_of("the_name"))
	read_at(WILLOWS)
	check(at_step("the_lamp"), "gündüz okundu")


func test_a_blow_stops_the_reading() -> void:
	skip_to("empty_grave")
	place(A, GRAVE)
	place(B, GRAVE + Vector3(0, 0, -1.4))
	run(60, command(Press.INTERACT))
	check(a.channel_tick > 30, "okuma başlamadı")
	for i in 40:
		run(1, command(Press.INTERACT), command(Press.LIGHT if i == 0 else 0, Vector2.ZERO, PI))
	run(seconds("story.trace_s"), command(Press.INTERACT))
	check(count(Type.HIT) > 0 and at_step("empty_grave"), "vurulan okudu")


func test_missing_offering_is_refused() -> void:
	skip_to("offering")
	give(A, item_of("herb", 4))
	go_home()
	check(not live(), "eksik ot kabul edildi")
	check_eq(amount_of(A, "herb"), 4, "ot boşa gitti")


func test_party_nearby_shares_the_keeper_but_strangers_do_not() -> void:
	for shared: bool in [false, true]:
		setup("yellow")
		skip_to("the_keeper")
		if shared:
			world.parties.join_everyone(world, A)
			world.parties.join_everyone(world, B)
		place(A, DEEP)
		place(B, DEEP + Vector3(0, 0, 6))
		world.combat.add_fighter(900, FighterDef.load_from(balance, "crypt_keeper"), DEEP + Vector3(0, 0, 3), 0.0)
		world._queued.append(world.combat.kill(900, B))
		run(1)
		check_eq(at_step("keep_or_light"), shared, "grup paylaşımı")


func test_keeper_elsewhere_does_not_count() -> void:
	skip_to("the_keeper")
	world.combat.add_fighter(900, FighterDef.load_from(balance, "crypt_keeper"), GRAVE, 0.0)
	world._queued.append(world.combat.kill(900, A))
	run(1)
	check(at_step("the_keeper"), "başka yerdeki bekçi sayıldı")


func test_chapter_is_rewarded_once_and_gives_no_item() -> void:
	skip_to("name_or_lamp")
	go_home()
	var before := player(A).growth.general
	var goods := bag(A).size()
	live(0)
	check(absf(player(A).growth.general - before - 120.0) < 0.01, "bölüm XP'si")
	check_eq(bag(A).size(), goods, "eşya verildi")
	before = player(A).growth.general
	live(0)
	check_eq(player(A).growth.general, before, "ödül yinelendi")


func test_story_survives_saving_and_unknown_steps_start_over() -> void:
	skip_to("name_or_lamp")
	go_home()
	live(1)
	var data: Dictionary = JSON.parse_string(JSON.stringify(story.to_data(player(A).tale)))
	var back := story.from_data(data)
	check_eq([back.at, back.choices["seek"], back.last], [player(A).tale.at, 1, player(A).tale.last], "kayıt")
	check_eq(story.from_data({}).at, 0, "eski kayıt baştan başlamalı")
	check_eq(story.from_data({"at": "silinen_adim"}).at, 0, "tanınmayan adım")


func test_every_place_and_person_is_reachable_on_the_open_map() -> void:
	var layout := AtlasLayout.build()
	var tale := Story.new(balance, layout)
	var land := Roads.Land.new(layout, RiskZones.new(balance, layout.slices_or("green"), layout))
	for step in tale.steps:
		if step.hall:
			# Kapalı mekânları test_tale_halls sınar; yolu buradan geçmez.
			continue
		if step.wait:
			check(not tale.is_open(step), step.id + " artık açık; bekleme sözü kaldırılmalı")
			continue
		check(tale.is_open(step), step.id + " haritada yok")
		if step.kind == "visit":
			var at: Vector3 = tale._traces[step.index]
			check(at != Vector3.INF, step.id + " izinin yeri yok")
			var place := tale._place(step.place)
			check(Vector2(at.x - place.position.x, at.z - place.position.z).length() < place.radius + 12.0, step.id + " izi yerin dışında")
			var from := place.position + Vector3(0, 0, place.radius + 20.0)
			var way := Roads.find(land, from, at, Roads.Wish.new())
			check(not way.is_empty() and way[-1].distance_to(Vector2(at.x, at.z)) < 2.0, step.id + " izine yürünemiyor")
		if step.kind == "bring":
			check(ItemCatalog.shared(balance).has_key(step.item), step.id + " eşyası yok")
		check(step.kind in Story.KINDS and step.goal and step.text, step.id + " eksik")
	var world_layout := RegionLayouts.world()
	check(world_layout.haven_tiers.size() == RegionLayouts.ROOMS, "eski harita")
	Story.new(balance, world_layout)
