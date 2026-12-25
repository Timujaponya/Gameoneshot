class_name ProfileRows
extends RefCounted
## Global profil sekmesi (B8, B13): istatistik, onaylı şikâyetler ve kazanılan kozmetikler. Kuralı sunucu uygular.

const KIND_NAMES: Array[String] = ["Unvan", "Pelerin rengi", "Adın önündeki nişan", "Çadır bezi", "Eyer örtüsü"]
const STAT_NAMES: Dictionary[String, String] = {
	"level": "Genel seviye", "researched": "Araştırılan yer", "firsts": "İlk keşif", "crafted": "Üretim",
	"done": "Bitirilen iş", "paid": "Ödenen iş", "refused": "Geri çevrilen ödeme", "failed": "Yarım bırakılan iş", "chapters": "Hikâye bölümü",
}


## view: Profiles.view; boşsa henüz gelmedi. wear(tür, numara) bir kozmetiği takar ya da çıkarır.
static func show_in(column: Control, view: Dictionary, wear: Callable) -> void:
	if view.is_empty():
		UiKit.hint(column, "Profil isteniyor...")
		return
	UiKit.hint(column, "Profil bütün dünyalarında ortaktır; güç, eşya ya da para taşımaz. Kozmetik oyun içinde kazanılır, satılmaz.")
	for kind in Profiles.KINDS.size():
		_cosmetics(column, view, kind, wear)
	UiKit.heading(column, "İstatistik ve itibar")
	UiKit.row_label(column, "Toplam" + UiKit.DETAIL + _stats(view.stats))
	for row: Dictionary in view.worlds:
		var name: String = row.name if row.name else "Bu dünya"
		var here := " (buradasın)" if row.is_here and row.name else ""
		var text := _stats(row.stats)
		for one: Array in row.complaints:
			text += UiKit.DETAIL + "Onaylı şikâyet, %d. gün: %s" % [int(one[0]), one[1]]
		UiKit.row_label(column, name + here + UiKit.DETAIL + text)


static func _stats(stats: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat in Profiles.STATS:
		var value := int(stats.get(stat, 0))
		if value > 0:
			parts.append("%s %d" % [STAT_NAMES[stat].to_lower(), value])
	return ", ".join(parts) if parts else "henüz kayıt yok"


static func _cosmetics(column: Control, view: Dictionary, kind: int, wear: Callable) -> void:
	var all := Profiles.catalog(Balance, kind)
	var opened := all.filter(func(one: Dictionary) -> bool: return view.open.has(one.id)).size()
	UiKit.heading(column, "%s (%d/%d)" % [KIND_NAMES[kind], opened, all.size()])
	for i in all.size():
		var one: Dictionary = all[i]
		var is_open: bool = view.open.has(one.id)
		var is_worn := int(view.worn[kind]) == i + 1
		var line := UiKit.entry(column, is_worn)
		if one.has("color"):
			var swatch := ColorRect.new()
			swatch.color = Color(one.color)
			swatch.custom_minimum_size = Vector2(22, 18)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(swatch)
		var name: String = "%s  %s" % [one.glyph, one.name] if one.has("glyph") else one.name
		var need := "%s %d/%d" % [STAT_NAMES[one.stat], mini(int(view.stats.get(one.stat, 0)), int(one.need)), int(one.need)]
		UiKit.row_label(line, name if is_open else "%s%s%s" % [name, UiKit.DETAIL, need], UiKit.TEXT if is_open else UiKit.DIM)
		UiKit.button(line, "Çıkar" if is_worn else "Tak", func() -> void: wear.call(kind, 0 if is_worn else i + 1), is_open or is_worn)
