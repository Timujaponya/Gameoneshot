class_name GameWindow
extends PanelContainer
## Bütün oyun pencerelerinin ortak iskeleti (B19 Arayüz dili): başlık şeridi, sağında kısa bilgi ve kapatma düğmesi,
## altında gövde. Yeni ekran bundan türer, _ready içinde build çağırır ve body'yi doldurur; görünüm ui_theme.tres'ten gelir.

## Kapatma düğmesine basıldı; pencereyi açan kapatır.
signal closed

## Hud pencereyi buna göre yerleştirir. LEFT ve RIGHT boydan boya uzanır, MIDDLE içeriği ya da wish kadardır.
enum Place { LEFT, RIGHT, MIDDLE }

var side := Place.MIDDLE
## İstenen boy; yer darsa kısalır. y 0 ise içerik kadar.
var wish := Vector2(560, 0)
var body := VBoxContainer.new()

var _title: Label
var _head_note: Label
var _shut: Button
var _area := Rect2()


func build(title: String, new_side: Place, new_wish: Vector2) -> void:
	visible = false
	side = new_side
	wish = new_wish
	theme_type_variation = &"WindowFrame"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var head := PanelContainer.new()
	head.theme_type_variation = &"WindowHead"
	column.add_child(head)
	var line := UiKit.row(head)
	_title = UiKit.label(line, title)
	_title.theme_type_variation = &"WindowTitle"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	_head_note = UiKit.label(line, "", UiKit.DIM)
	_shut = UiKit.button(line, "×", closed.emit)
	_shut.theme_type_variation = &"Close"
	_shut.tooltip_text = Keybinds.fill("Kapat ([release_mouse])")
	var margin := MarginContainer.new()
	margin.theme_type_variation = &"WindowBody"
	margin.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(margin)
	body.add_theme_constant_override("separation", 8)
	margin.add_child(body)
	minimum_size_changed.connect(_settle)


func set_title(text: String) -> void:
	_title.text = text


## Başlığın sağındaki kısa bilgi: para, yük, puan.
func set_note(text: String, color: Color = UiKit.DIM) -> void:
	_head_note.text = text
	_head_note.add_theme_color_override("font_color", color)


## Kullanabileceği alan; ekran ya da oyun ekranı değişince Hud verir.
func fit(area: Rect2) -> void:
	_area = area
	_settle()


## İçeriği uzayıp kısalabilen gövde.
func scroll_body() -> VBoxContainer:
	return UiKit.scroll(body)


func _settle() -> void:
	if not _area.has_area():
		return
	var tall := _area.size.y if side != Place.MIDDLE else (minf(wish.y, _area.size.y) if wish.y > 0.0 else 0.0)
	size = Vector2(minf(wish.x, _area.size.x), tall)
	match side:
		Place.LEFT:
			position = _area.position
		Place.RIGHT:
			position = Vector2(_area.end.x - size.x, _area.position.y)
		Place.MIDDLE:
			position = (_area.get_center() - size * 0.5).max(_area.position).round()
