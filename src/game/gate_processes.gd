class_name GateProcesses
extends RefCounted
## Dünya sürecinin açtığı kapı süreçleri (LaunchOptions --gates). Ölen kapı yeniden açılır; dünya
## kapanınca ya da ölünce kapılar hattın koptuğunu görüp kendileri kapanır.

## Gizli anahtar süreç listesinde görünmesin diye ortam değişkeniyle verilir.
const SECRET := "GAMEONESHOT_KAPI"
const RETRY_S := 2.0

var _hub: GateHub
var _options: LaunchOptions
## Kapı sırası -> süreç numarası; çalışmıyorsa 0.
var _pids: PackedInt32Array = []
var _next_try: PackedFloat64Array = []


func _init(options: LaunchOptions, hub: GateHub) -> void:
	_options = options
	_hub = hub
	_pids.resize(options.gates)
	_next_try.resize(options.gates)


func watch(now: float) -> void:
	for i in _pids.size():
		if _pids[i] != 0 and not OS.is_process_running(_pids[i]):
			push_warning("%d numaralı kapının süreci kapandı, yeniden açılıyor" % (_options.port + i))
			_pids[i] = 0
			_next_try[i] = now + RETRY_S
		if _pids[i] == 0 and now >= _next_try[i]:
			_next_try[i] = now + RETRY_S
			_pids[i] = maxi(0, _open(_options.port + i))


func _open(port: int) -> int:
	OS.set_environment(SECRET, _hub.secret.hex_encode())
	var pid := OS.create_process(OS.get_executable_path(), _engine_arguments() + PackedStringArray(["--", "--server",
			"--port=%d" % port, "--link=%d" % _hub.link_port(), "--max-players=%d" % ServerHost.max_players(_options),
			"--per-address=%d" % ServerHost.per_address(_options)]))
	OS.unset_environment(SECRET)
	return pid


## Oyunun nereden açıldığı: editörle proje klasörü, verildiyse paket, yoksa çalıştırılabilir dosyanın kendisi.
static func _engine_arguments() -> PackedStringArray:
	var found: PackedStringArray = ["--headless"]
	var given := OS.get_cmdline_args()
	var pack := given.find("--main-pack")
	if pack >= 0 and pack + 1 < given.size():
		found.append_array(["--main-pack", given[pack + 1]])
	elif OS.has_feature("editor"):
		found.append_array(["--path", ProjectSettings.globalize_path("res://")])
	return found
