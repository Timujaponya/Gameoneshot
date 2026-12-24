class_name EventRows
extends VBoxContainer
## Panonun başı: süren dünya olayı, katkın ve dünyanın tarihi (B18 Dünya olayları). WorldEvents.view'ı çizer.

const Op := GameWorld.Op
const Kind := WorldEvents.Kind
const TITLES: Array[String] = ["Ejder", "Yağmacı akını", "Kıtlık", "Ortak yapı: gözcü kulesi"]
const TALES: Array[String] = ["{who} ve yanındakiler {place} ejderini öldürdü", "{place} ejderi yenilmeden gitti", "{place} yağmacıları püskürttü. En çok {who} emek verdi",
	"{place} yağmalandı", "{place} kıtlığı atlattı. En çok {who} emek verdi", "{place} kıtlıkta bir sakinini yitirdi", "{place} gözcü kulesini dikti. En çok {who} emek verdi",
	"{place} gözcü kulesi yarım kaldı", "{place} sakini {who} öldü",
	"{who}, {place} adlı efsanevi özü buldu", "{place} adlı efsanevi öz {who} eline geçti", "{place} adlı efsanevi öz doğaya döndü"]
const SHOWN := 8


## asked: (Op, bag_index, amount, target)
func _init(view: Dictionary, bag: Array[Item], asked: Callable) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	if view.has("now"):
		_show_now(view.now, bag, asked)
	var lines: Array = view.get("history", [])
	if lines.is_empty():
		return
	UiKit.label(self, "Dünyanın tarihi", UiKit.TITLE)
	for line: Array in lines.slice(0, SHOWN):
		UiKit.row_label(self, "%d. gün: %s" % [int(line[0]) + 1, TALES[int(line[1])].format({"who": line[2] if line[2] else "adı bilinmeyen biri", "place": line[3]})], UiKit.DIM)


func _show_now(now: Dictionary, bag: Array[Item], asked: Callable) -> void:
	var kind := int(now.kind)
	UiKit.label(self, "%s, %s" % [TITLES[kind], now.place], UiKit.TITLE)
	var minutes := maxi(1, ceili(now.left / 60.0))
	match kind:
		Kind.DRAKE:
			UiKit.row_label(self, "Yaklaşık %d dakika sonra uçup gider. Öldürülürse yollar bir süre rahatlar, öldürülmezse %s yağmacıların hedefi olur." % [minutes, now.town], UiKit.WARN)
		Kind.RAID:
			UiKit.row_label(self, ("Çete yaklaşık %d dakikaya yola çıkar." % minutes if int(now.phase) == WorldEvents.Phase.RUMOR
					else "Yağmacılar geliyor! %d kişi kaldılar, yerleşimin %%%d kadarı yağmalandı." % [int(now.foes), roundi(now.loss * 100.0)])
					+ " Toplanan erzak ve ok zararı azaltır.", UiKit.WARN)
		Kind.SHORTAGE:
			UiKit.row_label(self, "Erzak yaklaşık %d dakikaya tükenir. Yetişmezse bir sakin göç eder." % minutes, UiKit.WARN)
		Kind.TOWER:
			UiKit.row_label(self, "Malzeme %d dakika içinde tamamlanırsa kule kalıcı olur ve akını erken haber verir." % minutes)
	if int(now.needed) > 0:
		UiKit.row_label(self, "Toplanan: %d / %d değerinde mal" % [int(now.done), int(now.needed)])
	var mine: float = now.mine
	UiKit.row_label(self, "Katkın %d. %s" % [roundi(mine), "Ek ödülü hak ettin." if mine >= now.extra_at else "Temel ödülü hak ettin, ek ödül %d katkıda." % int(now.extra_at)
			if mine >= now.base_at else "Temel ödül %d katkıda." % int(now.base_at)], UiKit.DIM)
	if int(now.needed) == 0:
		return
	if not now.here:
		UiKit.button(self, "%s için yardım iste" % now.town, asked.bind(Op.EVENT_PLEAD, 0, 0, 0), not now.pleaded)
		UiKit.row_label(self, "Mal ancak %s panosunda verilir." % now.town, UiKit.DIM)
		return
	for i in bag.size():
		if WorldEvents.accepts(bag[i], kind, now.item, Balance):
			var line := UiKit.row(self)
			UiKit.row_label(line, UiKit.item_name(bag[i]))
			UiKit.button(line, "Hepsini ver", asked.bind(Op.EVENT_GIVE, i, bag[i].count, 0))
