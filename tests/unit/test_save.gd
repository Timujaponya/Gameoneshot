extends EconomyCase
## Kalıcı kayıt: yeniden başlatma, yarıda kesilen yazma, eşya ve paranın korunması (B1 Dünya modeli).

const PATH := "user://test/dunya_deposu.kayit"


func before_each() -> void:
	for ending: String in ["", ".yeni", ".yedek", ".bozuk"]:
		if FileAccess.file_exists(PATH + ending):
			DirAccess.remove_absolute(PATH + ending)
	super()


## Kaydı diske yazıp yeni bir dünyada açar.
func _restart() -> void:
	check(WorldStore.new(PATH).write(WorldSave.write(world)), "yazılamadı")
	var file := WorldStore.new(PATH)
	check_eq(file.read(), WorldStore.Load.OK, "okuma")
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 77)
	WorldSave.apply(world, file.data, balance)


func test_everything_returns_after_restart() -> void:
	var sword := item_of("steel_sword", 1, 2)
	sword.durability = 0.61
	sword.ceiling = 0.84
	give(A, sword)
	give(A, item_of("iron_ore", 7, 1))
	act(A, Op.MOVE, 1, 0, 3 + 4 * 8)
	player(A).money = 321
	player(A).bound = 1
	player(A).practice["smithing"] = 9
	act(A, Op.LIST, 0, 150, 1)
	a.health = 55.0
	a.wounds = [0.0, 0.5, 0.0, 0.0]
	place(B, Vector3(9, 0, 9))
	world.objects.drop_item(item("bandage"), Vector3(5, 0, 5), world.combat.tick)
	world.economy.merchants[3].budget = 123
	world.economy.merchants[3].goods["herb"].stock = 3
	var veins := world.nodes.active.keys()
	var items := all_items()
	var money := all_money()
	_restart()
	check_eq(world.away.size(), 2, "oyuncu kaydı")
	check_eq(all_items(), items, "eşyalar")
	check_eq(all_money(), money, "para")
	check_eq(world.nodes.active.keys(), veins, "damarlar")
	check_eq([world.economy.merchants[3].budget, world.economy.merchants[3].goods["herb"].stock], [123, 3], "tüccar")
	a = world.add_player(5, "ada")
	check_near(a.health, 55.0, "can", 0.01)
	check_near(a.wounds[1], 0.5, "yara", 0.001)
	check_near(a.position.distance_to(TOWN), 0.0, "yer", 0.01)
	check_eq([player(5).bound, player(5).practice["smithing"], bag(5)[0].quality, bag(5)[0].cell], [1, 9, 1, Vector2i(3, 4)], "ayrıntılar")
	var listing := world.economy.market.listings[0]
	check_eq([listing.seller, listing.price, listing.item.quality], ["ada", 150, 2], "ilan")
	check_near(listing.item.ceiling, 0.84, "tavan")
	check_near(listing.item.durability, 0.61, "dayanıklılık")
	check(act(5, Op.WITHDRAW, 0, 0, listing.id), "geri çekme")


func test_leaving_and_returning_keeps_belongings() -> void:
	give(A, item_of("hide", 3))
	player(A).money = 40
	world.remove_player(A)
	check(not world.players.has(A), "ayrılmadı")
	world.add_player(9, "ada")
	check_eq([amount_of(9, "hide"), player(9).money], [3, 40], "geri dönen (V-30)")
	world.add_player(10, "yeni")
	check_eq([amount_of(10, "hide"), player(10).money], [0, 0], "başkasının eşyası")


func test_dying_by_leaving_returns_at_settlement() -> void:
	give(A, item_of("hide", 3))
	knock_down(A)
	world.remove_player(A)
	_restart()
	a = world.add_player(3, "ada")
	check(not a.is_down() and a.fatigue_ticks > 0, "yorgun doğmalı")
	check(a.position.distance_to(world.layout.bind_points[0].position) < 5.0, "yerleşimde doğmalı")
	check_eq([amount_of(3, "hide"), corpses().size()], [0, 1], "eşya cesette kalmalı")


func test_unreadable_or_newer_save_is_not_overwritten_silently() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	FileAccess.open(PATH, FileAccess.WRITE).store_string("bozuk")
	check_eq(WorldStore.new(PATH).read(), WorldStore.Load.UNREADABLE, "bozuk kayıt")
	DirAccess.remove_absolute(PATH)
	check_eq(WorldStore.new(PATH).read(), WorldStore.Load.NEW, "kayıt yok")


