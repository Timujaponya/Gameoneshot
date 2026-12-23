class_name InventoryPanel
extends PanelContainer
## Çanta ve kuşanılanlar (I). İsteği yalnızca bildirir; sonucu sunucu söyler. Izgara Aşama 4'te gelir (B19).

signal asked(op: GameWorld.Op, bag_index: int)

const SLOT_NAMES: Array[String] = ["Silah", "Baş", "Gövde", "Kollar", "Bacaklar"]

var _worn := VBoxContainer.new()
var _bag := VBoxContainer.new()
var _title := Label.new()


func _ready() -> void:
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.05, 0.86)
	style.border_color = Color(0.36, 0.28, 0.18)
	style.set_border_width_all(1)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(430, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_add_text(column, "Kuşanılan", Color(0.75, 0.66, 0.48))
	column.add_child(_worn)
	column.add_child(HSeparator.new())
	_title.add_theme_color_override("font_color", Color(0.75, 0.66, 0.48))
	column.add_child(_title)
	column.add_child(_bag)
	_add_text(column, "Ölünce çantanın tamamı cesedinde kalır. Savaşta kuşanılmaz.", Color(0.6, 0.58, 0.52))


func show_belongings(belongings: NetMessages.Belongings, bag_size: int) -> void:
	for box: Node in [_worn, _bag]:
		for child in box.get_children():
			child.queue_free()
	for slot in belongings.worn.size():
		_add_text(_worn, "%s:  %s" % [SLOT_NAMES[slot], _describe(belongings.worn[slot])], Color(0.82, 0.8, 0.74))
	_title.text = "Çanta %d/%d" % [belongings.bag.size(), bag_size]
	for i in belongings.bag.size():
		var item := belongings.bag[i]
		var row := HBoxContainer.new()
		_add_text(row, _describe(item), Color(0.82, 0.8, 0.74)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if item.def.is_wearable():
			_add_button(row, "Kuşan", GameWorld.Op.WEAR, i)
		elif item.def.heals_wound > 0.0:
			_add_button(row, "Kullan", GameWorld.Op.USE, i)
		_add_button(row, "Bırak", GameWorld.Op.DROP, i)
		_bag.add_child(row)


static func _describe(item: Item) -> String:
	if item == null:
		return "boş"
	return item.def.name + ("  %%%d" % roundi(item.durability * 100.0) if item.def.is_wearable() else "")


func _add_text(parent: Node, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_button(parent: Node, text: String, op: GameWorld.Op, index: int) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(func() -> void: asked.emit(op, index))
	parent.add_child(button)
