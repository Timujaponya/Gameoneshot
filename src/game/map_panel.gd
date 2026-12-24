class_name MapPanel
extends PanelContainer
## Büyük harita, defter ve çizilmiş haritalar (M; 10.1-10.6). İsteği yalnızca bildirir; açıkken yürünebilir.

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int, text: String)

const Op := GameWorld.Op
const Part := MapDesk.Part
const SIZE := 520.0
enum Tool { LOOK, MARK, LINE, ROUTE, RUB }
const TOOL_NAMES: Array[String] = ["Bak", "İşaret", "Çizgi", "Rota", "Sil"]
const TOOL_HINTS: Array[String] = ["Çantandaki bir haritayı açarsan kendi haritanın üstüne serilir.",
		"Haritada bir yere tıkla. Açık işaretler çizdiğin haritalara geçebilir.",
		"Basılı tutup sürükle.",
		"Sırayla tıkla; her tıklama rotaya bir nokta ekler.",
		"Silinecek işarete, çizgiye ya da rota noktasına tıkla."]
const PART_NAMES: Dictionary[int, String] = {Part.MARKS: "açık işaretler", Part.LINES: "çizgiler", Part.ROUTE: "rota", Part.SIGHTS: "gözlemler"}
const SLICES: Array[String] = ["Bütün bildiğim", "Yeşil Bölge", "Sarı Bölge", "Kırmızı Bölge", "Siyah Bölge"]
## Silgi bu kadar metre yakındakini bulur.
const RUB_RANGE := 9.0

var map := MapView.new(true)

var _client: MatchClient
var _tool := Tool.LOOK
var _tools: Array[Button] = []
var _hint: Label
var _title: Label
var _list := VBoxContainer.new()
var _party := VBoxContainer.new()
## Gösterilen üyeler; değişmedikçe düğmeler yeniden kurulmaz.
var _members: PackedInt32Array = []
var _mark_form := HBoxContainer.new()
var _icon := OptionButton.new()
var _text := LineEdit.new()
var _is_open := UiKit.check_box()
var _draw_form := VBoxContainer.new()
var _name := LineEdit.new()
var _slice := OptionButton.new()
var _parts: Dictionary[int, CheckBox] = {}
var _navigation := Navigation.new(Balance)
## Açık haritanın numarası; içeriği sunucudan gelince serilir.
var _open_sheet := 0


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	map.custom_minimum_size = Vector2(SIZE, SIZE)
	map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(map)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 390
	row.add_child(column)
	_title = UiKit.label(column, "", UiKit.TITLE)
	var tools := UiKit.row(column)
	for i in Tool.size():
		var made := UiKit.button(tools, TOOL_NAMES[i], _pick.bind(i))
		made.toggle_mode = true
		_tools.append(made)
	_hint = UiKit.label(column, "", UiKit.DIM, 12)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(390, 36)
	_build_mark_form(column)
	_build_draw_form(column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_party)
	column.move_child(_party, 1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	map.clicked.connect(_on_clicked)
	map.drawn.connect(func(points: PackedVector2Array) -> void: _ask(Op.DRAW_LINE, 0, 0, MapInk.text_of(points)))
	_pick(Tool.LOOK)


func _build_mark_form(parent: Node) -> void:
	parent.add_child(_mark_form)
	for one in MapInk.ICON_NAMES:
		_icon.add_item(one)
	_icon.focus_mode = Control.FOCUS_NONE
	_mark_form.add_child(_icon)
	_text.placeholder_text = "not"
	_text.max_length = MapInk.TEXT_LENGTH
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mark_form.add_child(_text)
	_is_open.text = "açık"
	_is_open.focus_mode = Control.FOCUS_NONE
	_mark_form.add_child(_is_open)
	# Adı yazıp Enter'a basan yürümeye dönsün.
	for one: LineEdit in [_text, _name]:
		one.add_theme_font_size_override("font_size", 13)
		one.text_submitted.connect(func(_said: String) -> void: one.release_focus())


func _build_draw_form(parent: Node) -> void:
	parent.add_child(_draw_form)
	var line := UiKit.row(_draw_form)
	_name.placeholder_text = "haritanın adı"
	_name.max_length = int(Balance.num("navigation.title_length"))
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_name)
	for one in SLICES:
		_slice.add_item(one)
	_slice.add_theme_font_size_override("font_size", 13)
	_icon.add_theme_font_size_override("font_size", 13)
	_slice.focus_mode = Control.FOCUS_NONE
	line.add_child(_slice)
	var flow := HFlowContainer.new()
	_draw_form.add_child(flow)
	for part in PART_NAMES:
		var box := UiKit.check_box()
		box.text = PART_NAMES[part]
		box.focus_mode = Control.FOCUS_NONE
		box.add_theme_font_size_override("font_size", 12)
		flow.add_child(box)
		_parts[part] = box
	UiKit.button(flow, "Parşömene çiz", _draw_map)


