class_name MapPanel
extends PanelContainer
## Büyük harita ve keşif defteri (M). Fare istemez; açıkken yürünebilir.

const SIZE := 520.0

var map := MapView.new(true)

var _log := VBoxContainer.new()
var _title: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	map.custom_minimum_size = Vector2(SIZE, SIZE)
	row.add_child(map)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 330
	row.add_child(column)
	_title = UiKit.label(column, "", UiKit.TITLE)
	column.add_child(_log)


func refresh(client: MatchClient) -> void:
	map.show_chart()
	if not visible:
		return
	var walked := client.chart.cells.count(Chart.Cell.WALKED)
	_title.text = "Keşif defteri   %d XP   açılan: %%%d" % [client.chart.xp, floori(100.0 * walked / client.chart.cells.size())]
	UiKit.clear(_log)
	for i in client.chart.stages.size():
		if client.chart.stages[i] >= Chart.Stage.REACHED:
			UiKit.row_label(_log, MapView.describe(client, i),
					UiKit.TEXT if client.chart.stages[i] >= Chart.Stage.RESEARCHED else UiKit.DIM)
	if _log.get_child_count() == 0:
		UiKit.row_label(_log, "Henüz bir yere ulaşmadın.", UiKit.DIM)
