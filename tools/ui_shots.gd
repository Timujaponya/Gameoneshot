extends Node
## Oyunun bütün ekranlarını sırayla açıp out/ui/ altına kaydeder: giriş, yaratım, oyun ekranı, paneller, her iş yeri türü.
## Arayüze dokunan iş bunlara bakarak denetlenir: tools/ui_shots.sh [çıktı klasörü] [genişlikxyükseklik] [arayüz boyu]

const OUT := "UI_SHOTS"
## Bir arada görülmesi gereken eşyalar.
const KITS: Array[String] = ["siege"]

var _folder := OS.get_environment(OUT)
var _game: OnlineGame
var _count := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var fast := Settings.new()
	fast.shadows = 0
	fast.smoothing = 0
	fast.sharpness = 0.5
	fast.ui_scale = maxf(0.8, OS.get_environment("UI_SCALE").to_float()) if OS.get_environment("UI_SCALE") else 1.0
	Settings.current = fast
	fast.apply(get_window())
	Menu._started = true
	if OS.get_environment("UI_PART") == "crafts":
		await _open_world()
		await _shoot_crafts()
		get_tree().quit()
		return
	var menu: Menu = (load(LaunchOptions.MENU_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	await _wait(0.5)
	await _shoot("giris")
	for card: GameWindow in menu._cards:
		menu._show_card(card)
		await _shoot("giris-%d" % (menu._cards.keys().find(card) + 1))
	menu.queue_free()
	var creator := CharacterPanel.new()
	add_child(creator)
	await _wait(0.5)
	await _shoot("yaratim")
	creator.queue_free()
	await _open_world()
	await _shoot_hud()
	await _shoot_panels()
	await _shoot_stations()
	await _shoot_custody()
	await _shoot_crafts()
	get_tree().quit()


func _open_world() -> void:
	var options := LaunchOptions.new()
	options.port = 24990
	options.be_test(true)
	LaunchOptions.current = options
	_game = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_game)
	while not _game._views.has(_game.player_id) or not _game._hud.admin.visible:
		await get_tree().physics_frame
	# Yavaş makinede ilk yüklemede bağlantı bir kez kopup dönebilir.
	await _wait(1.0)
	await _order(Admin.Order.GOD)
	await _order(Admin.Order.MONEY, 5000)
	await _order(Admin.Order.CHART)
	await _order(Admin.Order.GUILD)
	await _order(Admin.Order.SOLDIER)
	await _wait(0.5)


func _order(order: Admin.Order, amount: int = 0, target: int = 0, text: String = "") -> void:
	while _game.client == null or _game.client.phase != MatchClient.Phase.PLAYING:
		await get_tree().physics_frame
	_game.client.command(order, amount, target, text)


func _shoot_hud() -> void:
	_game._toggle_panels(false)
	await _order(Admin.Order.PATH, 0, 3)
	await _wait(0.6)
	var hud := _game._hud
	hud.add_news("Topladın: Şifalı ot")
	hud.add_news("Satın aldın: Demir külçe, 24 para. Terminale teslim edilecek")
	await _shoot("oyun")
	await _order(Admin.Order.FIRST_STEPS)
	await _wait(0.4)
	await _shoot("ilk-adimlar")
	hud.show_help(true)
	await _shoot("tuslar")
	hud.show_help(false)
	hud.menu.open("Dövüştesin. Çıksan da karakterin bir süre dünyada kalır ve vurulabilir.")
	await _shoot("menu")
	for tab in 4:
		hud.menu._show_settings(true)
		hud.menu.settings._tabs.current_tab = tab
		await _shoot("ayarlar-%d" % (tab + 1))
	hud.menu.close()
	hud.fall.open(["Demir kılıç", "Şifalı ot x4", "Deri yelek"], 1, "kuzeydoğu yönünde, aşağı yukarı 85 m")
	hud.refresh_help()
	await _shoot("ilk-olum")
	hud.fall.visible = false


func _shoot_panels() -> void:
	for kit in KITS:
		await _order(Admin.Order.KIT, 0, 0, kit)
	for key: String in ["warden_blade", "steel_sword", "parchment", "compass", "herb"]:
		await _order(Admin.Order.GIVE, 1 | 2 << 16, ItemCatalog.shared(Balance).by_key(key).id)
	await _wait(0.4)
	_game._toggle_panels(true)
	await _shoot("canta")
	_game._hud.bag._select(0)
	await _shoot("canta-secili")
	_game._hud.stall.is_portable = true
	_game._show_panels()
	await _shoot("elde-uretim")
	_game._toggle_path(true)
	for tab: int in PathPanel.Tab.size():
		_game._hud.path.open_tab(tab)
		# Profil sunucudan sonra gelir.
		await _wait(0.4)
		await _shoot("yolun-%d" % (tab + 1))
		await _shoot_rest(_game._hud.path, "yolun-%d" % (tab + 1))
	_game._toggle_path(false)
	_game._toggle_map(true)
	await _wait(0.3)
	await _shoot("harita")
	_game._hud.map._pick(MapPanel.Tool.MARK)
	await _shoot("harita-isaret")
	_game._toggle_map(false)
	for tab in _game._hud.admin._tabs.get_tab_count():
		_game._hud.admin._tabs.current_tab = tab
		_game._toggle_admin(true)
		await _shoot("test-paneli-%d" % (tab + 1))
		await _shoot_rest(_game._hud.admin, "test-paneli-%d" % (tab + 1))
	_game._toggle_admin(false)
	var trade := NetMessages.TradeView.new()
	trade.partner = _game.player_id
	trade.my_items = [0, 1]
	trade.my_money = 40
	trade.their_money = 120
	trade.their_items = [_game.client.belongings.bag[2]]
	trade.is_their_locked = true
	_game.client.trade = trade
	_game._show_panels()
	await _shoot("takas")
	_game.client.trade = NetMessages.TradeView.new()
	_game._toggle_panels(false)


## Her iş yeri türünden birine gider ve açar.
func _shoot_stations() -> void:
	var layout := _game.client.layout
	var seen: Dictionary[String, bool] = {}
	for i in layout.stations.size():
		var station := layout.stations[i]
		if seen.has(station.kind) or station.room >= 0:
			continue
		seen[station.kind] = true
		await _order(Admin.Order.GO, i, Admin.Spot.STATION)
		await _wait(0.5)
		_game.client.request(GameWorld.Op.OPEN, -1, 0, i)
		for tries in 60:
			if _game.client.stall.kind:
				break
			await get_tree().physics_frame
		if _game.client.stall.kind.is_empty():
			print("AÇILMADI ", station.kind)
			continue
		await _shoot("yer-" + station.kind)
		await _shoot_rest(_game._hud.stall, "yer-" + station.kind)
		var tabs := _tab_buttons(_game._hud.stall).size()
		for tab in range(1, tabs):
			_tab_buttons(_game._hud.stall)[tab].pressed.emit()
			await _wait(0.2)
			await _shoot("yer-%s-%d" % [station.kind, tab + 1])
			await _shoot_rest(_game._hud.stall, "yer-%s-%d" % [station.kind, tab + 1])
		_game._toggle_panels(false)
		await _wait(0.2)


## Yerdeki biri, bağlı esir, teslim masası, sürüklenen ve incelenen ceset (B9).
func _shoot_custody() -> void:
	var guard := _game.client.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "guard")
	await _order(Admin.Order.CLEAR_FOES)
	await _order(Admin.Order.GO, guard, Admin.Spot.STATION)
	await _wait(0.8)
	await _order(Admin.Order.SPAWN, 1, 0, Admin.RIVAL)
	await _wait(0.3)
	var world := _server()
	var me := world.combat.fighters[_game.player_id]
	var foe := world.combat.fighters[Admin.FIRST_ID]
	foe.position = me.position + me.forward() * 1.3
	foe.health = 0.0
	foe.blood_ticks = 100000
	foe.start(FighterState.Action.DOWN, 0)
	await _wait(0.6)
	await _shoot("yerde-yarali")
	world.custody.tie(world, _game.player_id, Admin.FIRST_ID)
	await _wait(0.6)
	await _shoot("esir")
	world.custody.release(world, Admin.FIRST_ID)
	await _order(Admin.Order.CLEAR_FOES)
	# Haberler sönsün.
	await _wait(5.5)
	var items: Array[Item] = [Item.create(ItemCatalog.shared(Balance).by_key("herb"))]
	var body := world.objects.leave_corpse(items, me.position + me.forward() * 1.2, 0.0, 0, world.combat.tick)
	body.number = world.players[_game.player_id].number
	body.wound_zone = BodyZones.Zone.HEAD
	await _wait(0.6)
	await _shoot("ceset")
	world.custody.inspect(world, _game.player_id, body)
	await _wait(0.6)
	await _shoot("ceset-inceleme")
	world.objects.all.erase(body.id)


