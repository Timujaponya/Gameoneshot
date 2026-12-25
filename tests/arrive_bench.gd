extends Node
## Şehre ışınlanınca ya da yürüyünce karelerin ne kadar uzadığı. Gerçek sunucu ve istemci tek pencerede; oyuncunun yeri
## sunucuda değiştirilir. Çizimin kendisi ölçülmez, yalnızca kurulumu.
##   xvfb-run -a godot --path . --resolution 160x120 res://tests/arrive_bench.tscn -- --only=Tozluhan --walk=1
## walk=1: 240 m öteden dörtnala (12 m/sn) yaklaşır. quality: grafik kalitesi, 0-3.

const START := Vector3(-590, 0, -590)

var _options: Dictionary[String, String] = {"only": "", "walk": "0", "quality": "1"}
var _game: OnlineGame
## Perdenin son bakışta indiği süre, ms.
var _veiled := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		_options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	_measure.call_deferred()


func _measure() -> void:
	Settings.current.quality = _options.quality.to_int()
	var options := LaunchOptions.new()
	options.is_host = true
	options.port = 24600 + randi() % 1000
	options.character_name = "Yolcu"
	options.path = "warrior"
	LaunchOptions.current = options
	_game = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	add_child(_game)
	while _game.client == null or not _game.client.shown.has(_game.player_id) or _game._is_entering:
		await get_tree().process_frame
	Engine.max_fps = 60
	# Çizim ölçülmez: yazılım çizicide kare saniyeler sürer. Ağlar yine de yüklenir.
	get_viewport().disable_3d = true
	var layout := _game.client.layout
	for town in layout.bind_points:
		if _options.only and not town.name.contains(_options.only):
			continue
		_put(START)
		await _watch(5.0)
		var way := (START - town.position).normalized()
		if _options.walk == "1":
			_put(town.position + way * 240.0)
			await _watch(8.0)
			_tell("%s, yürüyerek" % town.name, await _watch(20.0, func(seconds: float) -> void: _put(town.position + way * (240.0 - seconds * 12.0))))
		else:
			_put(town.position + way * 3.0)
			_tell("%s, ışınlanma" % town.name, await _watch(6.0))
	get_tree().quit()


func _put(at: Vector3) -> void:
	var host: ServerHost = _game.get_children().filter(func(one: Node) -> bool: return one is ServerHost)[0]
	var me := host.server.game.combat.fighters[_game.player_id]
	me.position = Vector3(at.x, _game.client.layout.arena.base_height(at.x, at.z) + 0.1, at.z)


## Karelerin süresi, ms.
func _watch(seconds: float, move: Callable = Callable()) -> Array[float]:
	var times: Array[float] = []
	var from := Time.get_ticks_usec()
	var last := from
	_veiled = 0.0
	while last - from < seconds * 1000000.0:
		if move.is_valid():
			move.call((last - from) / 1000000.0)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if _game._is_arriving:
			_veiled += times[-1]
		last = now
	return times


func _tell(what: String, times: Array[float]) -> void:
	times.sort()
	times.reverse()
	print("%s: en uzun kareler %s ms, ortanca %d ms, perde %d ms, bağlantı %s" % [what, times.slice(0, 6).map(func(one: float) -> int: return roundi(one)),
			roundi(times[times.size() / 2]), roundi(_veiled), "sürüyor" if _game.client and _game.client.phase == MatchClient.Phase.PLAYING else "KOPTU"])
