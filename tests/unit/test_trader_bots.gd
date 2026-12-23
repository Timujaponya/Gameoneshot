extends NetCase
## Aşama 4 ölçütünün ilk yarısı: bir oyuncu yalnızca girdi ve istek yollayarak toplar, üretir, tüccara satar, ilan
## verir; ikinci oyuncu ilanı alır. Çantaya elle hiçbir şey konmaz.

const Note := WorldPlayer.Note


func test_gathered_goods_are_crafted_and_sold() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	var maker := add_client(40.0)
	var buyer := add_client(40.0)
	run(60)
	var told: Dictionary[int, int] = {}
	maker.told.connect(func(m: WorldPlayer.Message) -> void: told[m.note] = told.get(m.note, 0) + 1)
	var bot := TraderBot.new(balance, ExplorerBot.new(balance, [Vector3.ZERO]))
	var think := func(k: int) -> CombatInput: return bot.think(maker) if k == 0 else still(buyer)
	for i in 60 * 8:
		run(60, think)
		if told.has(Note.LISTED):
			break
	for note: int in [Note.CRAFTED, Note.SOLD, Note.LISTED]:
		check(told.has(note), "%s olmadı (%d sn)" % [Note.find_key(note), int(now)])
	var earned := maker.belongings.money
	check(earned > 0, "tüccar para ödemedi")
	if server.game.economy.market.listings.is_empty():
		return

	server.game.players[buyer.id].money = 50
	real(buyer).position = real(maker).position + Vector3(0, 0, 0.9)
	run(20, think)
	buyer.request(GameWorld.Op.OPEN, -1, 0, buyer.layout.stations.find_custom(
			func(s: RegionLayout.Station) -> bool: return s.kind == "terminal"))
	run(20, think)
	check_eq(buyer.stall.listings.size(), 1, "ilan görünmüyor")
	buyer.request(GameWorld.Op.PURCHASE, -1, buyer.stall.listings[0].price, buyer.stall.listings[0].id)
	run(20, think)
	check(told.has(Note.SALE), "satıcıya satış haberi gelmedi")
	check(maker.belongings.money > earned, "satıcı parasını almadı")