func _server() -> GameWorld:
	var host: ServerHost = _game.get_children().filter(func(one: Node) -> bool: return one is ServerHost)[0]
	return host.server.game


## Kayan içeriğin altta kalanı: sonuna kadar kaydırılıp bir kez daha çekilir.
func _shoot_rest(under: Node, title: String) -> void:
	var hidden: Array[ScrollContainer] = []
	for one: ScrollContainer in under.find_children("*", "ScrollContainer", true, false):
		var bar := one.get_v_scroll_bar()
		if one.is_visible_in_tree() and bar.max_value - bar.page > 8.0:
			hidden.append(one)
	if hidden.is_empty():
		return
	for one in hidden:
		one.scroll_vertical = 100000
	await _shoot(title + "-alt")
	for one in hidden:
		one.scroll_vertical = 0


## Tarifleri bilen ustanın ocağı, büyü işleme ve göl kıyısı.
func _shoot_crafts() -> void:
	var forge := _game.client.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "forge")
	await _order(Admin.Order.CLEAR_BAG)
	await _order(Admin.Order.LEVEL, 5)
	await _open_station(forge)
	await _scroll(_game._hud.stall, 100000)
	await _shoot("kilitli-tarifler")
	_game._toggle_panels(false)
	await _order(Admin.Order.LEVEL, 30)
	await _order(Admin.Order.KIT, 0, 0, "enchanting")
	await _order(Admin.Order.RECIPES, 1)
	await _order(Admin.Order.RENOWN, 100)
	await _open_station(forge)
	_game._toggle_panels(true)
	_game._hud.bag._select(_game.client.belongings.bag.find_custom(func(one: Item) -> bool: return one.def.key == "steel_sword"))
	await _scroll(_game._hud.bag, 110)
	await _shoot("buyu-isleme")
	_game._toggle_panels(false)
	await _order(Admin.Order.KIT, 0, 0, "hunting")
	await _order(Admin.Order.TIME, 12 * 60)
	await _order(Admin.Order.GO, 0, Admin.Spot.POND)
	for animal in Wildlife.kinds(Balance):
		await _order(Admin.Order.ANIMAL, 1, 0, animal)
	await _wait(0.4)
	await _shoot("golet")
	Input.action_press("interact")
	await _wait(0.2)
	Input.action_release("interact")
	await _wait(1.0)
	await _shoot("olta")
	for i in 700:
		if _game.client.world.fighters[_game.player_id].line == Fishing.Line.BITING:
			break
		await get_tree().physics_frame
	await _shoot("balik-vurdu")
	Input.action_press("interact")
	await _wait(0.2)
	Input.action_release("interact")
	await _wait(0.6)
	await _shoot("balik-tutuldu")
	# Panel hayvanı kadrajın dışına koyar; burada yan yana görülsünler.
	var world := _server()
	var kinds := Wildlife.kinds(Balance)
	for i in kinds.size():
		world.wildlife.place(world, kinds[i], world.combat.fighters[_game.player_id].position + Vector3(2.5 * i - 4.0, 0, -3.5))
	await _wait(0.35)
	await _shoot("av-hayvanlari")
	_game._toggle_admin(true)
	_game._hud.admin._tabs.current_tab = 4
	await _shoot("test-paneli-av")
	_game._toggle_admin(false)


func _scroll(under: Node, down: int) -> void:
	await _wait(0.2)
	for one: ScrollContainer in under.find_children("*", "ScrollContainer", true, false):
		one.scroll_vertical = down


func _open_station(index: int) -> void:
	await _order(Admin.Order.GO, index, Admin.Spot.STATION)
	await _wait(0.6)
	_game.client.request(GameWorld.Op.OPEN, -1, 0, index)
	await _wait(0.6)


func _tab_buttons(under: Node) -> Array[Node]:
	return under.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.theme_type_variation == &"Tab")


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _shoot(title: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_count += 1
	get_viewport().get_texture().get_image().save_jpg("%s/%02d-%s.jpg" % [_folder, _count, title], 0.92)
	print("EKRAN ", title)
