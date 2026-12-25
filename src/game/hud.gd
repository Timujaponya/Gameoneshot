class_name Hud
extends CanvasLayer
## Sol altta portre, seviye, can, stamina ve öz enerjisi (B19). Hedef çubuğu yoktur; kuklanın durumu dünyadan okunur.
## Pencere açılınca üstteki öğeler (bölge şeridi, mini harita, ilk adımlar) yerini ona bırakır; can ve yetenekler hep görünür.

## Biçimi HelpCard'dadır.
const HELP := """
# Hareket
[walk] | yürü, fareyle bakış yönü
[sprint] | koş
[jump] | zıpla
[focus] | basılı: odaklan
[toggle_camera] | kamera değiştir
[zoom_in] | yakınlaştır, uzaklaştır
# Dövüş
[attack_light] | hafif saldırı, üçlü zincir
[attack_heavy] | ağır saldırı
[block] | basılı: block
[parry] | parry
[dodge] | kaçış
[kick] | tekme, block'tayken itme
[grapple] | kap; tutarken hafif vur, ağır fırlat, parry silah düşür
[throw_weapon] | elindeki silahı fırlat
[swap_weapon] | silah değiştir
[skill_1] [skill_2] [skill_3] [skill_4] | yetenek
[skill_5] | silkin
# Antrenman
[next_class] | sınıf değiştir
[next_mastery] | mastery değiştir
[next_weapon] | silah takımı
[dummy_fight] | kukla dövüşür
[dummy_still] | kukla durur
[dummy_guard] | kukla savunur
[dummy_swing] | kukla savurur
[reset_training] | sıfırla
# Ekran
[toggle_help] | bu liste
[release_mouse] | menü"""
const ZONES: Array[String] = ["baş", "gövde", "kol", "bacak"]
const RISKS: Array[String] = ["Yeşil Bölge — Düşük Risk", "Sarı Bölge — Orta Risk", "Kırmızı Bölge — Yüksek Risk",
		"Siyah Bölge — En Yüksek Risk"]
const RISK_COLORS: Array[Color] = [Color(0.62, 0.76, 0.48), Color(0.88, 0.74, 0.38), Color(0.92, 0.42, 0.33), Color(0.7, 0.64, 0.73)]
const SAFE := Color(0.72, 0.68, 0.86)
const MINI_MAP := 176.0
## Ekranın kenarında bırakılan boşluk.
const EDGE := 16.0
const GAP := 12.0
const VEIL_S := 0.35
const ARRIVING := "Varıyorsun..."
const BANDS: Array[String] = ["dik", "eğik", "sıyırma"]

var portrait := Portrait.new()
var _corner := HBoxContainer.new()
var _health := _Bar.new(Color("9c2f28"), 20.0)
var _stamina := _Bar.new(Color("74894a"), 12.0)
var _essence := _Bar.new(Color("6f5cad"), 12.0)
var _skills := SkillBar.new()
var _help := HelpCard.new()
var _help_text := HELP
var _is_help_wanted := false
var _has_purse := false
## Üst ortadaki bölge şeridi: yer ve risk, hava, yön.
var _strip := PanelContainer.new()
var _region: Label
var _sky: Label
var _route: Label
## Mini haritanın altındaki küçük yazılar.
var _training := Label.new()
var _last := Label.new()
var _center := Label.new()
var _veil := Panel.new()
var _hurt := ColorRect.new()
## Yetenek çubuğunun üstünde yukarı doğru dizilenler: haberler, istem, süren iş, etkiler.
var _stack := VBoxContainer.new()
var _news := VBoxContainer.new()
var _prompt_card := PanelContainer.new()
var _prompt := RichTextLabel.new()
var _channel := _Bar.new(Color("b8994f"), 8.0)
var _status := Label.new()
var _wounds := Label.new()
var _shortcuts := PanelContainer.new()
var _shortcut_rows := VBoxContainer.new()
var _purse: Label
var _message_left := 0.0
var bag := BagPanel.new()
var stall := StallPanel.new()
var trade := TradePanel.new()
var map := MapPanel.new()
var path := PathPanel.new()
var menu := GameMenu.new()
var first_steps := FirstStepsPanel.new()
var story_card := StoryCard.new()
var fall := FallCard.new()
## Yalnızca test dünyasında açılır.
var admin := AdminPanel.new()
var mini_map := MapView.new(false)
var _has_map := false
## [satır, kalan saniye]
var _news_lines: Array[Array] = []
var _notice := ""
var _foe := "Kukla"
var _foe_genitive := "Kuklanın"


