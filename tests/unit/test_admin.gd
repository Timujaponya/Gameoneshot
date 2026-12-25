extends WorldCase
## Test dünyasının paneli (V-106): yetki, hesap hazırlığı, eşya, dünya ve düşman emirleri.

const Order := Admin.Order
const Answer := Admin.Answer
const KEY := "gizli"


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	world.admin = Admin.new(balance, KEY)


func order(what: Admin.Order, amount: int = 0, target: int = 0, text: String = "") -> Admin.Answer:
	return world.admin.act(world, A, what, amount, target, text)


func unlock() -> void:
	check_eq(order(Order.UNLOCK, 0, 0, KEY), Answer.DONE)


func on_map() -> void:
	world = GameWorld.new(balance, RegionLayouts.build(RegionLayouts.Map.WORLD), "yellow", 1)
	world.admin = Admin.new(balance, KEY)
	a = world.add_player(A, "ada")
	b = world.add_player(B, "bora")
	unlock()


func test_every_order_needs_the_key() -> void:
	for what: Admin.Order in Order.values():
		if what != Order.UNLOCK:
			check_eq(order(what, 1, 0, "ready"), Answer.REFUSED)
	check_eq(order(Order.UNLOCK, 0, 0, "yanlış"), Answer.WRONG_KEY)
	check_eq(order(Order.UNLOCK), Answer.WRONG_KEY)
	check_eq(world.players[A].money, 0)
	check(not world.admin.is_trusted(world, A), "yanlış anahtar yetki verdi")


func test_empty_key_never_unlocks() -> void:
	world.admin = Admin.new(balance, "")
	check_eq(order(Order.UNLOCK), Answer.WRONG_KEY)


func test_account_comes_ready_once() -> void:
	unlock()
	var player := world.players[A]
	check_eq(player.money, int(balance.num("admin.money")))
	check_eq(player.growth.general_level(world.experience.book, 0), int(balance.num("admin.level")))
	check(player.inventory.bag.size() > 0, "takım verilmedi")
	player.money = 5
	unlock()
	check_eq(player.money, 5)


func test_trust_is_given_and_taken_back() -> void:
	unlock()
	check_eq(order(Order.TRUST, 0, B), Answer.DONE)
	check(world.admin.is_trusted(world, B), "yetki verilmedi")
	order(Order.TRUST, 0, B)
	check(not world.admin.is_trusted(world, B), "yetki geri alınmadı")
	check_eq(order(Order.TRUST, 0, A), Answer.NOT_NOW)


func test_god_is_hit_but_not_hurt() -> void:
	unlock()
	order(Order.GOD)
	var before := a.health
	world.combat.apply_sustained_damage(A, 5000.0)
	check_eq(a.health, before)
	check_eq(order(Order.DIE), Answer.NOT_NOW)
	order(Order.GOD)
	check_eq(order(Order.DIE), Answer.DONE)
	run(1)
	check(a.is_down(), "panelden düşülemedi")
	check_eq(count(Type.DOWNED), 1)
	check_eq(order(Order.HEAL), Answer.DONE)
	check(not a.is_down() and a.health == world.combat.defs[A].health, "iyileşmedi")


func test_free_actions_cost_nothing() -> void:
	unlock()
	order(Order.FREE)
	a.stamina = 1.0
	a.cooldowns[0] = 500
	run(1)
	check_eq(a.stamina, world.combat.defs[A].stamina)
	check_eq(a.cooldowns[0], 0)


func test_what_does_not_fit_lies_at_the_feet() -> void:
	unlock()
	check_eq(order(Order.CLEAR_BAG), Answer.DONE)
	check_eq(bag(A).size(), 0)
	var catalog := ItemCatalog.shared(balance)
	check_eq(order(Order.GIVE, 2 | 2 << 16, catalog.by_key("steel_sword").id), Answer.DONE)
	check_eq(bag(A).size(), 2)
	check_eq(bag(A)[0].quality, 2)
	check_eq(order(Order.GIVE, 200, catalog.by_key("stone").id), Answer.DROPPED)
	var lying := 0
	for object: WorldObject in world.objects.all.values():
		lying += object.items[0].count if object.items[0].def.key == "stone" else 0
	check_eq(lying + world.players[A].inventory.count_of(catalog.by_key("stone")), 200)


