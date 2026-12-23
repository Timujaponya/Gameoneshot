extends EconomyCase
## Birebir ticaret: iki taraflı onay, son anda değişiklik yok (4.1-1).


func _open() -> Trade:
	act(A, Op.TRADE_ASK, 0, 0, B)
	check(world.economy.trade_of(A) == null, "tek taraflı açıldı")
	act(B, Op.TRADE_ASK, 0, 0, A)
	return world.economy.trade_of(A)


func _lock_both(trade: Trade) -> void:
	check(act(A, Op.TRADE_LOCK, 0, 0, trade.revision), "A kilit")
	check(act(B, Op.TRADE_LOCK, 0, 0, trade.revision), "B kilit")


func test_goods_and_money_change_hands() -> void:
	give(A, item("steel_sword"))
	player(B).money = 80
	var before := all_items()
	var trade := _open()
	check(act(A, Op.TRADE_OFFER, 0), "teklif")
	check(act(B, Op.TRADE_MONEY, 0, 80), "para")
	_lock_both(trade)
	act(A, Op.TRADE_CONFIRM)
	check_eq(amount_of(B, "steel_sword"), 0, "tek onayla gerçekleşti")
	act(B, Op.TRADE_CONFIRM)
	check_eq([amount_of(A, "steel_sword"), amount_of(B, "steel_sword")], [0, 1], "kılıç")
	check_eq([player(A).money, player(B).money], [80, 0], "para")
	check_eq(all_items(), before, "eşya çoğaldı veya kayboldu")
	check(world.economy.trade_of(A) == null, "takas açık kaldı")


func test_no_change_after_both_locked_and_change_unlocks() -> void:
	give(A, item("steel_sword"))
	give(A, item("bandage"))
	player(B).money = 80
	var trade := _open()
	act(A, Op.TRADE_OFFER, 0)
	var seen := trade.revision
	act(A, Op.TRADE_TAKE_BACK, 0)
	check(not act(B, Op.TRADE_LOCK, 0, 0, seen), "eski teklif kilitlendi")
	act(A, Op.TRADE_OFFER, 0)
	check(act(B, Op.TRADE_LOCK, 0, 0, trade.revision), "kilit")
	act(A, Op.TRADE_OFFER, 1)
	check(not trade.side_of(B).is_locked, "değişiklik kilidi açmadı")
	_lock_both(trade)
	check(not act(A, Op.TRADE_TAKE_BACK, 0) and not act(A, Op.TRADE_MONEY, 0, 0) and not act(B, Op.TRADE_MONEY, 0, 1),
			"kilitliyken değişti")
	check(not act(A, Op.DROP, 0) and not act(A, Op.SELL, 0, 1), "teklif edilen başka yoldan gitti")


func test_walking_away_combat_and_leaving_cancel() -> void:
	for way in 3:
		setup("yellow")
		give(A, item("steel_sword"))
		_open()
		act(A, Op.TRADE_OFFER, 0)
		match way:
			0:
				place(B, Vector3(-50, 0, 0))
			1:
				b.combat_ticks = 100
			2:
				world.remove_player(B)
		if way == 2:
			world.step({A: command()})
		else:
			run(1)
		check(world.economy.trade_of(A) == null, "bozulmadı: %d" % way)
		check_eq(amount_of(A, "steel_sword"), 1, "eşya gitti")
		check(was_told(A, Note.TRADE_CANCELLED), "haber yok")


func test_no_room_leaves_both_sides_as_they_were() -> void:
	while player(B).inventory.free_cell(item("bandage").def).x >= 0:
		give(B, item_of("small_potion", 5))
	give(A, item("steel_sword"))
	player(A).money = 30
	var before := all_items()
	var trade := _open()
	act(A, Op.TRADE_OFFER, 0)
	act(A, Op.TRADE_MONEY, 0, 30)
	_lock_both(trade)
	act(A, Op.TRADE_CONFIRM)
	act(B, Op.TRADE_CONFIRM)
	check(was_told(B, Note.TRADE_NO_ROOM), "haber yok")
	check_eq([all_items(), player(A).money, amount_of(A, "steel_sword")], [before, 30, 1], "yarım takas")


func test_spent_money_cannot_be_traded() -> void:
	player(A).money = 50
	_open()
	check(not act(A, Op.TRADE_MONEY, 0, 51), "olmayan para")
	act(A, Op.TRADE_MONEY, 0, 50)
	player(A).money = 10
	run(1)
	check(world.economy.trade_of(A) == null, "karşılıksız teklif sürdü")
