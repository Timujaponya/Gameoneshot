class_name OnlineGame
extends CombatStage
## Çevrimiçi savaş: girdiyi MatchClient'a verir, onun gösterdiği durumu çizer. Kural uygulamaz.
## Bağlantı koparsa aynı karaktere dönmeyi dener.

const RETRY_S := 2.0
const MAX_RETRIES := 8
## Rota noktasına bu kadar yaklaşan sıradakine geçer.
const ROUTE_REACH := 12.0
const MAX_FIRST_TRIES := 2
## Hesap başka yerde oyundaysa kaç kez beklenir: az önce kapanan pencere olabilir.
const MAX_WAITS := 2
## Biçimi HelpCard'dadır.
const HELP := """
# Hareket
[walk] | yürü, fareyle bakış yönü
[sprint] | koş
[jump] | zıpla; basılı: tırman
[focus] | basılı: odaklan
[ride] | bineğe bin, in, çağır
[gait] | izini gizle (iz takımıyla)
[toggle_camera] | kamera değiştir
[zoom_in] | yakınlaştır, uzaklaştır
# Dövüş
[attack_light] | hafif saldırı; arbaleti kur
[attack_heavy] | ağır saldırı
[block] | basılı: block
[parry] | parry
[dodge] | kaçış; tutulunca çırpın
[kick] | tekme, block'tayken itme
[grapple] | kap; tutarken hafif vur, ağır fırlat, parry silah düşür
[throw_weapon] | elindeki silahı fırlat
[swap_weapon] | silah değiştir
[skill_1] [skill_2] [skill_3] [skill_4] | yetenek
[skill_5] | silkin
[quick_heal] [quick_stamina] | can ve soluk iksiri
# Dünya
[interact] | al, aç, konuş; basılı: topla, yardım et
[finish] | basılı: bitir, onar, söndür, cesedi incele
[seize] | basılı: yerdekini bağla, cesedi sürükle
[ritual] | basılı: Inner Domain ritüeli
[sign] | işaret taşı koy
[toggle_build] | inşa kipi (loncan varsa)
[dismantle] | önündekini sök
# Oyuncular
[trade] | takas iste
[party] | gruba çağır, kabul et
[invite] | alanına davet et
[evidence] | kanıt görüntüsü al
[surrender] | aranıyorsan teslim ol
# Ekranlar
[toggle_bag] | çanta
[craft] | elde üretim
[toggle_map] | harita, defter, rota
[toggle_path] | sınıfın ve becerilerin
[toggle_help] | bu liste
[release_mouse] | menü"""
const CLOAK := Color(0.42, 0.2, 0.13)

var client: MatchClient

var _options := LaunchOptions.current
var _token: PackedByteArray
var _pin: ServerPin
## Test dünyasını bu pencere kurduysa panelin anahtarı.
var _admin_key := ""
var _waits := 0
var _creator: CharacterPanel
## Yaratım ekranında yazılan hesap kodu deneniyor.
var _is_code_tried := false
var _retries := 0
var _next_try_s := 0.0
var _was_down := false
var _first_steps: FirstSteps
var _seen_steps := -1
## Bu ölümde cesette kalanlar ve nerede kaldığı; ilk ölümün kartı daha açılmadıysa _is_first_fall.
var _lost: PackedStringArray = []
var _fell_at := Vector3.ZERO
var _is_first_fall := false
## Sınıfı olmayan oyuncuya panel bir kez kendiliğinden açılır.
var _is_path_offered := false
var _last_at := Vector3.ZERO
var _had_panel := false
## Rotada sıradaki nokta.
var _next_point := 0
var _bot: DummyBrain
var _explorer: ExplorerBot
var _skills: SkillBrain
var _trader: TraderBot
var _told: Dictionary[String, int] = {}
var _objects := ObjectViews.new()
var _telegraphs := Telegraphs.new()
var _veins := VeinViews.new()
var _prints := TrackViews.new()
var _rigs := RigViews.new()
var _tents := TentViews.new()
var _buildings := BuildingViews.new()
var _build := BuildMode.new()
var _engines := EngineViews.new()
var _weather := WeatherView.new()
## Hikâyenin yalnızca bu oyuncuya görünen izi (B18); yoksa null.
var _trace: EssenceSpark
var _traced_at := Vector3.INF
var _map_name := ""
## Katıldı ama dünyanın görünümü daha kurulmadı.
var _is_entering := false
## Işınlandığı yerin çevresi kuruluyor: sahne perdeli, oyuncu bekliyor.
var _is_arriving := false
var _senses: Senses
var _zone := -1
var _reach := 0.0
var _name_range := 0.0
## Fizik adımlarıyla sayılan süre. Açılışta takılan bir kare, kurulmakta olan bağlantıyı düşürmesin
## diye bekleme süreleri duvar saatiyle ölçülmez.
var _elapsed := 0.0
var _counts: Dictionary[int, int] = {}


func _ready() -> void:
	super()
	add_child(_objects)
	_objects.figure_of = _figure_of
	add_child(_telegraphs)
	add_child(_veins)
	add_child(_prints)
	add_child(_rigs)
	add_child(_tents)
	add_child(_buildings)
	add_child(_build)
	add_child(_engines)
	add_child(_weather)
	_reach = Balance.num("world_objects.reach")
	_name_range = Balance.num("character.name_range")
	for asked: Signal in [_hud.bag.asked, _hud.stall.asked, _hud.trade.asked, _hud.path.asked]:
		asked.connect(func(op: GameWorld.Op, index: int, amount: int, target: int) -> void:
			if client:
				client.request(op, index, amount, target)
			if op == GameWorld.Op.SEND_WAGON:
				# Araba yola çıktı: eller dizgine.
				_toggle_panels(false))
	_hud.stall.asked_in_writing.connect(func(op: GameWorld.Op, amount: int, target: int, text: String) -> void:
		if client:
			client.request(op, -1, amount, target, text))
	_hud.map.asked.connect(func(op: GameWorld.Op, index: int, amount: int, target: int, text: String) -> void:
		if client:
			client.request(op, index, amount, target, text))
	_hud.path.account.password_chosen.connect(func(password: String) -> void:
		if client:
			client.set_password(password))
	_hud.path.account.renewal_asked.connect(func() -> void:
		if client:
			client.renew_code())
	_hud.admin.asked.connect(func(order: Admin.Order, amount: int, target: int, text: String) -> void:
		if client:
			client.command(order, amount, target, text))
	_hud.bag.map_opened.connect(func(index: int) -> void:
		_toggle_map(true)
		_hud.map.open_sheet(index))
	for window in _hud._windows():
		window.closed.connect(_toggle_panels.bind(false))
	_hud.set_texts(HELP, "Rakip", "Rakibin")
	if _options.is_host:
		var host := ServerHost.new()
		add_child(host)
		if not host.open(_options):
			_leave(host.problem)
			return
		_options.address = "127.0.0.1"
		_pin = ServerPin.new(host.certificate_text)
		_admin_key = host.admin_key
		_hud.path.account.server_code = host.code
	else:
		_pin = ServerPin.new(Identity.known_server(_options), _options.server_code)
	if _options.is_bot:
		_skills = SkillBrain.new(Balance)
		_bot = DummyBrain.new(Balance, Vector3.ZERO)
		_bot.set_mode(DummyBrain.Mode.SWING if _options.is_host else DummyBrain.Mode.FIGHT)
	_camera.snap_to(Vector3.ZERO, 0.0)
	_token = Identity.recall(Identity.key_for(_options))
	_connect()


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	_elapsed += delta
	if _options.quit_after_s > 0.0 and _elapsed >= _options.quit_after_s:
		print("ÖZET istemci %d " % player_id, ServerHost.summary(_counts),
				" tepki=%dms düzeltme=%.2fm" % [roundi(client.response_time * 1000.0) if client else -1,
				client.correction.length() if client else 0.0], "" if _trader == null else " para=%d %s" % [client.belongings.money, _told])
		get_tree().quit()
		return
	if client == null:
		if _elapsed >= _next_try_s:
			_connect()
		return
	if not client.receive(now):
		# Alınan paketler bağlantıyı kapatmış olabilir.
		if client and client.phase == MatchClient.Phase.CONNECTING and _elapsed >= _next_try_s:
			_retry()
		return
	if _is_entering and not _enter():
		return
	_remember(client.shown)
	var events := client.advance(_read_input(), now)
	_match_views()
	for event in events:
		_counts[event.type] = _counts.get(event.type, 0) + 1
	_play_events(events, client.shown, client.world.defs)
	var me := client.shown[player_id]
	_play_footsteps(me)
	_play_music(me, client.climate)
	_feedback.show_work(client.shown, _veins, _reach)
	if (_was_down and not me.is_down()) or me.position.distance_to(_last_at) > RegionView.LEAP:
		_camera.snap_to(me.position, me.yaw)
	if _was_down and not me.is_down():
		_explain_fall(me)
	elif me.is_down():
		_fell_at = me.position
	_last_at = me.position
	_was_down = me.is_down()
	_offer_path(me)
	_show_status()


