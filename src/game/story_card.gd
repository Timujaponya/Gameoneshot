class_name StoryCard
extends PanelContainer
## Dışarıda yaşanan hikâye anının yazısı (B18): ekranın üstünde bir süre durur, günlükte kalır.

const WIDTH := 460.0
const BASE_S := 5.0
const LETTERS_S := 16.0

var _column: VBoxContainer
var _title: Label
var _text: Label
var _left := 0.0


func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_column = VBoxContainer.new()
	_column.mouse_filter = MOUSE_FILTER_IGNORE
	_column.custom_minimum_size.x = WIDTH
	add_child(_column)
	_title = UiKit.row_label(_column, "", UiKit.TITLE)
	_title.theme_type_variation = &"Strong"
	_text = UiKit.row_label(_column, "")


func tell(title: String, text: String) -> void:
	_title.text = title
	_text.text = text
	_left = BASE_S + text.length() / LETTERS_S
	size = Vector2.ZERO


## Yazı sütununu ekranın bıraktığı yere göre daraltır ya da genişletir.
func fit_width(room: float) -> void:
	_column.custom_minimum_size.x = minf(WIDTH, room - get_theme_stylebox("panel").get_minimum_size().x)


## is_free: üstünü kapatan bir ekran yok. Kapalıyken süre işlemez.
func advance(delta: float, is_free: bool) -> void:
	visible = _left > 0.0 and is_free
	if visible:
		_left -= delta