class _Bar extends Control:
	var fill: Color
	var value := 1.0
	var ghost := 1.0
	var mark := -1.0
	var warn := 0.0
	var dimmed := false
	var text := ""

	func _init(color: Color, height: float) -> void:
		fill = color
		custom_minimum_size = Vector2(240, height)
		mouse_filter = MOUSE_FILTER_IGNORE

	func update(new_value: float, delta: float) -> void:
		value = clampf(new_value, 0.0, 1.0)
		ghost = maxf(value, ghost - delta * 0.45)
		warn = maxf(0.0, warn - delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var inside := Rect2(Vector2.ZERO, size).grow(-1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.PIT, 0.88))
		draw_rect(Rect2(inside.position, Vector2(inside.size.x * ghost, inside.size.y)), Color(0.75, 0.68, 0.5, 0.45))
		var color := fill.darkened(0.45) if dimmed else fill
		draw_rect(Rect2(inside.position, Vector2(inside.size.x * value, inside.size.y)), color)
		# Üst yarı hafif açık: çubuk zeminden ayrılsın.
		draw_rect(Rect2(inside.position, Vector2(inside.size.x * value, inside.size.y * 0.45)), color.lightened(0.12))
		if mark > 0.0:
			draw_line(Vector2(size.x * mark, 2), Vector2(size.x * mark, size.y - 2), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.IRON.lerp(Color(0.95, 0.3, 0.2), warn), false, 1.0 + warn)
		if text:
			var font := get_theme_default_font()
			var at := Vector2(0, size.y * 0.5 + 5)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, 4, Color(0, 0, 0, 0.7))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UiKit.TEXT)


