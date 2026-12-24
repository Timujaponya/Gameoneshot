class_name BoardRows
extends VBoxContainer
## Görev panosunun içi (B11, B13): işler, yeni ilan, bounty, koruma, kanıt ve şikâyet. Society.view'ı çizer.

const Op := GameWorld.Op
const Kind := JobBoard.Kind
const State := JobBoard.State
const TABS: Array[String] = ["İlanlar", "İlan ver", "Aranan kişiler", "İtibarın"]
const KINDS: Array[String] = ["Teslimat", "Av", "Serbest", "Rehberlik"]
const STATES: Array[String] = ["açık", "yapılıyor", "bitti deniyor", "ödendi", "süresi doldu", "bırakıldı", "geri çekildi"]
const VERDICTS: Array[String] = ["moderatör bekliyor", "onaylandı", "reddedildi"]

## (Op, amount, target, text)
var ask: Callable
## Yazılmakta olanlar; pano yenilenince kaybolmasın.
var drafts: Dictionary = {}
## Süren dünya olayının satırlarını kurar; ilk sayfanın başına konur.
var events: Callable

var _view: Dictionary
var _money := 0
var _layout: RegionLayout


func _init(view: Dictionary, layout: RegionLayout, money: int, old_drafts: Dictionary, asked: Callable, new_events: Callable) -> void:
	_view = view
	_layout = layout
	_money = money
	drafts = old_drafts
	ask = asked
	events = new_events
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_show_page()


func _show_page() -> void:
	UiKit.clear(self)
	var page: int = drafts.get("board_page", 0)
	UiKit.tabs(self, TABS, page, func(i: int) -> void:
		drafts["board_page"] = i
		_show_page.call_deferred())
	match page:
		0:
			if events:
				add_child(events.call())
			_show_jobs()
		1:
			_show_form()
		2:
			_show_bounties()
		3:
			_show_reputation()
			_show_mottos()


func _show_jobs() -> void:
	for job: Dictionary in _view.get("jobs", []):
		var state := int(job.state)
		var is_live := state <= State.CLAIMED
		var facts: PackedStringArray = ["ödül %d" % int(job.reward), STATES[state]]
		if int(job.kind) in [Kind.DELIVERY, Kind.HUNT]:
			facts.append("%d/%d" % [int(job.done), int(job.count)])
		facts.append("ilan: %s" % ("sen" if job.mine else "%s (%s)" % [People.name_of(int(job.from)), _record(job.record)]))
		if int(job.to) != 0 and not job.taken:
			facts.append("üstlenen: %s" % People.name_of(int(job.to)))
		var line := UiKit.entry(self)
		var note := "\n    “%s”" % job.text if job.text and int(job.kind) != Kind.FREE else ""
		UiKit.row_label(line, "%s%s\n    %s" % [job.name, note, ", ".join(facts)], UiKit.TEXT if is_live else UiKit.DIM)
		if state == State.OPEN:
			_button(line, "Geri çek" if job.mine else "Üstlen", Op.CANCEL_JOB if job.mine else Op.TAKE_JOB, 0, int(job.id))
		if job.taken and state == State.TAKEN and int(job.kind) in [Kind.DELIVERY, Kind.FREE]:
			_button(line, "Teslim et" if int(job.kind) == Kind.DELIVERY else "Bitti", Op.HAND_IN, 0, int(job.id))
		if job.taken and is_live:
			_button(line, "Bırak", Op.DROP_JOB, 0, int(job.id))
		if job.mine and int(job.kind) == Kind.FREE and state in [State.TAKEN, State.CLAIMED]:
			_button(line, "Öde", Op.APPROVE_JOB, 0, int(job.id))
			if state == State.CLAIMED:
				_button(line, "Geri çevir", Op.REFUSE_JOB, 0, int(job.id))
		if (job.mine or job.taken) and int(job.to) != 0 and not job.complained and (not is_live or job.refused):
			_offer_complaint(job)
	if _view.get("jobs", []).is_empty():
		UiKit.hint(self, "Şu an ilan yok.")


