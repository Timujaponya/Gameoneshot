class_name Menu
extends Control
## Giriş ekranı: antrenman, sunucu kurma, sunucuya bağlanma. Komut satırı seçeneği varsa
## ekran atlanır (LaunchOptions).

## Silmeden önce ikinci basış istenir.
const SURE := "Silinsin mi?"

static var _started := false

var _address := LineEdit.new()
var _password := LineEdit.new()
var _party := UiKit.check_box()
var _notice := Label.new()
var _who := OptionButton.new()
var _settings := SettingsPanel.new()


func _ready() -> void:
	_build()
	var default_port := int(Balance.num("net.port"))
	if not _started:
		_started = true
		LaunchOptions.current = LaunchOptions.parse(OS.get_cmdline_user_args(), default_port)
		var options := LaunchOptions.current
		if not options.is_server:
			Settings.current = Settings.load_from()
			Settings.current.apply(get_window())
		if options.is_server:
			_open(LaunchOptions.SERVER_SCENE)
		elif options.is_host or options.address:
			_open(LaunchOptions.ONLINE_SCENE)
	_address.text = LaunchOptions.current.address
	_password.text = LaunchOptions.current.server_password
	_notice.text = LaunchOptions.current.notice


func host() -> void:
	var options := _fresh_options()
	options.is_host = true
	options.world = LaunchOptions.DEFAULT_WORLD
	options.same_party = _party.button_pressed
	_open(LaunchOptions.ONLINE_SCENE)


## Her şeyin denenebildiği ayrı dünya; öteki dünyaların kaydına dokunmaz (V-106).
func open_test(is_fresh: bool) -> void:
	var options := _fresh_options()
	options.be_test()
	options.is_reset = is_fresh
	_open(LaunchOptions.ONLINE_SCENE)


func join() -> void:
	var options := _fresh_options()
	options.set_address(_address.text)
	if options.address.is_empty():
		_notice.text = "Önce sunucunun adresini yaz. Aynı bilgisayar için 127.0.0.1"
		_address.grab_focus()
		return
	if options.is_code_wrong:
		_notice.text = "Sunucu kodu yanlış yazılmış. Biçimi: adres#kod"
		_address.grab_focus()
		return
	_open(LaunchOptions.ONLINE_SCENE)


## Kötü bağlantı benzetimi komut satırından gelir ve menüde kaybolmaz.
func _fresh_options() -> LaunchOptions:
	var old := LaunchOptions.current
	var options := LaunchOptions.new()
	options.port = int(Balance.num("net.port"))
	options.lag_ms = old.lag_ms
	options.jitter_ms = old.jitter_ms
	options.loss_percent = old.loss_percent
	options.profile = LaunchOptions.DEFAULT_PROFILE
	options.server_password = _password.text
	options.slot = _who.selected + 1
	LaunchOptions.current = options
	return options


func _open(scene: String) -> void:
	get_tree().change_scene_to_file.call_deferred(scene)


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.055, 0.067, 0.078)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	var title := Label.new()
	title.text = "Gameoneshot"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	column.add_child(title)
	_add_button(column, "Antrenman", _open.bind(LaunchOptions.TRAINING_SCENE)).grab_focus.call_deferred()
	var tests := HBoxContainer.new()
	column.add_child(tests)
	var test := _add_button(tests, "Test dünyası", open_test.bind(false))
	test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test.tooltip_text = Keybinds.fill("Hazır hesap ve [toggle_admin] ile açılan panel: eşya, seviye, yer, hava, düşman, olay. Öteki dünyalara dokunmaz")
	var fresh := _add_button(tests, "Baştan kur", func() -> void: pass)
	fresh.tooltip_text = "Eski test dünyasını siler, yenisini açar"
	fresh.pressed.connect(func() -> void:
		if fresh.text == SURE:
			open_test(true)
		fresh.text = SURE)
	column.add_child(HSeparator.new())
	var line := HBoxContainer.new()
	column.add_child(line)
	UiKit.row_label(line, "Oynayan")
	for slot in range(1, LaunchOptions.SLOTS + 1):
		var last := Identity.last_name(slot)
		_who.add_item("%d. kişi%s" % [slot, ": " + last if last else ""])
	_who.selected = LaunchOptions.current.slot - 1
	_who.tooltip_text = "Bu bilgisayardaki her kişinin kendi karakteri vardır"
	line.add_child(_who)
	_password.placeholder_text = "Sunucu parolası (isteğe bağlı)"
	_password.tooltip_text = "Kurarken yazarsan yalnızca bilenler girer. Bağlanırken sunucuyu açanın verdiğini yaz"
	_password.secret = true
	_password.max_length = 64
	column.add_child(_password)
	_add_button(column, "Sunucu kur ve oyna", host)
	_party.text = "Herkes aynı partide (dost ateşi bölgeye göre)"
	column.add_child(_party)
	column.add_child(HSeparator.new())
	_address.placeholder_text = "Adres: 192.168.1.20 ya da adres#sunucu kodu"
	_address.text_submitted.connect(func(_text: String) -> void: join())
	column.add_child(_address)
	_add_button(column, "Bağlan", join)
	column.add_child(HSeparator.new())
	_add_button(column, "Ayarlar", func() -> void:
		column.visible = false
		_settings.open())
	_add_button(column, "Çıkış", func() -> void: get_tree().quit())
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_color", Color(0.9, 0.7, 0.45))
	column.add_child(_notice)
	_settings.visible = false
	_settings.closed.connect(func() -> void: column.visible = true)
	center.add_child(_settings)


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	parent.add_child(button)
	return button