func _ready() -> void:
	_hurt.color = Color(0.5, 0.02, 0.02, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)
	_veil.theme_type_variation = &"Veil"
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	add_child(_veil)
	_build_corner()
	add_child(_skills)
	_build_shortcuts()
	_build_strip()
	add_child(mini_map)
	mini_map.visible = false
	mini_map.size = Vector2(MINI_MAP, MINI_MAP)
	for one: Label in [_training, _last]:
		_float(one, HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(one)
	add_child(first_steps)
	add_child(story_card)
	add_child(_help)
	for window: GameWindow in _windows():
		add_child(window)
	_build_stack()
	_float(_center, HORIZONTAL_ALIGNMENT_CENTER)
	_center.theme_type_variation = &"WindowTitle"
	_center.add_theme_font_size_override("font_size", 30)
	add_child(_center)
	add_child(menu)
	menu.visibility_changed.connect(refresh_help)
	refresh_help()
	get_viewport().size_changed.connect(_arrange)
	for one: Control in [_corner, _shortcuts, _strip, _stack, first_steps, story_card]:
		one.minimum_size_changed.connect(_arrange)
	for one: Control in [first_steps, story_card]:
		one.visibility_changed.connect(_arrange)


func _build_corner() -> void:
	var bars := VBoxContainer.new()
	bars.alignment = BoxContainer.ALIGNMENT_END
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", 4)
	_float(_wounds, HORIZONTAL_ALIGNMENT_LEFT)
	_wounds.add_theme_color_override("font_color", UiKit.WARN)
	_wounds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for one: Control in [_wounds, _health, _stamina, _essence]:
		bars.add_child(one)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.add_theme_constant_override("separation", 14)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_END
	_corner.add_child(portrait)
	_corner.add_child(bars)
	add_child(_corner)


## Sağ alt: para ve ekranların kısayolları (B19).
func _build_shortcuts() -> void:
	_shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcuts.visible = false
	_shortcuts.theme_type_variation = &"Strip"
	add_child(_shortcuts)
	_shortcut_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcut_rows.add_theme_constant_override("separation", 4)
	_shortcuts.add_child(_shortcut_rows)


func _list_shortcuts() -> void:
	UiKit.clear(_shortcut_rows)
	_purse = UiKit.label(_shortcut_rows, "")
	_purse.theme_type_variation = &"Strong"
	_float(_purse, HORIZONTAL_ALIGNMENT_RIGHT, false)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcut_rows.add_child(grid)
	for one: Array in [["toggle_bag", "Çanta"], ["toggle_path", "Yolun"], ["toggle_map", "Harita"], ["toggle_help", "Tuşlar"]]:
		UiKit.key_cap(grid, "[%s]" % one[0])
		_float(UiKit.label(grid, one[1]), HORIZONTAL_ALIGNMENT_LEFT)


func _build_strip() -> void:
	_strip.theme_type_variation = &"Strip"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = false
	add_child(_strip)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", -1)
	_strip.add_child(column)
	_region = UiKit.label(column, "")
	_region.theme_type_variation = &"Strong"
	_sky = UiKit.label(column, "")
	_sky.theme_type_variation = &"Small"
	_route = UiKit.label(column, "")
	_route.add_theme_color_override("font_color", UiKit.TITLE)
	for one: Label in [_region, _sky, _route]:
		one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_stack() -> void:
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.add_theme_constant_override("separation", 6)
	_news.add_theme_constant_override("separation", 3)
	_prompt_card.theme_type_variation = &"Note"
	_prompt.bbcode_enabled = true
	_prompt.fit_content = true
	_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prompt.scroll_active = false
	_prompt_card.add_child(_prompt)
	_channel.custom_minimum_size.x = 280.0
	_channel.visible = false
	_float(_status, HORIZONTAL_ALIGNMENT_CENTER)
	for one: Control in [_news, _prompt_card, _channel, _status]:
		one.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_stack.add_child(one)
	for one: Control in [_stack, _news, _prompt_card, _prompt]:
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_card.visible = false
	add_child(_stack)


func _windows() -> Array[GameWindow]:
	return [stall, trade, admin, bag, path, map, fall]


## Zeminsiz, dünyanın üstüne yazılan yazı.
func _float(made: Label, align: HorizontalAlignment, is_small: bool = true) -> void:
	made.horizontal_alignment = align
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_small:
		made.theme_type_variation = &"Small"
		made.add_theme_color_override("font_color", UiKit.TEXT)
	made.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	made.add_theme_constant_override("outline_size", 5)


## Her şeyin yeri buradan çıkar: alt sıra, üst sıra ve pencerelere kalan alan. En dar ekran 1024 birimdir (arayüz %125).
func _arrange() -> void:
	var view := get_viewport().get_visible_rect().size
	for one: Control in [_corner, _shortcuts, _strip, _stack]:
		one.size = one.get_combined_minimum_size()
	_corner.position = Vector2(EDGE, view.y - EDGE - _corner.size.y)
	_shortcuts.position = view - Vector2.ONE * EDGE - _shortcuts.size
	# Yetenekler ortadadır; dar ekranda can çubuklarına binmeyecek kadar sağa kayar.
	_skills.position = Vector2(maxf((view.x - _skills.size.x) * 0.5, _corner.position.x + _corner.size.x + GAP), view.y - EDGE - _skills.size.y).round()
	_strip.position = Vector2(roundf((view.x - _strip.size.x) * 0.5), 0)
	mini_map.position = Vector2(view.x - MINI_MAP - EDGE, EDGE)
	var below := EDGE + (MINI_MAP + 6.0 if _has_map else 0.0)
	for one: Label in [_training, _last]:
		one.size = Vector2(320, 0)
		one.position = Vector2(view.x - 320 - EDGE, below)
		below += one.get_combined_minimum_size().y + 2.0
	first_steps.position = Vector2(EDGE, EDGE if view.x >= 1200.0 else _strip.size.y + GAP)
	_place_story(view)
	_help.position = Vector2(EDGE, EDGE)
	_center.size = Vector2(view.x, 0)
	_center.position = Vector2(0, roundf(view.y * 0.5 - 150.0))
	# Bölge duyurusu hikâye kartının üstüne yazılmaz.
	if story_card.visible:
		_center.position.y = maxf(_center.position.y, story_card.position.y + story_card.size.y + GAP)
	_fit_windows(view)
	_place_stack(view)


## Dünyadaki yazıların giremeyeceği yerler: üst sıradaki görünen öğeler.
func covered() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for one: Control in [_strip, mini_map, story_card, first_steps]:
		if one.visible:
			found.append(one.get_global_rect())
	for one: Label in [_training, _last]:
		# Kutusu geniş, yazısı sağa yaslıdır; yalnızca yazı kadarı doludur.
		if one.visible and not one.text.is_empty():
			var wide := minf(one.size.x, one.get_theme_font("font").get_multiline_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					one.get_theme_font_size("font_size")).x)
			found.append(Rect2(one.global_position + Vector2(one.size.x - wide, 0), Vector2(wide, one.size.y)))
	return found


