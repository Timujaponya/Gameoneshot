class_name WorkerRows
extends VBoxContainer
## NPC işçi tutma ve işçinin başı (B12 NPC emeği). Workers.view_hire ile Workers.view'ı çizer; sandığı StallPanel gösterir.

const Op := GameWorld.Op
const State := Workers.State
const STATES: Array[String] = ["İş bekliyor", "Çalışıyor", "Vardiya dışında, dinleniyor", "Malzeme bitti", "Ücret bitti", "Sandıkta yer yok",
	"Yakında dövüş var, iş durdu"]
const PAYMENTS: Array[int] = [20, 100]

var _ask: Callable


func _init(asked: Callable) -> void:
	_ask = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)


## Kâtipte ve lonca atölyesinde: tuttukların ve tutabileceklerin.
static func hiring(view: Dictionary, money: int, asked: Callable) -> WorkerRows:
	var rows := WorkerRows.new(asked)
	rows._show_hiring(view, money)
	return rows


## İşçinin başı.
static func working(view: Dictionary, belongings: NetMessages.Belongings, box: Array[Item], asked: Callable) -> WorkerRows:
	var rows := WorkerRows.new(asked)
	rows._show_worker(view, belongings, box)
	return rows


static func trade_name(trade: int) -> String:
	return Balance.text("skills.%s.name" % Workers.TRADES[trade])


func _show_hiring(view: Dictionary, money: int) -> void:
	UiKit.label(self, "İşçi tut", UiKit.TITLE)
	UiKit.row_label(self, "Sen yokken de çalışır: gündüzleri, verdiğin malzeme ve ücretle. Takımda en çok %s kaliteye çıkar, imza atmaz. Saldırıya açıktır; ölürse sandığı ortada kalır."
			% Balance.list("quality.names")[int(Balance.num("workers.gear_quality_max"))].to_lower(), UiKit.DIM)
	for one: Dictionary in view.mine:
		UiKit.row_label(self, "%s, %s: %s. Ücret için %d para" % [trade_name(int(one.trade)), one.town if one.town else "atölyede",
				STATES[int(one.state)].to_lower(), int(one.purse)], UiKit.TEXT if int(one.state) in [State.WORKING, State.OFF_SHIFT] else UiKit.WARN)
	if view.mine.size() >= int(view.most):
		UiKit.row_label(self, "En çok %d işçi tutabilirsin." % int(view.most), UiKit.DIM)
		return
	var line := UiKit.row(self)
	UiKit.row_label(line, "Peşin %d para. Tuttuğun %d / %d" % [int(view.price), view.mine.size(), int(view.most)])
	for trade: float in view.trades:
		UiKit.button(line, trade_name(int(trade)), func() -> void: _ask.call(Op.HIRE_WORKER, 0, int(trade), ""), money >= int(view.price))


func _show_worker(view: Dictionary, belongings: NetMessages.Belongings, box: Array[Item]) -> void:
	var state := int(view.state) as State
	var recipe := RecipeBook.shared(Balance).by_id(int(view.recipe))
	var text := STATES[state]
	if state == State.WORKING:
		text += ": %s, yaklaşık %d sn kaldı" % [recipe.output.name.to_lower(), maxi(1, ceili(Workers.seconds_for(recipe, Balance)) - int(view.done))]
	elif recipe:
		text += ". İşi: " + recipe.output.name.to_lower()
	UiKit.row_label(self, text, UiKit.TEXT if state in [State.WORKING, State.OFF_SHIFT] else UiKit.WARN)
	var line := UiKit.row(self)
	UiKit.row_label(line, "Ücret için yatırdığın: %d para" % int(view.purse))
	for sum in PAYMENTS:
		UiKit.button(line, "+%d" % sum, func() -> void: _ask.call(Op.PAY_WORKER, sum, 0, ""), belongings.money >= sum)
	UiKit.button(line, "Yol ver", func() -> void: _ask.call(Op.DISMISS_WORKER, 0, 0, ""), box.is_empty())
	UiKit.label(self, "Yapabildikleri", UiKit.TITLE)
	for one in RecipeBook.shared(Balance).all:
		if not Workers.can_make(int(view.trade), one, Balance):
			continue
		var needs: PackedStringArray = []
		for i in one.inputs.size():
			var have := 0
			for item in box:
				have += item.count if item.def == one.inputs[i] else 0
			needs.append("%s %d/%d" % [one.inputs[i].name.to_lower(), have, one.amounts[i]])
		line = UiKit.row(self)
		UiKit.row_label(line, "%s%s\n    %s. %d para, %d sn" % [one.output.name, " x%d" % one.count if one.count > 1 else "", ", ".join(needs),
				Workers.wage_for(one, Balance), roundi(Workers.seconds_for(one, Balance))], UiKit.TEXT if one == recipe else UiKit.DIM)
		UiKit.button(line, "Seçili" if one == recipe else "Bunu yap", func() -> void: _ask.call(Op.SET_WORK, 0, one.id, ""), one != recipe)
