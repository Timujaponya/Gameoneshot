extends EconomyCase
## Tarif öğrenme ve atölye itibarı (B12 Üretim).

const Lack := Lore.Lack


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_place(RecipeBook.shared(balance).for_item("heartwood_bow").secret, Vector3(-80, 0, -80), 6.0)


## Hiçbir şey bilmeyen, itibarsız A; mesleğinde istenen seviyede.
func _novice(trade: String = "smithing", level: int = 0) -> WorldPlayer:
	var me := player(A)
	me.lore = Lore.new()
	var skill := world.experience.book.by_key(trade)
	me.growth.xp[skill.index] = world.experience.book.xp_for(level)
	me.messages.clear()
	return me


func _recipe(key: String) -> RecipeBook.Recipe:
	return RecipeBook.shared(balance).for_item(key)


func _make(key: String) -> bool:
	return act(A, Op.CRAFT, 0, 0, recipe(key))


func test_every_rare_recipe_can_be_learned_somehow() -> void:
	var book := RecipeBook.shared(balance)
	var places := RegionLayouts.build(RegionLayouts.Map.WORLD).places
	check(book.all.any(func(one: RecipeBook.Recipe) -> bool: return one.is_rare), "nadir tarif yok")
	for one in book.all:
		if one.secret:
			check(places.any(func(place: RegionLayout.Place) -> bool: return place.name == one.secret and place.has_secret), "sırrı olmayan yer: %s" % one.secret)
		if one.teacher:
			check(Townsfolk.TRADES.has(one.teacher) and one.price > 0, "öğretmen: %s" % one.output.key)
		if one.is_rare:
			check(RecipeRows.ways_of(one).length() > "Öğrenmek için: ".length(), "yolu yok: %s" % one.output.key)


func test_trade_level_opens_basic_recipes() -> void:
	var me := _novice()
	give(A, item_of("iron_ingot", 6))
	give(A, item_of("hide", 2))
	check(not _make("iron_helm"), "seviyesiz yapıldı")
	check(was_told(A, Note.RECIPE_LEVEL), "neden söylenmedi")
	check_eq(amount_of(A, "iron_ingot"), 6, "malzeme harcandı")
	_novice("smithing", _recipe("iron_helm").level)
	check(_make("iron_helm"), "seviyesi yeten yapamadı")
	check(me.lore.renown_in("") > 0.0, "üretim itibar getirmedi")


func test_taking_samples_apart_teaches() -> void:
	var me := _novice("medicine", 5)
	check(not _make("strong_tonic") and was_told(A, Note.RECIPE_UNKNOWN), "bilinmeyen tarif")
	var place := give(A, item_of("stamina_tonic", _recipe("strong_tonic").study_count))
	for i in _recipe("strong_tonic").study_count:
		check(not me.lore.known.has("strong_tonic"), "erken öğrendi")
		check(act(A, Op.STUDY, place, 0, recipe("strong_tonic")), "sökülemedi")
	check(me.lore.known.has("strong_tonic") and was_told(A, Note.RECIPE_LEARNED), "öğrenmedi")
	check_eq(amount_of(A, "stamina_tonic"), 0, "örnekler geri geldi")
	place = give(A, item_of("stamina_tonic", 1))
	check(not act(A, Op.STUDY, place, 0, recipe("strong_tonic")), "bilineni yeniden araştırdı")


func test_a_book_teaches_once_and_a_plan_is_spent() -> void:
	var me := _novice("smithing", 8)
	check(act(A, Op.USE, give(A, item("sword_plan"))), "plan okunmadı")
	check(me.lore.known.has("tempered_sword"), "öğretmedi")
	check(not act(A, Op.USE, give(A, item("sword_plan"))) and was_told(A, Note.RECIPE_KNOWN), "ikinci okuma")
	me.lore.renown[""] = 100.0
	give(A, item_of("iron_ingot", 6))
	give(A, item_of("hide", 2))
	give(A, item_of("essence_shard", 1))
	check(not _make("warden_helm") and was_told(A, Note.RECIPE_PLAN), "plansız yapıldı")
	give(A, item("warden_plan"))
	check(_make("warden_helm"), "planla yapılamadı")
	check_eq(amount_of(A, "warden_plan"), 0, "plan harcanmadı")