## Hikâye kartı üst ortadadır. "İlk adımlar" ya da küçük harita ortaya kadar geliyorsa kart aralarında kalır, gerekirse daralır.
func _place_story(view: Vector2) -> void:
	var from := EDGE
	if first_steps.visible:
		from = first_steps.position.x + first_steps.get_combined_minimum_size().x + GAP
	var to := view.x - EDGE - (MINI_MAP + GAP if mini_map.visible else 0.0)
	story_card.fit_width(to - from)
	story_card.size = story_card.get_combined_minimum_size()
	var left := clampf((view.x - story_card.size.x) * 0.5, from, maxf(from, to - story_card.size.x))
	story_card.position = Vector2(left, _strip.size.y + GAP).round()


## Haber, ipucu ve kanal çubuğu yığını. Pencere açıkken yetenek çubuğu gizlidir, yığın en alta iner.
func _place_stack(view: Vector2) -> void:
	if bag.visible:
		# Çanta boydan boya iner: yığın solunda kalır, sığmayan haber alt satıra geçer.
		var beside := not (stall.visible or trade.visible)
		var from := EDGE if beside else _corner.position.x + _corner.size.x + GAP
		var room := bag.position.x - GAP - from
		_wrap_news(room)
		_stack.size = _stack.get_combined_minimum_size()
		var under := _corner.position.y - GAP if beside else view.y - 4.0
		_stack.position = Vector2(from + maxf(0.0, room - _stack.size.x) * 0.5, under - _stack.size.y).round()
		return
	_wrap_news(view.x - EDGE * 2.0)
	_stack.size = _stack.get_combined_minimum_size()
	var middle := _skills.position.x + _skills.size.x * 0.5
	if bag.visible and (stall.visible or trade.visible):
		var left: GameWindow = stall if stall.visible else trade
		if bag.position.x - left.position.x - left.size.x > 240.0:
			middle = (bag.position.x + left.position.x + left.size.x) * 0.5
	_stack.position = Vector2(clampf(middle - _stack.size.x * 0.5, EDGE, maxf(EDGE, view.x - EDGE - _stack.size.x)), _skills.position.y - GAP - _stack.size.y).round()
	# Pencereye binecekse en alta iner: düğmeler örtülmez.
	var spot := Rect2(_stack.position, _stack.size)
	for one: Control in _windows():
		if one.visible and spot.intersects(Rect2(one.position, one.size)):
			_stack.position.y = view.y - 4.0 - _stack.size.y


## Haber kartları en çok bu kadar geniş olur.
func _wrap_news(most: float) -> void:
	for line: Array in _news_lines:
		var card: PanelContainer = line[0]
		var label: Label = card.get_child(0)
		var font := label.get_theme_font("font")
		var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		var room := most - card.get_theme_stylebox("panel").get_minimum_size().x
		var is_long := wide > room
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_long else TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = room if is_long else 0.0


func _fit_windows(view: Vector2) -> void:
	var above := Rect2(EDGE, EDGE, view.x - EDGE * 2.0, _skills.position.y - GAP - EDGE)
	for window in _windows():
		var area := above
		# Sağdaki pencerenin altında yalnızca kısayollar vardır; onlar da çanta açıkken gizlenir.
		if window.side == GameWindow.Place.RIGHT:
			area.size.y = view.y - EDGE * 2.0
		window.fit(area)


## Açık panel varken fare onundur.
func has_open_panel() -> bool:
	return menu.visible or admin.visible or has_world_panel()


## Menü ve test paneli dışındaki, oyunun kendi panelleri.
func has_world_panel() -> bool:
	return bag.visible or stall.visible or trade.visible or path.visible or map.visible or fall.visible


## Harita yalnızca arazisi olan bölgede vardır.
func set_up_map(client: MatchClient, region: RegionView) -> void:
	_has_map = region.map_image != null
	mini_map.visible = _has_map
	if not _has_map:
		return
	for view: MapView in [map.map, mini_map]:
		view.set_up(client, region.map_image, region.map_across)
	_arrange()


## Yönün ve rotan; üst ortadaki bölge yazısının altında (10.3, 10.4).
func show_route(text: String) -> void:
	_route.text = text
	_route.visible = text != ""


