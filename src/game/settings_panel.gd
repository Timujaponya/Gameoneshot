class_name SettingsPanel
extends PanelContainer
## Ayar ekranı: ses, görüntü, oynanış, tuşlar. Değişiklik hemen uygulanır; ekran kapanınca dosyaya yazılır.
## Giriş ekranında ve oyundaki Esc menüsünde aynı panel açılır.

signal closed

const SIZE := Vector2(620, 440)
const TITLE_WIDTH := 210.0

## Testler oyuncunun dosyasına dokunmasın diye değiştirilebilir.
var path := Settings.PATH

var _tabs := TabContainer.new()
var _keys := VBoxContainer.new()
var _note: Label
## Yeni tuşu beklenen iş ve yuvası; beklenmiyorsa iş boştur.
var _asked := &""
var _asked_slot := 0


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	UiKit.label(column, "Ayarlar", UiKit.TITLE, 20)
	_tabs.custom_minimum_size = SIZE
	_tabs.tab_focus_mode = Control.FOCUS_NONE
	_tabs.tab_changed.connect(func(_tab: int) -> void: _stop_asking())
	column.add_child(_tabs)
	_note = UiKit.row_label(column, "", UiKit.DIM)
	_note.custom_minimum_size.y = 20
	var line := UiKit.row(column)
	UiKit.button(line, "Bu sekmeyi varsayılana döndür", _reset_tab)
	UiKit.row_label(line, "")
	UiKit.button(line, "Kapat", close).custom_minimum_size.x = 120
	_fill()


func open() -> void:
	visible = true
	_note.text = ""


func close() -> void:
	_stop_asking()
	Settings.current.save_to(path)
	visible = false
	closed.emit()


## Yeni tuş beklenirken basılan ilk tuş ya da düğme odur; Esc vazgeçirir, boş yuva için Delete.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _asked == &"":
		if event.is_action_pressed(Keybinds.MENU):
			get_viewport().set_input_as_handled()
			close()
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var code := Keybinds.code_of(event)
	if code == KEY_ESCAPE:
		_stop_asking()
		_note.text = "Tuş değişmedi."
		return
	take(Keybinds.NONE if code == KEY_DELETE else code)


## Beklenen işe tuşu verir ve kimin tuşunun değiştiğini söyler.
func take(code: int) -> void:
	var action := _asked
	var others := Keybinds.bind(action, _asked_slot, code)
	var said: PackedStringArray = ["%s: %s." % [Keybinds.title_of(action), Keybinds.key(action)]]
	for other in others:
		said.append("%s artık: %s." % [Keybinds.title_of(other), Keybinds.key(other)])
	_stop_asking()
	_note.text = " ".join(said)


func _ask(action: StringName, slot: int) -> void:
	_asked = action
	_asked_slot = slot
	_note.text = "%s için bir tuşa ya da fare düğmesine bas. Esc: vazgeç, Delete: boş bırak." % Keybinds.title_of(action)
	_list_keys()


func _stop_asking() -> void:
	_asked = &""
	_list_keys()


func _reset_tab() -> void:
	var tab := _tabs.current_tab
	if tab == 3:
		Keybinds.reset()
	else:
		var fresh := Settings.new()
		for field in Settings.FIELDS:
			if Settings.FIELDS[field][0] == ["ses", "goruntu", "oynanis"][tab]:
				Settings.current.set(field, fresh.get(field))
		Settings.current.apply(get_window())
	_fill()
	_tabs.current_tab = tab
	_note.text = "Varsayılana döndü."


