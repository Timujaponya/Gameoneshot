class_name GuardRows
extends VBoxContainer
## Muhafız karakolunun içi (B14): aranma, nezaret ve tanıklık. Justice.view'ı çizer.

const Op := GameWorld.Op
const CRIMES: Array[String] = ["saldırı", "cinayet", "hırsızlık", "sabotaj", "muhafıza karşı gelme", "yalan tanıklık"]

var ask: Callable
## Seçilmekte olanlar; panel yenilenince kaybolmasın.
var drafts: Dictionary = {}

var _view: Dictionary


func _init(view: Dictionary, old_drafts: Dictionary, asked: Callable) -> void:
	_view = view
	drafts = old_drafts
	ask = asked
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	if _view.get("held", {}):
		_show_custody(_view.held)
	else:
		_show_standing()
		_show_debt()
		_show_report()
		if _view.has("authority"):
			WarRows.show_law(self, _view.authority)
			for war: Dictionary in _view.wars.filter(func(one: Dictionary) -> bool: return not one.asked):
				UiKit.row_label(self, WarRows.war_text(war))


func _show_custody(held: Dictionary) -> void:
	var total := int(held.fine) + int(held.owed)
	UiKit.label(self, "Nezarettesin", UiKit.TITLE)
	_show_cases()
	UiKit.row_label(self, "Ceza %d, tazminat %d. Kalan süre %s; oyundan çıksan da işler." % [int(held.fine), int(held.owed), _span(int(held.left))], UiKit.WARN)
	var line := UiKit.row(self)
	UiKit.row_label(line, "Öde ve hemen çık")
	UiKit.button(line, "%d para öde" % total, func() -> void: ask.call(Op.PAY_FINE, 0, 0, ""))
	line = UiKit.row(self)
	UiKit.row_label(line, "Sürgünü seç: hemen çıkarsın, %d saat bu yerleşim sana hizmet vermez. Tazminat paran yettiğince alınır."
			% int(Balance.num("law.exile_hours")))
	UiKit.button(line, "Sürgün", func() -> void: ask.call(Op.EXILE, 0, 0, ""))


func _show_standing() -> void:
	if _view.get("wanted", false):
		UiKit.row_label(self, "Burada aranıyorsun. Teslim olmak için U'ya bas ve kıpırdama.", UiKit.WARN)
		_show_cases()
	elif int(_view.get("exile", 0)) > 0:
		UiKit.row_label(self, "Sürgünsün: %s daha hizmet alamazsın." % _span(int(_view.exile)), UiKit.WARN)
	else:
		UiKit.row_label(self, "Burada aranmıyorsun.", UiKit.DIM)


## Yargıcın yazdığı sözleşme borcu (12.5, 12.8).
func _show_debt() -> void:
	var debt := int(_view.get("debt", 0))
	if debt == 0:
		return
	var line := UiKit.row(self)
	UiKit.row_label(line, "Yargıç kararıyla %d para borcun var. Ödeyene dek bu otoritenin yerleşimleri sana hizmet vermez." % debt, UiKit.WARN)
	UiKit.button(line, "%d para öde" % debt, func() -> void: ask.call(Op.PAY_DEBT, 0, 0, ""))


func _show_cases() -> void:
	for one: Dictionary in _view.get("cases", []):
		var source := "muhafız gördü" if one.seen else "%d tanık" % int(one.told)
		UiKit.row_label(self, "%s, %s, gün %d (%s)" % [CRIMES[int(one.crime)].capitalize(), one.place, int(one.day) + 1, source])


func _show_report() -> void:
	UiKit.label(self, "Gördüğünü anlat", UiKit.TITLE)
	UiKit.row_label(self, "Muhafız görmediği suçu bilmez. Tek anlatı yetmez; başka tanık ya da kavgayı gösteren bir görüntü (J) inandırıcılığı artırır."
			+ (" Buradaki kutsal muhafız yalanı anlar." if _view.get("holy", false) else ""), UiKit.DIM)
	var line := UiKit.row(self)
	var who := People.box(line, drafts, "accused")
	var crime := _choice(line, "crime", Law.REPORTABLE.map(func(one: Law.Crime) -> String: return CRIMES[one]))
	var proofs: Array = _view.get("evidence", [])
	var labels: Array = ["Görüntü yok"]
	for proof: Dictionary in proofs:
		labels.append("Görüntü %d: %s, %d dövüşen" % [int(proof.id), proof.place, proof.fighting.size()])
	line = UiKit.row(self)
	var chosen := _choice(line, "picture", labels)
	UiKit.button(line, "Bildir", func() -> void:
		var evidence := int(proofs[chosen.selected - 1].id) if chosen.selected > 0 else 0
		var number := People.picked(who, drafts, "accused")
		if number != 0:
			ask.call(Op.REPORT, evidence, number | Law.REPORTABLE[crime.selected] << 16, ""))


func _choice(line: Control, key: String, labels: Array) -> OptionButton:
	var one := OptionButton.new()
	for label: String in labels:
		one.add_item(label)
	one.selected = clampi(drafts.get(key, 0), 0, labels.size() - 1)
	one.item_selected.connect(func(index: int) -> void: drafts[key] = index)
	line.add_child(one)
	return one


static func _span(seconds: int) -> String:
	return "%d sa %d dk" % [seconds / 3600, seconds / 60 % 60]
