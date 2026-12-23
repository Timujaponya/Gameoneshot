class_name ContractRows
extends VBoxContainer
## Kâtipteki sözleşme sayfası (12.5): oyuncunun kendi sözleşmeleri ve yeni teklif. Notary.view'ı çizer.

const Op := GameWorld.Op
const Kind := Contracts.Kind
const State := Contracts.State
const KINDS: Array[String] = ["Serbest iş", "Koruma", "Savaş hizmeti", "Zanaat siparişi"]
const STATES: Array[String] = ["imza bekliyor", "sürüyor", "ödeme bekliyor", "ödenmedi", "yargıçta", "ödendi", "kapandı", "yarıda bırakıldı", "karara bağlandı"]

var ask: Callable
var drafts: Dictionary

var _view: Dictionary
var _wars: Array


func _init(view: Dictionary, old_drafts: Dictionary, asked: Callable) -> void:
	_view = view.contracts
	# Yalnızca loncasının savaştığı savaş için asker tutulur.
	_wars = view.get("wars", []).filter(func(war: Dictionary) -> bool: return int(war.side) != Diplomacy.NOBODY and not war.asked)
	drafts = old_drafts
	ask = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	UiKit.label(self, "Sözleşmelerin", UiKit.TITLE)
	for one: Dictionary in _view.mine:
		_show(one)
	if _view.mine.is_empty():
		UiKit.row_label(self, "Yok.", UiKit.DIM)
	_show_form(view.has("authority"))


func _show(one: Dictionary) -> void:
	var state := int(one.state)
	var other := People.name_of(int(one.other))
	var line := UiKit.row(self)
	var facts: PackedStringArray = ["%s %s" % [other, "yapıyor" if one.issuer else "yaptırıyor"], "%d para" % int(one.pay),
			"teminatlı (%d)" % int(one.bond) if one.secured else "güven esaslı", STATES[state]]
	if state == State.SIGNED or state == State.CLAIMED:
		facts.append("%s kaldı" % GuardRows._span(int(one.left)))
	if state == State.OFFERED:
		facts.append("%d saatlik" % int(one.hours))
		if not one.issuer:
			facts.append("sicili %%%d" % roundi(one.record * 100.0))
	if state == State.JUDGED:
		facts.append("yapanın payı %%%d" % roundi(one.share * 100.0))
	UiKit.row_label(line, "%s\n    %s" % [_title(one), ", ".join(facts)], UiKit.TEXT if state <= State.HEARING else UiKit.DIM)
	var id := int(one.id)
	if state == State.OFFERED:
		if not one.issuer:
			_button(line, "İmzala (teminat %d)" % int(one.bond) if int(one.bond) > 0 else "İmzala", Op.SIGN_CONTRACT, id)
		_button(line, "Geri çek" if one.issuer else "Reddet", Op.END_CONTRACT, id)
	elif state == State.SIGNED:
		if one.issuer:
			_button(line, "Tamamını öde", Op.PAY_CONTRACT, id)
		else:
			if int(one.kind) == Kind.FREE:
				_button(line, "Bitti", Op.CLAIM_CONTRACT, id)
			_button(line, "Yarıda bırak", Op.END_CONTRACT, id)
			if int(one.kind) == Kind.CRAFT:
				UiKit.row_label(self, "    Bitirdiğini %s kâtibine getir, çantandan seçip teslim et." % one.town, UiKit.DIM)
	elif state in [State.CLAIMED, State.REFUSED] and one.issuer:
		_button(line, "%d öde" % int(one.due), Op.PAY_CONTRACT, id)
		if state == State.CLAIMED and not one.proven:
			_button(line, "Geri çevir", Op.REFUSE_CONTRACT, id)
	if state in [State.REFUSED, State.HEARING] and one.court:
		_show_court(one)


func _show_court(one: Dictionary) -> void:
	if one.spoke:
		UiKit.row_label(self, "    Sözünü söyledin. Karşı taraf konuşunca ya da %d dakika sonra karar çıkar." % ceili(one.left / 60.0), UiKit.DIM)
		return
	var line := UiKit.row(self)
	if one.proven:
		UiKit.row_label(line, "    İşin yapıldığı kayıtlı", UiKit.DIM)
	else:
		UiKit.row_label(line, "    Karşı tarafı gösteren, iş sürerken alınmış bir görüntü (J) ağır basar", UiKit.DIM)
	var proofs: Array = _view.evidence
	var chosen := _choice(line, "proof", ["Delil yok"] + proofs.map(func(proof: Dictionary) -> String:
		return "Görüntü %d: %s" % [int(proof.id), proof.place]))
	UiKit.button(line, "Savunmanı ver" if int(one.state) == State.HEARING else "Yargıca git", func() -> void:
		ask.call(Op.SUE, int(proofs[chosen.selected - 1].id) if chosen.selected > 0 else 0, int(one.id), ""))


