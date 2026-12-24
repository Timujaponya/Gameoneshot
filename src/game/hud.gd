class_name Hud
extends CanvasLayer
## Sol altta portre, seviye, can, stamina ve öz enerjisi (B19). Hedef çubuğu yoktur; kuklanın durumu dünyadan okunur.
## Üst köşelerdeki yazılar yalnızca antrenman alanı içindir.

const HELP := """[walk]  yürü        [sprint]  koş
Fare  bakış yönü        [toggle_camera]  kamera değiştir
[attack_light]  hafif saldırı (3'lü zincir)
[attack_heavy]  ağır saldırı        [block] (basılı)  block
[parry]  parry        [dodge]  kaçış
[kick]  tekme (block'tayken itme)
[grapple]  kap; tutarken [attack_light] vur, [attack_heavy] fırlat, [parry] silahını düşür
[throw_weapon]  elindeki silahı fırlat, [swap_weapon]  silah değiştir
[jump]  zıpla        [focus] (basılı)  odaklan
[skill_1] [skill_2] [skill_3] [skill_4]  yetenek, [skill_5]  silkin

[next_class]  sınıf   [next_mastery]  mastery   [next_weapon]  silah
[dummy_fight] [dummy_still] [dummy_guard] [dummy_swing]  kukla kipi
[reset_training]  sıfırla

[zoom_in], [zoom_out]  yakınlaştır
[toggle_help]  bu listeyi aç, kapa        [release_mouse]  menü"""
const ZONES: Array[String] = ["baş", "gövde", "kol", "bacak"]
const RISKS: Array[String] = ["Yeşil Bölge — Düşük Risk", "Sarı Bölge — Orta Risk", "Kırmızı Bölge — Yüksek Risk",
		"Siyah Bölge — En Yüksek Risk"]
const RISK_COLORS: Array[Color] = [Color(0.55, 0.68, 0.42), Color(0.85, 0.72, 0.36), Color(0.82, 0.32, 0.24), Color(0.6, 0.55, 0.62)]
const SAFE := Color(0.72, 0.68, 0.86)
const MINI_MAP := 176.0
const BANDS: Array[String] = ["dik", "eğik", "sıyırma"]

var portrait := Portrait.new()
var _corner := HBoxContainer.new()
var _health := _Bar.new(Color(0.55, 0.13, 0.11))
var _stamina := _Bar.new(Color(0.42, 0.5, 0.27))
var _essence := _Bar.new(Color(0.42, 0.34, 0.66))
var _skills := SkillBar.new()
var _status := Label.new()
var _help := Label.new()
var _help_text := HELP
var _is_help_wanted := false
var _training := Label.new()
var _last := Label.new()
var _center := Label.new()
var _hurt := ColorRect.new()
var _region := Label.new()
var _prompt := Label.new()
var _route := Label.new()
var _wounds := Label.new()
var _channel := _Bar.new(Color(0.72, 0.6, 0.32))
var _message_left := 0.0
var bag := BagPanel.new()
var stall := StallPanel.new()
var trade := TradePanel.new()
var map := MapPanel.new()
var path := PathPanel.new()
var menu := GameMenu.new()
var first_steps := FirstStepsPanel.new()
var fall := FallCard.new()
## Yalnızca test dünyasında açılır.
var admin := AdminPanel.new()
var mini_map := MapView.new(false)
var _has_map := false
var _purse := Label.new()
var _news := Label.new()
## [metin, kalan saniye]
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

	func _init(color: Color) -> void:
		fill = color
		custom_minimum_size = Vector2(280, 14)

	func update(new_value: float, delta: float) -> void:
		value = new_value
		ghost = maxf(value, ghost - delta * 0.45)
		warn = maxf(0.0, warn - delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.05, 0.7))
		draw_rect(Rect2(0, 0, size.x * ghost, size.y), Color(0.75, 0.68, 0.5, 0.45))
		draw_rect(Rect2(0, 0, size.x * value, size.y), fill.darkened(0.45) if dimmed else fill)
		if mark > 0.0:
			draw_line(Vector2(size.x * mark, 2), Vector2(size.x * mark, size.y - 2), Color(1, 1, 1, 0.3))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.28, 0.18).lerp(Color(0.95, 0.3, 0.2), warn), false, 1.5)


