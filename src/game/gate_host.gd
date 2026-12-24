class_name GateHost
extends Node
## Kapı süreci: GateKeeper'ı döngüye bağlar. ServerHost yerine çalışır (LaunchOptions.link_port).

## Paket dünya adımını beklemesin diye 60 Hz'den sık döner.
const RATE := 250

var _keeper: GateKeeper


func _ready() -> void:
	Engine.max_fps = RATE
	var options := LaunchOptions.current
	var secret := OS.get_environment(GateProcesses.SECRET).hex_decode()
	OS.unset_environment(GateProcesses.SECRET)
	var key := ServerKey.open()
	var outside := ServerHost.listen(options, key) if key else null
	var stream := StreamPeerTCP.new()
	if outside == null or stream.connect_to_host(GateHub.HOST, options.link_port) != OK:
		push_error("%d numaralı kapı açılamadı. Başka bir sunucu çalışıyor olabilir." % options.port)
		get_tree().quit(1)
		return
	stream.set_no_delay(true)
	_keeper = GateKeeper.new(outside, GateLink.new(stream), options.port, secret)


func _process(_delta: float) -> void:
	if _keeper and not _keeper.step(Time.get_ticks_usec() / 1000000.0):
		_keeper.close()
		_keeper = null
		get_tree().quit()


func _exit_tree() -> void:
	if _keeper:
		_keeper.close()