func _show_form() -> void:
	UiKit.hint(self, "Ödül baştan emanete alınır, ayrıca %d ilan ücreti kesilir. Teslimat ve avda ödeme kendiliğinden olur; rehberlikte, üstlenenle birlikte yürüyüp oraya vardığında. Serbest işte ödemeyi sen onaylarsın."
			% int(Balance.num("board.fee")))
	var line := UiKit.row(self)
	var kind := _choice(line, "kind", KINDS)
	var what := _choice(line, "what", _names(kind.selected))
	what.visible = kind.selected != Kind.FREE
	var count := _number(line, "count", int(Balance.num("board.max_count")), 1)
	count.visible = kind.selected in [Kind.DELIVERY, Kind.HUNT]
	kind.item_selected.connect(func(chosen: int) -> void:
		drafts["what"] = 0
		what.clear()
		for one in _names(chosen):
			what.add_item(one)
		what.visible = chosen != Kind.FREE
		count.visible = chosen in [Kind.DELIVERY, Kind.HUNT])
	line = UiKit.row(self)
	var text := _writing(line, "text", "Açıklama")
	UiKit.label(line, "Ödül", UiKit.DIM)
	var reward := _number(line, "reward", int(Balance.num("board.max_reward")), 20)
	UiKit.primary(line, "İlan ver", func() -> void:
		var number := 0
		if kind.selected == Kind.DELIVERY:
			number = ItemCatalog.shared(Balance).tradable()[what.selected].id
		elif kind.selected == Kind.HUNT:
			number = what.selected
		elif kind.selected == Kind.GUIDE:
			if what.selected < 0:
				return
			number = int(_view.places[what.selected])
		ask.call(Op.POST_JOB, int(reward.value), kind.selected | number << 8 | int(count.value) << 16, text.text))


func _show_bounties() -> void:
	if _view.get("bounties", []).is_empty():
		UiKit.hint(self, "Başına ödül konmuş kimse yok.")
	for row: Dictionary in _view.get("bounties", []):
		if row.has("by"):
			UiKit.row_label(self, "Senin başında %d para var. Koyanlar: %s" % [int(row.sum), _people(row.by)], UiKit.WARN)
			var line := UiKit.entry(self)
			UiKit.row_label(line, "Daha yüksek bir ödülle paralı asker tut")
			var pot := _number(line, "pot", int(Balance.num("board.max_reward")), int(row.sum) + 1)
			UiKit.button(line, "Koruma ilanı", func() -> void: ask.call(Op.PROTECT, int(pot.value), 0, ""))
		else:
			UiKit.row_label(self, "%s, ödül %d, %s" % [People.name_of(int(row.who)), int(row.sum), row.about])
	for row: Dictionary in _view.get("protections", []):
		var line := UiKit.entry(self)
		UiKit.row_label(line, "Koruma: %s. Ona saldıranı öldürene %d para (havuz %d, %d asker)" % [
				People.name_of(int(row.who)), int(row.share), int(row.pot), int(row.men)])
		if row.mine:
			UiKit.label(line, "sözleşmelisin", UiKit.DIM)
		else:
			_button(line, "İmzala", Op.HIRE, 0, int(row.who))
	var line := UiKit.row(self)
	var who := People.box(line, drafts, "who")
	UiKit.label(line, "Para", UiKit.DIM)
	var price := _number(line, "price", int(Balance.num("board.max_reward")), int(Balance.num("bounty.min")))
	UiKit.button(line, "Bounty koy", func() -> void:
		var number := People.picked(who, drafts, "who")
		if number != 0:
			ask.call(Op.BOUNTY, int(price.value), number, ""))


func _show_reputation() -> void:
	UiKit.heading(self, "İtibarın: %s" % _record(_view.get("me", [])))
	for proof: Dictionary in _view.get("evidence", []):
		UiKit.hint(self, "Kanıt %d: %s" % [int(proof.id), _proof(proof)])
	if _view.get("evidence", []).is_empty():
		UiKit.hint(self, "Kanıtın yok. [evidence] tuşu baktığın yönün görüntüsünü alır.")
	for one: Dictionary in _view.get("complaints", []):
		var line := UiKit.entry(self)
		var reply := "\n    Açıklama: “%s”" % one.reply if one.reply else ""
		var proof := "\n    Kanıt: %s" % _proof(one.proof) if one.proof else ""
		UiKit.row_label(line, "Şikâyet: %s, %s hakkında (%s, %s)\n    %s: “%s”%s%s" % [People.name_of(int(one.from)), People.name_of(int(one.to)), one.world,
				VERDICTS[int(one.state)], one.about, one.text, proof, reply], UiKit.WARN if one.mine else UiKit.TEXT)
		if one.judge:
			_button(line, "Onayla", Op.JUDGE, 1, int(one.id))
			_button(line, "Reddet", Op.JUDGE, 0, int(one.id))
		if one.mine:
			line = UiKit.row(self)
			var text := _writing(line, "reply", "Açıklaman")
			UiKit.button(line, "Ekle", func() -> void: ask.call(Op.EXPLAIN, 0, int(one.id), text.text))


