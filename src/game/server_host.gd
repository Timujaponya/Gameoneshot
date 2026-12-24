class_name ServerHost
extends Node
## MatchServer'ı oyun döngüsüne bağlar. Tek başına ekransız sunucu, ya da kuran oyuncunun
## sahnesinde çocuk düğümdür.

var server: MatchServer

## open() false dönerse nedeni.
var problem := ""

var _players := 0
var _elapsed := 0.0
var _counts: Dictionary[int, int] = {}


## Kapı açılamazsa ya da kayıt okunamıyorsa false. Okunamayan kaydın üstüne yeni dünya yazılmaz.
func open(options: LaunchOptions) -> bool:
	var save: SaveFile = null
	if options.save_path():
		save = SaveFile.new(options.save_path())
		var state := save.read()
		if state == SaveFile.Load.UNREADABLE or state == SaveFile.Load.TOO_NEW:
			problem = "Dünya kaydı %s: %s" % ["okunamadı" if state == SaveFile.Load.UNREADABLE else "daha yeni bir sürümden",
					ProjectSettings.globalize_path(save.path)]
			return false
	var transport := EnetTransport.host(options.port, int(Balance.num("net.max_players")) + 2, Balance.num("net.timeout_s"))
	if transport == null:
		problem = "%d numaralı kapı açılamadı. Başka bir sunucu çalışıyor olabilir." % options.port
		return false
	server = MatchServer.new(transport, Balance, options.map, options.zone, options.same_party, randi(), save)
	server.game.society.moderators = options.moderators
	server.game.climate.hold(options.weather)
	if options.event >= 0:
		server.game.world_events.next_tick = 0
		server.game.world_events.wanted = options.event
	if options.season != Climate.FREE:
		server.game.climate.set_season(options.season as Climate.Season)
	return true


func _ready() -> void:
	# Sunucu istemciden önce ilerlesin; kuran oyuncuya fazladan adım binmesin.
	process_physics_priority = -10
	if server or get_tree().current_scene != self:
		return
	var options := LaunchOptions.current
	if not open(options):
		push_error(problem)
		get_tree().quit(1)
		return
	Engine.max_fps = CombatRules.TICK_RATE
	print("Sunucu hazır. Kapı (UDP): %d, bölge: %s, tek parti: %s, dünya: %s, kayıtlı oyuncu: %d" % [options.port, options.zone,
			options.same_party, options.world if options.world else "kaydedilmiyor", server.game.away.size()])


func _physics_process(delta: float) -> void:
	if server == null:
		return
	server.tick(Time.get_ticks_usec() / 1000000.0)
	for event in server.tick_events:
		_counts[event.type] = _counts.get(event.type, 0) + 1
	if server.player_count() != _players:
		_players = server.player_count()
		print("Bağlı oyuncu: %d" % _players)
	_elapsed += delta
	var options := LaunchOptions.current
	if options.is_server and options.quit_after_s > 0.0 and _elapsed >= options.quit_after_s:
		print("ÖZET sunucu ", summary(_counts))
		get_tree().quit()


func _exit_tree() -> void:
	if server:
		server.close()


static func summary(counts: Dictionary[int, int]) -> String:
	var parts: PackedStringArray = []
	for type: String in ["HIT", "BLOCKED", "PARRIED", "STAGGERED", "DOWNED", "DIED", "REVIVED", "RESPAWNED", "PICKED_UP", "GATHERED",
			"CAST", "INTERRUPTED", "SHOT", "BURST", "HEALED", "AFFLICTED"]:
		parts.append("%s=%d" % [type, counts.get(CombatEvent.Type[type], 0)])
	return " ".join(parts)
