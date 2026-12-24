class_name BagGrid
extends Control
## Izgara çantanın çizimi ve sürükleme (B19). Eşyayı değiştirmez; seçimi ve taşıma isteğini bildirir.

signal picked(index: int)
signal used(index: int)
signal moved(index: int, cell: Vector2i)

var items: Array[Item] = []
var grid := Vector2i(8, 6)
var selected := -1
## Takasa konmuş olanlar soluk çizilir.
var offered: PackedInt32Array = []

## Bir karenin kenarı.
var cell_side := 46.0

var _held := -1
var _grab := Vector2i.ZERO
var _mouse := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(grid) * cell_side


func resize_cells(side: float) -> void:
	cell_side = side
	custom_minimum_size = Vector2(grid) * cell_side
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		if _held >= 0:
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := Vector2i((event.position / cell_side).floor())
		if event.pressed:
			var index := _at(cell)
			picked.emit(index)
			if index >= 0:
				_held = index
				_grab = cell - items[index].cell
				if event.double_click:
					_held = -1
					used.emit(index)
		elif _held >= 0:
			var index := _held
			_held = -1
			if index < items.size() and cell - _grab != items[index].cell:
				# Yığının üstüne bırakılırsa birleşir; bunun için imlecin altındaki kare gider.
				var under := _at(cell)
				var to := cell if under >= 0 and under != index and items[under].stacks_with(items[index]) else cell - _grab
				if Rect2i(Vector2i.ZERO, grid).has_point(to):
					moved.emit(index, to)
		accept_event()
		queue_redraw()


## Simgede yazmayan ad, imleç üstünde durunca görünür.
func _get_tooltip(at: Vector2) -> String:
	var index := _at(Vector2i((at / cell_side).floor()))
	return UiKit.item_name(items[index]) if index >= 0 else ""


func _draw() -> void:
	for x in grid.x:
		for y in grid.y:
			var box := Rect2(Vector2(x, y) * cell_side, Vector2.ONE * cell_side).grow(-1)
			draw_rect(box, Color(UiKit.PIT, 0.85))
			draw_rect(box, Color(UiKit.IRON, 0.45), false, 1.0)
	for i in items.size():
		if i != _held:
			_draw_item(i, Vector2(items[i].cell) * cell_side)
	if _held >= 0 and _held < items.size():
		_draw_item(_held, _mouse - (Vector2(_grab) + Vector2.ONE * 0.5) * cell_side)


func _draw_item(index: int, at: Vector2) -> void:
	draw_item(self, items[index], Rect2(at, Vector2(items[index].def.grid) * cell_side).grow(-2), index == selected, offered.has(index))


## Kuşanma yuvası da eşyayı böyle çizer: zemin türünü, üst çizgi kalitesini, alt çubuk durumunu söyler.
static func draw_item(on: Control, item: Item, place: Rect2, is_selected: bool, is_faded: bool = false) -> void:
	on.draw_rect(place, _tint(item).darkened(0.5 if is_faded else 0.0))
	on.draw_rect(place, UiKit.TITLE if is_selected else UiKit.FRAME, false, 2.0 if is_selected else 1.0)
	var font := on.get_theme_default_font()
	var icon := UiKit.item_icon(item.def)
	if icon:
		# Çantada kapladığı yerin oranı korunur; yuvada bozulmasın.
		var fit := icon.get_size() * minf(place.size.x / icon.get_width(), place.size.y / icon.get_height())
		on.draw_texture_rect(icon, Rect2(place.get_center() - fit * 0.5, fit), false, Color(1, 1, 1, 0.5 if is_faded else 1.0))
	else:
		on.draw_string(font, place.position + Vector2(4, 13), item.def.name, HORIZONTAL_ALIGNMENT_LEFT, place.size.x - 5, 12)
	if item.quality > 0:
		on.draw_line(place.position + Vector2.ONE, place.position + Vector2(place.size.x - 1, 1), UiKit.QUALITY[item.quality], 2.0)
	if item.count > 1:
		var corner := place.end - Vector2(28, 5)
		on.draw_string_outline(font, corner, str(item.count), HORIZONTAL_ALIGNMENT_RIGHT, 24, 15, 5, Color.BLACK)
		on.draw_string(font, corner, str(item.count), HORIZONTAL_ALIGNMENT_RIGHT, 24, 15, Color.WHITE)
	if item.def.wears_out():
		var bar := Rect2(place.position.x + 4, place.end.y - 6, place.size.x - 8, 3)
		on.draw_rect(bar, Color(0, 0, 0, 0.7))
		on.draw_rect(Rect2(bar.position, Vector2(bar.size.x * item.ceiling, 3)), UiKit.IRON)
		var is_low := item.durability < Balance.num("condition.damaged_below")
		on.draw_rect(Rect2(bar.position, Vector2(bar.size.x * item.durability, 3)), UiKit.WARN if is_low else Color(0.55, 0.62, 0.42))


static func _tint(item: Item) -> Color:
	if item.def.slot == ItemDef.Slot.WEAPON:
		return Color(0.2, 0.22, 0.24)
	if item.def.is_wearable():
		return Color(0.22, 0.17, 0.12)
	return Color(0.24, 0.13, 0.12) if item.def.potion else Color(0.16, 0.18, 0.14)


func _at(cell: Vector2i) -> int:
	for i in items.size():
		if Rect2i(items[i].cell, items[i].def.grid).has_point(cell):
			return i
	return -1
