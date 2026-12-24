class_name Lore
extends RefCounted
## Bir karakterin zanaat bilgisi (B12): öğrendiği nadir tarifler, sökerek sürdürdüğü araştırmalar ve yerleşimlerdeki
## atölye itibarı. Karakterindir; ölümle silinmez, başkasına geçmez.

## Tarif neden yapılamıyor.
enum Lack { NONE, LEVEL, UNKNOWN, PLAN, TRUST }
## Seviye sınırını kaldıran iz; yalnızca Admin koyar.
const EVERYTHING := "*"

## RecipeBook tarif anahtarı -> true.
var known: Dictionary[String, bool] = {}
## Tarif anahtarı -> sökülen örnek sayısı.
var studied: Dictionary[String, int] = {}
## Yerleşim adı -> 0-100.
var renown: Dictionary[String, float] = {}
## Son üretilen tarifler, en yeni önde; yinelenen iş az itibar kazandırır. Kaydedilmez.
var recent: PackedInt32Array = []


## Temel tarif meslek seviyesiyle açılır; nadir olan ayrıca öğrenilmiş, planlı olan planı elde olmalıdır. İlk eksik döner.
## plans: çantadaki plan sayısı.
func lack_of(recipe: RecipeBook.Recipe, level: int, plans: int, is_trusted: bool) -> Lack:
	if recipe.is_rare and not known.has(recipe.output.key):
		return Lack.UNKNOWN
	if level < recipe.level and not known.has(EVERYTHING):
		return Lack.LEVEL
	if recipe.needs_trust and not is_trusted:
		return Lack.TRUST
	return Lack.PLAN if recipe.plan and plans <= 0 else Lack.NONE


func renown_in(town: String) -> float:
	return renown.get(town, 0.0)


func learn_all(book: RecipeBook) -> void:
	known[EVERYTHING] = true
	for recipe in book.all:
		if recipe.is_rare:
			known[recipe.output.key] = true


func to_data() -> Dictionary:
	return {"known": known.keys(), "studied": studied, "renown": renown}


static func from_data(data: Dictionary) -> Lore:
	var lore := Lore.new()
	for key: String in data.get("known", []):
		lore.known[key] = true
	for key: String in data.get("studied", {}):
		lore.studied[key] = int(data.studied[key])
	for town: String in data.get("renown", {}):
		lore.renown[town] = data.renown[town]
	return lore
