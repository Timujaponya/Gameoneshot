class_name Hud
extends CanvasLayer
## Sol altta can ve stamina (B19). Hedef çubuğu yoktur; kuklanın durumu dünyadan okunur.
## Üst köşelerdeki yazılar yalnızca antrenman alanı içindir.

const HELP := """WASD  yürü        Shift  koş
Fare  bakış yönü
Sol tık  hafif saldırı (3'lü zincir)
R / orta tık  ağır saldırı
Sağ tık (basılı)  block
Q  parry        Space  kaçış
F  zıpla        V  kamera değiştir
Tekerlek  yakınlaştır
1-4  kukla kipi        T  sıfırla
Esc  fareyi bırak, bir daha Esc menü
H  yardımı gizle"""
const ZONES: Array[String] = ["baş", "gövde", "kol", "bacak"]
const BANDS: Array[String] = ["dik", "eğik", "sıyırma"]

var _health := _Bar.new(Color(0.55, 0.13, 0.11))
var _stamina := _Bar.new(Color(0.42, 0.5, 0.27))
var _help := Label.new()
var _training := Label.new()
var _last := Label.new()
var _center := Label.new()
var _hurt := ColorRect.new()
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
	bars.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bars.position += Vector2(24, -62)
	bars.add_theme_constant_override("separation", 6)
	bars.add_child(_health)
	bars.add_child(_stamina)
	add_child(bars)
	_place(_help, Control.PRESET_TOP_LEFT, Vector2(20, 16), HORIZONTAL_ALIGNMENT_LEFT)
	_help.text = HELP
	_place(_training, Control.PRESET_TOP_RIGHT, Vector2(-340, 16), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_last, Control.PRESET_TOP_RIGHT, Vector2(-340, 42), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_center, Control.PRESET_CENTER, Vector2(-160, -130), HORIZONTAL_ALIGNMENT_CENTER)
	_center.add_theme_font_size_override("font_size", 26)


func show_fighter(s: FighterState, def: FighterDef, rules: CombatRules, delta: float) -> void:
	_health.update(s.health / def.health, delta)
	_stamina.mark = rules.exhausted_until
	_stamina.dimmed = s.exhausted
	_stamina.update(s.stamina / def.stamina, delta)
	_hurt.color.a = maxf(0.0, _hurt.color.a - delta * 0.8)
	_center.text = "Yere düştün. Birazdan yeniden başlıyor." if s.is_down() else _notice


## Antrenman dışındaki sahne kendi yardım metnini ve rakibin adını verir.
func set_texts(help: String, foe: String, foe_genitive: String) -> void:
	_help.text = help
	_foe = foe
	_foe_genitive = foe_genitive


## Ekran ortasında kalan yazı; boş metin kaldırır.
func show_notice(text: String) -> void:
	_notice = text
	_center.text = text


func show_mode(text: String) -> void:
	_training.text = text


func toggle_help() -> void:
	_help.visible = not _help.visible


func show_event(event: CombatEvent, player_id: int) -> void:
	var mine := event.source == player_id
	if not mine and event.target != player_id:
		return
	match event.type:
		CombatEvent.Type.HIT:
			_last.text = "%s %s, %s, %d hasar%s" % ["Vurdun:" if mine else "Vuruldun:", ZONES[event.zone],
					BANDS[event.band], roundi(event.damage), ", zayıf nokta" if event.critical else ""]
			if not mine:
				_hurt.color.a = 0.12 + 0.12 * event.power
		CombatEvent.Type.BLOCKED:
			_last.text = _foe + " blokladı" if mine else "Blokladın"
		CombatEvent.Type.PARRIED:
			_last.text = "Parry! %s sendeledi" % _foe if mine else _foe + " parry etti"
		CombatEvent.Type.GUARD_BROKEN:
			_last.text = _foe_genitive + " savunması kırıldı" if mine else "Savunman kırıldı"
		CombatEvent.Type.DENIED:
			if mine:
				_stamina.warn = 1.0


func _place(label: Label, preset: Control.LayoutPreset, offset: Vector2, align: HorizontalAlignment) -> void:
	label.set_anchors_and_offsets_preset(preset)
	label.position += offset
	label.custom_minimum_size.x = 320
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7, 0.85))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