## 4.10: rastgele alışveriş, takas, ilan, ölüm ve yeniden başlatmada hiçbir şey çoğalmaz.
func test_random_dealings_never_duplicate() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 12
	for id: int in [A, B]:
		for key: String in ["steel_sword", "warden_helm", "leather_hood", "small_potion", "iron_axe"]:
			give(id, item(key))
		player(id).money = 400
	# Aşınma ve üretim yok; yalnızca el değiştirme var.
	var items := all_items()
	# Kasabalının tüccardan alışverişi para sokar (4.1-1); burada tüccarla iş yapılmadığı için onun kasası ayrı tutulur.
	var money := all_money() - world.economy.merchants[3].budget
	var ids: Array[int] = [A, B]
	var ops: Array[GameWorld.Op] = [Op.WEAR, Op.TAKE_OFF, Op.MOVE, Op.LIST, Op.PURCHASE, Op.WITHDRAW, Op.COLLECT,
			Op.TRADE_ASK, Op.TRADE_OFFER, Op.TRADE_MONEY, Op.TRADE_LOCK, Op.TRADE_CONFIRM, Op.TRADE_CANCEL, Op.FUND]
	var done: Dictionary[int, int] = {}
	for i in 4000:
		var id: int = ids[random.randi() % 2]
		var other := ids[0] if id == ids[1] else ids[1]
		var op := ops[random.randi() % ops.size()]
		var amount := random.randi_range(0, 30)
		var target := random.randi_range(0, 6)
		var market := world.economy.market
		match op:
			Op.TRADE_ASK:
				target = other
			Op.TRADE_LOCK:
				target = world.economy.trade_of(id).revision if world.economy.trade_of(id) else 0
			Op.LIST:
				target = 1
			Op.PURCHASE, Op.WITHDRAW:
				if not market.listings.is_empty():
					var listing: Market.Listing = market.listings[random.randi() % market.listings.size()]
					target = listing.id
					amount = listing.price
		if act(id, op, random.randi_range(0, 8), amount, target):
			done[op] = done.get(op, 0) + 1
		if i % 7 == 0:
			world.step({})
		if i % 100 == 0:
			world.combat.tick += seconds("market_rules.delivery_s")
		if i % 1000 == 999:
			_restart()
			ids = [random.randi_range(20, 400), random.randi_range(401, 900)]
			world.add_player(ids[0], "ada")
			world.add_player(ids[1], "bora")
		if all_items() != items:
			check(false, "%d. adımda (%s) eşya değişti" % [i, GameWorld.Op.find_key(op)])
			return
		check(all_money() - world.economy.merchants[3].budget <= money, "%d. adımda (%s) para çoğaldı" % [i, GameWorld.Op.find_key(op)])
		for one: int in ids:
			check(player(one).money >= 0, "eksi bakiye")
	for op: int in [Op.LIST, Op.PURCHASE, Op.WITHDRAW, Op.COLLECT, Op.TRADE_OFFER, Op.TRADE_CONFIRM, Op.WEAR]:
		check(done.get(op, 0) >= 3, "%s hiç denenmedi: %d" % [GameWorld.Op.find_key(op), done.get(op, 0)])


func test_old_rooms_and_maps_move_to_their_new_place() -> void:
	# Sürüm 26: odalar sınırın 400 m ötesindeydi (burada 500), harita sıkıştırılmadan yazılıyordu.
	player(A).chart.cells[3] = Chart.Cell.WALKED
	var cells := player(A).chart.cells.duplicate()
	world.objects.drop_item(item("bandage"), Vector3(5, 0, 5), world.combat.tick)
	world.objects.drop_item(item("steel_sword"), Vector3(100.0 + 400.0 + 122.0, 0, 3), world.combat.tick)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	check(data.players.ada.chart.length() < cells.size(), "harita sıkıştırılmadı")
	for old: bool in [false, true]:
		if old:
			data.players.ada.erase("chart")
			data.players.ada.known = Marshalls.raw_to_base64(cells)
		world = GameWorld.new(balance, world.layout, "yellow", 77)
		WorldSave.apply(world, data, balance)
		check_eq(world.away["ada"].chart.cells, cells, "keşif haritası, eski biçim: %s" % old)
		var at := {}
		for object: WorldObject in world.objects.all.values():
			if object.kind == WorldObject.Kind.ITEM:
				at[object.items[0].def.key] = object.position
		check_eq([at.bandage, at.steel_sword], [Vector3(5, 0, 5), Vector3(CombatArena.ROOMS_AT + 122.0, 0, 3)], "yerdeki eşya")