func _ready() -> void:
	_hurt.color = Color(0.5, 0.02, 0.02, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)
	var bars := VBoxContainer.new()
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", 6)
	bars.add_child(_health)
	bars.add_child(_stamina)
	bars.add_child(_essence)
	for bar: _Bar in [_health, _stamina, _essence]:
		bar.custom_minimum_size.x = 240.0
	_corner.alignment = BoxContainer.ALIGNMENT_END
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.add_theme_constant_override("separation", 18)
	_corner.add_child(portrait)
	_corner.add_child(bars)
	add_child(_corner)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_skills)
	_skills.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skills.position = Vector2(_skills.position.x - _skills.size.x * 0.5, _skills.position.y - _skills.size.y - 18.0)
	_place(_status, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -104), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_help, Control.PRESET_TOP_LEFT, Vector2(20, 16), HORIZONTAL_ALIGNMENT_LEFT)
	_help.add_theme_stylebox_override("normal", UiKit.panel_style())
	_help.add_theme_font_size_override("font_size", 13)
	add_child(first_steps)
	first_steps.position = Vector2(20, 16)
	_place(_training, Control.PRESET_TOP_RIGHT, Vector2(-340, 16), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_last, Control.PRESET_TOP_RIGHT, Vector2(-340, 42), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_center, Control.PRESET_CENTER, Vector2(-160, -130), HORIZONTAL_ALIGNMENT_CENTER)
	_center.add_theme_font_size_override("font_size", 26)
	_place(_region, Control.PRESET_CENTER_TOP, Vector2(0, 14), HORIZONTAL_ALIGNMENT_CENTER)
	_region.add_theme_font_size_override("font_size", 16)
	_place(_route, Control.PRESET_CENTER_TOP, Vector2(0, 120), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_prompt, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -256), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_wounds, Control.PRESET_BOTTOM_LEFT, Vector2(24, -134), HORIZONTAL_ALIGNMENT_LEFT)
	_channel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_channel.position += Vector2(-140, -124)
	_channel.size = Vector2(280, 10)
	_channel.visible = false
	add_child(_channel)
	_place(_purse, Control.PRESET_BOTTOM_RIGHT, Vector2(-344, -56), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_news, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -150), HORIZONTAL_ALIGNMENT_CENTER)
	_news.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for panel: Control in [bag, stall, trade]:
		add_child(panel)
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(path)
	path.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	path.grow_horizontal = Control.GROW_DIRECTION_BOTH
	path.grow_vertical = Control.GROW_DIRECTION_BOTH
	# İçeriği kısalınca panel de kısalsın diye ortalayan kabın içinde.
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.add_child(map)
	middle.add_child(fall)
	add_child(mini_map)
	mini_map.visible = false
	mini_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mini_map.offset_left = -MINI_MAP - 16.0
	mini_map.offset_right = -16.0
	mini_map.offset_top = 16.0
	mini_map.offset_bottom = MINI_MAP + 16.0
	bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	bag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(admin)
	admin.grow_vertical = Control.GROW_DIRECTION_BOTH
	for panel: Control in [stall, trade, admin]:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	add_child(menu)
	refresh_help()
	get_viewport().size_changed.connect(_arrange_corner)
	_corner.minimum_size_changed.connect(_arrange_corner)
	_arrange_corner()


