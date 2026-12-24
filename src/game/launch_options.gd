class_name LaunchOptions
extends RefCounted
## Komut satırı seçenekleri ve menüden oyuna taşınan seçimler. "--" işaretinden sonra yazılır:
##   --server             ekransız sunucu (motorun --headless seçeneğiyle)
##   --host               sunucu kur ve aynı pencerede oyna
##   --connect=ADRES      sunucuya bağlan; ADRES#SUNUCU-KODU yazılırsa ilk bağlanışta da yalnızca o sunucuya
##   --password=...       sunucunun parolası: kurarken koyar, bağlanırken yollar. Süreç listesinde görünür; ortak
##                        bilgisayarda yerine GAMEONESHOT_PAROLA ortam değişkenini kullan
##   --gates=3            ekransız sunucu, oyuncuları bu kadar ayrı kapı süreciyle karşılar: --port ve ardından gelen
##                        numaralar. Hepsi aynı dünyaya açılır; güvenlik duvarında hepsi açık olmalıdır
##   --max-players=32     bu sunucunun oyuncu sınırı; --per-address=8 aynı ağ adresinden en çok bağlantı
##   --port=24555  --party (herkes aynı partide)
##   --map=atlas|world|vale|training  dünya (verilmezse bu), eski dört bölgeli dünya, yalnız eski Kül Vadisi ya da küçük
##                        dövüş alanı; atlas dışındakiler --world ile ad verilmedikçe kaydedilmez
##   --zone=green|yellow|red|black  tek bölgeli haritanın (vale, training) risk bölgesi
##   --world=ad           kalıcı dünyanın adı; --world= (boş) kaydetmez. Verilmezse "kul-vadisi". Eski haritanın kaydı
##                        yeni haritaya taşınır, eskisi .eski-harita adıyla durur
##   --repair             ortası bozulmuş dünya kaydını, bozulmadan önceki son sağlam hâliyle açar
##   --profile=ad         kaydedilen karakter; aynı bilgisayarda ikinci oyuncu için
##   --weather=storm      havayı sabitler (clear, overcast, fog, rain, storm, dust, ash); --season=winter takvimi o mevsime alır.
##                        Deneme içindir; --season kayıtlı dünyada kalıcıdır
##   --event=raid         ilk oyuncu girince bu dünya olayı başlar (drake, raid, shortage, tower); deneme içindir
##   --test               test dünyası: ayrı kayıt, hazır hesap ve admin paneli (F10). Kendi bilgisayarında kurulur; --world= ile
##                        kaydedilmez, başka dünya adı verilemez. --test --reset önce eski test dünyasını siler
##   --slot=2             aynı bilgisayardaki ikinci kişinin karakteri (menüdeki "Oynayan")
##   --name=Ada           yeni karakterin adı; yaratım ekranı açılmaz. Bot ad verilmezse kendine ad uydurur
##   --moderators=1,4     serbest işlerin şikâyetine karar verebilen oyuncu numaraları (sunucuyu açan belirler)
##   --lag=100 --jitter=20 --loss=2   kötü bağlantı benzetimi: gidiş dönüş ms, ms, yüzde
##   --bot                karakteri kendi başına oynatır (deneme için); --bot=trader toplar, üretir, satar
##   --class=mage         yeni karakterin sınıfı (warrior, ranger, mage, cleric, rogue, summoner, artificer)
##   --quit-after-s=30    süre dolunca özet yazıp kapan (deneme için)

const MENU_SCENE := "res://scenes/menu.tscn"
const TRAINING_SCENE := "res://scenes/main.tscn"
const ONLINE_SCENE := "res://scenes/online.tscn"
const SERVER_SCENE := "res://scenes/server.tscn"

const MAPS: Dictionary[String, RegionLayouts.Map] = {
	"world": RegionLayouts.Map.WORLD, "vale": RegionLayouts.Map.VALE, "training": RegionLayouts.Map.TRAINING,
	"atlas": RegionLayouts.Map.ATLAS,
}
const DEFAULT_WORLD := "kul-vadisi"
const TEST_WORLD := "test-dunyasi"
const TEST_NAME := "Deneme"
const DEFAULT_PROFILE := "oyuncu"
## Bir bilgisayarda kaç kişinin ayrı karakteri olabilir.
const SLOTS := 4
const MAX_GATES := 16

static var current := LaunchOptions.new()

