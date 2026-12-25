class_name UiKit
extends RefCounted
## Arayüzün ortak parçaları (B19 Arayüz dili). Görünümün kendisi scenes/ui_theme.tres'tedir: renk, kenar ve yazı boyu
## ekranlarda tek tek verilmez, parçanın türü seçilir (Heading, Small, Entry, Primary, Tab...). Rehber: docs/UI.md.
## Yazılardaki [iş] yerine oyuncunun o işteki tuşu geçer (Keybinds.fill).

## Kendi simgesi çizilene kadar benzerininkini kullanan eşyalar (docs/ASSETS_TODO.md).
const BORROWED_ICONS: Dictionary[String, String] = {"mint_water": "stamina_tonic"}
const TITLE := Color("c2a878")
const TEXT := Color("d8d2c4")
const DIM := Color("9d988c")
const WARN := Color("e08a66")
const GOOD := Color("a3bd84")
const FRAME := Color("5e4a30")
const IRON := Color("3d4347")
const INK := Color("14171a")
const PIT := Color("0d0f11")
## Kalite 0-3; altın yalnızca en üst kalitededir (B20 Palet).
const QUALITY: Array[Color] = [Color("d8d2c4"), Color("9ebd8c"), Color("80a8cc"), Color("e0b257")]
## Satırın ayrıntısı bununla ayrılır: "Ad\n    ayrıntı". row_label ayrıntıyı küçük ve soluk yazar.
const DETAIL := "\n    "

static var _icons: Dictionary[String, Texture2D] = {}


static func label(parent: Node, text: String, color: Color = TEXT) -> Label:
	var made := Label.new()
	made.text = Keybinds.fill(text)
	if color != TEXT:
		made.add_theme_color_override("font_color", color)
	parent.add_child(made)
	return made


## Bölüm başlığı, altında ince çizgi.
static func heading(parent: Node, text: String) -> Label:
	var made := label(parent, text)
	made.theme_type_variation = &"Heading"
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## Açıklama yazısı: küçük, soluk, satır kaydırır.
static func hint(parent: Node, text: String) -> Label:
	var made := row_label(parent, text)
	made.theme_type_variation = &"Small"
	return made


## Satırı dolduran yazı; sağına düğme konur. DETAIL'den sonrası alt satıra ayrıntı olarak yazılır; ana yazıyı döndürür.
static func row_label(parent: Node, text: String, color: Color = TEXT) -> Label:
	var parts := text.split(DETAIL, true, 1)
	var holder := parent
	if parts.size() > 1:
		holder = VBoxContainer.new()
		holder.add_theme_constant_override("separation", -2)
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		parent.add_child(holder)
	var made := _wrapping(holder, parts[0], color)
	if parts.size() > 1:
		_wrapping(holder, parts[1].replace(DETAIL, "\n"), TEXT).theme_type_variation = &"Small"
	return made


static func _wrapping(parent: Node, text: String, color: Color) -> Label:
	var made := label(parent, text, color)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func button(parent: Node, text: String, action: Callable, enabled: bool = true) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.disabled = not enabled
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.pressed.connect(action)
	parent.add_child(made)
	return made


## Ekranın asıl işi; bir ekranda en çok bir tane.
static func primary(parent: Node, text: String, action: Callable, enabled: bool = true) -> Button:
	var made := button(parent, text, action, enabled)
	made.theme_type_variation = &"Primary"
	return made


## Yan yana sekmeler; picked seçilenin sırasını alır.
static func tabs(parent: Node, names: Array, chosen: int, picked: Callable) -> HFlowContainer:
	var line := flow(parent, 0)
	for i in names.size():
		var made := button(line, names[i], picked.bind(i))
		made.theme_type_variation = &"Tab"
		made.toggle_mode = true
		made.set_pressed_no_signal(i == chosen)
	# Aynı kümede tek sekme seçili kalır; seçili olana basmak onu kaldırmaz.
	var group := ButtonGroup.new()
	for made: Button in line.get_children():
		made.button_group = group
	return line


## Tuş kapağı: [iş] adı verilir, oyuncunun tuşu yazılır.
static func key_cap(parent: Node, action: String) -> Label:
	var made := label(parent, action)
	made.theme_type_variation = &"KeyCap"
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func check_box(text: String = "") -> CheckBox:
	var made := CheckBox.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	return made