func has_map() -> bool:
	return _has_map


func refresh_map(client: MatchClient) -> void:
	if not _has_map:
		return
	mini_map.show_chart()
	map.refresh(client)


func show_purse(money: int) -> void:
	_has_purse = true
	_shortcuts.visible = not bag.visible
	_list_shortcuts()
	_purse.text = "%d para" % money


## Birkaç saniye duran kısa haber; en çok dördü birden görünür.
func add_news(text: String) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Note"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_news.add_child(card)
	UiKit.label(card, text)
	_news_lines.append([card, 5.0])
	_arrange()


func _process(delta: float) -> void:
	story_card.advance(delta, not has_open_panel() and not _help.visible and not menu.visible)
	# Pencere açıkken haberlere iki satır yer kalır; çanta ile iş yeri arasında bire iner.
	var most := 1 if bag.visible and (stall.visible or trade.visible) else (2 if has_open_panel() or _help.visible else 4)
	while _news_lines.size() > most:
		_news_lines.pop_front()[0].queue_free()
	for line: Array in _news_lines.duplicate():
		line[1] -= delta
		if line[1] <= 0.0:
			line[0].queue_free()
			_news_lines.erase(line)


func show_fighter(s: FighterState, def: FighterDef, rules: CombatRules, delta: float) -> void:
	_health.text = "%d / %d" % [ceili(s.health), roundi(def.health)]
	_health.update(s.health / def.health, delta)
	_stamina.mark = rules.exhausted_until
	_stamina.dimmed = s.exhausted
	_stamina.update(s.stamina / def.stamina, delta)
	_essence.visible = def.essence > 0.0
	if _essence.visible:
		_essence.update(s.essence / def.essence, delta)
	_skills.show_fighter(s, def, rules.book)
	_show_status(s, def, rules)
	_hurt.color.a = maxf(0.0, _hurt.color.a - delta * 0.8)
	# Bölge duyurusu açık pencerenin üstüne yazılmaz; pencere kapanınca okunur.
	_center.visible = not has_open_panel()
	if _center.visible:
		_message_left -= delta
	if _message_left <= 0.0:
		_center.text = _notice
	if s.channel_length > 0:
		_channel.visible = true
		_channel.ghost = 0.0
		_channel.update(float(s.channel_tick) / s.channel_length, delta)
	_show_wounds(s, rules)


## Yeteneğin, çekişin ve üstündeki etkilerin durumu.
func _show_status(s: FighterState, def: FighterDef, rules: CombatRules) -> void:
	var parts: PackedStringArray = []
	for status in Effects.COUNT:
		if s.effects[status] > 0:
			parts.append("%s %.1f" % [Effects.NAMES[status], s.effects[status] * CombatRules.DT])
	if s.focusing:
		parts.append("odaklanıyor")
	if s.gait != Tracks.Gait.NORMAL:
		parts.append("izini siliyor" if s.gait == Tracks.Gait.SWEEPING else "ters iz bırakıyor")
	if def.shot:
		var arrow := ItemCatalog.shared(Balance).by_id(s.ammo)
		parts.append("%s: %d" % [arrow.name, s.ammo_left] if arrow and s.ammo_left > 0
				else ("Kaba ok (ücretsiz)" if def.ammo == "arrow" else "Kaba cıvata (ücretsiz)"))
		if not def.load_ticks.is_empty():
			parts.append("Kurulu" if Archery.is_loaded(s, def) else "Kurma %d/%d" % [s.loaded, def.load_ticks.size()])
	_status.text = "   ".join(parts)
	_status.visible = _status.text != ""
	if s.action == FighterState.Action.DRAW:
		_channel.visible = true
		_channel.ghost = 0.0
		_channel.update(Archery.power_of(s, def, rules), 0.0)
	elif s.action == FighterState.Action.RELOAD:
		_channel.visible = true
		_channel.ghost = 0.0
		_channel.update((s.loaded + float(s.action_tick) / s.action_length) / def.load_ticks.size(), 0.0)
	elif s.action == FighterState.Action.CAST:
		var ability := rules.book.by_id(s.cast_id)
		_channel.visible = ability.cast != AbilityDef.Cast.INSTANT
		_channel.ghost = 0.0
		_channel.update(clampf(float(s.action_tick) / (ability.windup + (ability.active if ability.is_channel() else 0)), 0.0, 1.0), 0.0)
	elif s.action == FighterState.Action.HELD:
		_channel.visible = true
		_channel.ghost = 0.0
		_channel.update(s.struggle, 0.0)
	elif s.channel_length == 0:
		_channel.visible = false


