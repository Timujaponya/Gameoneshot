class_name People
extends RefCounted
## Oyuncu numarası ile ad arasında çeviri; paneller herkesi adıyla yazar (V-62). İçeriği MatchClient'tan gelir.

static var sheets: Dictionary[int, CharacterSheet] = {}


static func name_of(number: int) -> String:
	return sheets[number].name if sheets.has(number) else "Oyuncu %d" % number


## Yazılan adın ya da "Oyuncu 3" gibi numaranın sahibi; yoksa 0. Türkçe harf ve boşluk önemsizdir.
static func find(text: String) -> int:
	var key := CharacterSheet.alike(text.strip_edges())
	for number in sheets:
		if CharacterSheet.alike(sheets[number].name) == key:
			return number
	return key.trim_prefix("oyuncu").to_int() if key.trim_prefix("oyuncu").is_valid_int() else 0


## Ad yazılan kutu. Yazılan, panel yenilenince kaybolmasın diye drafts'ta durur.
static func box(parent: Node, drafts: Dictionary, key: String) -> LineEdit:
	var made := LineEdit.new()
	made.placeholder_text = "Oyuncunun adı"
	made.max_length = int(Balance.num("character.name_max"))
	made.text = drafts.get(key, "")
	made.custom_minimum_size.x = 150
	made.add_theme_font_size_override("font_size", 13)
	made.text_changed.connect(func(now: String) -> void: drafts[key] = now)
	parent.add_child(made)
	return made


## Kutudaki oyuncu. Böyle biri yoksa kutu bunu söyler ve 0 döner.
static func picked(from: LineEdit, drafts: Dictionary, key: String) -> int:
	var number := find(from.text)
	if number == 0:
		drafts.erase(key)
		from.text = ""
		from.placeholder_text = "Böyle biri yok"
	return number
