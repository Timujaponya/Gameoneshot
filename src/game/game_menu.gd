class_name GameMenu
extends Control
## Oyundaki Esc menüsü: sürdür, tuşlar, ayarlar, giriş ekranı. Çevrimiçi dünya menü açıkken de akar.

signal resumed
signal help_asked
signal left

var settings := SettingsPanel.new()

var _box := GameWindow.new()
var _warning: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(_box)
	_box.build("Menü", GameWindow.Place.MIDDLE, Vector2(340, 0))
	_box.closed.connect(resumed.emit)
	var column := _box.body
	for entry: Array in [
		["Oyuna dön", func() -> void: resumed.emit()], ["Tuşlar", func() -> void: help_asked.emit()],
		["Ayarlar", _show_settings.bind(true)], ["Giriş ekranına dön", func() -> void: left.emit()],
	]:
		var made := UiKit.button(column, entry[0], entry[1])
		made.theme_type_variation = &"Big"
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_warning = UiKit.row_label(column, "", UiKit.WARN)
	settings.visible = false
	settings.closed.connect(_show_settings.bind(false))
	add_child(settings)
	resized.connect(_arrange)
	_arrange()


## warning: çıkmanın o anki bedeli; boşsa yazılmaz.
func open(warning: String = "") -> void:
	_warning.text = warning
	_warning.visible = warning != ""
	_show_settings(false)
	visible = true


func close() -> void:
	if settings.visible:
		settings.close()
	visible = false


func _arrange() -> void:
	for one: GameWindow in [_box, settings]:
		one.fit(Rect2(Vector2.ZERO, size).grow(-16))


func _show_settings(is_open: bool) -> void:
	_box.visible = not is_open
	if is_open:
		settings.open()
	else:
		settings.visible = false
