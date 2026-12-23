extends EconomyCase
## NPC işçiler: stok, ücret, vardiya, kapasite ve güvenlikle sınırlı, tutan yokken de süren üretim (B12 NPC emeği).

const State := Workers.State
const KASABA := "Kasaba"
const SMITH := 0
const TANNER := 1
const HEALER := 2

var workers: Workers


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for i in layout.stations.size():
		layout.stations[i].town = KASABA
		layout.stations[i].facing = Vector3(0, 0, -1)
	layout.add_station("registry", "registry", TOWN, KASABA)


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	workers = world.workers
	for id: int in [A, B]:
		player(id).money = 1000
		player(id).inventory.bag.clear()
	world.climate.day = 0.5


func hire(trade: int = TANNER, id: int = A) -> Workers.Worker:
	player(id).open_piece = null
	check(act(id, Op.HIRE_WORKER, 0, 0, trade), "tutulamadı")
	return workers.all.values()[-1]


## İşi, malzemesi ve parası olan işçi. Oyuncu çantasını boşaltmış kalır.
func busy(key: String = "leather_hood", hides: int = 4, quality: int = 0, purse: int = 100) -> Workers.Worker:
	var one := hire()
	open(one)
	if hides > 0:
		check(act(A, Op.STORE, give(A, item_of("hide", hides, quality)), hides), "malzeme konamadı")
	if purse > 0:
		check(act(A, Op.PAY_WORKER, 0, purse), "ücret yatırılamadı")
	check(act(A, Op.SET_WORK, 0, 0, recipe(key)), "iş verilemedi")
	return one


func open(one: Workers.Worker, id: int = A) -> bool:
	place(id, world.combat.fighters[one.id].position + Vector3(0, 0, -0.9))
	return act(id, Op.OPEN, 0, 0, GameWorld.WORKER_PLACE + one.id)


## Süren işi bitmesine bir adım kalana dek ilerletir ve bitirir.
func finish(one: Workers.Worker) -> void:
	one.done = CombatRules.to_ticks(Workers.seconds_for(RecipeBook.shared(balance).by_id(one.recipe), balance))
	run(61)


func in_box(one: Workers.Worker, key: String) -> int:
	return one.box.count_of(ItemCatalog.shared(balance).by_key(key))


func test_hiring_costs_money_and_is_limited() -> void:
	hire(SMITH)
	check_eq(player(A).money, 940, "peşin")
	hire(HEALER)
	check(not act(A, Op.HIRE_WORKER, 0, 0, SMITH), "sınırsız işçi")
	check(was_told(A, Note.WORKER_LIMIT), "neden söylenmedi")
	player(B).money = 59
	check(not act(B, Op.HIRE_WORKER, 0, 0, SMITH), "parasız")
	check(not act(B, Op.HIRE_WORKER, 0, 0, 3), "olmayan meslek")
	check_eq([player(B).money, workers.all.size()], [59, 2], "bir şey değişmemeli")


func test_a_worker_takes_time_materials_and_wages() -> void:
	var one := busy()
	check_eq(one.state, State.WORKING, "çalışmıyor")
	var hood := RecipeBook.shared(balance).for_item("leather_hood")
	run(120)
	check_eq([in_box(one, "leather_hood"), in_box(one, "hide"), one.purse], [0, 4, 100], "erken bitti ya da baştan harcandı")
	finish(one)
	check_eq([in_box(one, "leather_hood"), in_box(one, "hide"), one.purse], [1, 2, 100 - Workers.wage_for(hood, balance)], "ilk iş")
	finish(one)
	check_eq([in_box(one, "leather_hood"), in_box(one, "hide"), one.state], [2, 0, State.NO_STOCK], "ikinci iş")
	check(was_told(A, Note.WORKER_STOPPED), "malzeme bitti haberi")
	check(act(A, Op.FETCH, 0, one.box.bag[0].def.id, 0), "biten iş alınamadı")


