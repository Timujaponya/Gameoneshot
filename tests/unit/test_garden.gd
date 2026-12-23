extends EconomyCase
## Inner Domain'de tarım (B7): güvenli, yavaş, sahibine özel; yokken de büyür.

var herb: ItemDef
var barley: ItemDef


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("gate", "gate", TOWN, "Kasaba")
	RegionLayouts._dig_rooms(layout)


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	herb = ItemCatalog.shared(balance).by_key("herb")
	barley = ItemCatalog.shared(balance).by_key("barley")
	for id: int in [A, B]:
		player(id).inventory.bag.clear()


func enter(id: int = A) -> void:
	place(id, TOWN + Vector3(0, 0, 1.6))
	check(act(id, Op.ENTER), "alana girilemedi")
	stand(id)


func bed(room: int) -> int:
	return world.layout.stations.find_custom(func(s: RegionLayout.Station) -> bool: return s.kind == "garden" and s.room == room)


func stand(id: int) -> void:
	var station := world.layout.stations[bed(player(id).room)]
	world.combat.fighters[id].position = station.position + station.facing * 1.5


func ripen(id: int = A) -> void:
	for plot in player(id).plots:
		plot.ready_tick = world.combat.tick


func test_sow_wait_and_reap() -> void:
	give(A, item_of("herb", 10))
	enter()
	check(act(A, Op.OPEN, 0, 0, bed(player(A).room)), "yatak açılmadı")
	check(act(A, Op.SOW, 0, 2, herb.id), "ekilemedi")
	check_eq(amount_of(A, "herb"), 8, "tohum harcanmadı")
	check(not act(A, Op.REAP), "hemen toplandı")
	var grow := seconds("garden.crops.herb.grow_s")
	check_eq(player(A).plots[0].ready_tick - world.combat.tick, grow, "süre")
	ripen()
	check(act(A, Op.REAP), "toplanamadı")
	check_eq(amount_of(A, "herb"), 8 + 2 * int(balance.num("garden.crops.herb.yield")), "ürün")
	check(bag(A).all(func(item: Item) -> bool: return item.quality == 0), "güvenli yerde iyi kalite")
	check(not act(A, Op.REAP), "iki kez toplandı")


func test_plots_are_limited_and_only_crops_grow() -> void:
	give(A, item_of("herb", 20))
	give(A, item_of("iron_ore", 5))
	enter()
	check(not act(A, Op.SOW, 0, 1, ItemCatalog.shared(balance).by_key("iron_ore").id), "cevher ekildi")
	check(not act(A, Op.SOW, 0, 1, barley.id), "tohumsuz ekildi")
	check(not act(A, Op.SOW, 0, -3, herb.id), "eksi adet")
	check(act(A, Op.SOW, 0, 50, herb.id), "hepsi ekilemedi")
	check_eq(amount_of(A, "herb"), 20 - int(balance.num("garden.plots")), "yataktan çok harcandı")
	check(not act(A, Op.SOW, 0, 1, herb.id), "dolu yatağa ekildi")
	check(was_told(A, Note.GARDEN_FULL), "neden söylenmedi")


func test_only_the_owner_tends_the_bed() -> void:
	give(A, item_of("herb", 4))
	give(B, item_of("herb", 4))
	place(A, TOWN)
	check(act(A, Op.INVITE, 0, 0, B), "davet")
	enter()
	act(A, Op.SOW, 0, 1, herb.id)
	ripen()
	check_eq(player(B).room, player(A).room, "yanındaki konuk birlikte girmeli")
	stand(B)
	check(not act(B, Op.OPEN, 0, 0, bed(player(B).room)), "konuk açtı")
	check(not act(B, Op.SOW, 0, 1, herb.id) and not act(B, Op.REAP), "konuk ekti ya da biçti")
	place(A, TOWN)
	check(not act(A, Op.REAP), "uzaktan toplandı")


func test_a_full_bag_leaves_the_rest_in_the_bed() -> void:
	give(A, item_of("barley", 6))
	enter()
	act(A, Op.SOW, 0, 6, barley.id)
	ripen()
	while player(A).inventory.take(item_of("bandage"), false):
		pass
	check(not act(A, Op.REAP), "yersiz toplandı")
	check_eq(player(A).plots.filter(func(p: Garden.Plot) -> bool: return p.crop != null).size(), 6, "ürün kayboldu")


func test_it_grows_while_away_and_survives_a_restart() -> void:
	give(A, item_of("herb", 2))
	enter()
	act(A, Op.SOW, 0, 1, herb.id)
	world.remove_player(A)
	run(600)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 9)
	WorldSave.apply(world, data, balance)
	var plot := world.away["ada"].plots[0]
	check_eq([plot.crop.key, plot.ready_tick - world.combat.tick], ["herb", seconds("garden.crops.herb.grow_s") - 600], "yokken büyümedi")
	check_eq(world.away["ada"].plots.size(), int(balance.num("garden.plots")), "yatak sayısı")


func test_old_saves_get_an_empty_bed() -> void:
	var data := WorldSave.write(world)
	for account: String in data.players:
		data.players[account].erase("plots")
	data.erase("workers")
	world = GameWorld.new(balance, world.layout, "yellow", 9)
	WorldSave.apply(world, JSON.parse_string(JSON.stringify(data)), balance)
	check(world.away["ada"].plots.size() == int(balance.num("garden.plots")) and world.away["ada"].plots[0].crop == null, "eski kayıt")


## Güvenli yatak, aynı sürede açık dünyada toplamanın çok altında kalmalı (B12 Toplama).
func test_farming_is_slower_than_gathering() -> void:
	for crop in Garden.crops(balance):
		var path := "garden.crops.%s." % crop.key
		var per_hour: float = balance.num("garden.plots") * (balance.num(path + "yield") - 1.0) * 3600.0 / balance.num(path + "grow_s")
		check(per_hour * balance.num("nodes.herb.gather_s") < 60.0, "bir saatlik yatak, bir dakikalık toplamadan çok veriyor: " + crop.key)


func test_soup_restores_stamina_slowly() -> void:
	give(A, item_of("barley", 3))
	give(A, item_of("wood", 1))
	place(A, TOWN)
	check(act(A, Op.CRAFT, 0, 0, recipe("barley_soup")), "çorba pişmedi")
	check_eq(amount_of(A, "barley_soup"), 2, "adet")
	check(balance.num("potions.kinds.barley_soup.amount") < balance.num("potions.kinds.stamina_tonic.amount"), "çorba iksirden güçlü")
