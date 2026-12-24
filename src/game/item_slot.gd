class_name ItemSlot
extends Button
## Kuşanma yuvası: boşken adı, doluyken eşyanın kendisi görünür.

const SIDE := 56.0

var _name := ""
var _item: Item
var _is_chosen := false


func _init(slot_name: String) -> void:
	_name = slot_name
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(SIDE, SIDE)
	disabled = true


func show_item(item: Item, is_chosen: bool) -> void:
	_item = item
	_is_chosen = is_chosen
	disabled = item == null
	tooltip_text = "%s: %s" % [_name, UiKit.item_name(item) if item else "boş"]
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size).grow(-2)
	if _item:
		BagGrid.draw_item(self, _item, box, _is_chosen)
	else:
		draw_string(get_theme_default_font(), Vector2(2, size.y * 0.5 + 4), _name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 13, UiKit.DIM)
