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
		all.append(recipe)


func by_id(id: int) -> Recipe:
	return all[id] if id >= 0 and id < all.size() else null


func for_item(key: String) -> Recipe:
	for recipe in all:
		if recipe.output.key == key:
			return recipe
	return null
