extends WorldCase
## Kullanıma dayalı gelişim, sınıf ve mastery seçimi, puanlar (B8, 9.13, 9.15, 9.16).

const Op := GameWorld.Op

var skills: SkillBook
var book: AbilityBook


func before_each() -> void:
	super()
	skills = SkillBook.shared(balance)
	book = world.combat.rules.book


func furnish(layout: RegionLayout) -> void:
	layout.add_station("merchant", "Yerleşim", Vector3(0, 0, 60))


func _growth(id: int = A) -> Growth:
	return world.players[id].growth


func _path(key: String) -> int:
	return book.paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == key)


func _mastery(key: String) -> int:
	return book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool: return m != null and m.key == key)


func _train(key: String, level: int, id: int = A) -> void:
	_growth(id).xp[skills.by_key(key).index] = skills.xp_for(level)
	world.sync_growth(id)


func _told(note: WorldPlayer.Note) -> bool:
	return world.players[A].messages.any(func(m: WorldPlayer.Message) -> bool: return m.note == note)


func _ghoul(at: Vector3) -> FighterState:
	var ghoul := world.combat.add_fighter(900, FighterDef.load_from(balance, "ghoul"), at)
	ghoul.party = Creatures.PARTY
	return ghoul


func test_levels_follow_the_curve() -> void:
	for level: int in [1, 5, 20, 50]:
		check_eq(skills.level_of(skills.xp_for(level)), level, "beceri")
		check_eq(skills.general_level(skills.general_xp_for(level)), level, "genel")
	check_eq(skills.level_of(skills.xp_for(80)), skills.cap, "doğal sınır")
	check(skills.general_level(skills.general_xp_for(140)) == 140, "genel seviye sınırlı")


func test_using_a_weapon_trains_it() -> void:
	place(B, Vector3(40, 0, 40))
	_ghoul(Vector3(0, 0, -1.4))
	run(40, command(Press.LIGHT))
	check(_growth().xp[skills.by_key("longsword").index] > 0.0, "silah gelişmedi")
	check_eq(_growth().xp[skills.by_key("bow").index], 0.0, "kullanılmayan silah gelişti")
	check(_growth().general > 0.0, "genel XP yok")


func test_abilities_train_the_path() -> void:
	place(B, Vector3(40, 0, 40))
	world.act(A, Op.PATH, 0, 0, 0, _path("warrior"))
	_ghoul(Vector3(0, 0, -2))
	run(2, command(Press.SKILL_1))
	run(60)
	check(_growth().xp[skills.by_key("warrior").index] > 0.0, "sınıf yolu gelişmedi")


func test_friends_and_empty_swings_teach_nothing() -> void:
	a.party = 1
	b.party = 1
	run(200, command(Press.LIGHT))
	place(B, Vector3(40, 0, 40))
	run(100, command(Press.HEAVY))
	check_eq(_growth().general, 0.0, "karşılıksız XP")


func test_sparring_with_the_same_player_fades() -> void:
	var event := CombatEvent.create(Type.HIT, A, Vector3.ZERO, B)
	event.damage = 30.0
	var gains: Array[float] = []
	for i in 12:
		var before := _growth().general
		world.experience._learn(world, event)
		gains.append(_growth().general - before)
	check(gains[-1] < gains[0] * 0.5, "azalmadı: %.2f, %.2f" % [gains[0], gains[-1]])


func test_running_in_circles_teaches_nothing() -> void:
	place(B, Vector3(40, 0, 40))
	for i in 400:
		run(1, command(Press.SPRINT, Vector2.UP.rotated(i * 0.05), -i * 0.05))
		a.stamina = 100.0
	check_eq(_growth().xp[skills.by_key("running").index], 0.0, "dönerek gelişti")
	place(A, Vector3(0, 0, 30))
	for i in 420:
		run(1, command(Press.SPRINT, Vector2.UP))
		a.stamina = 100.0
	check(_growth().xp[skills.by_key("running").index] > 0.0, "koşu gelişmedi")


