extends NetCase
## Üretim ve ekonomi ağ üzerinden: istek, haber, iş yeri içeriği, takas, sunucunun yeniden başlaması.

const Op := GameWorld.Op
const PATH := "user://test/ag_deposu.kayit"


func before_each() -> void:
	super()
	for ending: String in ["", ".yeni", ".yedek"]:
		if FileAccess.file_exists(PATH + ending):
			DirAccess.remove_absolute(PATH + ending)
	_open_vale()


## Kaydı okuyarak vadide yeni bir sunucu açar; istemciler baştan bağlanır.
func _open_vale() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	var save := WorldStore.new(PATH)
	save.read()
	server = MatchServer.new(hub, balance, RegionLayouts.Map.VALE, "yellow", false, 5, save)


func _put_at(client: MatchClient, kind: String, side: float = 0.0) -> void:
	for station in server.game.layout.stations:
		if station.kind == kind and station.room < 0:
			var to_center := (server.game.layout.bind_points[0].position - station.position).normalized()
			var at := station.position + to_center * 1.6 + to_center.cross(Vector3.UP) * side
			at.y = server.world.arena.ground_height(at + Vector3.UP * 0.5)
			real(client).position = at


func _give(client: MatchClient, key: String, amount: int = 1) -> void:
	server.game.give(client.id, Item.create(ItemCatalog.shared(balance).by_key(key), 1.0, amount))


func _find(client: MatchClient, key: String) -> int:
	return client.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.key == key)


func test_craft_list_buy_and_restart_over_a_bad_link() -> void:
	var maker := add_client(120.0, 20.0, 3.0)
	var buyer := add_client(120.0, 20.0, 3.0)
	run(90)
	var told: Array[int] = []
	maker.told.connect(func(m: WorldPlayer.Message) -> void: told.append(m.note))
	_give(maker, "iron_ingot", 5)
	_give(maker, "wood", 1)
	_give(maker, "hide", 1)
	_put_at(maker, "forge")
	run(40)
	maker.request(Op.OPEN, -1, 0, 0)
	maker.request(Op.CRAFT, -1, 0, RecipeBook.shared(balance).for_item("steel_sword").id)
	run(40)
	check(_find(maker, "steel_sword") >= 0, "üretilen kılıç çantada yok")
	check_eq(maker.stall.kind, "forge", "açılan iş yeri")
	_put_at(maker, "merchant")
	run(40)
	check_eq(maker.stall.kind, "", "uzaklaşınca kapanmalı")
	maker.request(Op.OPEN, -1, 0, 3)
	run(40)
	check(maker.stall.budget > 0, "tüccarın kasası gelmedi")
	var price := StallPanel.merchant_of(maker.stall, maker.climate).offer_for(maker.belongings.bag[_find(maker, "iron_ingot")], 1)
	maker.request(Op.SELL, _find(maker, "iron_ingot"), 1)
	run(40)
	check_eq(maker.belongings.money, price, "ekrandaki fiyat ile ödenen")

	_put_at(maker, "terminal", -0.6)
	_put_at(buyer, "terminal", 0.6)
	server.game.players[buyer.id].money = 300
	run(40)
	maker.request(Op.LIST, _find(maker, "steel_sword"), 120, 1)
	buyer.request(Op.OPEN, -1, 0, 4)
	run(40)
	check_eq(buyer.stall.listings.size(), 1, "ilan alıcıda görünmüyor")
	buyer.request(Op.PURCHASE, -1, 120, buyer.stall.listings[0].id)
	run(40)
	check(told.has(WorldPlayer.Note.CRAFTED) and told.has(WorldPlayer.Note.SOLD) and told.has(WorldPlayer.Note.SALE), "haberler: %s" % [told])
	check_eq(buyer.stall.parcels.size(), 1, "teslimat yolda değil")
	var money := [maker.belongings.money, buyer.belongings.money]
	var tokens := [maker.token, buyer.token]

	# Sunucu kapanıp yeniden açılır; oyuncular aynı anahtarla döner.
	server.close()
	_open_vale()
	check_eq(server.game.away.size(), 2, "kayıtlı oyuncu")
	maker = add_client(0.0, 0.0, 0.0, tokens[0])
	buyer = add_client(0.0, 0.0, 0.0, tokens[1])
	run(CombatRules.to_ticks(balance.num("market_rules.delivery_s")) + 60)
	check_eq([maker.belongings.money, buyer.belongings.money], money, "para korunmadı")
	buyer.request(Op.OPEN, -1, 0, 4)
	run(10)
	buyer.request(Op.COLLECT, -1, 0, 0)
	run(10)
	check(_find(buyer, "steel_sword") >= 0, "satın alınan kılıç yeniden başlatmada kayboldu")


