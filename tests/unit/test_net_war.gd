extends NetCase
## Savaş tanıma ve sözleşme iki istemciyle, kötü hatta, kâtipteki ekranın kendi düğmeleriyle (12.1–12.5).

const Op := GameWorld.Op
const Note := WorldPlayer.Note

var ada: MatchClient
var bora: MatchClient
var told: Dictionary[int, Array] = {}
var drafts: Dictionary[int, Dictionary] = {}


func before_each() -> void:
	super()
	start_server("yellow", false, RegionLayouts.Map.VALE)
	ada = add_client(100.0, 20.0, 2.0)
	bora = add_client(100.0, 20.0, 2.0)
	run(90)
	for client: MatchClient in [ada, bora]:
		told[client.id] = []
		drafts[client.id] = {}
		client.told.connect(func(m: WorldPlayer.Message) -> void: told[client.id].append(m.note))
		server.game.players[client.id].money = 1000


func _put(client: MatchClient, at: Vector3) -> void:
	at.y = server.world.arena.ground_height(at + Vector3.UP * 2.0)
	real(client).position = at


func _open(client: MatchClient, kind: String, side: float) -> void:
	for i in server.game.layout.stations.size():
		var station := server.game.layout.stations[i]
		if station.kind == kind and station.room < 0:
			var to_center := (server.game.layout.bind_points[0].position - station.position).normalized()
			_put(client, station.position + to_center * 1.6 + to_center.cross(Vector3.UP) * side)
			run(20)
			client.request(Op.OPEN, -1, 0, i)
			run(30)
			return


## İstemcinin gördüğü sayfayı kurar; page: GuildRows.TABS sırası.
func _page(client: MatchClient, page: int) -> Control:
	drafts[client.id]["page"] = page
	var send := func(op: GameWorld.Op, amount: int, target: int, text: String) -> void: client.request(op, -1, amount, target, text)
	var rows := GuildRows.new(client.stall.view, drafts[client.id], send)
	tree.root.add_child(rows)
	return rows


## Sayfadaki adı bu olan düğmeye basar ve yanıtı bekler.
func _press(client: MatchClient, page: int, text: String) -> void:
	var rows := _page(client, page)
	var found := rows.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == text)
	check(not found.is_empty(), "düğme yok: " + text)
	if not found.is_empty():
		found[0].pressed.emit()
	rows.free()
	run(40)


func _says(client: MatchClient, page: int, text: String) -> bool:
	var rows := _page(client, page)
	var found := rows.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return one.text.contains(text))
	rows.free()
	return found


func test_war_recognised_by_both_sides_on_screen() -> void:
	_open(ada, "registry", -0.6)
	_open(bora, "registry", 0.6)
	ada.request(Op.FOUND_GUILD, -1, 0, 0, "Kül Bekçileri")
	bora.request(Op.FOUND_GUILD, -1, 0, 0, "Taş Kırıcılar")
	run(40)
	ada.request(Op.GIVE_TO_GUILD, -1, 200)
	run(30)
	check(_says(ada, 1, "Vadi Meclisi"), "otorite ekranda yok")
	check(not str(bora.stall.view).contains("Kül Bekçileri"), "düşman adı baştan sızdı (12.6)")
	drafts[ada.id]["foe"] = "Taş Kırıcılar"
	_press(ada, 1, "Savaş iste")
	check(told[bora.id].has(Note.WAR_ASKED), "istek karşı tarafa ulaşmadı")
	_press(bora, 1, "Kabul et")
	check(told[ada.id].has(Note.WAR_RECOGNISED) and _says(ada, 1, "sonra başlıyor"), "tanınma iki tarafa ulaşmadı")
	var war := server.game.society.diplomacy.live()[0]
	war.starts_tick = server.world.tick
	run(60)
	check(told[ada.id].has(Note.WAR_BEGUN) and told[bora.id].has(Note.WAR_BEGUN), "başlama haberi")

	# Yerleşimin hemen dışında, muhafızın gözü önünde gerçek kılıçla.
	var town := server.game.layout.bind_points[0].position
	var post := server.game.layout.posts[0].position
	var out := (post - town).normalized()
	_put(ada, town + out * 18.0)
	_put(bora, town + out * 18.0 + Vector3(0, 0, -1.4))
	server.world.fighters[Guards.FIRST_ID].yaw = atan2(-out.x, -out.z)
	run(20)
	real(ada).yaw = 0.0
	var health := real(bora).health
	run(120, func(k: int) -> CombatInput:
		return command(Press.LIGHT if clients[k] == ada and server.world.tick % 40 < 5 else 0, Vector2.ZERO, 0.0))
	check(real(bora).health < health, "vuruş olmadı")
	check(not server.game.society.justice.guards.towns_seeing(server.game, real(ada)).is_empty(), "muhafız görmüyordu, deneme boş")
	check(not told[ada.id].has(Note.WANTED), "tanınan savaşta vuran işaretlendi")