func _process(delta: float) -> void:
	if client and client.shown.has(player_id) and _views.has(player_id):
		_draw_fighters(client.shown, client.world.defs, client.world.rules, delta)
		_show_arrival(delta)
		WorldSigns.tidy(get_viewport().get_camera_3d(), _hud.covered())
		_objects.show_objects(client.objects, client.shown, client.world.rules, delta)
		_telegraphs.show_attacks(client.shown, client.world.defs, client.world.rules, _is_friend)
		_telegraphs.show_eruptions(client.fields, _is_friend)
		_magic.show_magic(client.shown, _views, client.world.rules, client.shots, client.fields, _is_friend, delta)
		_veins.show_veins(client.veins, client.layout.sites)
		_prints.show_prints(client.prints, client.layout.arena)
		_rigs.show_rigs(client.rigs.all)
		_tents.show_tents(client.tents, delta)
		_engines.show_engines(client.engines.all, delta)
		if _build.is_on:
			_build.show_ghost(client.shown[player_id], client.buildings)
		if client.layout.arena.is_in_room(client.shown[player_id].position):
			_weather.hush()
			_light_room(client.shown[player_id].position, delta)
		elif client.layout.arena.terrain:
			var at := client.shown[player_id].position
			var is_snow := client.climate.is_snow(client.layout, at)
			_weather.show_sky(client.climate.sky_over(client.layout, at), is_snow, at, delta, client.layout.arena.enclosure_at(at) != null)
			_light_world(client.climate, _weather.sky, at, is_snow, delta)


func _unhandled_input(event: InputEvent) -> void:
	if _creator:
		if event.is_action_pressed(&"release_mouse"):
			get_tree().change_scene_to_file(LaunchOptions.MENU_SCENE)
		return
	if _hud.menu.visible or _is_entering or _is_arriving:
		super(event)
		return
	if client and client.phase == MatchClient.Phase.PLAYING and _build_by_key(event):
		return
	if client and client.phase == MatchClient.Phase.PLAYING and event.is_action_pressed(&"toggle_map"):
		_toggle_map(not _hud.map.visible)
	elif event.is_action_pressed(&"toggle_admin") and _hud.admin.view.get("trusted", false):
		_toggle_admin(not _hud.admin.visible)
	elif event.is_action_pressed(&"toggle_path") and client and client.shown.has(player_id):
		_toggle_path(not _hud.path.visible)
	elif event.is_action_pressed(&"toggle_bag") or (_hud.has_open_panel() and event.is_action_pressed(&"release_mouse")):
		_toggle_panels(not _hud.has_open_panel())
	elif client and client.phase == MatchClient.Phase.PLAYING and client.shown.has(player_id) and _ask_by_key(event):
		pass
	elif not _hud.has_open_panel() or event is InputEventKey:
		super(event)
		if event.is_action_pressed(&"toggle_camera") and client and client.shown.has(player_id) \
				and client.steps & 1 << FirstSteps.Step.CAMERA == 0:
			client.request(GameWorld.Op.SAW_CAMERA)


## İnşa kipinin tuşları (B15); kip kapalıyken yalnızca açanı dinler.
func _build_by_key(event: InputEvent) -> bool:
	if event.is_action_pressed(&"toggle_build") and not _hud.has_open_panel():
		_set_building(not _build.is_on)
	elif not _build.is_on or _hud.has_open_panel():
		return false
	elif event.is_action_pressed(&"release_mouse"):
		_set_building(false)
	elif event.is_action_pressed(&"zoom_in"):
		_build.next_kind(-1)
	elif event.is_action_pressed(&"zoom_out"):
		_build.next_kind(1)
	elif event.is_action_pressed(&"build_stuff"):
		_build.next_stuff()
	elif event.is_action_pressed(&"attack_light") and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		client.request(GameWorld.Op.BUILD, -1, 0, _build.code())
	elif event.is_action_pressed(&"dismantle"):
		client.request(GameWorld.Op.DISMANTLE)
	else:
		return false
	return true


func _set_building(is_on: bool) -> void:
	_build.is_on = is_on
	_camera.can_zoom = not is_on


