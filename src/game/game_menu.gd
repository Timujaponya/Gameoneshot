class_name GameMenu
extends Control
## Oyundaki Esc menüsü: sürdür, tuşlar, ayarlar, giriş ekranı. Çevrimiçi dünya menü açıkken de akar.

signal resumed
signal help_asked
signal left

var settings := SettingsPanel.new()

var _box := PanelContainer.new()
var _warning: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.add_theme_stylebox_override("panel", UiKit.panel_style())
	center.add_child(_box)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 280
	column.add_theme_constant_override("separation", 8)
	_box.add_child(column)
	UiKit.label(column, "Menü", UiKit.TITLE, 20)
	for entry: Array in [
		["Oyuna dön", func() -> void: resumed.emit()], ["Tuşlar", func() -> void: help_asked.emit()],
		["Ayarlar", _show_settings.bind(true)], ["Giriş ekranına dön", func() -> void: left.emit()],
	]:
		UiKit.button(column, entry[0], entry[1]).custom_minimum_size.y = 38
	_warning = UiKit.row_label(column, "", UiKit.WARN)
	settings.visible = false
	settings.closed.connect(_show_settings.bind(false))
	center.add_child(settings)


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


func _show_settings(is_open: bool) -> void:
	_box.visible = not is_open
	if is_open:
		settings.open()
	else:
		settings.visible = false