func test_trade_screens_agree() -> void:
	var one := add_client(80.0)
	var two := add_client(80.0)
	run(60)
	_give(one, "steel_sword")
	server.game.players[two.id].money = 70
	server.game.players[two.id].is_changed = true
	real(two).position = real(one).position + Vector3(0.9, 0, 0)
	run(30)
	one.request(Op.TRADE_ASK, -1, 0, two.id)
	two.request(Op.TRADE_ASK, -1, 0, one.id)
	run(20)
	check_eq([one.trade.partner, two.trade.partner], [two.id, one.id], "takas açılmadı")
	one.request(Op.TRADE_OFFER, _find(one, "steel_sword"))
	two.request(Op.TRADE_MONEY, -1, 70)
	run(20)
	check_eq([two.trade.their_items[0].def.key, one.trade.their_money, one.trade.my_items.size()], ["steel_sword", 70, 1], "ekranlar")
	for op: int in [Op.TRADE_LOCK, Op.TRADE_CONFIRM]:
		one.request(op, -1, 0, one.trade.revision)
		two.request(op, -1, 0, two.trade.revision)
		run(20)
	check_eq([one.trade.partner, one.belongings.money, _find(two, "steel_sword") >= 0], [0, 70, true], "sonuç")


func test_stale_request_does_not_touch_another_item() -> void:
	var me := add_client(200.0)
	run(60)
	_give(me, "steel_sword")
	_give(me, "steel_sword")
	server.game.players[me.id].inventory.bag[1].quality = 2
	run(40)
	# İki istek de ilk sıraya: birincisi listeyi kaydırınca ikincisi iyi kılıcı bırakmamalı.
	me.request(Op.DROP, 0)
	me.request(Op.DROP, 0)
	run(40)
	check_eq(me.belongings.bag.map(func(item: Item) -> int: return item.quality), [2], "yanlış eşya bırakıldı")


func test_second_window_with_same_identity_waits() -> void:
	var first := add_client()
	run(30)
	var reasons: Array[int] = []
	var second := add_client(0.0, 0.0, 0.0, first.token)
	second.rejected.connect(func(reason: int) -> void: reasons.append(reason))
	run(30)
	check_eq([reasons, server.player_count(), first.phase], [[int(NetMessages.Reject.IN_USE)], 1, MatchClient.Phase.PLAYING], "bağlı oyuncu atıldı")


## Inner Domain'e giriş ve çıkış kötü hatta da iki tarafta aynı yeri gösterir (B7, 10.36).
func test_inner_domain_round_trip_over_a_bad_link() -> void:
	var owner := add_client(120.0, 20.0, 3.0)
	var guest := add_client(120.0, 20.0, 3.0)
	run(90)
	_put_at(owner, "gate", -0.5)
	_put_at(guest, "gate", 0.5)
	run(40)
	var door := real(owner).position
	owner.request(Op.INVITE, -1, 0, guest.id)
	owner.request(Op.ENTER)
	run(60)
	check(owner.layout.arena.is_in_room(owner.shown[owner.id].position), "sahibi kendini içeride görmüyor")
	check(guest.shown.has(owner.id) and guest.layout.arena.is_in_room(guest.shown[owner.id].position), "konuk sahibini yanında görmüyor")
	check(owner.shown[owner.id].position.distance_to(real(owner).position) < 0.3, "yer uyuşmuyor")
	for station in server.game.layout.stations:
		if station.kind == "door" and station.room == server.game.players[owner.id].room:
			real(owner).position = station.position + Vector3(0, 0, -1.4)
	run(40)
	owner.request(Op.LEAVE)
	run(60)
	check(owner.shown[owner.id].position.distance_to(door) < 0.3, "sahibi kapıya dönmedi")
	check(not guest.layout.arena.is_in_room(guest.shown[guest.id].position), "konuk içeride kaldı")
