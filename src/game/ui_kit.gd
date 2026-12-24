class_name UiKit
extends RefCounted
## Panellerin ortak görünümü: ince bronz çerçeve, koyu yarı saydam zemin (B19 Arayüz dili).
## Yazılardaki [iş] yerine oyuncunun o işteki tuşu geçer (Keybinds.fill).

const TITLE := Color(0.75, 0.66, 0.48)
const TEXT := Color(0.82, 0.8, 0.74)
const DIM := Color(0.6, 0.58, 0.52)
const WARN := Color(0.86, 0.5, 0.36)
const FRAME := Color(0.36, 0.28, 0.18)
## Kalite 0-3; altın yalnızca en üst kalitededir (B20 Palet).
const QUALITY: Array[Color] = [Color(0.82, 0.8, 0.74), Color(0.62, 0.74, 0.55), Color(0.5, 0.66, 0.8), Color(0.88, 0.7, 0.34)]

static var _icons: Dictionary[String, Texture2D] = {}


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.05, 0.9)
	style.border_color = FRAME
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	return style


static func label(parent: Node, text: String, color: Color = TEXT, size: int = 14) -> Label:
	var made := Label.new()
	made.text = Keybinds.fill(text)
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


## Onay kutusu; motorun kendi kutusu koyu zeminde seçilmez.
static func check_box() -> CheckBox:
	var made := CheckBox.new()
	made.add_theme_icon_override("checked", _icon("ui_check_on"))
	made.add_theme_icon_override("unchecked", _icon("ui_check_off"))
	return made


static func item_icon(def: ItemDef) -> Texture2D:
	return _icon("item_" + def.key)


static func ability_icon(ability: AbilityDef) -> Texture2D:
	return _icon("icon_" + ability.key)


## Simgesi çizilmemiş olan için null döner; çağıran yazıyla yetinir. Saklanır, çünkü _draw içinde çizilen dokuyu düğüm tutmaz.
static func _icon(file: String) -> Texture2D:
	if not _icons.has(file):
		var path := "res://assets/icons/%s.png" % file
		_icons[file] = load(path) if ResourceLoader.exists(path) else null
	return _icons[file]


## Satır başına konan küçük resim; oranını korur.
static func picture(parent: Node, texture: Texture2D, side: float = 30.0) -> TextureRect:
	var made := TextureRect.new()
	made.texture = texture
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2.ONE * side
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
	if item.has_legend():
		parts.append("· " + Imbuement.legend(Balance, item.legend.kind).name)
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
	return [condition_text(item), rune_text(item), legend_text(item), mark_text(item)].filter(func(one: String) -> bool: return one != "")


## Rünün ya da özün verdiği, basamağın payıyla.
static func effect_text(one: Imbuement, share: float = 1.0) -> String:
	const WORDS: Dictionary[StringName, String] = {&"damage": "hasar", &"poise_damage": "denge kırma", &"stamina_cost": "savuruş yorgunluğu",
			&"armor": "zırh", &"weight": "ağırlık cezası"}
	const FLAT: Dictionary[StringName, String] = {&"poise": "denge", &"stamina": "stamina", &"warmth": "sıcaklık"}
	var parts: PackedStringArray = []
	for field in WORDS:
		if one.get(field) != 0.0:
			parts.append("%s %s%%%d" % [WORDS[field], "+" if one.get(field) > 0.0 else "-", roundi(absf(one.get(field)) * share * 100.0)])
	for field in FLAT:
		if one.get(field) != 0.0:
			parts.append("%s %+d" % [FLAT[field], roundi(one.get(field) * share)])
	return ", ".join(parts)


static func rune_text(item: Item) -> String:
	var rune := Imbuement.rune(Balance, item.rune)
	return "%s rünü (%s)" % [rune.name, effect_text(rune)] if rune else ""


## Özün gücü; özü gitmiş eşya kalıntıdır (B10).
static func legend_text(item: Item) -> String:
	if item.legend == null:
		return ""
	var legend := Imbuement.legend(Balance, item.legend.kind)
	if not item.has_legend():
		return "%s özünden kalıntı" % legend.name
	var stages: Array = Balance.list("legends.stages")
	var head := "%s (%s)" % [legend.name, effect_text(legend, stages[item.legend.stage - 1])]
	return head if item.def.is_legend else head + ", uyum basamağı %d/%d" % [item.legend.stage, stages.size()]


## Eşyanın özle geçen tarihi, en yeni önce.
static func story_of(item: Item) -> String:
	const DEEDS: Array[String] = ["{who} buldu", "{who} eşyaya bağladı", "{who} eline geçirdi", "atıl kaldı, öz doğaya döndü", "eşya kırıldı, öz doğaya döndü",
			"bağlanırken öz doğaya döndü"]
	var lines: PackedStringArray = []
	for line in item.legend.lines:
		lines.append("%d. gün: %s" % [line[0] + 1, DEEDS[line[1]].format({"who": line[2] if line[2] else "biri"})])
	return "\n".join(lines)


static func condition_text(item: Item) -> String:
	if item.def.opens_dungeon:
		return "enerji %%%d, bütünlük %%%d" % [floori(item.durability * 100.0), roundi(item.ceiling * 100.0)]
	if not item.def.wears_out():
		return ""
	var state: String = Balance.list("condition.names")[item.condition(Balance.num("condition.damaged_below"))]
	return "%s, %%%d (tavan %%%d)" % [state, ceili(item.durability * 100.0), roundi(item.ceiling * 100.0)]