## Üstadın imza sözü ve moderatörün baktıkları (B12).
func _show_mottos() -> void:
	if _view.get("master", false):
		UiKit.heading(self, "İmza sözün")
		UiKit.hint(self, "Üstadı olduğun meslekte yaptığın seçkin takıma adın yazılır. İstersen yanına kısa bir söz ekle; yapılmış eşyadaki değişmez.")
		var state: String = ["yok", "moderatör bekliyor", "onaylı", "onaylanmadı"][int(_view.motto_state)]
		UiKit.row_label(self, "Şimdiki: %s" % ("“%s”, %s" % [_view.motto, state] if _view.motto else state))
		var line := UiKit.row(self)
		var text := _writing(line, "motto", "Kısa söz")
		text.max_length = int(Balance.num("signature.words_length"))
		UiKit.button(line, "Kaydet", func() -> void: ask.call(Op.SET_MOTTO, 0, 0, text.text))
	for one: Dictionary in _view.get("mottos", []):
		var line := UiKit.entry(self)
		var is_waiting := int(one.state) == WorldPlayer.Motto.WAITING
		UiKit.row_label(line, "İmza sözü, %s: “%s”" % [People.name_of(int(one.who)), one.text], UiKit.TEXT if is_waiting else UiKit.DIM)
		if is_waiting:
			_button(line, "Onayla", Op.JUDGE_MOTTO, 1, int(one.who))
		_button(line, "Reddet" if is_waiting else "Geri al", Op.JUDGE_MOTTO, 0, int(one.who))


func _offer_complaint(job: Dictionary) -> void:
	var line := UiKit.row(self)
	var proofs: Array = _view.get("evidence", [])
	if proofs.is_empty():
		UiKit.hint(line, "Şikâyet için oyun içi kanıt gerekir ([evidence])")
		return
	var text := _writing(line, "complaint", "Şikâyetin")
	var labels: Array[String] = []
	for proof: Dictionary in proofs:
		labels.append("Kanıt %d" % int(proof.id))
	var chosen := _choice(line, "proof", labels)
	UiKit.button(line, "Şikâyet et", func() -> void:
		ask.call(Op.COMPLAIN, int(proofs[chosen.selected].id), int(job.id), text.text))


func _names(kind: int) -> Array[String]:
	var names: Array[String] = []
	if kind == Kind.DELIVERY:
		names.assign(ItemCatalog.shared(Balance).tradable().map(func(def: ItemDef) -> String: return def.name))
	elif kind == Kind.HUNT:
		names.assign(Array(Balance.keys("board.prey")).map(func(key: String) -> String: return Balance.text("board.prey." + key)))
	elif kind == Kind.GUIDE:
		names.assign(_view.get("places", []).map(func(id: float) -> String: return _layout.places[int(id)].name))
	return names


static func _people(numbers: Array) -> String:
	return ", ".join(numbers.map(func(one: float) -> String: return People.name_of(int(one)) if one > 0 else "yerleşim"))


static func _proof(proof: Dictionary) -> String:
	return "%d. gün, %s, karede %s" % [int(proof.day) + 1, proof.place, _people(proof.people) if proof.people else "kimse yok"]


static func _record(record: Array) -> String:
	if record.size() < 5:
		return "kayıt yok"
	if record.all(func(n: float) -> bool: return n == 0.0):
		return "yeni"
	var text := "ödediği %d, geri çevirdiği %d, bitirdiği %d, yarım bıraktığı %d, onaylı şikâyet %d" % record.slice(0, 5).map(
			func(n: float) -> int: return int(n))
	if record.size() > 5 and record[5] > 0:
		text += " (başka dünyalarda %d)" % int(record[5])
	return text


func _button(parent: Node, text: String, op: GameWorld.Op, amount: int, target: int) -> void:
	UiKit.button(parent, text, func() -> void: ask.call(op, amount, target, ""))


func _choice(parent: Node, key: String, options: Array[String]) -> OptionButton:
	var made := UiKit.choice(parent, options, drafts.get(key, 0))
	made.item_selected.connect(func(chosen: int) -> void: drafts[key] = chosen)
	return made


func _number(parent: Node, key: String, highest: int, value: int) -> SpinBox:
	var made := UiKit.number_box(parent, highest, drafts.get(key, value))
	made.min_value = 1
	made.value_changed.connect(func(now: float) -> void: drafts[key] = int(now))
	return made


func _writing(parent: Node, key: String, hint: String) -> LineEdit:
	var made := LineEdit.new()
	made.placeholder_text = hint
	made.max_length = int(Balance.num("board.text_length"))
	made.text = drafts.get(key, "")
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.text_changed.connect(func(now: String) -> void: drafts[key] = now)
	parent.add_child(made)
	return made
