class_name RecipeBook
extends RefCounted
## Tarifler (B12). Sunucu ve istemci aynı dosyadan aynı sırayı çıkarır; ağda sıra numarası gider.

class Recipe:
	var id := 0
	var output: ItemDef
	var count := 1
	## Boşsa her yerde yapılır (B12: basit eşyalar taşınabilir aletlerle).
	var station := ""
	## Ustalığın sayıldığı meslek.
	var trade := ""
	var inputs: Array[ItemDef] = []
	var amounts: PackedInt32Array = []
	## Mesleğin bu seviyesinde açılır.
	var level := 0
	## Yalnızca araştırma, keşif, usta ya da planla öğrenilir.
	var is_rare := false
	## Sökülerek araştırılan örnek ve gereken adedi; yoksa null.
	var study: ItemDef
	var study_count := 0
	## Öğreten sakinin mesleği (Townsfolk.TRADES) ve ücreti; yoksa boş.
	var teacher := ""
	var price := 0
	## Sırrı bulununca öğreten yer; yoksa boş.
	var secret := ""
	## Her üretimde bir tane tükenen istisnai plan; yoksa null.
	var plan: ItemDef
	## Gelişmiş araç ister: yalnızca atölye itibarı olana açık.
	var needs_trust := false


var all: Array[Recipe] = []


static func shared(balance: Node) -> RecipeBook:
	if not balance.cache.has("recipes"):
		balance.cache["recipes"] = RecipeBook.new(balance)
	return balance.cache["recipes"]


func _init(balance: Node) -> void:
	var catalog := ItemCatalog.shared(balance)
	for key: String in balance.keys("recipes"):
		var path := "recipes.%s." % key
		var recipe := Recipe.new()
		recipe.id = all.size()
		recipe.output = catalog.by_key(key)
		recipe.count = int(balance.num(path + "count"))
		recipe.station = balance.text(path + "station")
		recipe.trade = balance.text(path + "trade")
		for entry: Array in balance.list(path + "in"):
			recipe.inputs.append(catalog.by_key(entry[0]))
			recipe.amounts.append(int(entry[1]))
		recipe.level = int(balance.num(path + "level")) if balance.has_value(path + "level") else 0
		recipe.needs_trust = balance.has_value(path + "trusted")
		recipe.plan = catalog.by_key(balance.text(path + "uses_plan")) if balance.has_value(path + "uses_plan") else null
		if balance.has_value(path + "learn"):
			_read_ways(recipe, path + "learn.", catalog, balance)
		all.append(recipe)


static func _read_ways(recipe: Recipe, path: String, catalog: ItemCatalog, balance: Node) -> void:
	recipe.is_rare = true
	if balance.has_value(path + "study"):
		recipe.study = catalog.by_key(balance.list(path + "study")[0])
		recipe.study_count = int(balance.list(path + "study")[1])
	if balance.has_value(path + "teacher"):
		recipe.teacher = balance.text(path + "teacher")
		recipe.price = int(balance.num(path + "price"))
	if balance.has_value(path + "secret"):
		recipe.secret = balance.text(path + "secret")


func by_id(id: int) -> Recipe:
	return all[id] if id >= 0 and id < all.size() else null


## Bu sakinin öğretebildikleri.
func taught_by(trade: String) -> Array[Recipe]:
	return all.filter(func(recipe: Recipe) -> bool: return recipe.teacher == trade)


func for_item(key: String) -> Recipe:
	for recipe in all:
		if recipe.output.key == key:
			return recipe
	return null