## İletiyle yapılan işlerin tuşları. Tuş bunlardan biri değilse false.
func _ask_by_key(event: InputEvent) -> bool:
	var me := client.shown[player_id]
	if event.is_action_pressed(&"interact"):
		var job := _job_here(me)
		var is_tent := job.kind == Interaction.Kind.CAMP
		if job.kind == Interaction.Kind.STRUCTURE and not _hud.has_open_panel():
			if job.target == Piece.Kind.GATE:
				client.request(GameWorld.Op.SWING_GATE)
			else:
				client.request(GameWorld.Op.OPEN, -1, 0, GameWorld.STRUCTURE_PLACE)
			return true
		if job.kind == Interaction.Kind.CARGO and not _hud.has_open_panel():
			client.request(GameWorld.Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + Wagons.BED_PLACE + job.target)
			return true
		if job.kind == Interaction.Kind.SOLDIER and not _hud.has_open_panel():
			client.request(GameWorld.Op.ORDER_SOLDIER, -1, 0, job.target)
			return true
		var is_worker := job.kind == Interaction.Kind.WORKER
		if not (is_tent or is_worker or job.kind == Interaction.Kind.STATION) or _hud.has_open_panel():
			return false
		client.request(GameWorld.Op.OPEN, -1, 0, job.target + (GameWorld.TENT_PLACE if is_tent else GameWorld.WORKER_PLACE if is_worker else 0))
	elif event.is_action_pressed(&"craft"):
		if not _hud.has_open_panel():
			_hud.stall.is_portable = true
			_toggle_panels(true)
	elif event.is_action_pressed(&"trade"):
		var other := _player_near(me)
		if other != 0:
			client.request(GameWorld.Op.TRADE_ASK, -1, 0, other)
			_hud.add_news("Takas isteği gönderildi")
	elif event.is_action_pressed(&"invite"):
		var other := _player_near(me)
		if other != 0:
			client.request(GameWorld.Op.INVITE, -1, 0, other)
	elif event.is_action_pressed(&"evidence"):
		client.request(GameWorld.Op.EVIDENCE)
	elif event.is_action_pressed(&"gait"):
		client.request(GameWorld.Op.GAIT, -1, 0, (me.gait + 1) % Tracks.Gait.size())
	elif event.is_action_pressed(&"party"):
		var other := _player_near(me)
		if other != 0:
			client.request(GameWorld.Op.PARTY_ASK, -1, 0, other)
	elif event.is_action_pressed(&"ride"):
		client.request(GameWorld.Op.RIDE)
	elif event.is_action_pressed(&"sign"):
		client.request(GameWorld.Op.SIGN)
	elif event.is_action_pressed(&"surrender"):
		client.request(GameWorld.Op.SURRENDER)
	elif event.is_action_pressed(&"dismantle") and client.engines.near(me.position, 2.0, func(one: SiegeEngine) -> bool: return one.is_mine):
		client.request(GameWorld.Op.DISMANTLE)
	elif event.is_action_pressed(&"quick_heal") or event.is_action_pressed(&"quick_stamina"):
		var category := "heal" if event.is_action_pressed(&"quick_heal") else "stamina"
		client.request(GameWorld.Op.USE, client.belongings.bag.find_custom(func(item: Item) -> bool:
			return item.def.potion != "" and Balance.text("potions.kinds.%s.category" % item.def.potion) == category))
	else:
		return false
	return true


## Savaşta güvenli çıkış yoktur (B9 Bağlantı kopması).
func _leave_warning() -> String:
	if client == null or not client.shown.has(player_id):
		return ""
	var me := client.shown[player_id]
	if me.is_down():
		return "Yerdesin. Şimdi çıkarsan ölmüş sayılırsın."
	return "Dövüştesin. Çıksan da karakterin bir süre dünyada kalır ve vurulabilir." if me.in_combat() else ""


func _toggle_path(is_open: bool) -> void:
	_toggle_panels(false)
	_hud.path.visible = is_open
	_show_panels()


func _toggle_admin(is_open: bool) -> void:
	_toggle_panels(false)
	_hud.admin.visible = is_open
	_show_panels()


## Yetki sunucudan gelir; geri alınınca panel kapanır.
func _on_admin_changed(view: Dictionary) -> void:
	_hud.admin.show_view(view)
	if _hud.admin.visible and not view.trusted:
		_toggle_admin(false)


func _toggle_map(is_open: bool) -> void:
	_toggle_panels(false)
	_hud.map.visible = is_open and _hud.has_map()
	_show_panels()


func _is_friend(id: int) -> bool:
	return id == player_id or client.shown.has(id) and client.world.fighters.has(player_id) \
			and Relations.is_friend(client.shown[player_id], client.shown[id])


func _toggle_panels(is_open: bool) -> void:
	_hud.path.visible = false
	_hud.map.visible = false
	_hud.admin.visible = false
	_hud.fall.visible = false
	_hud.bag.visible = is_open
	if not is_open:
		_hud.stall.is_portable = false
		if client and client.stall.kind:
			client.request(GameWorld.Op.CLOSE)
			client.stall = NetMessages.Stall.new()
		if client and client.trade.partner != 0:
			client.request(GameWorld.Op.TRADE_CANCEL)
			client.trade = NetMessages.TradeView.new()
	_show_panels()


## İçerik değişince panelleri yeniler; fare açık panele geçer, son panel kapanınca kameraya döner.
func _show_panels() -> void:
	var station := client.stall.station if client else NetMessages.Stall.CLOSED
	if client:
		_hud.show_purse(client.belongings.money)
		_hud.bag.stall = client.stall
		_hud.bag.trade = client.trade
		_hud.bag.climate = client.climate
		_hud.stall.climate = client.climate
		_hud.bag.show_belongings(client.belongings)
		_hud.stall.layout = client.layout
		_hud.stall.lore = client.lore
		_hud.stall.growth = client.growth
		_hud.stall.story = client.story
		_hud.stall.tale = client.tale
		_hud.stall.show_stall(client.stall, _stall_name(station), client.belongings)
		if client.stall.kind == "garden":
			_region.show_garden(client.layout.stations[station].room, client.stall.view.plots)
		_hud.trade.show_trade(client.trade, client.belongings)
		if client.shown.has(player_id):
			_hud.path.story = client.story
			_hud.path.tale = client.tale
			_hud.path.way = _story_way(client.shown[player_id])
			_hud.path.show_growth(client.growth, client.chart.xp, client.shown[player_id])
			_hud.portrait.show_level(client.growth.general_level(SkillBook.shared(Balance), client.chart.xp))
		if _hud.has_map():
			_hud.map.refresh(client)
		if _hud.trade.visible:
			_hud.stall.visible = false
		if _hud.trade.visible or _hud.stall.visible:
			_hud.bag.visible = true
			_hud.map.visible = false
			_hud.admin.visible = false
	_hud.refresh_help()
	if _options.is_bot:
		return
	if _hud.has_open_panel():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _had_panel:
		_grab_mouse()
	_had_panel = _hud.has_open_panel()


func _stall_name(station: int) -> String:
	if client.stall.kind == "camp":
		return "Kampın" if client.stall.is_owner else "Kamp"
	if client.stall.kind == "worker":
		return "İşçin: " + WorkerRows.trade_name(int(client.stall.view.trade)).to_lower()
	if client.stall.kind == "person":
		return "%s, %s" % [client.stall.view.name, FolkRows.TRADES[client.stall.view.trade]]
	if client.stall.kind == "bags":
		return Mounts.NAMES[int(client.stall.view.kind)]
	if client.stall.kind == "wagon":
		return SiegeEngine.NAMES[SiegeEngine.Kind.WAGON]
	if station == NetMessages.Stall.STRUCTURE:
		return Piece.NAMES[Piece.KEYS.find(client.stall.kind)]
	return client.layout.stations[station].name if client.stall.kind else ""


## Takas edilebilecek en yakın ayaktaki oyuncu; yoksa 0.
func _player_near(me: FighterState) -> int:
	var best := 0
	var best_distance := Balance.num("trade.range") * 0.9
	for id in client.shown:
		var other := client.shown[id]
		if id != player_id and Census.is_player(id) and not other.is_down() and other.position.distance_to(me.position) < best_distance:
			best = id
			best_distance = other.position.distance_to(me.position)
	return best


func _job_here(me: FighterState) -> Interaction:
	return Interaction.for_interact(me, client.scene(_reach))


func _exit_tree() -> void:
	super()
	if client:
		client.close()


