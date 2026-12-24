class_name Grandmaster
extends RefCounted
## Efsanevi usta (B12 NPC emeği ve efsanevi ustalar): dünyada bir tanedir, işe alınamaz. Yalnızca demircilerin kefil
## olduğu oyuncunun özel siparişini alır; tezgâhı bütün oyunculara ortaktır ve az sipariş tutar.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const DESK: Array[String] = ["grandmaster"]
const SECOND := 60


class Order:
	var account := ""
	var item: Item
	## Bağlanacak öz; takım siparişinde null.
	var essence: Item
	var ready_tick := 0
	var is_done := false
	## Zar atıldı; çantaya sığmayan parça bekliyor.
	var is_settled := false


var orders: Array[Order] = []

var _balance: Node


func _init(balance: Node) -> void:
	_balance = balance


func num(key: String) -> float:
	return _balance.num("grandmaster." + key)


func step(world: GameWorld) -> void:
	if world.combat.tick % SECOND != 0:
		return
	for order: Order in orders.duplicate():
		if order.essence:
			world.legends.keep(order.essence.legend)
		if order.is_done and world.combat.tick >= order.ready_tick + CombatRules.to_ticks(num("keep_s")):
			# Almaya gelmeyenin siparişi tezgâhı sonsuza dek tutmaz.
			orders.erase(order)
			if order.essence:
				world.legends.release(world, order.essence.legend, LegendMark.Deed.IDLE)
			_refresh(world)
		elif not order.is_done and world.combat.tick >= order.ready_tick:
			order.is_done = true
			_tell(world, order.account)
			_refresh(world)


func _tell(world: GameWorld, account: String) -> void:
	for player: WorldPlayer in world.players.values():
		if player.account == account:
			player.tell(Note.MASTER_READY)


func _refresh(world: GameWorld) -> void:
	world.economy.refresh_stalls(world, "grandmaster")


## Oyuncuya kefil olan demircilerin kasabaları. Arandığı kasabanın demircisi kefil olmaz.
func vouchers(world: GameWorld, account: String) -> Array[String]:
	var towns: Array[String] = []
	for one in world.folk.all:
		if one.trade == "smith" and one.state != Townsfolk.State.DEAD and world.folk.bond(one, account) >= num("vouch_bond") \
				and not world.society.justice.law.is_wanted(one.town, account):
			towns.append(one.town)
	return towns


func is_trusted(world: GameWorld, account: String) -> bool:
	return vouchers(world, account).size() >= int(num("vouch_towns"))


func order_of(account: String) -> Order:
	for order in orders:
		if order.account == account:
			return order
	return null


## Yalnızca ocakta ve tezgâhta yapılan savaş takımı.
static func makes(recipe: RecipeBook.Recipe) -> bool:
	return recipe.output.is_wearable() and recipe.output.station != "" and recipe.plan == null


static func gear_price(recipe: RecipeBook.Recipe, balance: Node) -> int:
	return roundi(recipe.output.value * balance.num("grandmaster.price_factor"))


func act(world: GameWorld, id: int, op: Op, bag_index: int, target: int) -> bool:
	var player := world.players[id]
	if player.account.is_empty() or world.combat.fighters[id].in_combat() or not world.economy.is_near(world, id, DESK):
		return false
	if op == Op.MASTER_FETCH:
		return _fetch(world, id)
	if not is_trusted(world, player.account):
		player.tell(Note.MASTER_REFUSES)
		return false
	if orders.size() >= int(num("capacity")) or order_of(player.account):
		player.tell(Note.MASTER_BUSY)
		return false
	var order := _order_gear(player, target) if op == Op.MASTER_GEAR else _order_binding(world, id, bag_index, target)
	if order == null:
		return false
	order.account = player.account
	order.ready_tick = world.combat.tick + CombatRules.to_ticks(num("work_s"))
	orders.append(order)
	player.tell(Note.MASTER_TOOK, order.item.def, ceili(num("work_s") / 60.0))
	world.sync_gear(id)
	_refresh(world)
	return true


