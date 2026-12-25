class_name Menu
extends Control
## Giriş ekranı: solda seçenekler, seçilenin ayrıntısı sağındaki pencerede, arkada MenuScene. Komut satırı seçeneği
## varsa ekran atlanır (LaunchOptions).

## Silmeden önce ikinci basış istenir.
const SURE := "Silinsin mi?"

static var _started := false

var _address := LineEdit.new()
var _password := LineEdit.new()
var _party: CheckBox
var _notice: Label
var _who := OptionButton.new()
var _column := VBoxContainer.new()
## Yan pencere -> onu açan düğme.
var _cards: Dictionary[GameWindow, Button] = {}
var _settings := SettingsPanel.new()
var _host_card := GameWindow.new()
var _join_card := GameWindow.new()
var _test_card := GameWindow.new()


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
	if not LaunchOptions.current.is_server:
		Music.ask(MusicBox.MENU)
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
		_show_card(_join_card)
		_address.grab_focus()
		return
	if options.is_code_wrong:
		_notice.text = "Sunucu kodu yanlış yazılmış. Biçimi: adres#kod"
		_show_card(_join_card)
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
	if DisplayServer.get_name() != "headless" and not LaunchOptions.current.is_server:
		add_child(MenuScene.new())
	# Yazıların arkası soldan sağa açılan gölge.
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0.03, 0.035, 0.04, 0.95))
	fade.gradient.set_color(1, Color(0.03, 0.035, 0.04, 0.0))
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.62

	_column.add_theme_constant_override("separation", 4)
	add_child(_column)
	var title := UiKit.label(_column, "Gameoneshot")
	title.theme_type_variation = &"GameTitle"
	UiKit.hint(_column, "Sürüm %s" % ProjectSettings.get_setting("application/config/version"))
	# CC BY 4.0 atfı (docs/ASSETS_TODO.md).
	UiKit.hint(_column, "Bazı modeller Meshy (meshy.ai) ile üretildi, CC BY 4.0.")
	var gap := Control.new()
	gap.custom_minimum_size.y = 2
	_column.add_child(gap)
	_add_big("Dünyanı kur ve oyna", _show_card.bind(_host_card), _host_card).grab_focus.call_deferred()
	_add_big("Sunucuya bağlan", _show_card.bind(_join_card), _join_card)
	_add_big("Antrenman", _open.bind(LaunchOptions.TRAINING_SCENE))
	_add_big("Test dünyası", _show_card.bind(_test_card), _test_card)
	_add_big("Ayarlar", _show_card.bind(_settings), _settings)
	_add_big("Çıkış", func() -> void: get_tree().quit())
	_notice = UiKit.row_label(_column, "", UiKit.WARN)
	_build_who()
	_build_host_card()
	_build_join_card()
	_build_test_card()
	add_child(_settings)
	for card in _cards:
		card.closed.connect(_show_card.bind(null))
	get_viewport().size_changed.connect(_arrange)
	_column.minimum_size_changed.connect(_arrange)
	_arrange()


func _build_who() -> void:
	UiKit.heading(_column, "Oynayan")
	for slot in range(1, LaunchOptions.SLOTS + 1):
		var last := Identity.last_name(slot)
		_who.add_item("%d. kişi%s" % [slot, ": " + last if last else ""])
	_who.selected = LaunchOptions.current.slot - 1
	_who.tooltip_text = "Bu bilgisayardaki her kişinin kendi karakteri vardır"
	_column.add_child(_who)


func _build_host_card() -> void:
	add_child(_host_card)
	_host_card.build("Dünyanı kur ve oyna", GameWindow.Place.MIDDLE, Vector2(420, 0))
	var column := _host_card.body
	UiKit.hint(column, "Dünya bu bilgisayarda kurulur ve kaydedilir. Arkadaşların adresinle bağlanır; tek başına da oynarsın.")
	_party = UiKit.check_box("Herkes aynı partide (dost ateşi bölgeye göre)")
	column.add_child(_party)
	_password.placeholder_text = "Sunucu parolası (isteğe bağlı)"
	_password.secret = true
	_password.max_length = 64
	column.add_child(_password)
	UiKit.hint(column, "Parola yazarsan yalnızca bilenler girer.")
	UiKit.primary(column, "Kur ve oyna", host).custom_minimum_size.y = 42


