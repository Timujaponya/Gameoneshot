extends EconomyCase
## Kamp (B16 10.12-10.15), sıcaklık ve gün (B17 Biyomlar, iklim ve zaman).

const WILD := Vector3(-60, 0, -60)


func pitch(id: int = A, at: Vector3 = WILD) -> Campsites.Tent:
	place(id, at)
	give(id, item("camp_kit"))
	check(act(id, Op.USE, bag(id).size() - 1), "kamp kurulmadı")
	return world.camps.all.values()[-1]


func open(id: int, tent: Campsites.Tent) -> bool:
	world.combat.fighters[id].position = tent.position + Vector3(1.5, 0, 0)
	return act(id, Op.OPEN, 0, 0, GameWorld.TENT_PLACE + tent.id)


func freeze_climate(degrees: float) -> void:
	for biome in world.climate._by_biome:
		world.climate._by_biome[biome] = degrees + 8.0
	world.climate.day = 0.0


func test_camp_needs_open_ground_away_from_town() -> void:
	give(A, item("camp_kit"))
	check(not act(A, Op.USE, 0), "yerleşimde kamp kuruldu")
	check(was_told(A, Note.CAMP_BAD_GROUND), "neden kurulmadığı söylenmedi")
	check_eq(amount_of(A, "camp_kit"), 1, "takım harcandı")
	world.layout.arena.add_box(WILD + Vector3(0, 1, -2.4), Vector3(2, 2, 2))
	place(A, WILD)
	check(not act(A, Op.USE, 0), "engelin içine kamp kuruldu")


func test_new_camp_abandons_the_old_one() -> void:
	var first := pitch()
	var second := pitch(A, WILD + Vector3(-25, 0, 0))
	check(first.is_abandoned and not second.is_abandoned, "bir oyuncunun iki aktif kampı var")


func test_chest_keeps_items_and_is_locked_to_others() -> void:
	var tent := pitch()
	give(A, item_of("iron_ore", 5))
	check(open(A, tent), "sahibi açamadı")
	check(act(A, Op.STORE, 0, 3), "sandığa konmadı")
	check_eq([amount_of(A, "iron_ore"), tent.chest.bag[0].count], [2, 3], "miktarlar")
	check(not open(B, tent), "yabancı kilitli sandığı açtı")
	check(act(A, Op.FETCH, 0, tent.chest.bag[0].def.id, 0), "sandıktan alınmadı")
	check_eq([amount_of(A, "iron_ore"), tent.chest.bag.size()], [5, 0], "geri alınca")


func test_fetch_refuses_an_item_the_player_did_not_see() -> void:
	var tent := pitch()
	give(A, item_of("iron_ore", 5))
	open(A, tent)
	act(A, Op.STORE, 0, 5)
	check(not act(A, Op.FETCH, 0, ItemCatalog.shared(balance).by_key("wood").id, 0), "görülmeyen eşya alındı")
	check_eq(tent.chest.bag[0].count, 5, "sandık değişti")


func test_forcing_the_lock_warns_the_owner_and_opens_the_chest() -> void:
	var tent := pitch()
	place(B, tent.position + Vector3(1.5, 0, 0))
	place(A, WILD + Vector3(0, 0, 30))
	run(seconds("camp.force_s") - 2, command(), command(Press.INTERACT))
	check(was_told(A, Note.CAMP_ALARM), "sahibine haber gitmedi")
	check(not tent.is_forced, "kilit erken kırıldı")
	run(4, command(), command(Press.INTERACT))
	check(tent.is_forced and open(B, tent), "zorlanan sandık açılmadı")


func test_camp_life_runs_only_without_owner_then_it_disappears_with_its_goods() -> void:
	var tent := pitch()
	give(A, item_of("iron_ore", 5))
	open(A, tent)
	act(A, Op.STORE, 0, 5)
	run(30)
	check_eq(tent.left_ticks, seconds("camp.active_s"), "sahibi yanındayken ömür azaldı")
	place(A, TOWN)
	run(10)
	check(tent.left_ticks < seconds("camp.active_s"), "sahibi yokken ömür azalmadı")
	tent.left_ticks = 1
	run(1)
	check(tent.is_abandoned and open(B, tent), "süresi dolan kamp terk edilmedi")
	tent.left_ticks = 1
	run(1)
	check(world.camps.all.is_empty(), "terk edilmiş kamp kalkmadı")
	check_eq(amount_of(A, "iron_ore"), 0, "eşya kendiliğinden döndü (10.15)")


func test_fire_burns_wood_and_warms() -> void:
	freeze_climate(-20.0)
	var tent := pitch()
	a.position = tent.position + Vector3(1.5, 0, 0)
	run(60)
	check_near(a.chill, 0.0, "ateşin yanında üşüdü")
	tent.fuel_ticks = 0
	run(60)
	check(a.chill > 0.0, "sönmüş ateş ısıttı")
	open(A, tent)
	check(not act(A, Op.FUEL), "odunsuz ateş yandı")
	give(A, item_of("wood", 2))
	check(act(A, Op.FUEL) and tent.is_burning(), "odun ateşi yakmadı")
	check_eq(amount_of(A, "wood"), 1, "harcanan odun")


