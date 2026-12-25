class_name Settings
extends RefCounted
## Oyuncunun bu bilgisayardaki tercihleri: ses, görüntü, oynanış, tuşlar. Kurallara dokunmaz ve sunucuya gitmez.
## Okuyan kod Settings.current kullanır; anında uygulanması gerekenler changed işaretini dinler.

signal changed

enum Screen { WINDOW, BORDERLESS, FULL }

const PATH := "user://ayarlar.cfg"
const KEYS_SECTION := "tuslar"
const SHADOW_SIZES: Array[int] = [0, 1024, 2048, 4096]
const FRAME_LIMITS: Array[int] = [0, 30, 60, 120, 144, 240]
## Ad -> [dosyadaki bölüm, en az, en çok]. Doğru/yanlış olanların sınırı yoktur.
const FIELDS: Dictionary[StringName, Array] = {
	&"master": ["ses", 0.0, 1.0], &"effects": ["ses", 0.0, 1.0], &"voices": ["ses", 0.0, 1.0], &"ambience": ["ses", 0.0, 1.0],
	&"music": ["ses", 0.0, 1.0],
	&"is_quiet_away": ["ses"],
	&"screen": ["goruntu", 0, 2], &"is_synced": ["goruntu"], &"frame_limit": ["goruntu", 0, 240],
	&"quality": ["goruntu", 0, 3], &"sharpness": ["goruntu", 0.5, 1.0], &"shadows": ["goruntu", 0, 3], &"smoothing": ["goruntu", 0, 2],
	&"brightness": ["goruntu", 0.8, 1.4], &"ui_scale": ["goruntu", 0.8, 1.25],
	&"mouse_speed": ["oynanis", 0.2, 3.0], &"is_look_flipped": ["oynanis"], &"shake": ["oynanis", 0.0, 1.0],
	&"is_guided": ["oynanis"],
}
const BUSES: Dictionary[StringName, StringName] = {
	&"master": &"Master", &"effects": &"Effects", &"voices": &"Voices", &"ambience": &"Ambience", &"music": &"Music",
}

static var current := Settings.new()

var master := 0.8
var effects := 1.0
var voices := 1.0
var ambience := 1.0
## Adım sesini bastırmasın diye ötekilerden kısık başlar.
var music := 0.7
## Pencere arkadayken ses kesilir.
var is_quiet_away := false
var screen := Screen.WINDOW
var is_synced := true
## Saniyede en çok kare; 0 sınırsız.
var frame_limit := 0
## Görünümün zenginliği: 0 sade, 1 orta, 2 yüksek, 3 en yüksek (RichLook). Görüş uzaklığı hepsinde aynıdır.
var quality := fitting_quality(RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_name())
## Dünyanın çizildiği çözünürlüğün ekrana oranı; yazılar etkilenmez.
var sharpness := 1.0
## SHADOW_SIZES sırası.
var shadows := 3
## Kenar yumuşatma: Viewport.MSAA değerleri.
var smoothing := 1
var brightness := 1.0
var ui_scale := 1.0
## Üçüncü şahısta fare hızının çarpanı.
var mouse_speed := 1.0
var is_look_flipped := false
var shake := 1.0
## Yeni oyuncuya sıradaki işi gösterir (B19 İlk otuz dakika).
var is_guided := true


## Dosyayı okur; bozuk ya da sınır dışı değerin yerine varsayılan geçer.
static func load_from(path: String = PATH) -> Settings:
	var made := Settings.new()
	var file := ConfigFile.new()
	if FileAccess.file_exists(path) and file.load(path) == OK:
		for field in FIELDS:
			var rule := FIELDS[field]
			var value: Variant = file.get_value(rule[0], field, made.get(field))
			if typeof(value) != typeof(made.get(field)):
				continue
			if value is float and not is_finite(value):
				continue
			made.set(field, clamp(value, rule[1], rule[2]) if rule.size() == 3 else value)
	var keys := {}
	if file.has_section(KEYS_SECTION):
		for action in file.get_section_keys(KEYS_SECTION):
			keys[action] = file.get_value(KEYS_SECTION, action)
	Keybinds.restore(keys)
	return made


func save_to(path: String = PATH) -> void:
	var file := ConfigFile.new()
	for field in FIELDS:
		file.set_value(FIELDS[field][0], field, get(field))
	var keys := Keybinds.changed()
	for action in keys:
		file.set_value(KEYS_SECTION, action, keys[action])
	if file.save(path) != OK:
		push_warning("Ayarlar kaydedilemedi: %s" % path)


func change(field: StringName, value: Variant, window: Window) -> void:
	set(field, value)
	apply(window)


## Tuşlar dışındaki her şeyi varsayılana döndürür.
func reset(window: Window) -> void:
	var fresh := Settings.new()
	for field in FIELDS:
		set(field, fresh.get(field))
	apply(window)


func apply(window: Window) -> void:
	for field in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[field])
		var loudness: float = get(field)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(loudness, 0.0001)))
		AudioServer.set_bus_mute(bus, loudness <= 0.0)
	Engine.max_fps = frame_limit
	window.scaling_3d_scale = sharpness
	window.msaa_3d = smoothing as Viewport.MSAA
	window.content_scale_factor = ui_scale
	if DisplayServer.get_name() != "headless":
		_apply_screen(window)
	changed.emit()


## Arkadaki pencere istenirse susar; öne gelince önceki düzeye döner.
func hear(is_in_front: bool) -> void:
	AudioServer.set_bus_mute(0, master <= 0.0 or (is_quiet_away and not is_in_front))


func _apply_screen(window: Window) -> void:
	var wanted: Window.Mode = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][screen]
	var is_windowed := window.mode != Window.MODE_FULLSCREEN and window.mode != Window.MODE_EXCLUSIVE_FULLSCREEN
	# Büyütülmüş pencere de penceredir; ona dokunulmaz.
	if window.mode != wanted and not (wanted == Window.MODE_WINDOWED and is_windowed):
		window.mode = wanted
	var sync := DisplayServer.VSYNC_ENABLED if is_synced else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync:
		DisplayServer.window_set_vsync_mode(sync)
	if shadows > 0:
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZES[shadows], true)


## İlk açılışta ekran kartına uyan kalite; oyuncu ayarlardan değiştirir. Yüksek yalnızca yeni nesil kartta seçilir: eski ayrı
## kart ölçülmedi, ortanın yükü yükseğin yaklaşık yarısıdır (V-114).
static func fitting_quality(adapter: RenderingDevice.DeviceType, card: String) -> int:
	match adapter:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return 2 if card.contains("RTX") or card.contains("RX 6") or card.contains("RX 7") or card.contains("RX 9") else 1
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU:
			return 1
	return 0


## Güneşin gölgesi ve parlaklık; sahne her değişiklikte çağırır.
func apply_to_stage(sun: DirectionalLight3D, environment: Environment) -> void:
	sun.shadow_enabled = shadows > 0
	environment.adjustment_enabled = quality > 0 or brightness != 1.0
	environment.adjustment_brightness = brightness