## Dar ekranda ya da büyütülmüş arayüzde sol köşe yetenek çubuğunun üstüne çıkar.
func _arrange_corner() -> void:
	var needed := _corner.get_combined_minimum_size()
	var skills := _skills.get_combined_minimum_size()
	var fits := 24.0 + needed.x + 12.0 <= (get_viewport().get_visible_rect().size.x - skills.x) * 0.5
	_corner.size = needed
	_corner.offset_left = 24.0
	_corner.offset_bottom = -20.0 if fits else -skills.y - 30.0
	_corner.offset_top = _corner.offset_bottom - needed.y
	_corner.offset_right = 24.0 + needed.x
	_purse.offset_bottom = -12.0 if fits else _corner.offset_bottom
	_purse.offset_top = _purse.offset_bottom - 44.0
	_wounds.offset_bottom = _corner.offset_top - 6.0
	_wounds.offset_top = _wounds.offset_bottom - 20.0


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
	_training.position.y = MINI_MAP + 24.0
	_last.position.y = MINI_MAP + 50.0


## Yönün ve rotan; üst ortadaki bölge yazısının altında (10.3, 10.4).
func show_route(text: String) -> void:
	_route.text = text


func has_map() -> bool:
	return _has_map


func refresh_map(client: MatchClient) -> void:
	mini_map.show_chart()
	map.refresh(client)


func show_purse(money: int) -> void:
	_purse.text = "Para: %d\n%s" % [money, Keybinds.fill("[toggle_bag]: çanta   [toggle_path]: yolun   [toggle_map]: harita   [toggle_help]: tuşlar")]


## Alt ortada birkaç saniye duran kısa haber; en çok dördü birden görünür.
func add_news(text: String) -> void:
	_news_lines.append([text, 5.0])
	if _news_lines.size() > 4:
		_news_lines.pop_front()


func _process(delta: float) -> void:
	for line: Array in _news_lines.duplicate():
		line[1] -= delta
		if line[1] <= 0.0:
			_news_lines.erase(line)
	_news.text = "\n".join(_news_lines.map(func(line: Array) -> String: return line[0]))


func show_fighter(s: FighterState, def: FighterDef, rules: CombatRules, delta: float) -> void:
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
	_message_left -= delta
	_center.visible = not fall.visible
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
	_wounds.text = ", ".join(parts)


## Dilim sınırı aşılınca (B2 Okunabilirlik).
func announce_zone(zone: int) -> void:
	_announce(RISKS[zone])


func show_safe_place(place: String) -> void:
	_region.text = "%s\nTam güvenli alan" % place
	_region.add_theme_color_override("font_color", SAFE)
	mini_map.visible = false


func show_region(place: String, zone: int, weather: String = "") -> void:
	mini_map.visible = _has_map and not has_open_panel()
	_region.text = "%s\n%s\n%s" % [place, RISKS[clampi(zone, 0, RISKS.size() - 1)], weather]
	_region.add_theme_color_override("font_color", RISK_COLORS[clampi(zone, 0, RISKS.size() - 1)])


func show_prompt(text: String) -> void:
	_prompt.text = Keybinds.fill(text)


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


func show_mode(text: String) -> void:
	_training.text = Keybinds.fill(text)


func toggle_help() -> void:
	show_help(not _is_help_wanted)


func show_help(is_wanted: bool) -> void:
	_is_help_wanted = is_wanted
	refresh_help()


## Açık panel yardım yazısının ve küçük haritanın üstüne biner; o sırada ikisi gizlenir.
func refresh_help() -> void:
	_help.text = Keybinds.fill(_help_text)
	_help.visible = _is_help_wanted and not has_open_panel()
	first_steps.forget()
	first_steps.visible = first_steps.visible and not _help.visible and not has_open_panel()
	mini_map.visible = _has_map and not has_open_panel()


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


func _place(label: Label, preset: Control.LayoutPreset, offset: Vector2, align: HorizontalAlignment) -> void:
	label.set_anchors_and_offsets_preset(preset)
	label.position += offset
	if preset == Control.PRESET_CENTER_TOP:
		# Uzun satır iki yana birden büyür.
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.custom_minimum_size.x = 320
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7, 0.85))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