func _fill() -> void:
	UiKit.clear(_tabs)
	_keys = VBoxContainer.new()
	var page := _page("Ses")
	_slider(page, "Genel", &"master", 0.05, _percent)
	_slider(page, "Dövüş ve efektler", &"effects", 0.05, _percent)
	_slider(page, "İnsan sesleri", &"voices", 0.05, _percent)
	_slider(page, "Hava, ateş ve çevre", &"ambience", 0.05, _percent)
	_check(page, "Pencere arkadayken sustur", &"is_quiet_away")
	page = _page("Görüntü")
	_choice(page, "Ekran", &"screen", ["Pencere", "Kenarlıksız tam ekran", "Tam ekran"], [0, 1, 2])
	_check(page, "Dikey eşitleme (yırtılmayı önler)", &"is_synced")
	_choice(page, "Kare sınırı", &"frame_limit", Settings.FRAME_LIMITS.map(func(one: int) -> String: return "%d" % one if one else "Sınırsız"),
			Settings.FRAME_LIMITS)
	_slider(page, "Dünya çözünürlüğü", &"sharpness", 0.05, _percent)
	_choice(page, "Gölgeler", &"shadows", ["Kapalı", "Düşük", "Orta", "Yüksek"], [0, 1, 2, 3])
	_choice(page, "Kenar yumuşatma", &"smoothing", ["Kapalı", "2x", "4x"], [0, 1, 2])
	_slider(page, "Parlaklık", &"brightness", 0.05, _percent)
	_slider(page, "Arayüz boyu", &"ui_scale", 0.05, _percent)
	UiKit.row_label(page, "Oyun yavaşsa önce gölgeleri, sonra dünya çözünürlüğünü düşür.", UiKit.DIM)
	page = _page("Oynanış")
	_slider(page, "Fare hızı (üçüncü şahıs)", &"mouse_speed", 0.05, _percent)
	_check(page, "Dikey bakışı ters çevir", &"is_look_flipped")
	_slider(page, "Ekran sarsıntısı", &"shake", 0.1, _percent)
	_check(page, "İlk adımları göster (yeni karakterde)", &"is_guided")
	page = _page("Tuşlar")
	page.add_child(_keys)
	_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_keys()


func _list_keys() -> void:
	UiKit.clear(_keys)
	for group in Keybinds.GROUPS:
		UiKit.label(_keys, group, UiKit.TITLE)
		for entry: Array in Keybinds.GROUPS[group]:
			var action: StringName = entry[0]
			var line := UiKit.row(_keys)
			UiKit.row_label(line, entry[1])
			var slots := Keybinds.slots_of(action)
			for slot in 2:
				var is_asked := _asked == action and _asked_slot == slot
				var made := UiKit.button(line, "bas..." if is_asked else Keybinds.name_of(slots[slot]), _ask.bind(action, slot))
				made.custom_minimum_size.x = 130
				if slots[slot] == Keybinds.NONE and not is_asked:
					made.add_theme_color_override("font_color", UiKit.DIM)


func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	scroll.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)
	return page


func _change(field: StringName, value: Variant) -> void:
	Settings.current.change(field, value, get_window())


func _slider(page: Control, title: String, field: StringName, step: float, words: Callable) -> void:
	var line := UiKit.row(page)
	UiKit.label(line, title).custom_minimum_size.x = TITLE_WIDTH
	var slider := HSlider.new()
	slider.min_value = Settings.FIELDS[field][1]
	slider.max_value = Settings.FIELDS[field][2]
	slider.step = step
	slider.value = Settings.current.get(field)
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.name = field
	line.add_child(slider)
	var number := UiKit.label(line, words.call(slider.value), UiKit.DIM)
	number.custom_minimum_size.x = 56
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if field == &"ui_scale":
		# Sürüklerken panel büyüyüp kaydırağı elden kaçırmasın.
		slider.drag_ended.connect(func(_is_moved: bool) -> void: _change(field, slider.value))
		slider.value_changed.connect(func(value: float) -> void: number.text = words.call(value))
		return
	slider.value_changed.connect(func(value: float) -> void:
		number.text = words.call(value)
		_change(field, value))


func _check(page: Control, title: String, field: StringName) -> void:
	var box := UiKit.check_box()
	box.text = title
	box.button_pressed = Settings.current.get(field)
	box.focus_mode = Control.FOCUS_NONE
	box.add_theme_font_size_override("font_size", 14)
	box.toggled.connect(func(is_on: bool) -> void: _change(field, is_on))
	page.add_child(box)


func _choice(page: Control, title: String, field: StringName, names: Array, values: Array) -> void:
	var line := UiKit.row(page)
	UiKit.label(line, title).custom_minimum_size.x = TITLE_WIDTH
	var box := OptionButton.new()
	for one: String in names:
		box.add_item(one)
	box.selected = maxi(0, values.find(Settings.current.get(field)))
	box.focus_mode = Control.FOCUS_NONE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_font_size_override("font_size", 13)
	box.item_selected.connect(func(index: int) -> void: _change(field, values[index]))
	line.add_child(box)


static func _percent(value: float) -> String:
	return "%%%d" % roundi(value * 100.0)