func _order_gear(player: WorldPlayer, recipe_id: int) -> Order:
	var recipe := RecipeBook.shared(_balance).by_id(recipe_id)
	if recipe == null or not makes(recipe):
		return null
	var trial := player.inventory.copy()
	for i in recipe.inputs.size():
		if trial.consume(recipe.inputs[i], recipe.amounts[i] * int(num("materials_factor"))) < 0:
			player.tell(Note.NO_MATERIAL)
			return null
	var price := gear_price(recipe, _balance)
	if not player.pay(price):
		player.tell(Note.TOO_POOR, recipe.output, price)
		return null
	player.inventory.become(trial)
	var order := Order.new()
	order.item = Item.create(recipe.output)
	order.item.quality = int(num("quality"))
	return order


func _order_binding(world: GameWorld, id: int, bag_index: int, place: int) -> Order:
	var player := world.players[id]
	var essence := player.inventory.in_bag(bag_index)
	var item := world.item_at(id, place)
	if essence == null or item == null or place >= GameWorld.WORN_PLACE or not world.legends.can_bind(item, essence):
		player.tell(Note.IMBUE_REFUSED, item.def if item else null)
		return null
	var catalog := ItemCatalog.shared(_balance)
	var trial := player.inventory.copy()
	if trial.consume(catalog.by_key("essence_shard"), int(world.legends.num("shards"))) < 0 \
			or trial.consume(catalog.by_key("iron_ingot"), int(world.legends.num("ingots"))) < 0:
		player.tell(Note.NO_MATERIAL)
		return null
	if not player.pay(int(num("bind_price"))):
		player.tell(Note.TOO_POOR, item.def, int(num("bind_price")))
		return null
	trial.bag = trial.bag.filter(func(one: Item) -> bool: return one.legend != essence.legend and not (one.cell == item.cell and one.def == item.def))
	player.inventory.become(trial)
	item.is_insured = false
	var order := Order.new()
	order.item = item
	order.essence = essence
	return order


## Bağlamanın sonucu eşya alınırken, sahibinin önünde belli olur.
func _fetch(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var order := order_of(player.account)
	if order == null or not order.is_done:
		return false
	if order.essence and not order.is_settled:
		if world.legends.owner_of(order.essence.legend):
			var outcome := world.legends.bind(world, order.item, order.essence.legend, "master", player)
			if outcome == Legends.Outcome.BOUND or outcome == Legends.Outcome.RETURNED:
				order.essence = null
		else:
			order.essence = null
	order.is_settled = true
	while order.item or order.essence:
		if not world.give(id, order.item if order.item else order.essence):
			break
		if order.item:
			order.item = null
		else:
			order.essence = null
	if order.item == null and order.essence == null:
		orders.erase(order)
	_refresh(world)
	return true


func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var order := order_of(player.account)
	var mine := {}
	if order:
		mine = {"item": order.item.def.id if order.item else order.essence.def.id, "legend": order.essence.legend.kind if order.essence else 0,
				"ready": order.is_done, "left": maxi(0, ceili((order.ready_tick - world.combat.tick) * CombatRules.DT))}
	return {"vouch": vouchers(world, player.account), "free": int(num("capacity")) - orders.size(), "mine": mine}


func to_data(tick: int) -> Array:
	return orders.map(func(one: Order) -> Dictionary:
		return {"account": one.account, "item": ItemData.write(one.item) if one.item else null,
				"essence": ItemData.write(one.essence) if one.essence else null, "left": one.ready_tick - tick, "done": one.is_done, "settled": one.is_settled})


func apply_data(rows: Array, tick: int, catalog: ItemCatalog) -> void:
	orders.clear()
	for row: Dictionary in rows:
		var one := Order.new()
		one.account = row.account
		one.item = ItemData.read(row.item, catalog) if row.item else null
		one.essence = ItemData.read(row.essence, catalog) if row.essence else null
		one.ready_tick = tick + int(row.left)
		one.is_done = row.done
		one.is_settled = row.settled
		if one.item or one.essence:
			orders.append(one)
