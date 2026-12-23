extends EconomyCase
## Zanaat sipariş sözleşmesi, üstadın imzası ve imza sözü (B12 Sözleşmeler ve imza).

const C := 3
const Kind := Contracts.Kind
const State := Contracts.State
const KASABA := "Kasaba"
const FAR := Vector3(-60, 0, -60)

var book: Contracts


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = KASABA
	layout.add_station("registry", "registry", TOWN, KASABA)
	layout.add_station("board", "board", TOWN, KASABA)
	layout.add_station("registry", "registry", FAR, "Uzak")


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	book = world.society.notary.contracts
	world.add_player(C, "cem")
	place(C, TOWN + Vector3(-2, 0, 0))
	for id: int in [A, B, C]:
		player(id).money = 1000


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


## Ada'nın Bora'ya verdiği, imzalanmış sipariş. Güven esaslı istense de teminatlı olur.
func ordered(key: String, quality: int, count: int, pay: int = 100) -> Contracts.Contract:
	check(ask(A, Op.OFFER_CONTRACT, pay, Notary.pack(B, Kind.CRAFT, false, 1, count), "%s %d" % [key, quality]), "önerilemedi")
	var one := book.all[-1]
	check(ask(B, Op.SIGN_CONTRACT, 0, one.id), "imzalanamadı")
	return one


func hand_in(one: Item, order: Contracts.Contract, id: int = B) -> bool:
	return act(id, Op.DELIVER_ORDER, give(id, one), 0, order.id)


func money() -> Array:
	return [player(A).money, player(B).money]


func last_hood() -> Item:
	return bag(B).filter(func(one: Item) -> bool: return one.def.key == "leather_hood")[-1]


func master(id: int, trade: String = "leatherwork") -> void:
	var skills := world.experience.book
	player(id).growth.xp[skills.by_key(trade).index] = skills.xp_for(int(balance.num("signature.master_level"))) + 1.0


func test_an_order_is_always_protected_and_pays_on_delivery() -> void:
	var one := ordered("steel_sword", 1, 2)
	check(one.is_secured, "sipariş korumalı olmalı")
	check_eq(money(), [900, 975], "emanet ve teminat")
	check(hand_in(item_of("steel_sword", 1, 1), one), "teslim")
	check_eq([one.state, one.done, money()], [State.SIGNED, 1, [900, 975]], "yarısı")
	check(hand_in(item_of("steel_sword", 1, 2), one), "daha iyisi de olur")
	check_eq([one.state, money()], [State.PAID, [900, 1100]], "ödül ve teminat")
	check_eq(player(A).parcels.map(func(p: WorldPlayer.Parcel) -> Array: return [p.item.def.key, p.town]),
			[["steel_sword", KASABA], ["steel_sword", KASABA]], "eşya terminalde beklemeli")
	check(act(A, Op.COLLECT, 0, 0, 0), "teslim alınamadı")
	check_eq(world.society.reputation.record_of("bora")[Reputation.Tally.DONE], 1, "sicil")


func test_the_clerk_refuses_what_was_not_ordered() -> void:
	var one := ordered("steel_sword", 1, 1)
	check(not hand_in(item_of("steel_sword"), one), "düşük kalite")
	check(not hand_in(item_of("iron_helm", 1, 2), one), "başka tür")
	var used := item_of("steel_sword", 1, 2)
	used.durability = 0.9
	check(not hand_in(used, one), "yıpranmış")
	var free := item_of("steel_sword", 1, 2)
	free.is_starter = true
	check(not hand_in(free, one), "ücretsiz takım")
	check(not hand_in(item_of("steel_sword", 1, 2), one, C), "yabancının teslimi")
	place(B, FAR)
	check(not hand_in(item_of("steel_sword", 1, 2), one), "başka yerleşimde teslim: bedava taşıma olurdu (4.1-1)")
	check_eq([one.done, player(A).parcels.size()], [0, 0], "hiçbiri sayılmamalı")


func test_only_the_missing_part_of_a_stack_is_taken() -> void:
	var one := ordered("wood_arrow", 0, 30)
	check(hand_in(item_of("wood_arrow", 40), one), "teslim")
	check_eq([one.state, amount_of(B, "wood_arrow"), player(A).parcels[0].item.count], [State.PAID, 10, 30], "fazlası yapanda")


func test_a_late_order_pays_the_delivered_part_and_splits_the_bond() -> void:
	var one := ordered("wood_arrow", 0, 40)
	hand_in(item_of("wood_arrow", 10), one)
	one.ends_tick = world.combat.tick
	run(61)
	# 100'ün dörtte biri ödenir; 25 teminatın 6'sı döner, kalanı yaptırana kalır.
	check_eq([one.state, money()], [State.PAID, [900 + 75 + 19, 975 + 25 + 6]], "yapılan kadarı")
	check_eq(world.society.reputation.record_of("bora")[Reputation.Tally.FAILED], 1, "sicil")