func _read_input() -> CombatInput:
	if _is_arriving and not _options.is_bot:
		# Görmediği yerde yürümez.
		var still := CombatInput.new()
		still.aim_yaw = client.shown[player_id].yaw if client.shown.has(player_id) else 0.0
		return still
	if not _options.is_bot:
		var input := _controls.read(_camera.screen_yaw(), _camera.aim_yaw)
		if _build.is_on:
			input.buttons &= CombatInput.Press.SPRINT | CombatInput.Press.JUMP | CombatInput.Press.DODGE
		var engine := _manned()
		if engine:
			# W ve S namluyu kaldırıp indirir ya da aracı iter; kameranın yönü karışmaz.
			var ahead := engine.forward()
			input.move = Vector2(ahead.x, ahead.z) * Input.get_axis(&"move_back", &"move_forward")
		if _hud.has_open_panel():
			# Çanta açıkken fare çantanındır; yürünebilir ama vurulmaz.
			input.buttons &= CombatInput.Press.SPRINT
			if get_viewport().gui_get_focus_owner() is LineEdit:
				# Yazarken harfler yürütmez.
				input.move = Vector2.ZERO
		return input
	var me := client.shown.get(player_id, client.world.fighters[player_id]) as FighterState
	if _trader:
		return _trader.think(client)
	var foe := _bot_foe(me)
	if foe or _explorer:
		var input := _explorer.think(me, client.shown, client.world.defs, client.objects, client.layout.arena) if _explorer \
				else _bot.think(me, foe)
		if foe:
			_skills.add_to(input, me, client.world.defs[player_id], foe, client.world.rules)
		return input
	var idle := CombatInput.new()
	idle.aim_yaw = me.yaw
	return idle


## Deneme oyuncusunun yeteneklerini kullanacağı en yakın düşman; haritada yalnızca yaratıklar.
func _bot_foe(me: FighterState) -> FighterState:
	var best: FighterState = null
	for s: FighterState in client.shown.values():
		if s.is_down() or _is_friend(s.id) or (_explorer and s.party >= 0):
			continue
		if best == null or s.position.distance_to(me.position) < best.position.distance_to(me.position):
			best = s
	return best


func _connect() -> void:
	_next_try_s = _elapsed + Balance.num("net.timeout_s")
	var pinned := PinnedTransport.join(_options.address, _options.port, Balance.num("net.timeout_s"), _pin)
	var transport: NetTransport = pinned
	if transport == null:
		_leave("Adres çözülemedi: %s" % _options.address)
		return
	pinned.learned.connect(func(text: String) -> void:
		Identity.remember_server(_options, text)
		client.profile_key = Identity.profile_key(_options, text))
	pinned.refused.connect(_on_stranger_server)
	if _options.has_bad_link():
		transport = BadLink.new(transport, _options.lag_ms / 1000.0, _options.jitter_ms / 1000.0,
				_options.loss_percent / 100.0, randi())
	client = MatchClient.new(transport, Balance, _token)
	client.server_password = _options.server_password
	client.profile_key = Identity.profile_key(_options, _pin.text)
	client.profile_changed.connect(_show_profile)
	client.joined.connect(_on_joined)
	client.login_refused.connect(_on_login_refused)
	client.secured.connect(_on_secured)
	client.token_given.connect(_on_token_given)
	client.rejected.connect(_on_rejected)
	client.character_needed.connect(_on_character_needed)
	client.people_changed.connect(_on_people_changed)
	client.disconnected.connect(_retry)
	for changed: Signal in [client.belongings_changed, client.stall_changed, client.trade_changed, client.growth_changed]:
		changed.connect(_show_panels)
	client.building_changed.connect(func(id: int) -> void:
		_buildings.show_building(id, client.buildings)
		if client.buildings.all.has(id):
			_look.clear_under(client.buildings.all[id]))
	for changed: Signal in [client.chart_changed, client.ink_changed]:
		changed.connect(func() -> void: _hud.refresh_map(client))
	client.ink_changed.connect(func() -> void: _next_point = 0)
	client.party_changed.connect(func() -> void:
		if _hud.map.visible:
			_hud.map.show_party())
	client.admin_changed.connect(_on_admin_changed)
	client.home_changed.connect(_show_home)
	client.story_changed.connect(_show_panels)
	client.told.connect(func(message: WorldPlayer.Message) -> void:
		var note: String = WorldPlayer.Note.find_key(message.note)
		_told[note] = _told.get(note, 0) + 1
		if message.note == WorldPlayer.Note.WORK_STANDS:
			_region.show_works()
			_look.tune_lamps()
			return
		if message.note == WorldPlayer.Note.LOST_ITEM:
			var lost := ItemCatalog.shared(Balance).by_id(message.item).name
			_lost.append(lost if message.amount < 2 else "%s x%d" % [lost, message.amount])
			return
		if message.note == WorldPlayer.Note.STORY_STEP:
			_tell_story(message.amount)
			return
		_hud.add_news(News.text_of(message, client.layout))
		if message.note == WorldPlayer.Note.EVIDENCE_KEPT:
			_save_picture(message.amount))
	_hud.show_notice("%s adresine bağlanılıyor..." % _options.address if _retries == 0 else "Bağlantı koptu, yeniden deneniyor...")


## Dışarıda yaşanan an ekranda okunur; konuşma ve Yankı kendi ekranındadır.
func _tell_story(index: int) -> void:
	var step := client.story.steps[clampi(index, 0, client.story.steps.size() - 1)]
	if step.kind in ["visit", "slay"]:
		_hud.story_card.tell(step.name, step.text)


## İçine girilen Inner Domain, sahibinin basamağıyla (V-117).
func _show_home() -> void:
	if _region and client.home:
		_region.show_home(client.layout, client.home.room, client.home.path)
		_look.tune_lamps()


func _show_trace() -> void:
	var at := client.trace()
	if at == _traced_at:
		return
	_traced_at = at
	if _trace:
		_trace.queue_free()
		_trace = null
	if at != Vector3.INF:
		_trace = EssenceSpark.of_path(client.tale.path)
		_trace.position = at
		add_child(_trace)


## Kanıtın görüntüsü oyuncunun kendi bilgisayarında kalır; geçerli olan sunucunun kaydıdır (B13).
func _save_picture(number: int) -> void:
	var picture := get_viewport().get_texture().get_image()
	if picture == null:
		return
	DirAccess.make_dir_recursive_absolute("user://kanit")
	picture.save_png("user://kanit/%d.png" % number)


func _on_joined() -> void:
	for id: int in _views.keys():
		_remove_view(id)
	if _map_name != client.layout.name:
		_map_name = client.layout.name
		_set_up_stage(client.layout, false)
		_zone = -1
		if _options.is_bot and not client.layout.camps.is_empty():
			_explorer = ExplorerBot.new(Balance, _bot_route())
			_explorer.pilot = Pilot.new(client.layout, client.risk)
			_trader = TraderBot.new(Balance, _explorer) if _options.is_trader else null
	_hud.admin.view = {}
	_hud.admin.set_up(client.layout, client.id)
	if _admin_key:
		client.command(Admin.Order.UNLOCK, 0, 0, _admin_key)
	_first_steps = FirstSteps.new(Balance, client.layout)
	_seen_steps = -1
	_buildings.clear()
	var camps := Campsites.new(Balance)
	camps.all = client.tents
	_senses = Senses.new(Balance, client.world, client.climate, camps, client.layout)
	_retries = 0
	_waits = 0
	_is_code_tried = false
	if _creator:
		_creator.queue_free()
		_creator = null
	_token = client.token
	Identity.remember(Identity.key_for(_options), _token)
	_hud.path.account.code = AccountCode.write(_token)
	player_id = client.id
	_feedback.listener_id = player_id
	_was_down = true
	_is_entering = true
	_hud.show_notice("Dünya kuruluyor...")
	if not _options.is_bot:
		_grab_mouse()