## B8: genel seviye doğrudan can veya hasar vermez.
func test_general_level_gives_no_power() -> void:
	var edges := a.edges.duplicate()
	var health := world.combat.defs[A].health
	_growth().general = skills.general_xp_for(200)
	world.sync_growth(A)
	check_eq(a.edges, edges, "genel seviye güç verdi")
	check_eq(world.combat.defs[A].health, health, "genel seviye can verdi")


func test_skill_levels_change_combat() -> void:
	_train("longsword", 50)
	check_near(a.edges[Edges.Kind.WEAPON], 0.1, "silah", 0.001)
	_train("bow", 50)
	check_near(a.edges[Edges.Kind.WEAPON], 0.1, "eldeki olmayan silah saydı", 0.001)
	run(40, command(Press.LIGHT))
	var strong := world.combat.defs[B].health - b.health
	setup("yellow")
	run(40, command(Press.LIGHT))
	check_near(strong / (world.combat.defs[B].health - b.health), 1.1, "hasar", 0.01)


func test_surpass_needs_the_cap_and_fades() -> void:
	_growth().general = skills.general_xp_for(20)
	var sword := skills.by_key("longsword")
	_train("longsword", 30)
	check(not world.act(A, Op.SURPASS, 0, 0, 0, sword.index), "sınırdan önce aşıldı")
	_train("longsword", 50)
	var gains: Array[float] = []
	for i in 3:
		var before := _growth().effective_level(sword, skills)
		check(world.act(A, Op.SURPASS, 0, 0, 0, sword.index), "aşım")
		gains.append(_growth().effective_level(sword, skills) - before)
	check(gains[0] > gains[1] and gains[1] > gains[2], "getiri azalmıyor")
	check_eq(_growth().free_surpass(skills, 0), 17, "kalan puan")


func test_craft_points_stop_at_ten() -> void:
	check_eq([5, 10, 19, 20, 100, 250].map(skills.craft_points), [0, 1, 1, 2, 10, 10], "puanlar")
	_growth().general = skills.general_xp_for(100)
	var smith := skills.by_key("smithing")
	for i in 11:
		check_eq(world.act(A, Op.CRAFT_POINT, 0, 0, 0, smith.index), i < 10, "puan %d" % i)
	check(world.craft_luck(A, "smithing") > 0.0, "etkisiz")
	check(not world.act(A, Op.CRAFT_POINT, 0, 0, 0, skills.by_key("bow").index), "meslek olmayana verildi")


func test_points_return_only_for_a_price() -> void:
	_growth().general = skills.general_xp_for(20)
	world.act(A, Op.CRAFT_POINT, 0, 0, 0, skills.by_key("smithing").index)
	check(not world.act(A, Op.OATH), "taştan uzakta")
	place(A, Vector3(60, 0, 0))
	check(not world.act(A, Op.OATH), "bedelsiz")
	var needed := int(balance.num("offering.count"))
	give(A, item_of("essence_shard", needed))
	world.players[A].money = 1000
	check(world.act(A, Op.OATH), "yemin")
	check_eq(_growth().free_craft(skills, 0), 2, "puan dönmedi")
	check_eq(world.players[A].money, 1000 - int(balance.num("offering.money")), "para")
	check_eq(bag(A).size(), 0, "malzeme")


func test_mastery_opens_with_the_path() -> void:
	world.act(A, Op.PATH, 0, 0, 0, _path("warrior"))
	place(A, Vector3(0, 0, 58))
	check(not world.act(A, Op.MASTERY, 0, 0, 0, _mastery("duelist")), "erken açıldı")
	_train("warrior", skills.mastery_from)
	check(not world.act(A, Op.MASTERY, 0, 0, 0, _mastery("trapper")), "başka sınıfın dalı")
	check(world.act(A, Op.MASTERY, 0, 0, 0, _mastery("duelist")), "açılmadı")
	check_eq(a.mastery, _mastery("duelist"), "savaşçıya geçmedi")
	world.act(A, Op.PATH, 0, 0, 0, _path("mage"))
	check_eq(a.mastery, 0, "sınıf değişince dal kaldı")
	check_eq(_growth().level(skills.by_key("warrior"), skills), skills.mastery_from, "sınıf değişince gelişim kayboldu")


