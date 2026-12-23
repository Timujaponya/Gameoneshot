class_name LaunchOptions
extends RefCounted
## Komut satırı seçenekleri ve menüden oyuna taşınan seçimler. "--" işaretinden sonra yazılır:
##   --server             ekransız sunucu (motorun --headless seçeneğiyle)
##   --host               sunucu kur ve aynı pencerede oyna
##   --connect=ADRES      sunucuya bağlan
##   --port=24555  --zone=green|yellow|red|black  --party (herkes aynı partide)
##   --map=vale|training  Kül Vadisi ya da küçük dövüş alanı
##   --lag=100 --jitter=20 --loss=2   kötü bağlantı benzetimi: gidiş dönüş ms, ms, yüzde
##   --bot                karakteri kendi başına oynatır (deneme için)
##   --quit-after-s=30    süre dolunca özet yazıp kapan (deneme için)

const MENU_SCENE := "res://scenes/menu.tscn"
const TRAINING_SCENE := "res://scenes/main.tscn"
const ONLINE_SCENE := "res://scenes/online.tscn"
const SERVER_SCENE := "res://scenes/server.tscn"

static var current := LaunchOptions.new()

var is_server := false
var is_host := false
var address := ""
var port := 0
var zone := "yellow"
var map := RegionLayouts.Map.VALE
var same_party := false
var lag_ms := 0.0
var jitter_ms := 0.0
var loss_percent := 0.0
var is_bot := false
var quit_after_s := 0.0
## Menüde gösterilecek son durum ("Bağlantı kurulamadı" gibi).
var notice := ""


static func parse(args: PackedStringArray, default_port: int) -> LaunchOptions:
	var options := LaunchOptions.new()
	options.port = default_port
	for arg in args:
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		match arg.get_slice("=", 0):
			"--server":
				options.is_server = true
			"--host":
				options.is_host = true
			"--connect":
				options.set_address(value)
			"--port":
				options.port = clampi(value.to_int(), 1, 65535)
			"--zone":
				if GameWorld.ZONES.has(value):
					options.zone = value
				else:
					push_error("Bilinmeyen bölge: %s" % value)
			"--map":
				if value == "training" or value == "vale":
					options.map = RegionLayouts.Map.TRAINING if value == "training" else RegionLayouts.Map.VALE
				else:
					push_error("Bilinmeyen harita: %s" % value)
			"--party":
				options.same_party = true
			"--lag":
				options.lag_ms = maxf(0.0, value.to_float())
			"--jitter":
				options.jitter_ms = maxf(0.0, value.to_float())
			"--loss":
				options.loss_percent = clampf(value.to_float(), 0.0, 90.0)
			"--bot":
				options.is_bot = true
			"--quit-after-s":
				options.quit_after_s = value.to_float()
	return options


## "adres" ya da "adres:kapı".
func set_address(text: String) -> void:
	address = text.strip_edges()
	if address.count(":") == 1:
		port = clampi(address.get_slice(":", 1).to_int(), 1, 65535)
		address = address.get_slice(":", 0)


func has_bad_link() -> bool:
	return lag_ms > 0.0 or jitter_ms > 0.0 or loss_percent > 0.0
