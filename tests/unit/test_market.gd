extends EconomyCase
## Küresel oyuncu pazarı: ilan bedeli, komisyon, teslimat (4.1-1, B11).


func _list(key: String, price: int, amount: int = 1) -> int:
	player(A).money += 1000
	var index := give(A, item_of(key, amount))
	check(act(A, Op.LIST, index, price, amount), "ilan açılamadı")
	return world.economy.market.listings[-1].id


func test_sale_pays_seller_minus_commission_and_delivers() -> void:
	var id := _list("steel_sword", 200)
	check_eq(player(A).money, 1000 - 2, "ilan bedeli")
	player(B).money = 500
	var listing := world.economy.market.find(id)
	var fee := world.economy.market.delivery_fee(listing.item)
	check(act(B, Op.PURCHASE, 0, 200, id), "alınamadı")
	check_eq(player(A).money, 998 + 190, "satıcının eline geçen (%5 komisyon)")
	check_eq(player(B).money, 500 - 200 - fee, "alıcı")
	check_eq(amount_of(B, "steel_sword"), 0, "vahşi doğadaki envantere geldi")
	check(not act(B, Op.COLLECT, 0, 0, 0), "teslimat süresinden önce alındı")
	run(seconds("market_rules.delivery_s"))
	check(act(B, Op.COLLECT, 0, 0, 0), "terminalden alınamadı")
	check_eq(amount_of(B, "steel_sword"), 1, "teslim edilen")
	check(not act(B, Op.COLLECT, 0, 0, 0), "iki kez alındı")


func test_stale_price_own_listing_and_double_buy_are_refused() -> void:
	var id := _list("steel_sword", 200)
	player(B).money = 5000
	check(not act(B, Op.PURCHASE, 0, 150, id), "görülen fiyat tutmuyor")
	check(not act(A, Op.PURCHASE, 0, 200, id), "kendi ilanı")
	check(act(B, Op.PURCHASE, 0, 200, id), "alınamadı")
	check(not act(B, Op.PURCHASE, 0, 200, id), "aynı ilan iki kez satıldı")


func test_heavy_goods_are_dear_to_ship() -> void:
	var market := world.economy.market
	var sword := item("steel_sword")
	var ore := item_of("iron_ore", 10)
	var light := market.delivery_fee(sword) / Worth.of(sword, balance)
	var heavy := market.delivery_fee(ore) / (Worth.of(ore, balance) * ore.count)
	check(heavy > light * 8.0, "ağır yük ucuz: %.3f / %.3f" % [heavy, light])


func test_withdrawn_and_expired_listings_come_back() -> void:
	var id := _list("wood", 30, 4)
	check(not act(B, Op.WITHDRAW, 0, 0, id), "başkasının ilanı")
	check(act(A, Op.WITHDRAW, 0, 0, id), "geri çekilemedi")
	check(act(A, Op.COLLECT, 0, 0, 0), "geri alınamadı")
	check_eq(amount_of(A, "wood"), 4, "kereste")
	_list("hide", 30, 2)
	world.economy.market.listings[0].ends_tick = world.combat.tick + 1
	run(2)
	check_eq([world.economy.market.listings.size(), player(A).parcels.size()], [0, 1], "süresi dolan ilan")


func test_offline_seller_is_paid() -> void:
	var id := _list("steel_sword", 100)
	var money := player(A).money
	world.remove_player(A)
	player(B).money = 500
	check(act(B, Op.PURCHASE, 0, 100, id), "çevrimdışı satıcıdan alınamadı")
	world.add_player(7, "ada")
	check_eq(player(7).money, money + 95, "satıcının parası")
	check(was_told(7, Note.EARNED_AWAY), "dönünce haber yok")


func test_listing_limit() -> void:
	for i in int(balance.num("market_rules.max_listings")):
		_list("herb", 5)
	check(not act(A, Op.LIST, give(A, item("herb")), 5, 1), "sınır aşıldı")


func test_average_price_follows_sales_but_not_one_extreme() -> void:
	var market := world.economy.market
	var sword := item("steel_sword")
	var base := market.average_value(sword)
	player(A).money = 100000
	player(B).money = 100000000
	act(B, Op.PURCHASE, 0, 900000, _list("steel_sword", 900000))
	check(market.average_value(sword) > base and market.average_value(sword) < base * 2.0, "tek satış ortalamayı sürükledi")