func test_every_kit_names_real_items() -> void:
	unlock()
	for kit in balance.keys("admin.kits"):
		order(Order.CLEAR_BAG)
		check(order(Order.KIT, 0, 0, kit) in [Answer.DONE, Answer.DROPPED], "takım verilmedi: " + kit)
	check_eq(order(Order.KIT, 0, 0, "yok"), Answer.NOT_NOW)


func test_legend_stays_unique() -> void:
	unlock()
	var id := ItemCatalog.shared(balance).by_key("legend_essence").id
	for i in world.legends.all.size():
		check(order(Order.GIVE, 1, id) != Answer.LIMIT, "öz verilmedi")
	check_eq(order(Order.GIVE, 1, id), Answer.LIMIT)
	order(Order.CLEAR_BAG)
	check(world.legends.all.any(func(one: Legends.Legend) -> bool: return one.mark == null), "silinen öz doğaya dönmedi")


func test_path_and_level_change_at_once() -> void:
	unlock()
	var book := world.combat.rules.book
	for path in range(1, book.paths.size()):
		check_eq(order(Order.PATH, 0, path), Answer.DONE)
		check_eq(a.path, path)
	check_eq(order(Order.PATH, 0, 99), Answer.NOT_NOW)
	var branch := range(1, book.masteries.size()).filter(func(i: int) -> bool: return book.masteries[i].path == a.path)[0] as int
	check_eq(order(Order.PATH, branch, a.path), Answer.DONE)
	order(Order.LEVEL, 0)
	check_eq(a.mastery, 0)
	check_eq(order(Order.PATH, branch, a.path), Answer.NOT_NOW)


func test_sky_follows_the_panel() -> void:
	unlock()
	order(Order.TIME, 18 * 60)
	check_eq(world.climate.clock_text(), "18:00")
	order(Order.SEASON, 0, Climate.Season.WINTER)
	check_eq(world.climate.season(), Climate.Season.WINTER)
	order(Order.WEATHER, 0, Climate.Kind.STORM + 1)
	check_eq(world.climate.held, Climate.Kind.STORM)
	order(Order.WEATHER)
	check_eq(world.climate.held, Climate.FREE)
	check(world.admin.is_sky_changed, "istemciler haber almaz")


func test_dummy_never_dies_and_rival_fights() -> void:
	unlock()
	place(B, Vector3(0, 0, 40))
	check_eq(order(Order.SPAWN, 1, 0, Admin.DUMMY), Answer.DONE)
	var dummy := Admin.FIRST_ID
	world.combat.apply_sustained_damage(dummy, 5000.0)
	run(5)
	check(not world.combat.fighters[dummy].is_down(), "kukla öldü")
	check_eq(order(Order.CLEAR_FOES), Answer.DONE)
	check(not world.combat.fighters.has(dummy), "kukla kalkmadı")
	order(Order.SPAWN, 1, 0, Admin.RIVAL)
	run(900)
	check(log.any(func(e: CombatEvent) -> bool: return e.type == Type.SWING and e.source == dummy), "rakip hiç vurmadı")


func test_still_creatures_do_not_move() -> void:
	unlock()
	order(Order.STILL)
	order(Order.SPAWN, 3, 0, "ghoul")
	run(5)
	var at := world.combat.fighters[Admin.FIRST_ID].position
	run(120)
	check_near(world.combat.fighters[Admin.FIRST_ID].position.distance_to(at), 0.0, "yol", 0.05)
	order(Order.STILL)
	run(120)
	check(world.combat.fighters[Admin.FIRST_ID].position.distance_to(at) > 0.5, "yaratık çözülmedi")