func _pick(tool: Tool) -> void:
	_tool = tool
	for i in _tools.size():
		_tools[i].set_pressed_no_signal(i == tool)
	map.is_drawing = tool == Tool.LINE
	_hint.text = TOOL_HINTS[tool]
	_mark_form.visible = tool == Tool.MARK
	if _client:
		refresh(_client)


func refresh(client: MatchClient) -> void:
	_client = client
	map.show_chart()
	var held := client.belongings.bag.filter(func(item: Item) -> bool: return item.sheet != null and item.sheet.id == _open_sheet)
	# Harita elden çıkınca üstüne serili kalmaz.
	map.sheet = client.sheets.get(_open_sheet) if not held.is_empty() else null
	if not visible:
		return
	show_party()
	var walked := client.chart.cells.count(Chart.Cell.WALKED)
	_title.text = "Harita ve defter   %d XP   açılan: %%%d" % [client.chart.xp, floori(100.0 * walked / client.chart.cells.size())]
	_draw_form.visible = _tool == Tool.LOOK and _blank() >= 0
	UiKit.clear(_list)
	if _tool == Tool.LOOK:
		_list_maps(client)
	if not client.ink.route.is_empty():
		var line := UiKit.row(_list)
		UiKit.row_label(line, "Rota: %d nokta" % client.ink.route.size(), UiKit.TITLE)
		UiKit.button(line, "Rotayı sil", _ask.bind(Op.SET_ROUTE))
	if _tool != Tool.LOOK or not client.ink.marks.is_empty():
		_list_marks(client)
	if _tool == Tool.LOOK or _tool == Tool.ROUTE:
		_list_places(client)


## Grubun; yalnızca öncü birini çıkarabilir (10.17).
func show_party() -> void:
	var members: PackedInt32Array = []
	if _client.party != 0:
		for one in _client.companions:
			members.append(one.number)
	if members == _members:
		return
	_members = members
	UiKit.clear(_party)
	if members.is_empty():
		return
	var head := UiKit.row(_party)
	UiKit.row_label(head, "Grubun: %d kişi" % members.size(), UiKit.TITLE)
	UiKit.button(head, "Gruptan ayrıl", _ask.bind(Op.PARTY_LEAVE))
	for i in members.size():
		var line := UiKit.row(_party)
		UiKit.row_label(line, People.name_of(members[i]) + (" (öncü)" if i == 0 else ""))
		if members[0] == _client.id and i > 0:
			UiKit.button(line, "Çıkar", _ask.bind(Op.PARTY_DROP, 0, members[i]))


func _list_maps(client: MatchClient) -> void:
	for i in client.belongings.bag.size():
		var item := client.belongings.bag[i]
		if item.sheet == null:
			continue
		var line := UiKit.row(_list)
		UiKit.row_label(line, UiKit.item_name(item))
		var is_shown := item.sheet.id == _open_sheet and map.sheet != null
		UiKit.button(line, "Kaldır" if is_shown else "Aç", close_sheet if is_shown else open_sheet.bind(i))
		UiKit.button(line, "Kopyala", func() -> void: asked.emit(Op.COPY_MAP, i, 0, 0, ""), _blank() >= 0)


func _list_marks(client: MatchClient) -> void:
	UiKit.label(_list, "Notların", UiKit.TITLE)
	for mark in client.ink.marks:
		var line := UiKit.row(_list)
		UiKit.row_label(line, "%s%s  (%d. gün, %s)" % [MapInk.ICON_NAMES[mark.icon], ": " + mark.text if mark.text else "",
				mark.day + 1, "açık" if mark.is_open else "gizli"], UiKit.TEXT if mark.is_open else UiKit.DIM)
		UiKit.button(line, "Gizle" if mark.is_open else "Paylaş", _ask.bind(Op.SHARE_MARK, 0, mark.id))
		UiKit.button(line, "Sil", _ask.bind(Op.UNMARK, 0, mark.id))


