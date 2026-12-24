class_name HelpCard
extends PanelContainer
## Tuş listesi (H). Oyunu durdurmaz ve fareyi almaz; denerken bakılabilsin diye solda durur.
## Metnin biçimi: "# Bölüm" başlık, "tuşlar | iş" satır. Tuşlar [iş] adıyla yazılır, aralarında boşluk olur.

const KEYS_WIDTH := 88.0
const COLUMN_WIDTH := 292.0

var _text := ""


func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE


func show_text(text: String) -> void:
	_text = text
	refresh()


## Tuşlar değişmiş olabilir; her açılışta yeniden yazılır.
func refresh() -> void:
	UiKit.clear(self)
	var columns := UiKit.row(self)
	columns.add_theme_constant_override("separation", 18)
	var sections := _text.strip_edges().split("# ", false)
	var total := _text.count("\n")
	var column := _add_column(columns)
	var count := 0
	for section in sections:
		var lines := section.strip_edges().split("\n")
		# Bölüm bölünmez; ilk sütun yarıya gelince ikincisi başlar.
		if count > 0 and count + lines.size() * 0.5 > total * 0.5 and columns.get_child_count() == 1:
			column = _add_column(columns)
		count += lines.size()
		UiKit.heading(column, lines[0])
		for line in lines.slice(1):
			_add_line(column, line.get_slice("|", 0).strip_edges(), line.get_slice("|", 1).strip_edges())
	size = Vector2.ZERO


func _add_column(parent: Node) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.custom_minimum_size.x = COLUMN_WIDTH
	made.add_theme_constant_override("separation", 1)
	parent.add_child(made)
	return made


func _add_line(column: Node, keys: String, what: String) -> void:
	var line := UiKit.row(column)
	var caps := HBoxContainer.new()
	caps.custom_minimum_size.x = KEYS_WIDTH
	caps.add_theme_constant_override("separation", 3)
	line.add_child(caps)
	for one in keys.split(" ", false):
		UiKit.key_cap(caps, one)
	UiKit.hint(line, what)