## Görünüm hazırsa oyunu açar. Beklerken paketler işlenir: tek karede kurulan dünya, yavaş bilgisayarda
## net.timeout_s'yi aşıp bağlantıyı koparıyordu.
func _enter() -> bool:
	if not _region.is_ready() or not _look.is_ready() or not _region.gather(client.world.fighters[player_id].position):
		return false
	_is_entering = false
	for building: Building in client.buildings.all.values():
		_look.clear_under(building)
	_show_home()
	_hud.set_up_map(client, _region)
	_hud.show_notice("")
	return true


## Işınlanınca çevre kurulana dek sahnenin önüne perde iner.
func _show_arrival(delta: float) -> void:
	_is_arriving = not _region.is_settled
	_hud.show_veil(_is_arriving, delta)


## Yeni oyuncu sınıfını seçer; deneme oyuncusununki seçeneklerden gelir.
func _offer_path(me: FighterState) -> void:
	if me.path != 0 or _is_path_offered or me.is_down() or client.belongings.worn[0] == null:
		return
	_is_path_offered = true
	if _options.is_test:
		# Hazır hesap: sınıfı da seçili gelir, panel kendini gösterir.
		var key := _options.path if _options.path else Balance.text("admin.class")
		client.command(Admin.Order.PATH, 0, client.world.rules.book.paths.find_custom(
				func(p: AbilityBook.Path) -> bool: return p != null and p.key == key))
		if not _options.is_bot:
			_toggle_admin(true)
	elif _options.path:
		client.request(GameWorld.Op.PATH, -1, 0, client.world.rules.book.paths.find_custom(
				func(p: AbilityBook.Path) -> bool: return p != null and p.key == _options.path))
	elif not _options.is_bot:
		_toggle_path(true)


## Deneme oyuncusu yaratık yuvalarını sırayla gezer.
func _bot_route() -> Array[Vector3]:
	var route: Array[Vector3] = []
	for camp in client.layout.camps:
		if camp.lair >= 0:
			continue
		route.append(camp.spots[0])
	return route


func _on_rejected(reason: NetMessages.Reject) -> void:
	if reason == NetMessages.Reject.IN_USE and _waits < MAX_WAITS:
		_waits += 1
		_retries = 0
		_retry()
		return
	_leave({
		NetMessages.Reject.FULL: "Sunucu dolu.",
		NetMessages.Reject.IN_USE: "Bu karakter başka bir pencerede ya da bilgisayarda oyunda. Aynı bilgisayardaki başka biri, Oynayan kutusundan kendi yerini seçsin.",
		NetMessages.Reject.PASSWORD: "Sunucunun parolası eksik ya da yanlış. Arka arkaya yanlış denersen bekletilirsin.",
		NetMessages.Reject.SLOW: "Karakter yaratımı çok uzun sürdü, bağlantı bırakıldı.",
	}.get(reason, "Sunucunun sürümü farklı. İki taraf da aynı sürümü açmalı."))


## Bu hesabın bu dünyada karakteri yok ya da son denenen ad olmadı (B8 Tek karakter).
func _on_character_needed(problem: CharacterSheet.Refusal) -> void:
	_retries = 0
	if _options.is_bot or _options.character_name:
		_create_unasked(problem)
		return
	if _creator == null:
		_creator = CharacterPanel.new()
		_creator.chosen.connect(_create)
		_creator.code_given.connect(_try_code)
		_creator.password_given.connect(func(name: String, password: String) -> void:
			if client:
				client.log_in_by_name(name, password))
		add_child(_creator)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _is_code_tried:
		_creator.show_problem("Bu kodun bu dünyada karakteri yok.")
	else:
		_creator.show_refusal(problem)
	if _is_code_tried:
		# Yanlış kodla karakter yaratılmasın.
		_is_code_tried = false
		_token = Identity.recall(Identity.key_for(_options))
		client.token = _token
	_hud.show_notice("")


## Bot ve --name ile açılan oyun yaratım ekranını beklemez.
func _create_unasked(problem: CharacterSheet.Refusal) -> void:
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var sheet := CharacterSheet.random(Balance, dice)
	if _options.character_name and problem == CharacterSheet.Refusal.NONE:
		sheet.name = _options.character_name
	elif _options.is_test:
		# Hesap kaydı silinmiş ama test dünyası duruyor: yanına yenisi açılır.
		sheet.name = "%s %s" % [LaunchOptions.TEST_NAME, char(dice.randi_range(97, 122)) + char(dice.randi_range(97, 122))]
	elif not _options.is_bot:
		_leave("Bu ad alınmış ya da kurala uymuyor: %s" % _options.character_name)
		return
	_create(sheet)


func _create(sheet: CharacterSheet) -> void:
	if client == null or client.phase != MatchClient.Phase.CREATING:
		if _creator:
			_creator.show_problem("Bağlantı koptu, yeniden deneniyor. Birazdan bir daha dene.")
		return
	client.create(sheet)
	_token = client.token
	# Yanıt yolda kaybolsa da karakterin anahtarı elde kalsın.
	Identity.remember(Identity.key_for(_options), _token)


func _try_code(token: PackedByteArray) -> void:
	if client and client.phase == MatchClient.Phase.CREATING:
		_is_code_tried = true
		_token = token
		client.log_in(token)


func _on_login_refused(problem: NetMessages.LoginProblem, wait_s: int) -> void:
	var text: String = {
		NetMessages.LoginProblem.WRONG: "Ad ya da parola yanlış. Parola koymadıysan hesap kodunla gir.",
		NetMessages.LoginProblem.WAIT: "Çok yanlış deneme oldu. %d saniye sonra yeniden dene." % wait_s,
		NetMessages.LoginProblem.REVOKED: "Bu hesap kodu yenilenmiş, artık geçmez. Yeni kodunu ya da adını ve parolanı yaz.",
		NetMessages.LoginProblem.BUSY: "Sunucu şu an yoğun. Birazdan yeniden dene.",
	}[problem]
	if problem == NetMessages.LoginProblem.REVOKED:
		_token = client.token
	if _creator:
		_creator.show_problem(text)
	elif _options.is_bot or _options.character_name:
		_leave(text)


## Yeni anahtar önce diske yazılır, sonra sunucuya eskisini silebileceği söylenir.
func _on_token_given(token: PackedByteArray) -> void:
	_token = token
	Identity.remember(Identity.key_for(_options), token)
	_hud.path.account.code = AccountCode.write(token)
	client.keep_token(token)


func _on_secured(what: NetMessages.Secured) -> void:
	_hud.path.account.show_result(what)
	_hud.path.refresh()