## Yalnızca hissedilen yaralar ve yorgunluk yazılır (B9, 11.2).
func _show_wounds(s: FighterState, rules: CombatRules) -> void:
	var parts: PackedStringArray = []
	for zone in s.wounds.size():
		if s.wounds[zone] >= rules.heavy_wound:
			parts.append("ağır %s yarası" % ZONES[zone])
		elif s.wounds[zone] > rules.wound_effect_from:
			parts.append("%s yarası" % ZONES[zone])
	if s.fatigue_ticks > 0:
		parts.append("öz yorgunluğu %d sn" % ceili(s.fatigue_ticks * CombatRules.DT))
	if s.chill > 0.6:
		parts.append("donuyorsun: soluk ve can çok yavaş yenileniyor")
	elif s.chill > 0.15:
		parts.append("üşüyorsun")
	if s.heat > 0.6:
		parts.append("sıcaktan bitkinsin: soluk ve can çok yavaş yenileniyor")
	elif s.heat > 0.15:
		parts.append("sıcaktan bunaldın")
	_wounds.text = ", ".join(parts)
	_wounds.visible = _wounds.text != ""


## Dilim sınırı aşılınca (B2 Okunabilirlik).
func announce_zone(zone: int) -> void:
	_announce(RISKS[zone])


func show_safe_place(place: String) -> void:
	_show_strip("%s  ·  Tam güvenli alan" % place, SAFE, "")
	mini_map.visible = false


## weather: tek satırda hava ve ne kadar göründüğün.
func show_region(place: String, zone: int, weather: String = "") -> void:
	var risk := clampi(zone, 0, RISKS.size() - 1)
	_show_strip("%s  ·  %s" % [place, RISKS[risk]], RISK_COLORS[risk], weather)


func _show_strip(text: String, color: Color, sky: String) -> void:
	_strip.visible = not has_open_panel() and not _help.visible
	mini_map.visible = _has_map and not has_open_panel()
	if _region.text == text and _sky.text == sky:
		return
	_region.text = text
	_region.add_theme_color_override("font_color", color)
	_sky.text = sky
	_sky.visible = sky != ""


func show_prompt(text: String) -> void:
	_prompt_card.visible = text != "" and not has_open_panel() and not _help.visible
	var filled := "[center]%s[/center]" % Keybinds.fill_rich(text) if text else ""
	if _prompt.text != filled:
		_prompt.text = filled


## Ekran ortasında birkaç saniye duran kısa haber.
func _announce(text: String) -> void:
	_center.text = text
	_message_left = 2.5


## Antrenman dışındaki sahne kendi yardım metnini ve rakibin adını verir.
func set_texts(help: String, foe: String, foe_genitive: String) -> void:
	_help_text = help
	refresh_help()
	_foe = foe
	_foe_genitive = foe_genitive


## Ekran ortasında kalan yazı; boş metin kaldırır.
func show_notice(text: String) -> void:
	_notice = text
	_center.text = text


## Sahneyi örten perde: birden iner, yavaşça kalkar.
func show_veil(is_down: bool, delta: float) -> void:
	_veil.modulate.a = 1.0 if is_down else move_toward(_veil.modulate.a, 0.0, delta / VEIL_S)
	_veil.visible = _veil.modulate.a > 0.0
	# Bölge duyurusunun önüne geçmez, onu silmez de.
	if is_down:
		_notice = ARRIVING
	elif _notice == ARRIVING:
		_notice = ""


func show_mode(text: String) -> void:
	_training.text = Keybinds.fill(text)


func toggle_help() -> void:
	show_help(not _is_help_wanted)


func show_help(is_wanted: bool) -> void:
	_is_help_wanted = is_wanted
	refresh_help()


## Pencere açılıp kapanınca, tuşlar değişince: üst öğeler gizlenir ya da döner, her şey yerine oturur.
func refresh_help() -> void:
	var is_free := not has_open_panel()
	_help.visible = _is_help_wanted and is_free
	_skills.visible = is_free
	_shortcuts.visible = _has_purse and not bag.visible
	# Tuş listesinin ya da menünün altında haber ve ipucu kalmasın.
	var is_covered := _help.visible or menu.visible
	_news.visible = not is_covered
	_prompt_card.visible = _prompt_card.visible and not is_covered
	if _help.visible:
		_help.show_text(_help_text)
	first_steps.forget()
	first_steps.visible = first_steps.visible and is_free and not _help.visible
	mini_map.visible = _has_map and is_free
	_strip.visible = _region.text != "" and is_free and not _help.visible
	_center.visible = is_free
	_training.visible = is_free
	_last.visible = is_free
	_arrange()