func test_changing_path_takes_preparation_in_the_wild() -> void:
	place(B, Vector3(40, 0, 40))
	check(world.act(A, Op.PATH, 0, 0, 0, _path("warrior")), "ilk seçim")
	check_eq(a.path, _path("warrior"), "ilk seçim beklemez")
	world.act(A, Op.PATH, 0, 0, 0, _path("rogue"))
	run(seconds("growth.prepare_s") - 5)
	check_eq(a.path, _path("warrior"), "hazırlıksız değişti")
	run(10)
	check_eq(a.path, _path("rogue"), "hazırlık bitmedi")
	check(a.cooldowns[0] > 0, "yeni yetenek beklemesiz geldi")
	world.act(A, Op.PATH, 0, 0, 0, _path("mage"))
	run(30, command(0, Vector2(1, 0)))
	run(seconds("growth.prepare_s"))
	check_eq(a.path, _path("rogue"), "yürürken hazırlandı")
	check(_told(WorldPlayer.Note.PREPARE_STOPPED), "haber yok")


func test_nothing_changes_in_combat() -> void:
	place(A, Vector3(0, 0, 58))
	world.act(A, Op.PATH, 0, 0, 0, _path("warrior"))
	a.combat_ticks = 100
	check(not world.act(A, Op.PATH, 0, 0, 0, _path("mage")), "savaşta sınıf değişti")
	give(A, item("hunting_bow"))
	check(not world.act(A, Op.SPARE, 0), "savaşta yedek silah değişti")


func test_weapon_set_swaps_in_combat() -> void:
	give(A, item("hunting_bow"))
	check(world.act(A, Op.SPARE, 0), "yedeğe konmadı")
	a.combat_ticks = 300
	run(world.combat.rules.swap_ticks + 3, command(Press.SWAP))
	check_eq(world.players[A].inventory.worn[ItemDef.Slot.WEAPON].def.key, "hunting_bow", "silah")
	check(world.combat.defs[A].shot != null, "savaş değeri değişmedi")


func test_ranger_starts_with_a_free_bow() -> void:
	world.act(A, Op.PATH, 0, 0, 0, _path("ranger"))
	var spare := world.players[A].inventory.worn[Inventory.SPARE]
	check(spare != null and spare.is_starter and spare.def.key == "worn_bow", "yay yok")


func test_death_takes_no_growth() -> void:
	_train("longsword", 12)
	_growth().general = 500.0
	knock_down(A)
	log.append(world.combat.kill(A, -1))
	world._die(A)
	run(seconds("downed.respawn_s") + 5)
	check_eq(_growth().level(skills.by_key("longsword"), skills), 12, "beceri kaybı")
	check_eq(_growth().general, 500.0, "XP kaybı")
	check_near(a.edges[Edges.Kind.WEAPON], 0.024, "etki", 0.0001)


func test_growth_survives_a_restart() -> void:
	world.act(A, Op.PATH, 0, 0, 0, _path("warrior"))
	_train("warrior", 7)
	place(A, Vector3(0, 0, 58))
	world.act(A, Op.MASTERY, 0, 0, 0, _mastery("duelist"))
	_growth().general = skills.general_xp_for(20)
	_growth().companion = 321.0
	world.act(A, Op.CRAFT_POINT, 0, 0, 0, skills.by_key("smithing").index)
	a.essence = 33.0
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 3)
	WorldSave.apply(world, data, balance)
	a = world.add_player(7, "ada")
	check_eq([a.path, a.mastery], [_path("warrior"), _mastery("duelist")], "dizilim")
	check_eq(_growth(7).level(skills.by_key("warrior"), skills), 7, "seviye")
	check_eq(_growth(7).craft[skills.by_key("smithing").index], 1, "zanaat puanı")
	check_near(a.essence, 33.0, "öz", 0.01)
	check_near(_growth(7).companion, 321.0, "yoldaş", 0.01)


func test_old_saves_without_growth_still_open() -> void:
	var data := WorldSave.write(world)
	for account: String in data.players:
		data.players[account].erase("growth")
		data.players[account].worn = data.players[account].worn.slice(0, 5)
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 3)
	WorldSave.apply(world, data, balance)
	a = world.add_player(7, "ada")
	check_eq(a.gear.size(), Inventory.SLOTS, "yuvalar")
	check_eq(a.path, 0, "sınıf")
