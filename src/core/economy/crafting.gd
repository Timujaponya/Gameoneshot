class_name Crafting
extends RefCounted
## Üretim ve kalite artırımı (B12, B10). Şartlar sağlanınca üretim garantilidir; malzeme ve yer yoksa hiçbir şey harcanmaz.

enum Result { DONE, NO_MATERIAL, NO_ROOM, MAX_QUALITY, BROKE }


## Malzeme ve ustalığın garanti ettiği en düşük kalite. quality_sum: harcananların kalite toplamı.
static func floor_quality(quality_sum: int, amount: int, practice: int, balance: Node) -> int:
	var skill := 1 if practice >= int(balance.num("quality.skilled_at")) else 0
	return mini(quality_sum / amount + skill, int(balance.num("quality.craft_max")))


## mark: yapan bu meslekte üstatsa imzası; yalnızca yüksek sınıf takıma işlenir (B12). quality_max: atölyenin izin verdiği.
static func craft(recipe: RecipeBook.Recipe, inventory: Inventory, practice: int, random: RandomNumberGenerator,
		balance: Node, luck: float = 0.0, mark: MakerMark = null, quality_max: int = Item.QUALITY_MAX) -> Result:
	var trial := inventory.copy()
	var is_gear := recipe.output.wears_out()
	var quality_sum := _spend(recipe, trial, is_gear)
	if quality_sum < 0:
		return Result.NO_MATERIAL
	var amount := _amount_of(recipe)
	var made := Item.create(recipe.output, 1.0, recipe.count)
	if is_gear:
		quality_max = mini(quality_max, int(balance.num("quality.craft_max")))
		made.quality = mini(floor_quality(quality_sum, amount, practice, balance), quality_max)
	else:
		# Ara malzeme iyi malzemenin kalitesini taşır; ustalık ve şans yalnızca bitmiş takımda sayılır.
		made.quality = quality_sum / amount
	if recipe.plan and trial.consume(recipe.plan, 1) < 0:
		return Result.NO_MATERIAL
	if not trial.take(made, false):
		return Result.NO_ROOM
	# İyi işçilik ve sınırlı rastlantı (B12): yalnızca yukarı, en çok bir kalite.
	if is_gear and random.randf() < balance.num("quality.luck") + luck:
		made.quality = mini(made.quality + 1, quality_max)
	if is_gear and made.quality >= int(balance.num("signature.quality_from")):
		made.mark = mark
	inventory.become(trial)
	return Result.DONE


## NPC işçinin yaptığı (B12 NPC emeği): ustalık, şans ve imza yoktur, takımın kalitesi sınırlıdır. İyi malzeme en sona kalır.
static func hired(recipe: RecipeBook.Recipe, box: Inventory, balance: Node) -> Result:
	var trial := box.copy()
	var quality_sum := _spend(recipe, trial, false)
	if quality_sum < 0:
		return Result.NO_MATERIAL
	var made := Item.create(recipe.output, 1.0, recipe.count)
	made.quality = quality_sum / _amount_of(recipe)
	if recipe.output.wears_out():
		made.quality = mini(made.quality, int(balance.num("workers.gear_quality_max")))
	if not trial.take(made, false):
		return Result.NO_ROOM
	box.become(trial)
	return Result.DONE


## Malzemeyi harcar, kalite toplamını döndürür; eksik varsa -1 (trial yarım kalır, atılır).
static func _spend(recipe: RecipeBook.Recipe, trial: Inventory, best_first: bool) -> int:
	var quality_sum := 0
	for i in recipe.inputs.size():
		var quality := trial.consume(recipe.inputs[i], recipe.amounts[i], best_first)
		if quality < 0:
			return -1
		quality_sum += quality
	return quality_sum


static func _amount_of(recipe: RecipeBook.Recipe) -> int:
	var total := 0
	for amount in recipe.amounts:
		total += amount
	return total


static func upgrade_material(item: Item, balance: Node) -> ItemDef:
	if item.def.station.is_empty():
		return null
	return ItemCatalog.shared(balance).by_key(balance.text("quality.upgrade_material." + item.def.station))


static func upgrade_count(item: Item, balance: Node) -> int:
	var counts: Array = balance.list("quality.upgrade_count")
	return int(counts[item.quality]) if item.quality < counts.size() else 0


## Son basamak kritik geliştirmedir ve eşyayı yok edebilir (B10); öncesi garantilidir.
static func is_critical(item: Item, balance: Node) -> bool:
	return item.quality >= int(balance.num("quality.critical_from"))


static func upgrade(index: int, inventory: Inventory, random: RandomNumberGenerator, balance: Node) -> Result:
	var trial := inventory.copy()
	var item := trial.in_bag(index)
	var needed := upgrade_count(item, balance)
	if needed == 0:
		return Result.MAX_QUALITY
	if trial.consume(upgrade_material(item, balance), needed) < 0:
		return Result.NO_MATERIAL
	var is_lost: bool = is_critical(item, balance) and random.randf() >= balance.num("quality.critical_success")
	if is_lost:
		trial.bag.erase(item)
	else:
		item.quality += 1
	inventory.become(trial)
	return Result.BROKE if is_lost else Result.DONE