func test_quality_stays_below_player_masters() -> void:
	var one := busy("leather_hood", 4, 2)
	check_eq(one.box.bag[0].quality, 2, "malzeme")
	for i in 2:
		finish(one)
	for item in one.box.bag:
		check_eq([item.quality, item.mark], [1, null], "işçinin işi seçkin ya da imzalı")
	check_eq(player(A).practice.get("leatherwork", 0), 0, "işçinin emeği oyuncuya ustalık kattı")
	check(not act(A, Op.SET_WORK, 0, 0, recipe("iron_helm")), "başka mesleğin işi")
	var smith := hire(SMITH)
	open(smith)
	check(not act(A, Op.SET_WORK, 0, 0, recipe("ward_seal")), "öz işledi")


func test_work_stops_without_wage_room_or_daylight() -> void:
	var one := busy("leather_hood", 4, 0, 0)
	check_eq(one.state, State.NO_WAGE, "ücretsiz çalıştı")
	act(A, Op.PAY_WORKER, 0, 50)
	check_eq(one.state, State.WORKING, "ücret gelince başlamadı")
	world.climate.day = 0.9
	run(61)
	var done := one.done
	run(120)
	check_eq([one.state, one.done], [State.OFF_SHIFT, done], "gece çalıştı")
	world.climate.day = 0.5
	run(61)
	check(one.state == State.WORKING and one.done >= done, "sabah kaldığı yerden sürmedi")
	one.box.take(item_of("hide", 10), false)
	while one.box.take(item_of("stone", 20), false):
		pass
	run(61)
	check_eq(one.state, State.NO_ROOM, "dolu sandıkla çalıştı")
	check(not act(A, Op.PAY_WORKER, 0, 5000), "sınırsız kese")


func test_work_goes_on_while_the_employer_is_away() -> void:
	var one := busy()
	world.remove_player(A)
	run(61)
	check_eq(world.combat.fighters[one.id].master, 0, "sahibi yok")
	finish(one)
	check_eq(in_box(one, "leather_hood"), 1, "yokken çalışmadı")
	world.add_player(A, "ada")
	run(2)
	check_eq(world.combat.fighters[one.id].master, A, "dönünce tanımadı")
	check(open(one), "dönünce açılamadı")


func test_only_the_employer_opens_the_box() -> void:
	var one := busy()
	check(not open(one, B), "yabancı açtı")
	for op: GameWorld.Op in [Op.SET_WORK, Op.PAY_WORKER, Op.DISMISS_WORKER, Op.FETCH]:
		check(not act(B, op, 0, 1, 0), "yabancının isteği geçti")
	place(A, TOWN + Vector3(0, 0, 20))
	run(1)
	check_eq(player(A).open_worker, 0, "uzaklaşınca açık kaldı")
	check(not act(A, Op.PAY_WORKER, 0, 5), "uzaktan ödeme")


func test_the_job_key_finds_the_nearer_of_worker_and_station() -> void:
	var one := busy()
	run(1)
	world._scene.stages = []
	check_eq(Interaction.for_interact(a, world._scene).kind, Interaction.Kind.WORKER, "işçinin dibinde")
	place(A, TOWN)
	check_eq(Interaction.for_interact(a, world._scene).kind, Interaction.Kind.STATION, "tezgâhın dibinde")
	place(B, world.combat.fighters[one.id].position + Vector3(0, 0, -0.5))
	check(Interaction.for_interact(b, world._scene).kind != Interaction.Kind.WORKER, "başkasının işçisi")


func test_dismissing_needs_an_empty_box_and_returns_the_purse() -> void:
	var one := busy()
	check(not act(A, Op.DISMISS_WORKER), "sandık doluyken")
	act(A, Op.FETCH, 0, one.box.bag[0].def.id, 0)
	check(act(A, Op.DISMISS_WORKER), "yol verilemedi")
	check_eq([player(A).money, workers.all.size(), world.combat.fighters.has(one.id)], [940, 0, false], "kese dönmedi")


func test_a_fight_nearby_stops_the_work() -> void:
	var one := busy()
	var hit := CombatEvent.create(CombatEvent.Type.HIT, B, world.combat.fighters[one.id].position + Vector3(6, 0, 0))
	workers.after_step(world, [hit] as Array[CombatEvent])
	run(61)
	check_eq(one.state, State.AFRAID, "dövüşte çalıştı")
	var done := one.done
	run(seconds("workers.fright_s"))
	check(one.state == State.WORKING and one.done <= done + 120, "sakinleşince sürmedi")