func test_a_secret_place_teaches_its_finder() -> void:
	var me := _novice("leatherwork", 6)
	me.chart.stages[0] = Chart.Stage.RESEARCHED
	run(61)
	check(not me.lore.known.has("heartwood_bow"), "sır bulunmadan öğrendi")
	me.chart.stages[0] = Chart.Stage.SECRET
	run(61)
	check(me.lore.known.has("heartwood_bow"), "keşif öğretmedi")


func test_repute_opens_tools_and_fine_quality() -> void:
	var me := _novice("smithing", 10)
	me.practice["smithing"] = 1000
	give(A, item_of("iron_ingot", 7, 2))
	give(A, item_of("hide", 2, 2))
	give(A, item_of("essence_shard", 4, 0))
	check(not _make("ward_seal") and was_told(A, Note.RECIPE_TRUST), "itibarsız gelişmiş araç")
	check(_make("iron_helm"), "kask yapılmadı")
	var plain := bag(A).filter(func(one: Item) -> bool: return one.def.key == "iron_helm")
	check_eq(plain[0].quality, int(balance.num("workshop.plain_quality")), "itibarsız kalite sınırı")
	me.lore.renown[""] = balance.num("workshop.trusted_at")
	check(_make("iron_helm"), "ikinci kask")
	check(bag(A).any(func(one: Item) -> bool: return one.def.key == "iron_helm" and one.quality > plain[0].quality), "itibar kaliteyi açmadı")


func test_repeating_the_same_craft_earns_less() -> void:
	var me := _novice("smithing", 10)
	give(A, item_of("iron_ingot", 12))
	give(A, item_of("hide", 4))
	give(A, item_of("wood", 4))
	var gains: Array[float] = []
	for i in 2:
		var before := me.lore.renown_in("")
		_make("steel_sword")
		gains.append(me.lore.renown_in("") - before)
	check(gains[0] > gains[1] and gains[1] > 0.0, "yineleme: %s" % [gains])
	var had := me.lore.renown_in("")
	give(A, item_of("hide", 2))
	_make("bandage")
	check(me.lore.renown_in("") - had < 0.01, "değersiz iş itibar verdi")


func test_shared_order_pays_the_first_from_the_till() -> void:
	var me := _novice()
	var order: Workshops.Order = world.workshops.orders.filter(func(one: Workshops.Order) -> bool: return one.trade == "smithing")[0]
	order.ends_tick = world.combat.tick
	run(61)
	check(order.item != null, "görev açılmadı")
	order.item = ItemCatalog.shared(balance).by_key("iron_ingot")
	order.count = 4
	order.quality = 1
	order.reward = 30
	give(A, item_of("iron_ingot", 4))
	check(not act(A, Op.DELIVER_WORK, 0, 0, order.id), "kalitesi düşük kabul edildi")
	give(A, item_of("iron_ingot", 5, 1))
	var money := all_money()
	var had := me.money
	check(act(A, Op.DELIVER_WORK, 0, 0, order.id), "teslim edilemedi")
	check_eq([me.money - had, all_money()], [30, money], "ödül kasadan çıkmalı")
	check_eq(amount_of(A, "iron_ingot"), 5, "alınan adet")
	check(me.lore.renown_in("") >= balance.num("workshop.order_gain"), "itibar")
	check(not act(B, Op.DELIVER_WORK, 0, 0, order.id), "ikinci kez ödendi")


func test_lore_survives_the_save_and_the_wire() -> void:
	var me := _novice("medicine", 5)
	me.lore.known["scale_vest"] = true
	me.lore.studied["strong_tonic"] = 2
	me.lore.renown["Külkapı"] = 12.5
	var data: Dictionary = JSON.parse_string(JSON.stringify(me.lore.to_data()))
	var back := Lore.from_data(data)
	check_eq([back.known, back.studied, back.renown], [me.lore.known, me.lore.studied, me.lore.renown], "kayıt")
	var sent: Lore = NetCodec.read_growth(NetCodec.growth(me, RecipeBook.shared(balance)), world.experience.book, RecipeBook.shared(balance))[2]
	check_eq([sent.known, sent.studied], [me.lore.known, me.lore.studied], "paket")