## Adresteki sunucu bilinen sunucu değil: ya yeniden kuruldu ya da araya biri girdi. Anahtar gönderilmedi.
func _on_stranger_server() -> void:
	_leave(("Bu adresteki sunucunun kodu yazdığınla aynı değil. Kodu sunucuyu açandan yeniden iste." if _options.server_code
			else "Bu adresteki sunucu, daha önce girdiğin sunucu değil. Sunucuyu açana sor; gerçekten değiştiyse adresi yeni sunucu koduyla yaz: adres#kod"))


func _on_people_changed() -> void:
	People.sheets = client.people
	if client.people.has(client.id):
		Identity.remember_name(_options, client.people[client.id].name)
	_show_panels()


func _retry() -> void:
	if client:
		client.close()
	client = null
	_retries += 1
	_next_try_s = _elapsed + RETRY_S
	if _retries > MAX_RETRIES or (_token.is_empty() and _retries > MAX_FIRST_TRIES):
		_leave("Sunucuya ulaşılamadı: %s:%d" % [_options.address, _options.port])
	else:
		_hud.show_notice("Bağlantı koptu, yeniden deneniyor...")


func _leave(message: String) -> void:
	print(message)
	_options.notice = message
	set_physics_process(false)
	if _options.quit_after_s > 0.0:
		get_tree().quit(1)
	else:
		get_tree().change_scene_to_file.call_deferred(LaunchOptions.MENU_SCENE)


## Katılan için görünüm açar, ayrılanınkini kaldırır, kuşandığı değişeninkini yeniler.
func _match_views() -> void:
	for id: int in _views.keys():
		var look := client.people[id].look if client.people.has(id) else (_views[id].look if Townsfolk.is_one(id) else PackedByteArray())
		var cosmetics := client.people[id].worn if client.people.has(id) else PackedByteArray()
		if not client.shown.has(id) or _views[id].def != client.def_of(id) or _views[id].look != look or _views[id].worn != cosmetics:
			_remove_view(id)
	for id in client.shown:
		if not _views.has(id):
			var def := client.def_of(id)
			var trade := FolkLook.trade_of(id, client.layout)
			_add_view(client.shown[id], def, FighterView.for_sheet(client.people[id]) if client.people.has(id)
					else (FighterView.for_resident(trade, id) if trade else FighterView.for_kind(def.kind, CLOAK)))
			if id == player_id and client.people.has(id):
				_hud.portrait.show_face(client.people[id], def)
		if id != player_id and client.people.has(id):
			_views[id].title = _sign_of(client.people[id]) if _is_name_seen(client.shown[id]) else ""


## Cesedin sahibi hâlâ çiziliyorsa bedeni onun görünüşünü alır (B9 Ceset).
func _figure_of(id: int) -> FighterView:
	return _views[id].twin() if _views.has(id) else null


## Ad, varsa önünde nişan ve altında unvan.
func _sign_of(sheet: CharacterSheet) -> String:
	var emblem := Profiles.worn(Balance, Profiles.Kind.EMBLEM, sheet.worn[Profiles.Kind.EMBLEM])
	var title := Profiles.worn(Balance, Profiles.Kind.TITLE, sheet.worn[Profiles.Kind.TITLE])
	var text := "%s %s" % [emblem.glyph, sheet.name] if emblem else sheet.name
	return "%s\n«%s»" % [text, title.name] if title else text


func _show_profile() -> void:
	_hud.path.profile = client.profile
	_hud.path.refresh()


## Ad yalnızca yakından okunur; karanlıkta duran daha geç, dumandaki hiç tanınmaz (B17 Gizlilik).
func _is_name_seen(s: FighterState) -> bool:
	if client.fields.values().any(func(field: Field) -> bool: return field.ability.hides and field.covers(s)):
		return false
	return s.position.distance_to(client.shown[player_id].position) < _name_range * minf(1.0, _senses.visibility(s))


func _show_status() -> void:
	_show_trace()
	_show_hall(client.shown[player_id].position)
	_show_first_steps(client.shown[player_id])
	var party := ""
	if client.party != 0:
		party = "\nGrup, dost ateşi %%%d" % roundi(client.risk.friendly_fire_at(client.shown[player_id].position) * 100.0)
		for one in client.companions:
			if one.number != player_id:
				party += "\n" + _companion_text(one)
	var players := client.shown.keys().filter(func(id: int) -> bool: return Census.is_player(id)).size()
	_hud.show_mode("Yakındaki oyuncu: %d   Tepki: %d ms%s" % [players, roundi(client.response_time * 1000.0),
			("   [toggle_admin]: panel" if _hud.admin.view.get("trusted", false) else "") + party])
	var me := client.shown[player_id]
	if me.is_down() and _hud.has_world_panel():
		# Yerdeyken tuşlar toparlanmak içindir.
		_toggle_panels(false)
	if client.layout.arena.is_haven(me.position):
		_hud.show_safe_place(client.layout.place_name_at(me.position))
		_hud.show_route("")
		_hud.show_prompt(_prompt(me))
		return
	_hud.show_region(client.layout.place_name_at(me.position), client.risk.at(me.position), _weather_at(me.position))
	_hud.show_route(_route_text(me))
	var zone := client.risk.at(me.position)
	if zone != _zone and _zone >= 0:
		_hud.announce_zone(zone)
	_zone = zone
	_hud.show_prompt(_prompt(me))


## İlk otuz dakikanın sıradaki işi ve biten işin haberi (B19).
func _show_first_steps(me: FighterState) -> void:
	var is_wanted := Settings.current.is_guided and _first_steps.is_on
	if _seen_steps >= 0 and client.steps & ~_seen_steps == FirstSteps.ALL:
		# Hepsi bir anda: test dünyasının hazır hesabı. Yapılmış iş yoktur ki haberi olsun.
		_seen_steps = client.steps
	if is_wanted and _seen_steps >= 0 and _seen_steps != client.steps:
		for step in FirstSteps.Step.size():
			if client.steps & ~_seen_steps & 1 << step:
				_hud.add_news("Tamam: " + FirstStepsPanel.TEXTS[step][0])
		if client.steps == FirstSteps.ALL:
			_hud.add_news("İlk adımlar bitti. Bundan sonrası senin.")
	if _seen_steps >= 0 and client.steps & ~_seen_steps & 1 << FirstSteps.Step.FALL:
		_is_first_fall = true
	_seen_steps = client.steps
	var step := FirstSteps.current(client.steps) if is_wanted and not me.is_down() else FirstSteps.NONE
	var goal: Variant = _first_steps.target(step, me.position) if not client.layout.arena.is_in_room(me.position) else null
	_hud.show_first_step(step, "" if goal == null else _way_to(me, goal))


## Kaba yön ve uzaklık; yönünü kaybeden bilmez (10.3).
func _way_to(me: FighterState, goal: Vector3) -> String:
	var error := _hud.map.map.error_at(me)
	if error == Navigation.LOST:
		return "yönünü kaybettin"
	var from := Navigation.rough(me.position, error)
	var to := Vector2(goal.x, goal.z)
	var away := from.distance_to(to)
	if away < 10.0:
		return "hemen yakında"
	var step := 25.0 if error > 0.0 else 5.0
	return "%s yönünde, aşağı yukarı %d m" % [Navigation.heading(from, to), maxi(int(step), roundi(away / step) * int(step))]


## Hikâyenin sıradaki yerine kaba yön; belli bir yeri yoksa ya da odadaysa boş.
func _story_way(me: FighterState) -> String:
	var goal: Variant = client.story.target(client.tale) if client.story else null
	return "" if goal == null or client.layout.arena.is_in_room(me.position) else _way_to(me, goal)


