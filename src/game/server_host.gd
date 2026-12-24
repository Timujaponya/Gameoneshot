class_name ServerHost
extends Node
## MatchServer'ı oyun döngüsüne bağlar. Tek başına ekransız sunucu, ya da kuran oyuncunun
## sahnesinde çocuk düğümdür.

var server: MatchServer

## Dolu sunucuda bile karşılanabilen bağlantı sayısı: dönen oyuncu ve sertifika soran için.
const SPARE_PEERS := 8
## Yeni haritaya geçerken saklanan eski kaydın son eki.
const OLD_MAP := ".eski-harita"
const MEASURED_STEPS := 3600

## Oyuncuların sunucuyu tanıdığı kod; arkadaşa adresle birlikte verilir.
var code := ""
var certificate_text := ""

## open() false dönerse nedeni.
var problem := ""
## Test dünyasında kuranın istemcisinin panel anahtarı; ağa ya da diske yazılmaz.
var admin_key := ""

var _gates: GateProcesses
var _hub: GateHub
var _players := 0
var _open_gates := 0
var _elapsed := 0.0
var _counts: Dictionary[int, int] = {}
var _steps: PackedFloat32Array = []
## Ölçülen adımların ilkinin ve sonuncusunun anı, mikrosaniye.
var _measured_from := 0
var _measured_to := 0
var _most_players := 0


## Kapı açılamazsa ya da kayıt okunamıyorsa false. Okunamayan kaydın üstüne yeni dünya yazılmaz.
func open(options: LaunchOptions) -> bool:
	var save: WorldStore = null
	if options.is_test and options.is_reset and options.save_path() and not WorldStore.erase(options.save_path()):
		problem = "Eski test dünyası silinemedi: %s" % ProjectSettings.globalize_path(options.save_path())
		return false
	options.is_reset = false
	if options.save_path():
		save = WorldStore.new(options.save_path())
		var state := save.read()
		if state == WorldStore.Load.DAMAGED and options.is_repairing and save.accept_damage():
			print("Dünya kaydının sağlam kısmı açıldı; bozuk dosya .bozuk adıyla duruyor")
		elif not state in [WorldStore.Load.OK, WorldStore.Load.NEW]:
			problem = "Dünya kaydı %s: %s" % [{
				WorldStore.Load.UNREADABLE: "okunamadı",
				WorldStore.Load.TOO_NEW: "daha yeni bir sürümden",
				WorldStore.Load.DAMAGED: "ortasından bozulmuş. Oyunu --repair seçeneğiyle açarsan bozulmadan önceki hâli kullanılır",
			}[state], ProjectSettings.globalize_path(save.path)]
			return false
	var key := ServerKey.open()
	if key == null:
		problem = "Sunucunun kimliği okunamadı ya da yazılamadı: %s" % ProjectSettings.globalize_path(ServerKey.DIR)
		return false
	code = key.code()
	certificate_text = key.text
	var transport: NetTransport
	if options.is_server and options.gates > 0:
		_hub = GateHub.open(per_address(options))
		transport = _hub
		if _hub == null:
			problem = "Kapı süreçleri için yerel hat açılamadı."
			return false
		_gates = GateProcesses.new(options, _hub)
	else:
		transport = listen(options, key)
		if transport == null:
			problem = "%d numaralı kapı açılamadı. Başka bir sunucu çalışıyor olabilir." % options.port
			return false
	server = MatchServer.new(transport, Balance, options.map, options.zone, options.same_party, randi(), save)
	# Kayıt eski haritadansa yeni hâli yazılmadan önce eskisinin eşi ayrılır.
	if save and save.state == WorldStore.Load.OK and save.data.get("map", "vale") != server.game.layout.key and not save.keep_copy(OLD_MAP):
		problem = "Eski haritanın kaydı yedeklenemedi: %s" % ProjectSettings.globalize_path(save.path)
		return false
	server.max_players = max_players(options)
	server.password = options.server_password
	# Test dünyasında kazanılan gerçek profile geçmez.
	if options.save_path() and not options.is_test:
		server.game.profiles.store = ProfileStore.new()
		server.game.profiles.world_name = options.world
	server.game.society.moderators = options.moderators
	if options.is_test:
		admin_key = Admin.new_key()
		server.game.admin = Admin.new(Balance, admin_key)
	server.game.climate.hold(options.weather)
	if options.event >= 0:
		server.game.world_events.next_tick = 0
		server.game.world_events.wanted = options.event
	if options.season != Climate.FREE:
		server.game.climate.set_season(options.season as Climate.Season)
	return true


