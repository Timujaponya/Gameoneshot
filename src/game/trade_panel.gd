class_name TradePanel
extends PanelContainer
## Birebir takas ekranı (4.1-1). Önce iki taraf kilitler, sonra ikisi de onaylar; kilitliyken teklif değişmez.

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)

const Op := GameWorld.Op

var _column := VBoxContainer.new()


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiKit.panel_style())
	custom_minimum_size.x = 500
	_column.add_theme_constant_override("separation", 6)
	add_child(_column)


func show_trade(trade: NetMessages.TradeView, belongings: NetMessages.Belongings) -> void:
	visible = trade.partner != 0
	if not visible:
		return
	UiKit.clear(_column)
	var is_frozen := trade.is_locked and trade.is_their_locked
	UiKit.label(_column, "Takas: %s" % People.name_of(trade.partner), UiKit.TITLE)
	UiKit.label(_column, "Senin teklifin%s" % _state(trade.is_locked, trade.is_confirmed), UiKit.TITLE)
	for index in trade.my_items:
		if index < belongings.bag.size():
			_show_item(belongings.bag[index])
	var line := UiKit.row(_column)
	UiKit.row_label(line, "Para (sende %d)" % belongings.money)
	var money := UiKit.number_box(line, belongings.money, trade.my_money)
	money.editable = not is_frozen
	UiKit.button(line, "Koy", func() -> void: asked.emit(Op.TRADE_MONEY, -1, int(money.value), 0), not is_frozen)
	_column.add_child(HSeparator.new())
	UiKit.label(_column, "Karşı teklif%s" % _state(trade.is_their_locked, trade.is_their_confirmed), UiKit.TITLE)
	for item in trade.their_items:
		_show_item(item)
	UiKit.label(_column, "Para: %d" % trade.their_money)
	_column.add_child(HSeparator.new())
	UiKit.row_label(_column, "Teklif değişmez. İki taraf da onaylayınca takas olur." if is_frozen
			else "Çantandan eşya seçip teklif et. İki taraf da kilitleyince onay açılır; her değişiklik kilidi kaldırır.", UiKit.DIM)
	line = UiKit.row(_column)
	if is_frozen:
		UiKit.button(line, "Onayla", func() -> void: asked.emit(Op.TRADE_CONFIRM, -1, 0, 0), not trade.is_confirmed)
	else:
		UiKit.button(line, "Teklifi kilitle", func() -> void: asked.emit(Op.TRADE_LOCK, -1, 0, trade.revision), not trade.is_locked)
	UiKit.button(line, "Vazgeç", func() -> void: asked.emit(Op.TRADE_CANCEL, -1, 0, 0))


func _show_item(item: Item) -> void:
	var condition := UiKit.condition_text(item)
	UiKit.label(_column, "    " + UiKit.item_name(item) + (", " + condition if condition else ""), UiKit.QUALITY[item.quality])


static func _state(is_locked: bool, is_confirmed: bool) -> String:
	return "   (onayladı)" if is_confirmed else ("   (kilitli)" if is_locked else "")