func test_contract_from_offer_to_verdict_on_screen() -> void:
	_open(ada, "registry", -0.6)
	_open(bora, "registry", 0.6)
	drafts[ada.id].merge({"hired": "Oyuncu %d" % bora.id, "work": "Suru onar", "pay": 80, "contract": 0})
	People.sheets.clear()
	_press(ada, 2, "Öner")
	check(told[bora.id].has(Note.CONTRACT_OFFERED), "teklif ulaşmadı")
	_press(bora, 2, "İmzala (teminat 20)")
	check_eq([ada.belongings.money, bora.belongings.money], [920, 980], "emanet")
	_press(bora, 2, "Bitti")
	_press(ada, 2, "Geri çevir")
	check(told[bora.id].has(Note.CONTRACT_REFUSED), "ret ulaşmadı")
	_press(bora, 2, "Yargıca git")
	_press(ada, 2, "Savunmanı ver")
	check(told[ada.id].has(Note.CONTRACT_JUDGED) and _says(bora, 2, "yapanın payı %50"), "karar ekranda yok")
	check_eq([ada.belongings.money, bora.belongings.money], [960, 1040], "bölünen emanet")


func test_debt_is_paid_at_the_guard_desk() -> void:
	server.game.society.notary.contracts.owe("valley", server.game.account_of(ada.id), server.game.account_of(bora.id), 60, server.world.tick)
	_open(ada, "registry", -0.6)
	check_eq(ada.stall.kind, "", "borçluya kâtip açıldı")
	_open(ada, "guard", -0.6)
	check_eq([ada.stall.kind, int(ada.stall.view.debt)], ["guard", 60], "borç masada yazmıyor")
	var rows := GuardRows.new(ada.stall.view, {}, func(op: GameWorld.Op, amount: int, target: int, text: String) -> void:
		ada.request(op, -1, amount, target, text))
	tree.root.add_child(rows)
	for one: Button in rows.find_children("*", "Button", true, false):
		if one.text == "60 para öde":
			one.pressed.emit()
	rows.free()
	run(40)
	check(told[bora.id].has(Note.DEBT_PAID), "alacaklı haber almadı")
	check_eq(bora.belongings.money, 1060, "alacak")


func test_order_is_written_filled_and_signed_on_screen() -> void:
	_open(ada, "registry", -0.6)
	_open(bora, "registry", 0.6)
	People.sheets.clear()
	var goods := RecipeBook.shared(balance).all.map(func(one: RecipeBook.Recipe) -> String: return one.output.key)
	# Form sırası: Serbest iş, Koruma, Zanaat siparişi.
	drafts[ada.id].merge({"hired": "Oyuncu %d" % bora.id, "pay": 80, "contract": 2, "ordered": goods.find("leather_hood"), "quality": 1, "count": 1})
	_press(ada, 2, "Öner")
	_press(bora, 2, "İmzala (teminat 20)")
	check(_says(bora, 2, "0 / 1"), "sipariş yapanın ekranında yok")
	var bag := server.game.players[bora.id].inventory
	bag.bag.clear()
	var hood := Item.create(ItemCatalog.shared(balance).by_key("leather_hood"), 1.0, 1)
	hood.quality = 2
	hood.mark = MakerMark.of(server.game.players[bora.id])
	hood.mark.words = "Şafağa dek"
	bag.take(hood, false)
	server.game.players[bora.id].is_changed = true
	run(60)
	check(bora.belongings.bag[0].mark.words == "Şafağa dek", "imza istemciye geçmedi")
	check(UiKit.mark_text(bora.belongings.bag[0]).contains("Şafağa dek"), "imza yazılmıyor")
	bora.request(Op.DELIVER_ORDER, 0, 0, server.game.society.notary.contracts.all[0].id)
	run(60)
	check(told[ada.id].has(Note.ORDER_ARRIVED) and told[bora.id].has(Note.CONTRACT_PAID), "teslim haberi")
	check_eq([ada.belongings.money, bora.belongings.money], [920, 1080], "ödeme")
	check_eq(server.game.players[ada.id].parcels.size(), 1, "eşya terminalde")