## Oyunculara açık şifreli taşıyıcı; kapı süreci de bunu kullanır. Açılamazsa null.
static func listen(options: LaunchOptions, key: ServerKey) -> EnetTransport:
	return EnetTransport.host(options.port, max_players(options) + SPARE_PEERS, Balance.num("net.timeout_s"), key, per_address(options))


static func max_players(options: LaunchOptions) -> int:
	return options.max_players if options.max_players > 0 else int(Balance.num("net.max_players"))


static func per_address(options: LaunchOptions) -> int:
	return options.per_address if options.per_address > 0 else int(Balance.num("net.peers_per_address"))


func _ready() -> void:
	# Sunucu istemciden önce ilerlesin; kuran oyuncuya fazladan adım binmesin.
	process_physics_priority = -10
	if server or get_tree().current_scene != self:
		return
	var options := LaunchOptions.current
	if options.link_port > 0:
		add_child(GateHost.new())
		return
	if not open(options):
		push_error(problem)
		get_tree().quit(1)
		return
	Engine.max_fps = CombatRules.TICK_RATE
	print("Sunucu hazır. Kapı (UDP): %s, bölge: %s, tek parti: %s, dünya: %s, kayıtlı oyuncu: %d" % [options.port if options.gates < 2 else "%d-%d" % [options.port, options.port + options.gates - 1], options.zone,
			options.same_party, options.world if options.world else "kaydedilmiyor", server.game.away.size()])
	print("Sunucu kodu: %s   parola: %s" % [code, "var" if options.server_password else "yok"])


func _physics_process(delta: float) -> void:
	if server == null:
		return
	var began := Time.get_ticks_usec()
	server.tick(began / 1000000.0)
	server.flush()
	if _gates:
		_gates.watch(began / 1000000.0)
		_tell_gates()
	_measure(began)
	for event in server.tick_events:
		_counts[event.type] = _counts.get(event.type, 0) + 1
	if server.player_count() != _players:
		_players = server.player_count()
		print("Bağlı oyuncu: %d" % _players)
	_elapsed += delta
	var options := LaunchOptions.current
	if options.is_server and options.quit_after_s > 0.0 and _elapsed >= options.quit_after_s:
		_steps.sort()
		var pace := (_steps.size() - 1) * 1000000.0 / maxi(1, _measured_to - _measured_from)
		print("ÖZET sunucu ", summary(_counts), " adım=%.1f/%.1f ms, saniyede %.0f adım" % [_steps[_steps.size() / 2],
				_steps[_steps.size() * 99 / 100], pace] if _steps else "")
		get_tree().quit()


## Bütün kapı süreçleri dinlemeye başlayınca bildirir; sunucuyu bekleyen betik bunu arar (tools/crowd_try.sh).
func _tell_gates() -> void:
	var open_now := _hub.open_ports().size()
	if open_now != _open_gates:
		_open_gates = open_now
		if open_now == LaunchOptions.current.gates:
			print("Kapılar açık: %d" % open_now)


## Sunucunun en kalabalık olduğu andaki adım süreleri; özet ortancayı, en yavaş yüzde birin sınırını ve saniyede
## gerçekten kaç adım atıldığını yazar.
func _measure(began: int) -> void:
	var players := server.player_count()
	if players > _most_players:
		_most_players = players
		_steps.clear()
		_measured_from = began
	if players == _most_players and _steps.size() < MEASURED_STEPS:
		_steps.append((Time.get_ticks_usec() - began) / 1000.0)
		_measured_to = began


func _exit_tree() -> void:
	if server:
		server.close()


static func summary(counts: Dictionary[int, int]) -> String:
	var parts: PackedStringArray = []
	for type: String in ["HIT", "BLOCKED", "PARRIED", "STAGGERED", "DOWNED", "DIED", "REVIVED", "RESPAWNED", "PICKED_UP", "GATHERED",
			"CAST", "INTERRUPTED", "SHOT", "BURST", "HEALED", "AFFLICTED"]:
		parts.append("%s=%d" % [type, counts.get(CombatEvent.Type[type], 0)])
	return " ".join(parts)