var is_server := false
var is_host := false
## Admin paneli olan test dünyası; her zaman bu pencerede kurulur.
var is_test := false
var is_reset := false
## Ayrı süreçteki kapılar; 0 ise oyuncular doğrudan dünya sürecine bağlanır.
var gates := 0
## Bu süreç bir kapıysa dünya sürecinin yerel hattı; değilse 0. Bunu yalnızca dünya süreci yazar.
var link_port := 0
## 0 ise data/balance/net.json'daki sınır.
var max_players := 0
var per_address := 0
var address := ""
var port := 0
## Adresle birlikte yazılan sunucu kodu (ServerKey.code) ya da boş. is_code_wrong: yazılmış ama okunamıyor.
var server_code := ""
var is_code_wrong := false
var server_password := ""
var zone := "yellow"
var map := RegionLayouts.Map.ATLAS
var same_party := false
## Climate.Kind ve Climate.Season; verilmezse Climate.FREE.
var weather := Climate.FREE
var season := Climate.FREE
## WorldEvents.Kind; verilmezse -1.
var event := -1
var lag_ms := 0.0
var jitter_ms := 0.0
var loss_percent := 0.0
## Boşsa dünya kaydedilmez.
var world := ""
var is_repairing := false
## Boşsa karakter hatırlanmaz; her bağlantı yeni oyuncudur.
var profile := ""
## Aynı bilgisayardaki kaçıncı kişi, 1'den başlar.
var slot := 1
## Doluysa yeni karakter bu adla kendiliğinden yaratılır.
var character_name := ""
var is_bot := false
var is_trader := false
## AbilityBook.paths anahtarı; boşsa oyuncu panelden seçer.
var path := ""
var moderators: PackedInt32Array = []
var quit_after_s := 0.0
## Menüde gösterilecek son durum ("Bağlantı kurulamadı" gibi).
var notice := ""


static func parse(args: PackedStringArray, default_port: int) -> LaunchOptions:
	var options := LaunchOptions.new()
	options.port = default_port
	options.profile = DEFAULT_PROFILE
	options.server_password = OS.get_environment("GAMEONESHOT_PAROLA")
	var world_name: Variant = null
	for arg in args:
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		match arg.get_slice("=", 0):
			"--server":
				options.is_server = true
			"--gates":
				options.gates = clampi(value.to_int(), 0, MAX_GATES)
			"--link":
				options.link_port = clampi(value.to_int(), 1, 65535)
			"--max-players":
				options.max_players = maxi(1, value.to_int())
			"--per-address":
				options.per_address = maxi(1, value.to_int())
			"--host":
				options.is_host = true
			"--connect":
				options.set_address(value)
			"--port":
				options.port = clampi(value.to_int(), 1, 65535)
			"--password":
				options.server_password = arg.trim_prefix("--password=")
			"--zone":
				if RiskZones.KEYS.has(value):
					options.zone = value
				else:
					push_error("Bilinmeyen bölge: %s" % value)
			"--map":
				if MAPS.has(value):
					options.map = MAPS[value]
				else:
					push_error("Bilinmeyen harita: %s" % value)
			"--weather":
				options.weather = Climate.KINDS.find(value)
				if options.weather < 0:
					push_error("Bilinmeyen hava: %s" % value)
			"--season":
				options.season = Climate.SEASONS.find(value)
				if options.season < 0:
					push_error("Bilinmeyen mevsim: %s" % value)
			"--event":
				options.event = WorldEvents.KEYS.find(value)
				if options.event < 0:
					push_error("Bilinmeyen olay: %s" % value)
			"--world":
				world_name = value.validate_filename()
			"--repair":
				options.is_repairing = true
			"--profile":
				options.profile = value.validate_filename()
			"--test":
				options.is_test = true
			"--reset":
				options.is_reset = true
			"--slot":
				options.slot = clampi(value.to_int(), 1, SLOTS)
			"--name":
				options.character_name = CharacterSheet.clean_name(value)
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
				options.is_trader = value == "trader"
			"--moderators":
				for number in value.split(",", false):
					options.moderators.append(number.to_int())
			"--class":
				options.path = value
			"--quit-after-s":
				options.quit_after_s = value.to_float()
	options.world = world_name if world_name != null else (DEFAULT_WORLD if options.map == RegionLayouts.Map.ATLAS else "")
	if options.is_test:
		options.be_test(options.world.is_empty())
	return options


## Test dünyası olağan dünyayla ne kaydı ne hesabı paylaşır.
func be_test(is_forgotten: bool = false) -> void:
	is_test = true
	is_server = false
	is_host = true
	address = ""
	server_password = ""
	map = RegionLayouts.Map.ATLAS
	world = "" if is_forgotten else TEST_WORLD
	if character_name.is_empty():
		character_name = TEST_NAME if slot == 1 else "%s %s" % [TEST_NAME, char(64 + slot)]


## Kayıt dosyasının yolu; dünya kaydedilmiyorsa boş.
func save_path() -> String:
	return "user://dunyalar/%s%s" % [world, WorldStore.ENDING] if world else ""


## "adres" ya da "adres:kapı"; ardından "#sunucu kodu" gelebilir.
func set_address(text: String) -> void:
	address = text.get_slice("#", 0).strip_edges()
	server_code = ServerPin.clean_code(text.get_slice("#", 1)) if text.contains("#") else ""
	is_code_wrong = text.contains("#") and server_code.is_empty()
	if address.count(":") == 1:
		port = clampi(address.get_slice(":", 1).to_int(), 1, 65535)
		address = address.get_slice(":", 0)


func has_bad_link() -> bool:
	return lag_ms > 0.0 or jitter_ms > 0.0 or loss_percent > 0.0