func _build_join_card() -> void:
	add_child(_join_card)
	_join_card.build("Sunucuya bağlan", GameWindow.Place.MIDDLE, Vector2(420, 0))
	var column := _join_card.body
	_address.placeholder_text = "Adres: 192.168.1.20 ya da adres#sunucu kodu"
	_address.text_submitted.connect(func(_text: String) -> void: join())
	column.add_child(_address)
	var password := LineEdit.new()
	password.placeholder_text = "Sunucu parolası (varsa)"
	password.secret = true
	password.max_length = 64
	# İki pencerede de aynı paroladır.
	password.text_changed.connect(func(text: String) -> void: _password.text = text)
	_join_card.visibility_changed.connect(func() -> void: password.text = _password.text)
	password.text_submitted.connect(func(_text: String) -> void: join())
	column.add_child(password)
	UiKit.hint(column, "Sunucuyu açan kişi adresi, varsa parolayı ve sunucu kodunu verir. Kod, doğru sunucuya bağlandığını kesinleştirir.")
	UiKit.primary(column, "Bağlan", join).custom_minimum_size.y = 42


func _build_test_card() -> void:
	add_child(_test_card)
	_test_card.build("Test dünyası", GameWindow.Place.MIDDLE, Vector2(420, 0))
	var column := _test_card.body
	UiKit.hint(column, "Hazır hesap ve [toggle_admin] ile açılan panel: eşya, seviye, yer, hava, düşman, olay. Öteki dünyalara dokunmaz.")
	UiKit.primary(column, "Aç", open_test.bind(false)).custom_minimum_size.y = 42
	var fresh := UiKit.button(column, "Baştan kur", func() -> void: pass)
	fresh.size_flags_vertical = SIZE_FILL
	fresh.tooltip_text = "Eski test dünyasını siler, yenisini açar"
	fresh.pressed.connect(func() -> void:
		if fresh.text == SURE:
			open_test(true)
		fresh.text = SURE)
	_test_card.visibility_changed.connect(func() -> void: fresh.text = "Baştan kur")


## Yan pencerelerden birini açar, ötekileri kapatır; açık olana basmak ya da null kapatır.
func _show_card(card: GameWindow) -> void:
	var is_opening := card != null and not card.visible
	for one: GameWindow in _cards:
		if one == _settings and one.visible:
			# Kapanışı kaydeder ve bu işlevi yeniden çağırır; önce gizlenir ki dönmesin.
			one.visible = false
			Settings.current.save_to(_settings.path)
		one.visible = one == card and is_opening
		_cards[one].set_pressed_no_signal(one.visible)
	if is_opening and card == _settings:
		_settings.open()
	_arrange()


func _arrange() -> void:
	var view := get_viewport_rect().size
	_column.size = Vector2(320, 0)
	_column.position = Vector2(roundf(view.x * 0.07), roundf((view.y - _column.size.y) * 0.5))
	var left := _column.position.x + _column.size.x + 32.0
	for card: GameWindow in _cards:
		var wide := minf(card.wish.x, view.x - left - 16.0)
		card.fit(Rect2(left, 16, wide, view.y - 32))


## Soldaki büyük seçenek. card verilirse düğme o pencere açıkken basılı durur.
func _add_big(text: String, action: Callable, card: GameWindow = null) -> Button:
	var made := UiKit.button(_column, text, action)
	made.theme_type_variation = &"Big"
	made.focus_mode = FOCUS_ALL
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if card:
		made.toggle_mode = true
		_cards[card] = made
	return made