## Hikâyenin kapalı mekânı yalnızca içindeyken çizilir; aydınlanması oyuncunun kendi hikâyesine bağlıdır.
func _show_hall(at: Vector3) -> void:
	if _region == null or client.story == null:
		return
	var hall := client.layout.hall_at(at)
	if _region.show_hall(client.layout, at, hall != null and client.story.is_lit(client.tale, hall.name)):
		_look.tune_lamps()


## Ölenin cesedinde ne kaldığı: ilk ölümde kartla, sonrakilerde tek satırla.
func _explain_fall(me: FighterState) -> void:
	# Yardımla kalkan ölmemiştir; ölenin üstünden en az bir parça düşer.
	if not _lost.is_empty() and _is_first_fall and Settings.current.is_guided and _first_steps.is_on and not _options.is_bot:
		_is_first_fall = false
		_toggle_panels(false)
		_hud.fall.open(_lost, client.risk.at(_fell_at), _way_to(me, _fell_at))
		_show_panels()
	elif not _lost.is_empty():
		_hud.add_news("Cesedinde kaldı: " + ", ".join(_lost))
	_lost.clear()


## Üyenin yeri ya da ondan son haber (10.17).
func _companion_text(one: Parties.Companion) -> String:
	var who := People.name_of(one.number)
	if one.seen_tick < 0:
		return "%s: haber yok" % who
	if not one.is_live:
		return "%s: son haber %s önce" % [who, "%d sn" % one.age if one.age < 60 else "%d dk" % (one.age / 60)]
	var me := client.shown[player_id].position
	var here := Vector2(me.x, me.z)
	return "%s: %s, %d m" % [who, Navigation.heading(here, one.at), roundi(here.distance_to(one.at))]


## Pusulanın gösterdiği yön ve rotadaki sıradaki nokta. Yerini bilmeyen, noktanın yönünü de bilmez (10.3, 10.4).
func _route_text(me: FighterState) -> String:
	if not _hud.has_map():
		return ""
	var parts: PackedStringArray = []
	var error := _hud.map.map.error_at(me)
	if client.belongings.bag.any(func(item: Item) -> bool: return item.def.is_compass):
		parts.append("Pusula: " + Navigation.heading(Vector2.ZERO, Vector2(me.forward().x, me.forward().z)))
	var route := client.ink.route
	if error == Navigation.LOST:
		parts.append("Yönünü kaybettin")
	elif not route.is_empty():
		var here := Vector2(me.position.x, me.position.z)
		while _next_point < route.size() and here.distance_to(route[_next_point]) < ROUTE_REACH:
			_next_point += 1
		if _next_point == route.size():
			parts.append("Rotanın sonundasın")
		else:
			var from := Navigation.rough(me.position, error)
			var step := 25.0 if error > 0.0 else 5.0
			parts.append("Rota %d/%d: %s, %s%d m" % [_next_point + 1, route.size(), Navigation.heading(from, route[_next_point]),
					"aşağı yukarı " if error > 0.0 else "", maxi(int(step), roundi(from.distance_to(route[_next_point]) / step) * int(step))])
	return "     ".join(parts)


func _weather_at(at: Vector3) -> String:
	# Karakterin uzaktan ne kadar fark edildiği (B17 Gizlilik).
	var seen := _senses.visibility(client.shown[player_id])
	var climate := client.climate
	var wind := climate.sky_at(client.layout, at).wind
	return "%s %s  ·  %d°C  ·  %s  ·  rüzgâr %s  ·  görünürlük %s" % [Climate.SEASON_NAMES[climate.season()], climate.clock_text(),
			roundi(climate.temperature(client.layout, at)), climate.sky_text(client.layout, at),
			"yok" if wind.length() < 0.7 else "%d m/sn, %s" % [roundi(wind.length()), Navigation.heading(Vector2.ZERO, wind)],
			"düşük" if seen < 0.7 else ("orta" if seen < 1.05 else "yüksek")]