func test_killing_a_worker_spills_the_box_and_is_murder() -> void:
	var one := busy()
	run(1)
	var died := world.combat.kill(one.id, B)
	var events: Array[CombatEvent] = [died]
	world.society.justice._follow(world, died)
	workers.after_step(world, events)
	check(world.society.justice.law.deeds.any(func(deed: Law.Deed) -> bool:
		return deed.crime == Law.Crime.MURDER and deed.culprit == "bora" and deed.victim == "ada"), "cinayet yazılmadı")
	check_eq(player(A).money, 940, "kese dönmedi")
	var corpses := world.objects.all.values().filter(func(o: WorldObject) -> bool: return o.kind == WorldObject.Kind.CORPSE)
	check(corpses.size() == 1 and corpses[0].items[0].count == 4, "sandık dökülmedi")
	check(was_told(A, Note.WORKER_DIED), "haber")
	run(seconds("workers.body_s") + 1)
	check_eq(workers.all.size(), 0, "beden kaldı")


func test_a_forgotten_worker_leaves_goods_at_the_terminal() -> void:
	var one := busy("leather_hood", 1)
	check_eq(one.state, State.NO_STOCK, "tek postla başladı")
	one.idle = seconds("workers.idle_s")
	run(61)
	check_eq([workers.all.size(), player(A).money], [0, 940], "ayrılmadı")
	check_eq([player(A).parcels.size(), player(A).parcels[0].town], [1, KASABA], "mal kayboldu")


func test_no_money_or_item_is_created() -> void:
	var one := busy()
	var money := all_money() + one.purse
	finish(one)
	var wage := Workers.wage_for(RecipeBook.shared(balance).for_item("leather_hood"), balance)
	check_eq(all_money() + one.purse, money - wage, "ücret dünyadan silinmeli")


func test_workers_survive_a_restart_and_a_new_map() -> void:
	var one := busy()
	run(130)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 9)
	WorldSave.apply(world, data, balance)
	var back: Workers.Worker = world.workers.all.values()[0]
	check_eq([back.account, back.town, back.recipe, back.purse, back.box.bag[0].count], ["ada", KASABA, one.recipe, 100, 4], "işçi")
	check(back.done > 0, "yarım iş")
	data.map = "başka"
	world = GameWorld.new(balance, layout, "yellow", 9)
	WorldSave.apply(world, data, balance)
	check_eq([world.workers.all.size(), world.away["ada"].money, world.away["ada"].parcels.size()], [0, 940, 1], "harita değişince mal kayboldu")


func test_guild_workshop_workers_live_and_fall_with_it() -> void:
	check(world.act(A, Op.FOUND_GUILD, 0, 0, 0, 0, "Kül"), "lonca")
	var building := Building.new()
	building.id = 7
	building.guild = world.society.hall.guilds.of("ada").id
	building.origin = Vector3(-50, 0, -30)
	building.funds = 1000.0
	for kind: Piece.Kind in [Piece.Kind.FOUNDATION, Piece.Kind.WORKSHOP]:
		var piece := Piece.new()
		piece.kind = kind
		piece.slot = Vector4i(0, 0, 0, Piece.Side.BASE if kind == Piece.Kind.FOUNDATION else Piece.Side.INSIDE)
		building.add(piece, world.layout.arena)
	world.buildings.all[7] = building
	var shop: Piece = building.pieces[Vector4i(0, 0, 0, Piece.Side.INSIDE)]
	place(A, building.center_of(shop) + Vector3(0, 0, 1.6))
	a.yaw = 0.0
	check(act(A, Op.OPEN, 0, 0, GameWorld.STRUCTURE_PLACE), "atölye açılmadı")
	check(not act(A, Op.HIRE_WORKER, 0, 0, HEALER), "atölyede kazan yok")
	check(act(A, Op.HIRE_WORKER, 0, 0, TANNER), "atölyede tutulamadı")
	var one: Workers.Worker = workers.all.values()[0]
	one.box.take(item_of("hide", 4), false)
	run(61)
	check_eq(workers.all.size(), 1, "sağlam atölyeden ayrıldı")
	building.guild = 99
	run(61)
	check_eq(workers.all.size(), 0, "ele geçirilen atölyede kaldı")
	check(world.objects.all.values().any(func(o: WorldObject) -> bool: return o.items.size() > 0 and o.items[0].def.key == "hide"), "mal saçılmadı")