static func item_icon(def: ItemDef) -> Texture2D:
	return _icon("item_" + BORROWED_ICONS.get(def.key, def.key))


static func ability_icon(ability: AbilityDef) -> Texture2D:
	return _icon("icon_" + ability.key)


## Simgesi çizilmemiş olan için null döner; çağıran yazıyla yetinir. Saklanır, çünkü _draw içinde çizilen dokuyu düğüm tutmaz.
static func _icon(file: String) -> Texture2D:
	if not _icons.has(file):
		var path := "res://assets/icons/%s.png" % file
		_icons[file] = load(path) if ResourceLoader.exists(path) else null
	return _icons[file]


## Satır başına konan küçük resim, çukur bir karede; oranını korur.
static func picture(parent: Node, texture: Texture2D, side: float = 34.0) -> TextureRect:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"Slot"
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var made := TextureRect.new()
	made.texture = texture
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2.ONE * side
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(made)
	return made


## Zeminsiz satır: form alanları ve düğmeler.
static func row(parent: Node) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", 8)
	parent.add_child(made)
	return made


## Listedeki bir kayıt: hafif zeminli satır. is_chosen süren ya da seçili olanı belli eder.
static func entry(parent: Node, is_chosen: bool = false) -> HBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Chosen" if is_chosen else &"Entry"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	return row(card)


## Eşya satırı: simge, kalitesinin rengiyle ad, altında bilgileri. Düğmeler döndürülen satıra eklenir.
static func item_entry(parent: Node, item: Item, facts: Array = []) -> HBoxContainer:
	var line := entry(parent)
	picture(line, item_icon(item.def))
	row_label(line, item_name(item) + (DETAIL + ", ".join(facts) if not facts.is_empty() else ""), QUALITY[item.quality])
	return line


## Yapılacak şeyin adı, altında malzemeleri: elde olan yeşil, eksik olan kızıl. needs: [yazı, yetiyor mu].
static func needs_label(parent: Node, title: String, needs: Array[Array]) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(column)
	var is_ready := needs.all(func(one: Array) -> bool: return one[1])
	label(column, title, TEXT if is_ready else DIM)
	var line := flow(column, 0)
	line.add_theme_constant_override("h_separation", 12)
	for one in needs:
		label(line, one[0], GOOD if one[1] else WARN).theme_type_variation = &"Small"


## Sığmayınca alt satıra geçen dizi.
static func flow(parent: Node, gap: int = 6) -> HFlowContainer:
	var made := HFlowContainer.new()
	made.add_theme_constant_override("h_separation", gap)
	made.add_theme_constant_override("v_separation", gap)
	parent.add_child(made)
	return made


## Düşeyde kayan sütun; üstündeki kabı doldurur.
static func scroll(parent: Node) -> VBoxContainer:
	var frame := ScrollContainer.new()
	frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Çubuk içeriğe yapışmasın.
	margin.add_theme_constant_override("margin_right", 8)
	frame.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	return column


static func number_box(parent: Node, highest: int, value: int) -> SpinBox:
	var made := SpinBox.new()
	made.max_value = highest
	made.value = value
	made.custom_minimum_size.x = 96
	parent.add_child(made)
	return made


static func choice(parent: Node, options: Array, chosen: int = 0) -> OptionButton:
	var made := OptionButton.new()
	made.focus_mode = Control.FOCUS_NONE
	for one: String in options:
		made.add_item(one)
	if not options.is_empty():
		made.select(clampi(chosen, 0, options.size() - 1))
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
	return [condition_text(item), rune_text(item), spell_text(item), legend_text(item), mark_text(item)].filter(func(one: String) -> bool: return one != "")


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


static func spell_text(item: Item) -> String:
	var spell := Spell.by_number(Balance, item.spell)
	return "%s büyüsü (%s)" % [spell.name, spell_effect(spell)] if spell else ""


static func spell_effect(spell: Spell) -> String:
	return "%s %.1f sn %s, %d öz" % ["ağır vuruşun hedefi" if spell.on_heavy else "%d ve üstü hasar yiyince" % int(spell.from_damage),
			spell.ticks * CombatRules.DT, Effects.NAMES[spell.status], int(spell.essence)]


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
