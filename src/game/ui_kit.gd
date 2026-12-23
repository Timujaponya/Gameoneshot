class_name UiKit
extends RefCounted
## Panellerin ortak görünümü: ince bronz çerçeve, koyu yarı saydam zemin (B19 Arayüz dili).

const TITLE := Color(0.75, 0.66, 0.48)
const TEXT := Color(0.82, 0.8, 0.74)
const DIM := Color(0.6, 0.58, 0.52)
const WARN := Color(0.86, 0.5, 0.36)
const FRAME := Color(0.36, 0.28, 0.18)
## Kalite 0-3; altın yalnızca en üst kalitededir (B20 Palet).
const QUALITY: Array[Color] = [Color(0.82, 0.8, 0.74), Color(0.62, 0.74, 0.55), Color(0.5, 0.66, 0.8), Color(0.88, 0.7, 0.34)]


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.05, 0.9)
	style.border_color = FRAME
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	return style


static func label(parent: Node, text: String, color: Color = TEXT, size: int = 14) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	parent.add_child(made)
	return made


## Satırı dolduran yazı; sağına düğme konur.
static func row_label(parent: Node, text: String, color: Color = TEXT) -> Label:
	var made := label(parent, text, color)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func button(parent: Node, text: String, action: Callable, enabled: bool = true) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.disabled = not enabled
	made.add_theme_font_size_override("font_size", 13)
	made.pressed.connect(action)
	parent.add_child(made)
	return made


static func row(parent: Node) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", 6)
	parent.add_child(made)
	return made


static func number_box(parent: Node, highest: int, value: int) -> SpinBox:
	var made := SpinBox.new()
	made.max_value = highest
	made.value = value
	made.custom_minimum_size.x = 96
	made.get_line_edit().add_theme_font_size_override("font_size", 13)
	parent.add_child(made)
	return made


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


static func item_name(item: Item) -> String:
	var parts: PackedStringArray = []
	if item.quality > 0:
		parts.append(Balance.list("quality.names")[item.quality])
	parts.append(item.def.name.to_lower() if item.quality > 0 else item.def.name)
	if item.count > 1:
		parts.append("x%d" % item.count)
	if item.sheet:
		parts.append("“%s” (%s, %d. gün, dünyanın %%%d kadarı)" % [item.sheet.title if item.sheet.title else "adsız",
				People.name_of(item.sheet.author), item.sheet.day + 1, item.sheet.share])
	return " ".join(parts)


## Yapan üstadın imzası (B12); imzasızsa boş.
static func mark_text(item: Item) -> String:
	if item.mark == null:
		return ""
	return "imza: %s%s" % [People.name_of(item.mark.maker), ", “%s”" % item.mark.words if item.mark.words else ""]


## Alıcının bilmesi gerekenler: durum ve imza.
static func facts_of(item: Item) -> Array:
	return [condition_text(item), mark_text(item)].filter(func(one: String) -> bool: return one != "")


static func condition_text(item: Item) -> String:
	if item.def.opens_dungeon:
		return "enerji %%%d, bütünlük %%%d" % [floori(item.durability * 100.0), roundi(item.ceiling * 100.0)]
	if not item.def.wears_out():
		return ""
	var state: String = Balance.list("condition.names")[item.condition(Balance.num("condition.damaged_below"))]
	return "%s, %%%d (tavan %%%d)" % [state, ceili(item.durability * 100.0), roundi(item.ceiling * 100.0)]
