class_name TradePanel
extends GameWindow
## Birebir takas ekranı (4.1-1). Önce iki taraf kilitler, sonra ikisi de onaylar; kilitliyken teklif değişmez.

signal asked(op: GameWorld.Op, bag_index: int, amount: int, target: int)

const Op := GameWorld.Op

var _column: VBoxContainer
var _foot := VBoxContainer.new()


func _ready() -> void:
	build("Takas", Place.LEFT, Vector2(520, 0))
	_column = scroll_body()
	body.add_child(_foot)


func show_trade(trade: NetMessages.TradeView, belongings: NetMessages.Belongings) -> void:
	visible = trade.partner != 0
	if not visible:
		return
	UiKit.clear(_column)
	UiKit.clear(_foot)
	var is_frozen := trade.is_locked and trade.is_their_locked
	set_title("Takas: %s" % People.name_of(trade.partner))
	set_note("Paran: %d" % belongings.money)
	UiKit.heading(_column, "Senin teklifin%s" % _state(trade.is_locked, trade.is_confirmed))
	for index in trade.my_items:
		if index < belongings.bag.size():
			_show_item(belongings.bag[index])
	var line := UiKit.row(_column)
	UiKit.row_label(line, "Para")
	var money := UiKit.number_box(line, belongings.money, trade.my_money)
	money.editable = not is_frozen
	UiKit.button(line, "Koy", func() -> void: asked.emit(Op.TRADE_MONEY, -1, int(money.value), 0), not is_frozen)
	UiKit.heading(_column, "Karşı teklif%s" % _state(trade.is_their_locked, trade.is_their_confirmed))
	for item in trade.their_items:
		_show_item(item)
	UiKit.label(_column, "Para: %d" % trade.their_money)
	UiKit.hint(_foot, "Teklif değişmez. İki taraf da onaylayınca takas olur." if is_frozen
			else "Çantandan eşya seçip teklif et. İki taraf da kilitleyince onay açılır; her değişiklik kilidi kaldırır.")
	line = UiKit.row(_foot)
	if is_frozen:
		UiKit.primary(line, "Onayla", func() -> void: asked.emit(Op.TRADE_CONFIRM, -1, 0, 0), not trade.is_confirmed)
	else:
		UiKit.primary(line, "Teklifi kilitle", func() -> void: asked.emit(Op.TRADE_LOCK, -1, 0, trade.revision), not trade.is_locked)
	UiKit.button(line, "Vazgeç", func() -> void: asked.emit(Op.TRADE_CANCEL, -1, 0, 0))


func _show_item(item: Item) -> void:
	UiKit.item_entry(_column, item, UiKit.facts_of(item))


static func _state(is_locked: bool, is_confirmed: bool) -> String:
	return ": onayladı" if is_confirmed else (": kilitli" if is_locked else "")