## İlk otuz dakikanın sıradaki işi; NONE ise kalkar. Tuş listesiyle aynı yerdedir, ikisi birden durmaz.
func show_first_step(step: int, way: String) -> void:
	first_steps.visible = step != FirstSteps.NONE and not _help.visible and not has_open_panel()
	if first_steps.visible:
		first_steps.show_step(step, way)


func show_event(event: CombatEvent, player_id: int) -> void:
	var mine := event.source == player_id
	if not mine and event.target != player_id:
		return
	match event.type:
		CombatEvent.Type.CAST_STARTED:
			if mine:
				_last.text = AbilityBook.shared(Balance).by_id(event.ability).name
		CombatEvent.Type.INTERRUPTED:
			_last.text = "Yeteneğin kesildi" if mine else _last.text
		CombatEvent.Type.EVADED:
			if mine:
				_last.text = "Kaçtın"
		CombatEvent.Type.HEALED:
			if event.target == player_id:
				_last.text = "İyileştin: %d can" % roundi(event.damage)
		CombatEvent.Type.HIT:
			_last.text = "%s %s, %s, %d hasar%s" % ["Vurdun:" if mine else "Vuruldun:", ZONES[event.zone],
					BANDS[event.band], roundi(event.damage), ", zayıf nokta" if event.critical else ""]
			if not mine:
				_hurt.color.a = 0.12 + 0.12 * event.power
		CombatEvent.Type.BLOCKED:
			_last.text = _foe + " blokladı" if mine else "Blokladın"
		CombatEvent.Type.PARRIED:
			_last.text = "Parry! %s sendeledi" % _foe if mine else _foe + " parry etti"
		CombatEvent.Type.GRABBED:
			_last.text = "Yakaladın" if mine else Keybinds.fill("Yakalandın! [dodge]  çırpın")
		CombatEvent.Type.DISARMED:
			_last.text = _foe + " silahını düşürdü" if mine else "Silahın elinden düştü"
		CombatEvent.Type.GUARD_BROKEN:
			_last.text = _foe_genitive + " savunması kırıldı" if mine else "Savunman kırıldı"
		CombatEvent.Type.PICKED_UP:
			if mine:
				_last.text = "Aldın: %s" % ItemCatalog.shared(Balance).by_id(event.item).name
		CombatEvent.Type.GATHERED:
			if mine:
				_last.text = "Topladın: %s" % ItemCatalog.shared(Balance).by_id(event.item).name
		CombatEvent.Type.TREATED:
			_last.text = "Yaranı sardın"
		CombatEvent.Type.BOUND:
			_announce("Ruhun bu taşa bağlandı")
		CombatEvent.Type.REVIVED:
			_announce("Ayağa kaldırdın" if mine and event.target != player_id else "Ayağa kalktın")
		CombatEvent.Type.RESPAWNED:
			_announce("Uyandın. Eşyaların öldüğün yerde kaldı.")
		CombatEvent.Type.DOWNED:
			if mine:
				_last.text = "Yere serdin"
		CombatEvent.Type.DENIED:
			if mine:
				_show_lack(event.zone)


func _show_lack(lack: int) -> void:
	match lack:
		CombatEvent.Lack.ESSENCE:
			_essence.warn = 1.0
		CombatEvent.Lack.COOLDOWN:
			_last.text = "Henüz hazır değil"
		CombatEvent.Lack.NOTHING_THERE:
			_last.text = "Bu yuva boş"
		CombatEvent.Lack.NO_BODY:
			_last.text = "Yakında kaldırılacak bir ölü yok"
		CombatEvent.Lack.HEALTH:
			_last.text = "Bu bedeli ödeyecek canın yok"
		CombatEvent.Lack.SILENCED:
			_last.text = "Susturuldun"
		CombatEvent.Lack.STILL_STRONG:
			_last.text = "Hâlâ sıkı tutuyor, önce yor"
		_:
			_stamina.warn = 1.0