func test_dead_creature_leaves_loot_and_goes() -> void:
	unlock()
	order(Order.SPAWN, 1, 0, "warden")
	log.append_array(world.combat.apply_sustained_damage(Admin.FIRST_ID, 50000.0))
	world.admin.after_step(world, log)
	check(world.objects.all.size() > 0, "ganimet düşmedi")
	run(seconds("creatures.body_s") + 1)
	check_eq(world.admin.foes.size(), 0)


func test_foe_limit() -> void:
	unlock()
	for i in 10:
		order(Order.SPAWN, 10, 0, Admin.DUMMY)
	check_eq(world.admin.foes.size(), int(balance.num("admin.max_foes")))
	check_eq(order(Order.SPAWN, 1, 0, "guard"), Answer.NOT_NOW)


func test_goes_anywhere_on_the_map() -> void:
	on_map()
	var layout := world.layout
	for i in layout.places.size():
		check_eq(order(Order.GO, i, Admin.Spot.PLACE), Answer.DONE)
		var flat := a.position - layout.places[i].position
		check(Vector2(flat.x, flat.z).length() < 12.0, "uzağa gitti: " + layout.places[i].name)
	for i in layout.stations.size():
		if layout.stations[i].room < 0:
			check_eq(order(Order.GO, i, Admin.Spot.STATION), Answer.DONE)
			check(layout.station_near(a.position, balance.num("stations.reach")) >= 0, "iş yerine yetişmiyor: " + layout.stations[i].name)
	for i in layout.lairs.size():
		# Hikâye mekânının kapısı kişinin adımına açılır; oraya Order.STORY indirir.
		check_eq(order(Order.GO, i, Admin.Spot.LAIR), Answer.NOT_NOW if layout.lairs[i].is_tale else Answer.DONE)
	for i in layout.camps.size():
		check_eq(order(Order.GO, i, Admin.Spot.NEST), Answer.DONE)
	check_eq(order(Order.GO, 9999, Admin.Spot.PLACE), Answer.NOT_NOW)
	check_eq(order(Order.GO, B, Admin.Spot.PLAYER), Answer.DONE)
	check(a.position.distance_to(b.position) < 4.0, "oyuncunun yanına gitmedi")


func test_every_world_event_starts_and_ends() -> void:
	on_map()
	for kind in WorldEvents.KEYS.size():
		check_eq(order(Order.EVENT, 0, kind), Answer.DONE)
		check_eq(world.world_events.now.kind, kind)
		check_eq(order(Order.GO, 0, Admin.Spot.EVENT), Answer.DONE)
	check_eq(order(Order.EVENT_HURRY), Answer.NOT_NOW)
	order(Order.EVENT, 0, WorldEvents.Kind.RAID)
	check_eq(order(Order.EVENT_HURRY), Answer.DONE)
	run(61)
	check_eq(world.world_events.now.phase, WorldEvents.Phase.ACTIVE)
	check_eq(order(Order.EVENT_END, 1), Answer.DONE)
	check(world.world_events.now == null and world.world_events.foes.is_empty(), "olay bitmedi")
	check_eq(order(Order.EVENT_CANCEL), Answer.NOT_NOW)


func test_nests_and_dungeons_refill() -> void:
	on_map()
	world.creatures.keep_dead(0, Creatures.NEVER)
	order(Order.WAKE_NESTS)
	check(world.creatures.spots[0].is_alive, "yuva dolmadı")
	world.dungeons.energy.fill(0.1)
	order(Order.FILL_DUNGEONS)
	check_eq(world.dungeons.energy[0], 1.0)