func test_camp_gives_basic_crafting_only() -> void:
	var tent := pitch()
	give(A, item_of("hide", 10))
	give(A, item_of("iron_ingot", 5))
	give(A, item_of("wood", 5))
	open(A, tent)
	check(act(A, Op.CRAFT, 0, 0, recipe("leather_hood")), "kampta deri işi yapılamadı")
	check(not act(A, Op.CRAFT, 0, 0, recipe("iron_pickaxe")), "kampta demir dövüldü")


func test_only_owner_packs_an_empty_camp() -> void:
	var tent := pitch()
	give(A, item_of("wood", 1))
	open(A, tent)
	act(A, Op.STORE, 0, 1)
	check(not act(A, Op.PACK), "dolu kamp toplandı")
	act(A, Op.FETCH, 0, tent.chest.bag[0].def.id, 0)
	check(act(A, Op.PACK), "boş kamp toplanmadı")
	check_eq([world.camps.all.size(), amount_of(A, "camp_kit")], [0, 1], "takım geri gelmedi")


func test_cold_slows_recovery_and_warm_clothes_help() -> void:
	freeze_climate(-15.0)
	place(A, WILD)
	place(B, WILD + Vector3(20, 0, 0))
	for slot in Inventory.SLOTS:
		world.players[B].inventory.worn[slot] = null
	world.players[A].inventory.worn[ItemDef.Slot.TORSO] = item("fur_vest")
	world.players[A].inventory.worn[ItemDef.Slot.HEAD] = item("fur_hood")
	run(seconds("climate.cool_s") + 10)
	check(a.chill < b.chill * 0.5 and b.chill > 0.9, "kürk işe yaramadı: %.2f / %.2f" % [a.chill, b.chill])
	a.stamina = 10.0
	b.stamina = 10.0
	a.regen_delay = 0
	b.regen_delay = 0
	run(30)
	check(a.stamina > b.stamina + 1.0, "üşüyen aynı hızda soluklandı")
	check(b.health > 0.0, "soğuk can götürdü")
	place(B, TOWN)
	b.chill = 1.0
	run(seconds("climate.warm_s") + 5)
	check_near(b.chill, 0.0, "yerleşimde ısınmadı")


func test_night_is_colder_and_the_day_turns() -> void:
	var climate := world.climate
	climate.day = 0.5
	var noon := climate.temperature(world.layout, WILD)
	climate.day = 0.0
	check(climate.temperature(world.layout, WILD) < noon - 5.0, "gece soğumadı")
	check(climate.darkness() > 0.95, "gece yarısı karanlık değil")
	climate.advance(seconds("climate.day_s") / 2)
	check_near(climate.day, 0.5, "gün ilerlemedi", 0.001)
	check(climate.darkness() < 0.05, "öğlen karanlık")


func test_camp_and_hour_survive_a_restart() -> void:
	var tent := pitch()
	give(A, item_of("iron_ore", 5))
	open(A, tent)
	act(A, Op.STORE, 0, 5)
	world.climate.day = 0.7
	a.chill = 0.4
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	setup("yellow")
	world.players.clear()
	world.combat.fighters.clear()
	world.combat.defs.clear()
	WorldSave.apply(world, data, balance)
	a = world.add_player(A, "ada")
	var back: Campsites.Tent = world.camps.all.values()[0]
	check_eq([back.owner_id, back.chest.bag[0].count, back.left_ticks], [A, 5, tent.left_ticks], "kamp aynı dönmedi")
	check_near(world.climate.day, 0.7, "saat")
	check_near(a.chill, 0.4, "üşüme")


func test_camp_reaches_the_client() -> void:
	var tent := pitch()
	give(A, item_of("iron_ore", 5))
	open(A, tent)
	act(A, Op.STORE, 0, 5)
	var message := NetCodec.read_stall(NetCodec.stall(world.players[A], world, ItemCatalog.shared(balance)), world.layout, ItemCatalog.shared(balance))
	check(message != null and message.kind == "camp" and message.is_owner, "kamp iletisi okunamadı")
	check_eq(message.chest[0].count, 5, "sandık içeriği")
	var snapshot := NetMessages.Snapshot.new()
	snapshot.own = a
	a.chill = 0.5
	snapshot.tents = [tent]
	var read := NetCodec.read_snapshot(NetCodec.snapshot(snapshot), ItemCatalog.shared(balance), AbilityBook.shared(balance))
	check(read != null and read.tents[0].is_burning() and read.tents[0].owner_id == A, "kamp görünmüyor")
	check_near(read.own.chill, 0.5, "üşüme ağdan geçmedi")
