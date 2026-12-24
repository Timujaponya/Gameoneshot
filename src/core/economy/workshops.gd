class_name Workshops
extends RefCounted
## Tarif öğrenme ve atölye itibarı (B12 Üretim). İtibar yerleşim başınadır; anlamlı üretimle ve atölye görevleriyle artar,
## gelişmiş araçları ve yüksek kaliteyi açar. Görevler ortaktır: ilk teslim eden alır, bedeli tüccarın kasasından çıkar.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const SECOND := 60
const DESKS: Dictionary[String, String] = {"smithing": "forge", "leatherwork": "bench", "medicine": "cauldron"}


class Order:
	var id := 0
	var town := ""
	var trade := ""
	## Boşsa sıradaki görev ends_tick'te açılır.
	var item: ItemDef
	var count := 0
	var quality := 0
	var reward := 0
	var ends_tick := 0


## Yerleşim ve meslek başına bir tane.
var orders: Array[Order] = []

var _balance: Node
var _recipes: RecipeBook
var _random := RandomNumberGenerator.new()
var _next_id := 1


func _init(balance: Node, layout: RegionLayout, random_seed: int) -> void:
	_balance = balance
	_recipes = RecipeBook.shared(balance)
	_random.seed = random_seed + 173
	for station in layout.stations:
		var trade: Variant = DESKS.find_key(station.kind)
		if trade == null or station.room >= 0 or layout.stations.all(func(one: RegionLayout.Station) -> bool:
				return one.kind != "merchant" or one.town != station.town):
			continue
		var order := Order.new()
		order.town = station.town
		order.trade = trade
		order.ends_tick = _random.randi_range(1, _gap())
		orders.append(order)


func num(key: String) -> float:
	return _balance.num("workshop." + key)


func _gap() -> int:
	var window: Vector2 = _balance.num_range("workshop.gap_s")
	return CombatRules.to_ticks(_random.randf_range(window.x, window.y))


func step(world: GameWorld) -> void:
	if world.combat.tick % SECOND != 0:
		return
	for order in orders:
		if order.ends_tick <= world.combat.tick:
			if order.item:
				_close(world, order)
			else:
				_open(world, order)
	for id in world.players:
		_discover(world, id)


# ---- Atölye görevleri

func _open(world: GameWorld, order: Order) -> void:
	var rows: Array = _balance.list("workshop.orders." + order.trade)
	var row: Array = rows[_random.randi_range(0, rows.size() - 1)]
	order.id = _next_id
	_next_id += 1
	order.item = ItemCatalog.shared(_balance).by_key(row[0])
	order.count = int(row[1])
	order.quality = int(row[2])
	var sample := Item.create(order.item)
	sample.quality = order.quality
	order.reward = maxi(1, roundi(Worth.of(sample, _balance) * order.count * num("pay")))
	order.ends_tick = world.combat.tick + CombatRules.to_ticks(num("life_s"))
	world.economy.refresh_stalls(world, DESKS[order.trade])


func _close(world: GameWorld, order: Order) -> void:
	order.item = null
	order.ends_tick = world.combat.tick + _gap()
	world.economy.refresh_stalls(world, DESKS[order.trade])


## Teslim edilebilecek adet: en düşük kaliteyi tutan, sağlam ve başlangıç takımından olmayan.
static func fits(item: Item, order: Order) -> bool:
	return item.def == order.item and item.quality >= order.quality and not item.is_starter and not item.has_legend() \
			and item.durability >= 0.99


func _deliver(world: GameWorld, id: int, order_id: int) -> bool:
	var player := world.players[id]
	var found := orders.filter(func(one: Order) -> bool: return one.id == order_id and one.item != null)
	if found.is_empty() or not _is_at_desk(world, id, found[0]):
		return false
	var order: Order = found[0]
	var merchant := _merchant_of(world, order.town)
	var trial := player.inventory.copy()
	if merchant == null or not _take(trial, order):
		player.tell(Note.NO_MATERIAL)
		return false
	if merchant.budget < order.reward:
		player.tell(Note.MERCHANT_BROKE, order.item)
		return false
	player.inventory.become(trial)
	merchant.budget -= order.reward
	player.money += order.reward
	player.tell(Note.WORK_DELIVERED, order.item, order.reward)
	earn(player, order.town, num("order_gain"))
	_close(world, order)
	world.sync_gear(id)
	world.economy.refresh_stalls(world, "merchant")
	return true


## Kalitesi düşük olan önce gider.
static func _take(inventory: Inventory, order: Order) -> bool:
	var left := order.count
	var usable := inventory.bag.filter(func(item: Item) -> bool: return fits(item, order))
	usable.sort_custom(func(a: Item, b: Item) -> bool: return a.quality < b.quality)
	for item: Item in usable:
		if left > 0:
			var part := mini(left, item.count)
			left -= part
			inventory.remove_from_bag(inventory.bag.find(item), part)
	return left == 0