func test_an_order_never_delivered_costs_the_bond() -> void:
	var one := ordered("steel_sword", 0, 1)
	one.ends_tick = world.combat.tick
	run(61)
	check_eq([one.state, money()], [State.LAPSED, [1025, 975]], "teminat")
	check_eq(world.society.reputation.record_of("bora")[Reputation.Tally.FAILED], 1, "sicil")


func test_impossible_orders_are_not_written() -> void:
	for words: String in ["", "steel_sword", "iron_ore 0", "yok 1"]:
		check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.CRAFT, true, 1, 1), words), "yazıldı: " + words)
	check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.CRAFT, true, 1, 201), "bandage 0"), "sınırsız adet")
	check_eq(player(A).money, 1000, "para")


func test_orders_survive_a_restart() -> void:
	var one := ordered("steel_sword", 2, 3)
	one.done = 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	world = GameWorld.new(balance, world.layout, "yellow", 9)
	WorldSave.apply(world, data, balance)
	var back := world.society.notary.contracts.all[0]
	check_eq([back.kind, back.item, back.quality, back.town, back.done, back.count, back.bond], [Kind.CRAFT, "steel_sword", 2, KASABA, 1, 3, 25], "sipariş")


func test_a_master_signs_only_fine_gear() -> void:
	player(B).practice["leatherwork"] = 25
	give(B, item_of("hide", 4, 1))
	act(B, Op.CRAFT, 0, 0, recipe("leather_hood"))
	check(last_hood().quality == 2 and last_hood().mark == null, "üstat olmayan imzaladı")
	master(B)
	act(B, Op.CRAFT, 0, 0, recipe("leather_hood"))
	check(last_hood().mark != null and last_hood().mark.maker == B, "üstadın imzası yok")
	setup("yellow", 3)
	master(B, "smithing")
	player(B).practice["leatherwork"] = 25
	give(B, item_of("hide", 2, 1))
	act(B, Op.CRAFT, 0, 0, recipe("leather_hood"))
	check(last_hood().mark == null, "başka mesleğin üstadı imzaladı")
	master(B)
	player(B).practice.clear()
	for i in 10:
		give(B, item_of("hide", 2))
		act(B, Op.CRAFT, 0, 0, recipe("leather_hood"))
	check(bag(B).all(func(one: Item) -> bool: return one.quality == 2 or one.mark == null), "sıradan işe imza")


func test_signature_follows_the_item() -> void:
	master(B)
	player(B).practice["leatherwork"] = 25
	ask(B, Op.SET_MOTTO, 0, 0, "  Taş kırılır,\n deri kalır ")
	give(B, item_of("hide", 2, 1))
	act(B, Op.CRAFT, 0, 0, recipe("leather_hood"))
	ask(B, Op.SET_MOTTO, 0, 0, "Başka söz")
	var hood := last_hood()
	check_eq(hood.mark.words, "Taş kırılır, deri kalır", "söz eşyada kalmalı")
	check_eq(Worth.of(hood, balance), Worth.of(item_of("leather_hood", 1, 2), balance), "imza değer katmaz")
	var back := ItemData.read(JSON.parse_string(JSON.stringify(ItemData.write(hood))), ItemCatalog.shared(balance))
	check_eq([back.mark.maker, back.mark.words], [B, hood.mark.words], "kayıt")
	var plain := item_of("leather_hood")
	give(B, plain)
	give(B, item_of("hide", 40))
	check(act(B, Op.UPGRADE, bag(B).find(plain)), "geliştirilemedi")
	check(plain.mark == null, "geliştirme imza kattı")


func test_mottos_wait_for_the_moderator() -> void:
	world.society.moderators = [C]
	check(not ask(B, Op.SET_MOTTO, 0, 0, "Söz"), "üstat olmayan söz yazdı")
	master(B)
	check(ask(B, Op.SET_MOTTO, 0, 0, "Söz"), "yazılamadı")
	check_eq([player(B).motto_state, MakerMark.of(player(B)).words], [WorldPlayer.Motto.WAITING, ""], "onaysız söz işlendi")
	check(not ask(A, Op.JUDGE_MOTTO, 1, B), "moderatör olmayan onayladı")
	check(ask(C, Op.JUDGE_MOTTO, 1, B), "onay")
	check_eq(MakerMark.of(player(B)).words, "Söz", "onaylı söz")
	check(ask(C, Op.JUDGE_MOTTO, 0, B), "geri alma")
	check_eq(MakerMark.of(player(B)).words, "", "geri alınan söz")
	check_eq(world.society.view(world, player(A)).mottos, [], "sözler moderatör olmayana göründü")
