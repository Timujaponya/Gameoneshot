extends EconomyCase
## NPC tüccar: bütçe, stok, fiyat (4.1-1), alış-satış farkı (B11).


func test_selling_moves_money_and_never_creates_it() -> void:
	give(A, item_of("iron_ingot", 10))
	var before := all_money()
	check(act(A, Op.SELL, 0, 4), "satılamadı")
	check(player(A).money > 0, "para gelmedi")
	check_eq(all_money(), before, "toplam para")
	check_eq(amount_of(A, "iron_ingot"), 6, "kalan")


func test_price_falls_with_stock_until_buying_stops() -> void:
	world.economy.merchants[3].budget = 1000000
	var last := 1 << 30
	var sold := 0
	while sold < 200:
		var index := give(A, item_of("iron_ingot", 1))
		var money := player(A).money
		if not act(A, Op.SELL, index, 1):
			break
		var price := player(A).money - money
		check(price <= last, "stok artarken fiyat arttı")
		last = price
		sold += 1
	check(sold > 5 and sold < 200, "alım durmadı: %d" % sold)
	check(was_told(A, Note.MERCHANT_FULL), "haber yok")


func test_budget_limits_purchases() -> void:
	world.economy.merchants[3].budget = 10
	give(A, item("warden_cuirass"))
	check(not act(A, Op.SELL, 0, 1), "bütçesiz aldı")
	check(was_told(A, Note.MERCHANT_BROKE), "haber yok")
	check_eq([amount_of(A, "warden_cuirass"), player(A).money], [1, 0], "eşya veya para değişti")


func test_starter_gear_cannot_be_sold_listed_or_traded() -> void:
	# V-26: ücretsiz ve sınırsız takım paraya çevrilemez.
	act(A, Op.TAKE_OFF, 0, 0, 0)
	player(A).money = 50
	check(not act(A, Op.SELL, 0, 1), "satıldı")
	check(not act(A, Op.LIST, 0, 10, 1), "ilana kondu")
	check(not act(A, Op.INSURE, 0, 0, 0), "sigortalandı")
	act(A, Op.TRADE_ASK, 0, 0, B)
	act(B, Op.TRADE_ASK, 0, 0, A)
	check(not act(A, Op.TRADE_OFFER, 0), "takasa kondu")
	check_eq([amount_of(A, "worn_sword"), player(A).money], [1, 50], "sonuç")


func test_round_trip_always_loses_money() -> void:
	for key: String in ["iron_ingot", "herb", "bandage", "iron_axe", "steel_sword"]:
		for stock: int in [0, 2, 9, 20]:
			setup("yellow")
			var merchant := world.economy.merchants[3]
			merchant.budget = 100000
			merchant._good(key).stock = stock
			player(A).money = 10000
			give(A, item_of(key, 1))
			if not act(A, Op.SELL, 0, 1):
				continue
			act(A, Op.BUY, 0, 1, item(key).def.id)
			check(player(A).money <= 10000, "%s, stok %d: al-sat kâr etti" % [key, stock])


func test_town_refills_budget_only_against_goods() -> void:
	var merchant := world.economy.merchants[3]
	merchant.budget = 0
	for key in merchant.goods:
		merchant.goods[key].stock = 0
		merchant.goods[key].make = 0
	merchant.step(merchant.next_tick)
	check_eq(merchant.budget, 0, "malsız para bastı (4.1-1)")
	merchant._good("iron_ingot").stock = 1
	merchant.step(merchant.next_tick)
	check_eq([merchant.budget, merchant.goods["iron_ingot"].stock], [item("iron_ingot").def.value, 0], "satılan mal")
	for i in 500:
		merchant._good("iron_ingot").stock = 5
		merchant.step(merchant.next_tick)
	check(merchant.budget <= int(balance.num("merchant.budget_max")), "bütçe sınırı")


func test_buying_needs_money_stock_and_distance() -> void:
	var herb := item("herb").def.id
	check(not act(A, Op.BUY, 0, 1, herb), "parasız alındı")
	player(A).money = 1000
	check(act(A, Op.BUY, 0, 5, herb), "alınamadı")
	check_eq(amount_of(A, "herb"), 5, "mal")
	check(not act(A, Op.BUY, 0, 1, item("warden_blade").def.id), "satmadığı mal")
	place(A, Vector3(-50, 0, 0))
	check(not act(A, Op.BUY, 0, 1, herb), "uzaktan alındı")
