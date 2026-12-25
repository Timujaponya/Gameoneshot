class_name StoryCard
extends PanelContainer
## Dışarıda yaşanan hikâye anının yazısı (B18): ekranın üstünde bir süre durur, günlükte kalır.

const WIDTH := 460.0
const BASE_S := 5.0
const LETTERS_S := 16.0

var _title: Label
var _text: Label
var _left := 0.0


func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = WIDTH
	add_child(column)
	_title = UiKit.row_label(column, "", UiKit.TITLE)
	_title.theme_type_variation = &"Strong"
	_text = UiKit.row_label(column, "")


func tell(title: String, text: String) -> void:
	_title.text = title
	_text.text = text
	_left = BASE_S + text.length() / LETTERS_S
	size = Vector2.ZERO


## is_free: üstünü kapatan bir ekran yok. Kapalıyken süre işlemez.
func advance(delta: float, is_free: bool) -> void:
	visible = _left > 0.0 and is_free
	if visible:
		_left -= delta