func _is_at_desk(world: GameWorld, id: int, order: Order) -> bool:
	var desk := _desk_near(world, id, DESKS[order.trade])
	return desk != null and desk.town == order.town


static func _merchant_of(world: GameWorld, town: String) -> Merchant:
	for station in world.economy.merchants:
		if world.layout.stations[station].town == town:
			return world.economy.merchants[station]
	return null


# ---- İtibar

## Yanında durulan iş yeri; Inner Domain'deki sayılmaz, orada itibar yoktur.
func _desk_near(world: GameWorld, id: int, kind: String) -> RegionLayout.Station:
	var place := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), [kind])
	return world.layout.stations[place] if place >= 0 and world.layout.stations[place].room < 0 else null


## Yerleşimin gelişmiş araçları güvenilene açıktır; loncanın kendi atölyesi üyesine hep açık. Kampta ve Inner Domain'de yoktur.
func is_trusted(world: GameWorld, id: int, kind: String) -> bool:
	if kind in ["forge", "bench"] and world.buildings.has_workshop(world, id):
		return true
	var desk := _desk_near(world, id, kind)
	return desk != null and world.players[id].lore.renown_in(desk.town) >= num("trusted_at")


func earn(player: WorldPlayer, town: String, amount: float) -> void:
	var before := player.lore.renown_in(town)
	player.lore.renown[town] = minf(100.0, before + amount)
	player.is_stall_changed = true
	if before < num("trusted_at") and player.lore.renown[town] >= num("trusted_at"):
		player.tell(Note.WORKSHOP_TRUSTED)


## Anlamlı üretim: değersiz iş ve aynı şeyi yineleyip durmak itibar getirmez (B12).
func crafted(world: GameWorld, id: int, recipe: RecipeBook.Recipe) -> void:
	var lore := world.players[id].lore
	var value := recipe.output.value * recipe.count
	var repeats := lore.recent.count(recipe.id)
	lore.recent.insert(0, recipe.id)
	lore.recent.resize(mini(lore.recent.size(), int(num("remembers"))))
	var desk := _desk_near(world, id, recipe.station) if recipe.station else null
	if desk and value >= num("min_value"):
		earn(world.players[id], desk.town, minf(num("gain_max"), value * num("per_value")) * pow(num("repeat"), repeats))


# ---- Öğrenme

func level_in(player: WorldPlayer, trade: String, book: SkillBook) -> int:
	var skill := book.by_key(trade)
	return player.growth.level(skill, book) if skill else 0


func lack_of(world: GameWorld, id: int, recipe: RecipeBook.Recipe) -> Lore.Lack:
	var player := world.players[id]
	return player.lore.lack_of(recipe, level_in(player, recipe.trade, world.experience.book),
			player.inventory.count_of(recipe.plan) if recipe.plan else 0, is_trusted(world, id, recipe.station))


## Üretimden önce sorulur; eksiği oyuncuya söyler.
func may_craft(world: GameWorld, id: int, recipe: RecipeBook.Recipe) -> bool:
	const NOTES: Dictionary[Lore.Lack, Note] = {Lore.Lack.LEVEL: Note.RECIPE_LEVEL, Lore.Lack.UNKNOWN: Note.RECIPE_UNKNOWN,
			Lore.Lack.PLAN: Note.RECIPE_PLAN, Lore.Lack.TRUST: Note.RECIPE_TRUST}
	var lack := lack_of(world, id, recipe)
	if lack != Lore.Lack.NONE:
		world.players[id].tell(NOTES[lack], recipe.output, recipe.level)
	return lack == Lore.Lack.NONE


func quality_max(world: GameWorld, id: int, recipe: RecipeBook.Recipe) -> int:
	return Item.QUALITY_MAX if is_trusted(world, id, recipe.station) else int(num("plain_quality"))


func learn(player: WorldPlayer, recipe: RecipeBook.Recipe) -> bool:
	if not recipe.is_rare or player.lore.known.has(recipe.output.key):
		return false
	player.lore.known[recipe.output.key] = true
	player.lore.studied.erase(recipe.output.key)
	player.is_growth_changed = true
	player.is_stall_changed = true
	player.tell(Note.RECIPE_LEARNED, recipe.output)
	return true