func _show_form(has_court: bool) -> void:
	UiKit.label(self, "Sözleşme öner", UiKit.TITLE)
	UiKit.row_label(self, ("Teminatlıda ödül emanete alınır, yapacak olan da ödülün dörtte birini yatırır; yarıda bırakan onu yitirir. Güven esaslıda para baştan alınmaz. "
			+ "Koruma, savaş hizmeti ve siparişi dünya sayar, yapılan kadarı ödenir. Serbest işte anlaşamazsanız NPC yargıç delile ve sicile bakar.")
			if has_court else "Bu yerleşimin yargıcı yok: anlaşmazlıkta dava açılamaz.", UiKit.DIM)
	var line := UiKit.row(self)
	var kinds: Array[Kind] = [Kind.FREE, Kind.GUARD, Kind.CRAFT]
	if _wars:
		kinds.append(Kind.SERVE)
	var kind := _choice(line, "contract", kinds.map(func(one: Kind) -> String: return KINDS[one]))
	var secured := _choice(line, "secured", ["Teminatlı", "Güven esaslı"])
	var spans: Array = Balance.list("contracts.hours")
	var hours := _choice(line, "hours", spans.map(func(one: float) -> String: return "%d saat" % int(one)))
	line = UiKit.row(self)
	var unit := UiKit.label(line, "", UiKit.DIM)
	var count := UiKit.number_box(line, 4320, drafts.get("count", 30))
	count.min_value = 1
	count.value_changed.connect(func(now: float) -> void: drafts["count"] = int(now))
	var war := _choice(line, "war", _wars.map(func(one: Dictionary) -> String: return " – ".join(PackedStringArray(one.names))))
	var goods := RecipeBook.shared(Balance).all
	var item := _choice(line, "ordered", goods.map(func(one: RecipeBook.Recipe) -> String: return one.output.name))
	var quality := _choice(line, "quality", Balance.list("quality.names").map(func(one: String) -> String: return "en az " + one.to_lower()))
	var text := LineEdit.new()
	text.placeholder_text = "Yapılacak iş"
	text.max_length = int(Balance.num("board.text_length"))
	text.text = drafts.get("work", "")
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 13)
	text.text_changed.connect(func(now: String) -> void: drafts["work"] = now)
	line.add_child(text)
	var arrange := func(index: int) -> void:
		var chosen := kinds[index]
		text.visible = chosen == Kind.FREE
		count.visible = chosen != Kind.FREE
		unit.text = ["", "Yanında geçecek dakika", "Devrilecek düşman", "Adet"][chosen]
		war.visible = chosen == Kind.SERVE
		item.visible = chosen == Kind.CRAFT
		quality.visible = chosen == Kind.CRAFT
		# Sipariş her zaman korumalıdır (B12).
		secured.visible = chosen != Kind.CRAFT
	arrange.call(kind.selected)
	kind.item_selected.connect(arrange)
	line = UiKit.row(self)
	var who := People.box(line, drafts, "hired")
	UiKit.label(line, "Para", UiKit.DIM)
	var pay := UiKit.number_box(line, int(Balance.num("board.max_reward")), drafts.get("pay", 50))
	pay.min_value = 1
	pay.value_changed.connect(func(now: float) -> void: drafts["pay"] = int(now))
	UiKit.button(line, "Öner", func() -> void:
		var number := People.picked(who, drafts, "hired")
		if number == 0:
			return
		var chosen := kinds[kind.selected]
		var words := text.text
		if chosen == Kind.SERVE:
			words = str(int(_wars[war.selected].id))
		elif chosen == Kind.CRAFT:
			words = "%s %d" % [goods[item.selected].output.key, quality.selected]
		ask.call(Op.OFFER_CONTRACT, int(pay.value),
				Notary.pack(number, chosen, secured.selected == 0, hours.selected, int(count.value)), words))


static func _title(one: Dictionary) -> String:
	match int(one.kind):
		Kind.GUARD:
			return "Koruma: %d / %d dakika" % [int(one.done), int(one.count)]
		Kind.SERVE:
			return "Savaş hizmeti, %s karşısında: %d / %d düşman" % [one.foe if one.foe else "bitmiş savaş", int(one.done), int(one.count)]
		Kind.CRAFT:
			return "Sipariş, %s: %d / %d %s (en az %s)" % [one.town, int(one.done), int(one.count),
					ItemCatalog.shared(Balance).by_key(one.item).name.to_lower(), Balance.list("quality.names")[int(one.quality)].to_lower()]
	return "Serbest iş: “%s”" % one.text


func _button(parent: Node, text: String, op: GameWorld.Op, target: int) -> void:
	UiKit.button(parent, text, func() -> void: ask.call(op, 0, target, ""))


func _choice(line: Control, key: String, labels: Array) -> OptionButton:
	var made := OptionButton.new()
	made.focus_mode = Control.FOCUS_NONE
	made.add_theme_font_size_override("font_size", 13)
	for label: String in labels:
		made.add_item(label)
	if not labels.is_empty():
		made.selected = clampi(drafts.get(key, 0), 0, labels.size() - 1)
	made.item_selected.connect(func(index: int) -> void: drafts[key] = index)
	line.add_child(made)
	return made