func _list_places(client: MatchClient) -> void:
	UiKit.label(_list, "Keşfettiklerin", UiKit.TITLE)
	var count := 0
	for i in client.chart.stages.size():
		if client.chart.stages[i] < Chart.Stage.REACHED:
			continue
		count += 1
		var line := UiKit.row(_list)
		UiKit.row_label(line, MapView.describe(client, i),
				UiKit.TEXT if client.chart.stages[i] >= Chart.Stage.RESEARCHED else UiKit.DIM)
		UiKit.button(line, "Yol öner", _suggest.bind(i))
	if count == 0:
		UiKit.row_label(_list, "Henüz bir yere ulaşmadın.", UiKit.DIM)


## Çantadaki haritayı okur ve üstüne serer.
func open_sheet(index: int) -> void:
	_open_sheet = _client.belongings.bag[index].sheet.id
	if _client.sheets.has(_open_sheet):
		refresh(_client)
	else:
		asked.emit(Op.READ_MAP, index, 0, 0, "")


func close_sheet() -> void:
	_open_sheet = 0
	refresh(_client)


func _on_clicked(at: Vector2) -> void:
	match _tool:
		Tool.MARK:
			_ask(Op.MARK, MapInk.pack(at), _icon.selected | (0x100 if _is_open.button_pressed else 0), _text.text)
			_text.clear()
			_text.release_focus()
		Tool.ROUTE:
			if _client.ink.route.size() < MapInk.MAX_ROUTE:
				var route := _client.ink.route.duplicate()
				route.append(at)
				_ask(Op.SET_ROUTE, 0, 0, MapInk.text_of(route))
		Tool.RUB:
			_rub(at)


func _rub(at: Vector2) -> void:
	var ink := _client.ink
	var best := RUB_RANGE
	var action := Callable()
	for mark in ink.marks:
		if mark.at.distance_to(at) < best:
			best = mark.at.distance_to(at)
			action = _ask.bind(Op.UNMARK, 0, mark.id)
	for i in ink.route.size():
		if ink.route[i].distance_to(at) < best:
			best = ink.route[i].distance_to(at)
			var route := ink.route.duplicate()
			route.remove_at(i)
			action = _ask.bind(Op.SET_ROUTE, 0, 0, MapInk.text_of(route))
	for i in ink.lines.size():
		for j in ink.lines[i].size() - 1:
			var away := at.distance_to(Geometry2D.get_closest_point_to_segment(at, ink.lines[i][j], ink.lines[i][j + 1]))
			if away < best:
				best = away
				action = _ask.bind(Op.RUB_LINE, 0, i)
	if action.is_valid():
		action.call()


## Bilinen güvenli yoldan rota; yoksa oyuncu elle çizer (10.4).
func _suggest(place: int) -> void:
	var me: FighterState = _client.shown.get(_client.id)
	if me == null:
		return
	if map.error_at(me) != 0.0:
		_hint.text = "Yerini kesin bilmeden yol önerilemez. Bildiğin bir yere yaklaş."
		return
	var route := _navigation.suggest(me.position, _client.layout.places[place].position, _client.chart, _client.chart_side,
			_client.layout, _client.risk)
	if route.is_empty():
		_hint.text = "Oraya bildiğin güvenli bir yol yok. Rotayı elle çizebilirsin."
	else:
		_hint.text = "Yol önerildi; yalnızca yürüdüğün güvenli yerlerden geçer."
		_ask(Op.SET_ROUTE, 0, 0, MapInk.text_of(route.slice(1) if route.size() > 1 else route))


func _draw_map() -> void:
	var parts := 0
	for part in _parts:
		parts |= part if _parts[part].button_pressed else 0
	asked.emit(Op.DRAW_MAP, _blank(), parts, _slice.selected, _name.text)
	_name.clear()
	_name.release_focus()


func _blank() -> int:
	return _client.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.is_parchment)


func _ask(op: Op, amount: int = 0, target: int = 0, text: String = "") -> void:
	asked.emit(op, -1, amount, target, text)
