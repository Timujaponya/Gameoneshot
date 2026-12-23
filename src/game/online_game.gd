class_name OnlineGame
extends CombatStage
## Çevrimiçi savaş: girdiyi MatchClient'a verir, onun gösterdiği durumu çizer. Kural uygulamaz.
## Bağlantı koparsa aynı karaktere dönmeyi dener.

const RETRY_S := 2.0
const MAX_RETRIES := 8
const MAX_FIRST_TRIES := 2
const HELP := """WASD  yürü        Shift  koş
Fare  bakış yönü
Sol tık  hafif saldırı (3'lü zincir)
R / orta tık  ağır saldırı
Sağ tık (basılı)  block
Q  parry        Space  kaçış
F  zıpla        V  kamera değiştir
Tekerlek  yakınlaştır
Esc  fareyi bırak, bir daha Esc menü
H  yardımı gizle"""
const CLOAKS: Array[Color] = [
	Color(0.42, 0.2, 0.13), Color(0.16, 0.26, 0.36), Color(0.24, 0.32, 0.16), Color(0.36, 0.3, 0.12),
]

var client: MatchClient

var _options := LaunchOptions.current
var _token: PackedByteArray
var _retries := 0
var _next_try_s := 0.0
var _was_down := false
var _bot: DummyBrain
## Fizik adımlarıyla sayılan süre. Açılışta takılan bir kare, kurulmakta olan bağlantıyı düşürmesin
## diye bekleme süreleri duvar saatiyle ölçülmez.
var _elapsed := 0.0
var _counts: Dictionary[int, int] = {}


func _ready() -> void:
	_set_up_stage(RegionLayouts.training().arena)
	_hud.set_texts(HELP, "Rakip", "Rakibin")
	if _options.is_host:
		var host := ServerHost.new()
		add_child(host)
		if not host.open(_options):
			_leave("%d numaralı kapı açılamadı. Başka bir sunucu çalışıyor olabilir." % _options.port)
			return
		_options.address = "127.0.0.1"
	if _options.is_bot:
		_bot = DummyBrain.new(Balance, Vector3.ZERO)
		_bot.set_mode(DummyBrain.Mode.SWING if _options.is_host else DummyBrain.Mode.FIGHT)
	_camera.snap_to(Vector3.ZERO, 0.0)
	_connect()


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	_elapsed += delta
	if _options.quit_after_s > 0.0 and _elapsed >= _options.quit_after_s:
		print("ÖZET istemci %d " % player_id, ServerHost.summary(_counts),
				" tepki=%dms düzeltme=%.2fm" % [roundi(client.response_time * 1000.0) if client else -1,
				client.correction.length() if client else 0.0])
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
	_remember(client.shown)
	var events := client.advance(_read_input(), now)
	_match_views()
	for event in events:
		_counts[event.type] = _counts.get(event.type, 0) + 1
	_play_events(events, client.shown, client.def_of(player_id))
	var me := client.shown[player_id]
	_play_footsteps(me)
	if _was_down and not me.is_down():
		_camera.snap_to(me.position, me.yaw)
	_was_down = me.is_down()
	_show_status()


func _process(delta: float) -> void:
	if client and client.shown.has(player_id) and _views.has(player_id):
		_draw_fighters(client.shown, client.world.defs, client.world.rules, delta)


func _exit_tree() -> void:
	super()
	if client:
		client.close()


func _read_input() -> CombatInput:
	if _bot == null:
		return _controls.read(_camera.screen_yaw(), _camera.aim_yaw)
	var me := client.world.fighters[player_id]
	for other in client.shown:
		if other != player_id:
			return _bot.think(me, client.shown[other])
	var idle := CombatInput.new()
	idle.aim_yaw = me.yaw
	return idle


func _connect() -> void:
	_next_try_s = _elapsed + Balance.num("net.timeout_s")
	var transport: NetTransport = EnetTransport.join(_options.address, _options.port, Balance.num("net.timeout_s"))
	if transport == null:
		_leave("Adres çözülemedi: %s" % _options.address)
		return
	if _options.has_bad_link():
		transport = BadLink.new(transport, _options.lag_ms / 1000.0, _options.jitter_ms / 1000.0,
				_options.loss_percent / 100.0, randi())
	client = MatchClient.new(transport, Balance, RegionLayouts.training().arena, _token)
	client.joined.connect(_on_joined)
	client.rejected.connect(_on_rejected)
	client.disconnected.connect(_retry)
	_hud.show_notice("%s adresine bağlanılıyor..." % _options.address if _retries == 0 else "Bağlantı koptu, yeniden deneniyor...")


func _on_joined() -> void:
	for id: int in _views.keys():
		_remove_view(id)
	_retries = 0
	_token = client.token
	player_id = client.id
	_feedback.listener_id = player_id
	_was_down = true
	_hud.show_notice("")
	if not _options.is_bot:
		_grab_mouse()


func _on_rejected(reason: NetMessages.Reject) -> void:
	_leave("Sunucu dolu." if reason == NetMessages.Reject.FULL else "Sunucunun sürümü farklı. İki taraf da aynı sürümü açmalı.")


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


## Katılan için görünüm açar, ayrılanınkini kaldırır.
func _match_views() -> void:
	for id: int in _views.keys():
		if not client.shown.has(id):
			_remove_view(id)
	for id in client.shown:
		if not client.world.defs.has(id):
			client.world.defs[id] = client.def_of(id)
		if not _views.has(id):
			var view := FighterView.new()
			view.accent = CLOAKS[id % CLOAKS.size()]
			_add_view(client.shown[id], client.def_of(id), view)


func _show_status() -> void:
	var party := ""
	if client.party != 0:
		party = "\nParti, dost ateşi %%%d" % roundi(client.friendly_fire * 100.0)
	_hud.show_mode("Oyuncu: %d   Tepki: %d ms%s" % [client.shown.size(), roundi(client.response_time * 1000.0), party])