func test_wanted_and_pardoned() -> void:
	on_map()
	check_eq(order(Order.WANTED), Answer.DONE)
	var law := world.society.justice.law
	check(law.cases.any(func(one: Law.Case) -> bool: return law.is_wanted(one.town, "ada")), "aranmıyor")
	order(Order.PARDON)
	check(law.cases.is_empty(), "dosya kaldı")


func test_guild_and_enemy_fort() -> void:
	on_map()
	check_eq(order(Order.GUILD), Answer.DONE)
	var guilds := world.society.hall.guilds
	check(guilds.of("ada") != null and guilds.of("ada").purse > 0, "lonca kurulmadı")
	# Yerleşimin içinde yer yoktur; bir yuvanın ötesindeki açıklıklar denenir.
	var built := false
	for i in world.layout.places.size():
		order(Order.GO, i, Admin.Spot.PLACE)
		a.position += Vector3(35, 0, 35)
		if order(Order.FORT) == Answer.DONE:
			built = true
			break
	check(built, "kale hiçbir yere sığmadı")
	var fort: Building = world.buildings.all.values()[0]
	check_eq(fort.pieces.size(), 9 + 12 + 2)
	check(fort.unsupported().is_empty(), "kalenin desteksiz parçası var")
	check(fort.guild != guilds.of("ada").id, "kale kendi loncasının oldu")
	run(120)
	check_eq(fort.pieces.size(), 23)
	world.buildings.blast(world, fort.origin, 20.0, 100000.0, "siege", A, log)
	check(fort.pieces.size() < 23, "kale yıkılmıyor")


func test_mounts_have_the_same_limit() -> void:
	on_map()
	var given := 0
	while order(Order.MOUNT, 0, given % Mounts.KEYS.size()) == Answer.DONE:
		given += 1
	check_eq(given, int(balance.num("mounts.per_player")))


func test_chart_opens_whole() -> void:
	on_map()
	var level := world.players[A].growth.general_level(world.experience.book, world.players[A].chart.xp)
	order(Order.CHART)
	check(not world.players[A].chart.cells.has(Chart.Cell.UNKNOWN), "harita açılmadı")
	check_eq(world.players[A].growth.general_level(world.experience.book, world.players[A].chart.xp), level)


## Büyük haritada: seyreltme, kalabalıklaştırma, yolu gerçekten açık bir göç ve avcının haberi (B18, V-129).
func test_herds_can_be_tried_on_the_open_map() -> void:
	world = GameWorld.new(balance, RegionLayouts.build(RegionLayouts.Map.ATLAS), "yellow", 1)
	world.admin = Admin.new(balance, KEY)
	a = world.add_player(A, "ada")
	unlock()
	var herd := world.herds.nearest(a.position)
	order(Order.HERD, 0)
	check_eq(world.creatures.living(herd.nest), 1, "seyrelmedi")
	order(Order.HERD, 1)
	check(world.creatures.living(herd.nest) > herd.slots, "kalabalıklaşmadı")
	check_eq(order(Order.HERD, 2), Answer.DONE)
	var band := world.creatures.travellers()
	check(not band.is_empty(), "haritada göç yolu yok")
	if band.is_empty():
		return
	world.creatures.tend_sleep(world._people())
	check(band[-1].is_awake and band[-1].home.distance_to(a.position) < 40.0, "sürünün yanına gidilmedi")
	var told := world.folk.all.filter(func(one: Townsfolk.Person) -> bool:
		return one.memory.any(func(memory: Townsfolk.Memory) -> bool: return memory.about == Townsfolk.About.HERD))
	check(not told.is_empty(), "göçü duyan avcı ya da hancı yok")
	var open := {}
	for from: Herds.Herd in world.herds.all.values():
		for to: Herds.Herd in world.herds.all.values():
			if from != to and from.creature == to.creature and from.home.distance_to(to.home) < balance.num("herds.trek.range") and world.herds.way(from.home, to.home):
				open[from.creature] = true
	check(open.size() >= 3, "yolu açık türler: %s" % [open.keys()])