func act(world: GameWorld, id: int, op: Op, bag_index: int, target: int) -> bool:
	if world.combat.fighters[id].in_combat():
		return false
	if op == Op.DELIVER_WORK:
		return _deliver(world, id, target)
	var recipe := _recipes.by_id(target)
	if recipe == null or world.players[id].lore.known.has(recipe.output.key):
		return false
	return _study(world, id, bag_index, recipe) if op == Op.STUDY else _be_taught(world, id, recipe)


## Araştırma: örneği iş yerinde söker (B12). Örnek geri gelmez.
func _study(world: GameWorld, id: int, bag_index: int, recipe: RecipeBook.Recipe) -> bool:
	var player := world.players[id]
	var item := player.inventory.in_bag(bag_index)
	if item == null or item.def != recipe.study or item.is_starter or not world.economy.is_near(world, id, [recipe.station]):
		return false
	if level_in(player, recipe.trade, world.experience.book) < recipe.level:
		player.tell(Note.RECIPE_LEVEL, recipe.output, recipe.level)
		return false
	player.inventory.remove_from_bag(bag_index, 1)
	player.lore.studied[recipe.output.key] = player.lore.studied.get(recipe.output.key, 0) + 1
	player.is_growth_changed = true
	if player.lore.studied[recipe.output.key] >= recipe.study_count:
		learn(player, recipe)
	else:
		player.tell(Note.RECIPE_STUDIED, recipe.output, recipe.study_count - player.lore.studied[recipe.output.key])
	world.sync_gear(id)
	return true


## Usta yalnızca dostuna öğretir.
func _be_taught(world: GameWorld, id: int, recipe: RecipeBook.Recipe) -> bool:
	var player := world.players[id]
	var one := world.folk.opened_by(world, id)
	if one == null or one.trade != recipe.teacher or world.folk.bond(one, player.account) < _balance.num("townsfolk.friend"):
		return false
	if not player.pay(recipe.price):
		player.tell(Note.TOO_POOR, recipe.output, recipe.price)
		return false
	return learn(player, recipe)


## Çantadaki planı okuyup öğrenir.
func read_plan(world: GameWorld, id: int, bag_index: int) -> bool:
	var player := world.players[id]
	var recipe := _recipes.for_item(player.inventory.in_bag(bag_index).def.teaches)
	if world.combat.fighters[id].in_combat():
		return false
	if not learn(player, recipe):
		player.tell(Note.RECIPE_KNOWN, recipe.output)
		return false
	player.inventory.remove_from_bag(bag_index, 1)
	world.sync_gear(id)
	return true


## Keşif: sırrı bulunan yerin sakladığı tarif. Sırrı bu tariften önce bulan da öğrenir.
func _discover(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	for recipe in _recipes.all:
		if recipe.secret.is_empty() or player.lore.known.has(recipe.output.key):
			continue
		for i in player.chart.stages.size():
			if player.chart.stages[i] == Chart.Stage.SECRET and world.layout.places[i].name == recipe.secret:
				learn(player, recipe)


# ---- Görünüm ve kayıt

func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var station := world.layout.stations[player.open_station]
	var trade: String = DESKS.find_key(station.kind)
	var shown: Array = []
	for order in orders:
		if order.town == station.town and order.trade == trade and order.item:
			shown.append({"id": order.id, "item": order.item.id, "count": order.count, "quality": order.quality, "reward": order.reward,
					"left": maxi(0, ceili((order.ends_tick - world.combat.tick) * CombatRules.DT))})
	return {"town": station.town, "is_home": station.room >= 0, "renown": floori(player.lore.renown_in(station.town)), "orders": shown,
			"is_trusted": is_trusted(world, world.players.find_key(player), station.kind)}


## Öğretebildiği ve oyuncunun bilmediği tarifler.
func lessons(player: WorldPlayer, trade: String) -> Array:
	return _recipes.taught_by(trade).filter(func(one: RecipeBook.Recipe) -> bool: return not player.lore.known.has(one.output.key)) \
			.map(func(one: RecipeBook.Recipe) -> int: return one.id)


func to_data(tick: int) -> Array:
	return orders.map(func(one: Order) -> Dictionary:
		return {"town": one.town, "trade": one.trade, "item": one.item.key if one.item else "", "count": one.count, "quality": one.quality,
				"reward": one.reward, "left": one.ends_tick - tick})


func apply_data(rows: Array, tick: int) -> void:
	for row: Dictionary in rows:
		for order in orders:
			if order.town != row.town or order.trade != row.trade:
				continue
			var is_known := ItemCatalog.shared(_balance).has_key(row.item)
			order.item = ItemCatalog.shared(_balance).by_key(row.item) if is_known else null
			order.id = _next_id
			_next_id += 1
			order.count = int(row.count)
			order.quality = int(row.quality)
			order.reward = int(row.reward)
			order.ends_tick = tick + int(row.left)