## Etkileşimin adını sunucuyla aynı hesaptan çıkarır (Interaction).
func _prompt(me: FighterState) -> String:
	var world := client.world
	var is_heavy := me.worst_wound() >= world.rules.heavy_wound
	if me.is_dead():
		return "Öldün. Kaybettiklerin cesedinde.\nUyanacağın yer: %s" % client.layout.bind_points[client.belongings.bound].name
	if me.is_down() and me.mark & FighterState.Mark.BOUND:
		return "Bağlandın. Biri bağını çözebilir     [finish] (basılı): vazgeç"
	if me.is_down():
		var has_bandage := client.belongings.bag.any(func(item: Item) -> bool: return item.def.heals_wound > 0.0)
		var hope := "[interact] (basılı): toparlan" if not is_heavy else ("[interact] (basılı): yaranı sar" if has_bandage else "Yaran ağır, biri yardım etmeli")
		return "Yere düştün. Kan kaybı: %d sn\n%s     [finish] (basılı): vazgeç" % [ceili(me.blood_ticks * CombatRules.DT), hope]
	if _build.is_on:
		return _build.text(client.buildings, client.belongings)
	var engine := _manned()
	if engine:
		return _engine_text(engine)
	if me.line != Fishing.Line.IN:
		return "Balık vurdu! [interact]: çek" if me.line == Fishing.Line.BITING else "Olta suda, şamandırayı izle     [interact]: oltayı topla"
	if me.tow != 0 or me.haul != 0:
		var held := Interaction.for_seize(me, client.scene(_reach))
		if held.kind == Interaction.Kind.DELIVER:
			return "[seize] (basılı): muhafıza teslim et"
		return "[seize]: %s     Yürüyüşün ağırlaştı, vuramazsın" % ("bağını çöz" if me.tow != 0 else "cesedi bırak")
	var job := _job_here(me)
	# Yardım ve ganimet dışında, yanan bir şeyin dibinde ilk iş söndürmektir.
	if not job.kind in [Interaction.Kind.HELP, Interaction.Kind.LOOT] \
			and not Fires.burning_ahead(me, client.buildings, client.engines, _reach).is_empty():
		return "[finish] (basılı): yangını söndür"
	var mending := "     [finish] (basılı): onar" if _can_mend(me) else ""
	match job.kind:
		Interaction.Kind.MAN:
			engine = client.engines.all[job.target]
			return "[interact]: %s başına geç%s     [dismantle]: sök%s" % [_genitive(engine), " (mürettebattan devral)" if engine.crew != 0 else "", "     [finish] (basılı): onar" if engine.band() > 0 or engine.is_sabotaged else ""]
		Interaction.Kind.SEIZE:
			engine = client.engines.all[job.target]
			if engine.ward > 0.0:
				return "[interact] (basılı): %s koruyan mührü kır" % _accusative(engine)
			return "[interact] (basılı): %s ele geçir%s" % [_accusative(engine), "" if engine.is_sabotaged else "     [finish] (basılı): boz"]
		Interaction.Kind.STRUCTURE:
			if _hud.has_open_panel():
				return ""
			return "[interact]: %s%s" % ["kapıyı aç ya da kapa" if job.target == Piece.Kind.GATE else Piece.NAMES[job.target].to_lower(), mending]
		Interaction.Kind.BREAK:
			return "[interact] (basılı): kilidi kır, %s     Sahibi haber alır" % Piece.NAMES[job.target].to_lower()
		Interaction.Kind.CLEAR:
			return "[interact] (basılı): enkazı temizle" + mending
		Interaction.Kind.HELP:
			var wounded: FighterState = client.shown.get(job.target)
			if wounded and wounded.mark & FighterState.Mark.BOUND:
				return "[interact] (basılı): bağını çöz, kaldır     [finish] (basılı): bitir"
			var tie := "     [seize] (basılı): bağla" if Custody.is_person(job.target) else ""
			return "[interact] (basılı): yardım et     [finish] (basılı): bitir" + tie
		Interaction.Kind.LOOT:
			var object := client.objects[job.target]
			var more := "  (cesette %d eşya)" % object.items.size() if object.kind == WorldObject.Kind.CORPSE else ""
			var body := "     [seize] (basılı): sürükle     [finish] (basılı): incele" if object.kind == WorldObject.Kind.CORPSE else ""
			return "[interact]: %s al%s%s" % [object.items[0].def.name, more, body]
		Interaction.Kind.BIND:
			if client.belongings.bound != job.target:
				return "[interact]: ruhunu buraya bağla (%s)" % client.layout.bind_points[job.target].name
		Interaction.Kind.STATION:
			if client.layout.stations[job.target].kind == "echo" and client.home.get("owner", player_id) != player_id:
				return "Bu ışık yalnızca sahibine konuşur"
			return "" if _hud.has_open_panel() else "[interact]: %s" % client.layout.stations[job.target].name
		Interaction.Kind.WORKER:
			return "" if _hud.has_open_panel() else "[interact]: konuş" if Townsfolk.is_one(job.target) else "[interact]: heybe     [ride]: bin" if Mounts.is_beast(job.target) else "[interact]: işçin"
		Interaction.Kind.SOLDIER:
			return "" if _hud.has_open_panel() else "[interact]: askere emir ver (nöbet ya da peşimden)"
		Interaction.Kind.CARGO:
			return "" if _hud.has_open_panel() else "[interact]: kasayı aç     Önünden: dizgini al"
		Interaction.Kind.CAMP:
			return "" if _hud.has_open_panel() else "[interact]: kamp"
		Interaction.Kind.FORCE:
			return "[interact] (basılı): kilidi zorla     Sahibi haber alır"
		Interaction.Kind.TRACE:
			return "[interact] (basılı): izi oku, Yankı burada bir şey sezdi"
		Interaction.Kind.SURVEY:
			var place := client.layout.places[job.target]
			if client.chart.stages[job.target] == Chart.Stage.RESEARCHED:
				return "[interact] (basılı): burada bir şey gizli"
			return "[interact] (basılı): %s, %s" % [place.name, "çevreyi gözle" if place.is_lookout else "araştır"]
		Interaction.Kind.RIG when client.rigs.all[job.target].kind == Rigs.Kind.SIGN:
			var way := client.rigs.all[job.target].forward()
			return "İşaret taşı: %s     [interact] (basılı): dağıt" % Navigation.heading(Vector2.ZERO, Vector2(way.x, way.z))
		Interaction.Kind.RIG:
			return "[interact] (basılı): %s     %s" % ["halatı sök", "[jump] (basılı) ve [move_forward]: tırman"] if client.rigs.all[job.target].kind == Rigs.Kind.ROPE \
					else "[interact] (basılı): köprüyü sök"
		Interaction.Kind.TRACK:
			return "[interact] (basılı): izi oku"
		Interaction.Kind.FISH:
			return "[interact]: olta at%s" % ("  (burada balık bol)" if client.veins[job.target].is_rich else "")
		Interaction.Kind.SKIN:
			return "[interact] (basılı): yüz, %s" % News.SPECIES[FighterDef.KINDS[world.fighters[job.target].kind]]
		Interaction.Kind.GATHER:
			var kind := client.layout.sites[job.target].kind
			var vein := client.veins[job.target]
			return "[interact] (basılı): topla, %s%s  (%d kaldı)" % ["iyi " if vein.is_rich else "",
					ItemCatalog.shared(Balance).by_key(Balance.text("nodes.%s.item" % kind)).name.to_lower(), vein.left]
	if mending:
		return mending.strip_edges()
	if Interaction.nearest_body(me, client.objects, _reach) >= 0:
		return "[seize] (basılı): cesedi sürükle     [finish] (basılı): incele"
	if _player_near(me) != 0 and not me.in_combat():
		var who := People.name_of(_player_near(me))
		return "%s     [trade]: takas iste     [party]: gruba çağır" % who if client.layout.rooms.is_empty() else "%s     [trade]: takas iste     [party]: gruba çağır     [invite]: Inner Domain'ine davet et" % who
	return ""


## Önünde, loncasının hasarı görünen bir parçası var mı (9.56).
func _can_mend(me: FighterState) -> bool:
	var found := client.buildings.aimed(me, func(piece: Piece) -> bool: return piece.band() > 0)
	return not found.is_empty() and found[0].is_mine


## Başında durduğu kuşatma aracı; yoksa null.
func _manned() -> SiegeEngine:
	var me: FighterState = client.world.fighters.get(player_id)
	return client.engines.all.get(me.crew) if me else null


func _engine_text(engine: SiegeEngine) -> String:
	if engine.kind == SiegeEngine.Kind.WAGON:
		return "Yük arabası\n[move_forward], [move_back]: sür, geri al   Fare: yön   [interact]: bırak"
	if engine.is_wheeled():
		var health: String = "bozuk, onarılmalı" if engine.is_sabotaged else ["sağlam", "hasarlı", "dağılmak üzere"][engine.band()]
		var blow := ""
		if engine.kind == SiegeEngine.Kind.RAM:
			blow = "[attack_light]: vur%s   " % ("" if engine.reload_ticks == 0 else " (%d sn)" % ceili(engine.reload_ticks * CombatRules.DT))
		return "%s: %s\n%s[move_forward], [move_back]: it, çek   Fare: yön   [attack_heavy]: mürettebata bırak   [interact]: bırak" % [SiegeEngine.NAMES[engine.kind], health, blow]
	var ammo := client.engines.spec_of(engine).ammo
	var have := 0
	for item in client.belongings.bag:
		have += item.count if item.def == ammo else 0
	have += engine.stock
	var state := "bozuk, onarılmalı" if engine.is_sabotaged else ("dolu" if engine.reload_ticks == 0 else "doluyor, %d sn" % ceili(engine.reload_ticks * CombatRules.DT))
	return "%s: %s     %s: %d     Yükseliş: %d°\n[attack_light]: at   Fare: yön   [move_forward], [move_back]: yükselt, alçalt   [attack_heavy]: mürettebata bırak   [interact]: bırak" % [
			SiegeEngine.NAMES[engine.kind], state, ammo.name, have, roundi(rad_to_deg(engine.pitch))]


static func _genitive(engine: SiegeEngine) -> String:
	return ["balistanın", "mancınığın", "koçbaşının", "kulenin", "arabanın"][engine.kind]


static func _accusative(engine: SiegeEngine) -> String:
	return ["balistayı", "mancınığı", "koçbaşını", "kuleyi", "arabayı"][engine.kind]
