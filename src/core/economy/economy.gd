class_name Economy
extends RefCounted
## Oyuncuların iş yerlerinde ve birbirleriyle yaptıkları: üretim, onarım, tüccar, pazar, takas, sigorta (B9-B12).
## Her iş ya bütünüyle olur ya hiç olmaz. Dünyayı tutmaz, parametre olarak alır.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const TERMINAL: Array[String] = ["terminal"]
const MERCHANT: Array[String] = ["merchant"]
const TENT_REFRESH := 1800
## Süren işin ve ekilenin ilerleyişi.
const WORK_REFRESH := 300
const REPAIRERS: Array[String] = ["merchant", "forge"]

## İş yeri sırası -> tüccar: her yerleşimin kasası, stoğu ve dolayısıyla fiyatı kendinindir (4.1-1).
var merchants: Dictionary[int, Merchant] = {}
var market: Market
var trades: Array[Trade] = []
## İsteyen -> [istenen, bitiş adımı].
var asks: Dictionary[int, Array] = {}

var _balance: Node
var _reach := 0.0
var _trade_range := 0.0
var _recipes: RecipeBook


func _init(balance: Node, layout: RegionLayout) -> void:
	_balance = balance
	for i in layout.stations.size():
		if layout.stations[i].kind == "merchant":
			merchants[i] = Merchant.new(balance)
	market = Market.new(balance)
	_reach = balance.num("stations.reach")
	_trade_range = balance.num("trade.range")
	_recipes = RecipeBook.shared(balance)


func step(world: GameWorld) -> void:
	var tick := world.combat.tick
	for merchant: Merchant in merchants.values():
		if merchant.step(tick):
			refresh_stalls(world, "merchant")
	for listing: Market.Listing in market.listings.duplicate():
		if listing.ends_tick <= tick:
			market.listings.erase(listing)
			_return(world, listing)
			refresh_stalls(world, "terminal")
	for id in world.players:
		var player := world.players[id]
		if player.open_station >= 0 and not _is_at(world, id, player.open_station):
			player.open_station = -1
			player.is_stall_changed = true
		elif player.open_station >= 0 and tick % WORK_REFRESH == 0 and world.layout.stations[player.open_station].kind == "garden":
			player.is_stall_changed = true
		if player.open_piece and open_structure(world, id) == null:
			player.open_piece = null
			player.is_stall_changed = true
		if player.open_tent != 0:
			if _open_tent(world, id) == null:
				player.open_tent = 0
				player.is_stall_changed = true
			elif tick % TENT_REFRESH == 0:
				# Ateşin ve kampın kalan süresi.
				player.is_stall_changed = true
		if player.open_worker != 0:
			if world.workers.opened_by(world, id) == null and world.folk.opened_by(world, id) == null \
					and world.mounts.opened_by(world, id) == null and world.wagons.opened_by(world, id) == null:
				player.open_worker = 0
				player.is_stall_changed = true
			elif tick % WORK_REFRESH == 0:
				player.is_stall_changed = true
	for trade: Trade in trades.duplicate():
		if not _is_trade_alive(world, trade):
			_end_trade(world, trade, Note.TRADE_CANCELLED)
	for id: int in asks.keys():
		if asks[id][1] <= tick or not world.players.has(id):
			asks.erase(id)


func trade_of(id: int) -> Trade:
	for trade in trades:
		if trade.sides[0].id == id or trade.sides[1].id == id:
			return trade
	return null


func leave(world: GameWorld, id: int) -> void:
	var trade := trade_of(id)
	if trade:
		_end_trade(world, trade, Note.TRADE_CANCELLED)
	asks.erase(id)


func act(world: GameWorld, id: int, op: Op, index: int, amount: int, target: int) -> bool:
	var player := world.players[id]
	var item := player.inventory.in_bag(index)
	match op:
		Op.OPEN:
			if target == GameWorld.STRUCTURE_PLACE:
				return _open_piece(world, id)
			player.open_piece = null
			player.open_worker = 0
			if target >= GameWorld.WORKER_PLACE:
				player.open_station = -1
				player.open_tent = 0
				target -= GameWorld.WORKER_PLACE
				if target >= Wagons.BED_PLACE:
					return world.wagons.open(world, id, target)
				if Mounts.is_beast(target):
					return world.mounts.open(world, id, target)
				return world.folk.open(world, id, target) if Townsfolk.is_one(target) else world.workers.open(world, id, target)
			if target >= GameWorld.TENT_PLACE:
				var tent: Campsites.Tent = world.camps.all.get(target - GameWorld.TENT_PLACE)
				if tent == null or not tent.is_open_to(id) or not _is_by_tent(world, id, tent):
					return false
				player.open_station = -1
				player.open_tent = tent.id
				player.is_stall_changed = true
				return true
			if target < 0 or target >= world.layout.stations.size() or not _is_at(world, id, target):
				return false
			var station := world.layout.stations[target]
			if world.society.justice.is_barred(world, id, target):
				player.tell(Note.SERVICE_REFUSED)
				return false
			if station.kind in ["vault", "garden", "echo"] and world.domains.owners[station.room] != id:
				player.tell(Note.CHEST_LOCKED)
				return false
			player.open_station = target
			player.open_tent = 0
			player.is_stall_changed = true
			return true
		Op.CLOSE:
			player.open_station = -1
			player.open_tent = 0
			player.open_worker = 0
			player.open_piece = null
			return true
		Op.CRAFT:
			return _craft(world, id, target)
		Op.UPGRADE:
			return item != null and _upgrade(world, id, index)
		Op.REPAIR:
			return _repair(world, id, target)
		Op.STARTER:
			if not is_near(world, id, MERCHANT):
				return false
			var given := world.give_starter(id)
			player.tell(Note.STARTER_GIVEN if given > 0 else Note.STARTER_HAS_ALL)
			return given > 0
		Op.SELL:
			return item != null and _sell(world, id, index, amount)
		Op.BUY:
			return _buy(world, id, target, amount)
		Op.LIST:
			return item != null and _list(world, id, index, amount, target)
		Op.PURCHASE:
			return _purchase(world, id, target, amount)
		Op.WITHDRAW:
			return _withdraw(world, id, target)
		Op.COLLECT:
			return _collect(world, id, target)
		Op.INSURE:
			return _insure(world, id, target)
		Op.FUND:
			if amount <= 0 or not is_near(world, id, TERMINAL) or not player.pay(amount):
				return false
			player.fund += amount
			return true
		Op.STORE:
			return item != null and _store(world, id, index, amount)
		Op.FETCH:
			return _fetch(world, id, target, amount)
		Op.FUEL:
			return _feed_fire(world, id)
		Op.PACK:
			return _pack(world, id)
		Op.TRADE_ASK:
			return _ask(world, id, target)
		_:
			return _act_in_trade(world, id, op, item, amount, target)


## Ölümde kuşanılan sigortalı eşya korunur mu; ücret önce fondan, sonra bakiyeden, sorulmadan kesilir (B9 Sigorta).
func cover(item: Item, player: WorldPlayer) -> bool:
	if not item.is_insured:
		return false
	var fee := market.insurance_fee(item)
	if player.fund + player.money < fee:
		player.tell(Note.INSURANCE_SHORT, item.def, fee)
		return false
	var from_fund := mini(fee, player.fund)
	player.fund -= from_fund
	player.money -= fee - from_fund
	player.tell(Note.INSURANCE_PAID, item.def, fee)
	return true


## Bir sonraki ölümün ücreti karşılanamıyorsa uyarır.
func warn_if_short(player: WorldPlayer) -> void:
	var needed := 0
	for item in player.inventory.worn:
		if item and item.is_insured:
			needed += market.insurance_fee(item)
	if needed > player.fund + player.money:
		player.tell(Note.INSURANCE_LOW, null, needed)


func _craft(world: GameWorld, id: int, recipe_id: int) -> bool:
	var player := world.players[id]
	var recipe := _recipes.by_id(recipe_id)
	if recipe == null or (recipe.station and not is_near(world, id, [recipe.station])):
		return false
	if not world.workshops.may_craft(world, id, recipe):
		return false
	var is_master := MakerMark.is_master(player, recipe.trade, world.experience.book, _balance)
	var result := Crafting.craft(recipe, player.inventory, player.practice.get(recipe.trade, 0), world.random, _balance,
			world.craft_luck(id, recipe.trade), MakerMark.of(player) if is_master else null, world.workshops.quality_max(world, id, recipe))
	if result != Crafting.Result.DONE:
		player.tell(Note.NO_ROOM if result == Crafting.Result.NO_ROOM else Note.NO_MATERIAL)
		return false
	player.practice[recipe.trade] = player.practice.get(recipe.trade, 0) + 1
	world.experience.crafted(world, id, recipe.trade)
	world.workshops.crafted(world, id, recipe)
	player.tell(Note.CRAFTED, recipe.output, recipe.count)
	world.first_steps.mark(player, FirstSteps.Step.CRAFT)
	world.sync_gear(id)
	return true


func _upgrade(world: GameWorld, id: int, index: int) -> bool:
	var player := world.players[id]
	var before := player.inventory.in_bag(index)
	var def := before.def
	if def.station.is_empty() or not is_near(world, id, [def.station]):
		return false
	var result := Crafting.upgrade(index, player.inventory, world.random, _balance)
	var notes: Dictionary[Crafting.Result, Note] = {
		Crafting.Result.DONE: Note.UPGRADED, Crafting.Result.BROKE: Note.UPGRADE_LOST,
		Crafting.Result.NO_MATERIAL: Note.NO_MATERIAL, Crafting.Result.MAX_QUALITY: Note.MAX_QUALITY,
	}
	if result == Crafting.Result.BROKE and before.has_legend():
		world.legends.release(world, before.legend, LegendMark.Deed.BROKEN)
	player.tell(notes[result], def)
	world.sync_gear(id)
	return result == Crafting.Result.DONE or result == Crafting.Result.BROKE


## place: GameWorld.item_at biçiminde yer. Ücret ekonomiden silinir (B11 Para giderleri).
func _repair(world: GameWorld, id: int, place: int) -> bool:
	var player := world.players[id]
	var item := world.item_at(id, place)
	if item == null or not is_near(world, id, REPAIRERS):
		return false
	if not WearRules.can_repair(item, _balance):
		player.tell(Note.CANNOT_REPAIR, item.def)
		return false
	var price := WearRules.repair_price(item, Worth.as_new(item, _balance), _balance)
	if not player.pay(price):
		player.tell(Note.TOO_POOR, item.def, price)
		return false
	WearRules.repair(item, _balance)
	player.tell(Note.REPAIRED, item.def, price)
	world.sync_gear(id)
	return true


func _sell(world: GameWorld, id: int, index: int, amount: int) -> bool:
	var player := world.players[id]
	var item := player.inventory.in_bag(index)
	var merchant := _merchant_near(world, id)
	if amount <= 0 or amount > item.count or merchant == null:
		return false
	if item.is_starter or item.def.value <= 0 or item.has_legend():
		player.tell(Note.LEGEND_NOT_SOLD if item.has_legend() else Note.NOT_TRADABLE, item.def)
		return false
	var price := merchant.offer_for(item, amount)
	if price < 0 or price > merchant.budget:
		player.tell(Note.MERCHANT_FULL if price < 0 else Note.MERCHANT_BROKE, item.def)
		return false
	merchant.buy(item, amount, price)
	player.inventory.remove_from_bag(index, amount)
	player.money += price
	player.tell(Note.SOLD, item.def, price)
	world.sync_gear(id)
	refresh_stalls(world, "merchant")
	return true


func _buy(world: GameWorld, id: int, def_id: int, amount: int) -> bool:
	var player := world.players[id]
	var def := ItemCatalog.shared(_balance).by_id(def_id)
	var merchant := _merchant_near(world, id)
	if def == null or amount <= 0 or amount > def.stack or merchant == null:
		return false
	var price := merchant.price_of(def.key, amount, discount_at(world, player))
	if price < 0:
		return false
	if price > player.money:
		player.tell(Note.TOO_POOR, def, price)
		return false
	if not world.give(id, Item.create(def, 1.0, amount)):
		return false
	player.pay(price)
	merchant.sell(def.key, amount, price)
	player.tell(Note.BOUGHT, def, price)
	refresh_stalls(world, "merchant")
	return true


func _list(world: GameWorld, id: int, index: int, price: int, amount: int) -> bool:
	var player := world.players[id]
	var item := player.inventory.in_bag(index)
	if amount <= 0 or amount > item.count or price <= 0 or price > int(_balance.num("market_rules.max_price")) \
			or player.account.is_empty() or not is_near(world, id, TERMINAL):
		return false
	if item.is_starter:
		player.tell(Note.NOT_TRADABLE, item.def)
		return false
	if market.count_of(player.account) >= int(_balance.num("market_rules.max_listings")):
		player.tell(Note.TOO_MANY_LISTINGS)
		return false
	var fee := market.listing_fee(price)
	if not player.pay(fee):
		player.tell(Note.TOO_POOR, item.def, fee)
		return false
	var sold := player.inventory.remove_from_bag(index, amount)
	sold.is_insured = false
	market.add(player.account, sold, price, world.combat.tick).town = _town_at(world, id)
	player.tell(Note.LISTED, sold.def, price)
	world.sync_gear(id)
	refresh_stalls(world, "terminal")
	return true


## expected: alıcının gördüğü ilan bedeli.
func _purchase(world: GameWorld, id: int, listing_id: int, expected: int) -> bool:
	var player := world.players[id]
	if not is_near(world, id, TERMINAL):
		return false
	var listing := market.find(listing_id)
	if listing == null or listing.price != expected:
		player.tell(Note.LISTING_GONE)
		return false
	if listing.seller == player.account or player.account.is_empty():
		return false
	var total := listing.price + market.delivery_fee(listing.item)
	if not player.pay(total):
		player.tell(Note.TOO_POOR, listing.item.def, total)
		return false
	market.listings.erase(listing)
	market.record_sale(listing)
	deliver(player, listing.item, _town_at(world, id), world.combat.tick + CombatRules.to_ticks(_balance.num("market_rules.delivery_s")))
	player.tell(Note.ORDERED, listing.item.def, total)
	var seller := world.find_account(listing.seller)
	if seller:
		var income := market.proceeds(listing.price)
		seller.money += income
		seller.is_changed = true
		if world.players.values().has(seller):
			seller.tell(Note.SALE, listing.item.def, income)
		else:
			seller.income_away += income
	refresh_stalls(world, "terminal")
	return true


func _withdraw(world: GameWorld, id: int, listing_id: int) -> bool:
	var player := world.players[id]
	var listing := market.find(listing_id)
	if listing == null or listing.seller != player.account or not is_near(world, id, TERMINAL):
		return false
	market.listings.erase(listing)
	_return(world, listing)
	refresh_stalls(world, "terminal")
	return true


func _collect(world: GameWorld, id: int, index: int) -> bool:
	var player := world.players[id]
	if index < 0 or index >= player.parcels.size() or not is_near(world, id, TERMINAL):
		return false
	var parcel := player.parcels[index]
	if parcel.town != _town_at(world, id) or parcel.ready_tick > world.combat.tick or not world.give(id, parcel.item):
		return false
	player.parcels.erase(parcel)
	player.is_stall_changed = true
	return true


## Açık sandığın içi; sandık açık değilse null. Dövüşürken sandık karıştırılmaz.
func _open_chest(world: GameWorld, id: int) -> Inventory:
	if world.combat.fighters[id].in_combat():
		return null
	if world.players[id].open_piece:
		return world.players[id].open_piece.chest
	var worker := world.workers.opened_by(world, id)
	if worker:
		return worker.box
	var beast := world.mounts.opened_by(world, id)
	if beast:
		return beast.bags
	var wagon := world.wagons.opened_by(world, id)
	if wagon:
		return wagon.bed
	var tent := _open_tent(world, id)
	return tent.chest if tent else chest_of(world.players[id], world)


## Açık iş yeri kişisel bir depoysa içi (B7 güvenli depo, B17 banka); değilse null.
static func chest_of(player: WorldPlayer, world: GameWorld) -> Inventory:
	if player.open_station < 0:
		return null
	var station := world.layout.stations[player.open_station]
	if station.kind == "vault":
		return player.vault
	if station.kind == "depot":
		return player.depots.get_or_add(station.town, world.new_chest("domain.depot"))
	if station.kind == "lease":
		return world.leases.chest_for(world, player.open_station, player)
	return null


func _store(world: GameWorld, id: int, index: int, amount: int) -> bool:
	var player := world.players[id]
	var chest := _open_chest(world, id)
	var item := player.inventory.in_bag(index)
	if chest == null or amount <= 0 or amount > item.count:
		return false
	var part := item.copy()
	part.count = amount
	if chest.limit_kg > 0.0 and chest.kg() + part.kg() > chest.limit_kg:
		player.tell(Note.CARGO_HEAVY)
		return false
	if not chest.take(part, false):
		player.tell(Note.CHEST_FULL)
		return false
	player.inventory.remove_from_bag(index, amount)
	world.sync_gear(id)
	_refresh_chest(world, chest)
	return true


## seen: istemcinin o sırada gördüğü eşya türü; sandık arada değiştiyse yanlış eşya alınmasın.
func _fetch(world: GameWorld, id: int, index: int, seen: int) -> bool:
	var chest := _open_chest(world, id)
	var item := chest.in_bag(index) if chest else null
	if item == null or item.def.id != seen or not world.give(id, item.copy()):
		return false
	chest.remove_from_bag(index)
	_refresh_chest(world, chest)
	world.leases.on_taken(world, id)
	return true


func _feed_fire(world: GameWorld, id: int) -> bool:
	var tent := _open_tent(world, id)
	if tent == null:
		return false
	var player := world.players[id]
	var wood := ItemCatalog.shared(_balance).by_key("wood")
	if player.inventory.count_of(wood) == 0:
		player.tell(Note.NO_FUEL)
		return false
	if not world.camps.add_fuel(tent):
		player.tell(Note.FIRE_FULL)
		return false
	player.inventory.consume(wood, 1)
	world.sync_gear(id)
	_refresh_chest(world, tent.chest)
	return true


## Kampı yalnızca sahibi toplar; sandık boş olmalıdır.
func _pack(world: GameWorld, id: int) -> bool:
	var tent := _open_tent(world, id)
	if tent == null or tent.owner_id != id or world.combat.fighters[id].in_combat():
		return false
	if not tent.chest.bag.is_empty():
		world.players[id].tell(Note.CAMP_NOT_EMPTY)
		return false
	if not world.give(id, Item.create(ItemCatalog.shared(_balance).by_key("camp_kit"))):
		return false
	world.camps.all.erase(tent.id)
	return true


func _open_tent(world: GameWorld, id: int) -> Campsites.Tent:
	var tent: Campsites.Tent = world.camps.all.get(world.players[id].open_tent)
	return tent if tent and tent.is_open_to(id) and _is_by_tent(world, id, tent) else null


func _is_by_tent(world: GameWorld, id: int, tent: Campsites.Tent) -> bool:
	return world.combat.fighters[id].position.distance_to(tent.position) <= _reach


## Önündeki sandığı, sancağı ya da atölyeyi açar (B15).
func _open_piece(world: GameWorld, id: int) -> bool:
	var found := world.buildings.aimed(world.combat.fighters[id], func(piece: Piece) -> bool:
		return Buildings.USABLE.has(piece.kind) and piece.kind != Piece.Kind.GATE)
	if found.is_empty() or (found[1].kind != Piece.Kind.BANNER and not world.buildings.is_open_to(world, found[0], found[1], id)):
		return false
	var player := world.players[id]
	player.open_station = -1
	player.open_tent = 0
	player.open_worker = 0
	player.open_piece = found[1]
	player.is_stall_changed = true
	return true


## Açık parçanın yapısı; parça yıkıldıysa ya da uzaklaşıldıysa null.
func open_structure(world: GameWorld, id: int) -> Building:
	var piece := world.players[id].open_piece
	for building: Building in world.buildings.all.values():
		if building.pieces.get(piece.slot) == piece:
			return building if building.distance_to(piece, world.combat.fighters[id].position + Vector3.UP) < _reach else null
	return null


func _refresh_chest(world: GameWorld, chest: Inventory) -> void:
	for player: WorldPlayer in world.players.values():
		if player.open_worker != 0 and world.workers.all.has(player.open_worker) and world.workers.all[player.open_worker].box == chest:
			player.is_stall_changed = true
			world.workers.on_box_changed(world, player.open_worker)
		if chest.limit_kg > 0.0 and player.open_worker != 0:
			player.is_stall_changed = true
		if player.open_station >= 0 and chest_of(player, world) == chest:
			player.is_stall_changed = true
		if player.open_piece and player.open_piece.chest == chest:
			player.is_stall_changed = true
		if player.open_tent != 0 and world.camps.all.has(player.open_tent) and world.camps.all[player.open_tent].chest == chest:
			player.is_stall_changed = true


## Kurulum ücreti, eşyanın pazar ortalama değerinin beşte biridir (B9 Sigorta).
func _insure(world: GameWorld, id: int, place: int) -> bool:
	var player := world.players[id]
	var item := world.item_at(id, place)
	if item == null or item.is_insured or not item.def.is_wearable() or not is_near(world, id, TERMINAL):
		return false
	if item.is_starter:
		player.tell(Note.NOT_TRADABLE, item.def)
		return false
	var fee := market.insurance_fee(item)
	if not player.pay(fee):
		player.tell(Note.TOO_POOR, item.def, fee)
		return false
	item.is_insured = true
	player.tell(Note.INSURED, item.def, fee)
	warn_if_short(player)
	return true


## İlandan dönen eşya konduğu şehrin terminaline gelir; pazar bedava taşıma aracı olmaz (4.1-1, 10.36).
func _return(world: GameWorld, listing: Market.Listing) -> void:
	var seller := world.find_account(listing.seller)
	if seller:
		deliver(seller, listing.item, listing.town, world.combat.tick)
		seller.tell(Note.RETURNED, listing.item.def)


func deliver(player: WorldPlayer, item: Item, town: String, ready_tick: int) -> void:
	var parcel := WorldPlayer.Parcel.new()
	parcel.item = item
	parcel.town = town
	parcel.ready_tick = ready_tick
	player.parcels.append(parcel)
	player.is_stall_changed = true


## Karşılıklı istek takası açar.
func _ask(world: GameWorld, id: int, other: int) -> bool:
	if other == id or not world.players.has(other) or trade_of(id) or trade_of(other) or not _may_trade(world, id, other):
		return false
	if asks.has(other) and asks[other][0] == id:
		asks.erase(other)
		asks.erase(id)
		trades.append(Trade.between(id, other))
		_show_trade(world, trades[-1])
		return true
	asks[id] = [other, world.combat.tick + CombatRules.to_ticks(_balance.num("trade.ask_s"))]
	world.players[other].tell(Note.TRADE_ASKED, null, id)
	return true


func _act_in_trade(world: GameWorld, id: int, op: Op, item: Item, amount: int, target: int) -> bool:
	var trade := trade_of(id)
	if trade == null:
		return false
	var done := false
	match op:
		Op.TRADE_OFFER:
			done = item != null and trade.side_of(id).items.size() < int(_balance.num("trade.max_items")) and trade.offer(id, item)
			if item and item.is_starter:
				world.players[id].tell(Note.NOT_TRADABLE, item.def)
		Op.TRADE_TAKE_BACK:
			done = item != null and trade.take_back(id, item)
		Op.TRADE_MONEY:
			done = amount <= world.players[id].money and trade.set_money(id, amount)
		Op.TRADE_LOCK:
			done = trade.lock(id, target)
		Op.TRADE_CONFIRM:
			var is_agreed := trade.confirm(id)
			done = trade.side_of(id).is_confirmed
			if is_agreed:
				_end_trade(world, trade, Note.TRADE_DONE if _exchange(world, trade) else Note.TRADE_NO_ROOM)
				return true
		Op.TRADE_CANCEL:
			_end_trade(world, trade, Note.TRADE_CANCELLED)
			return true
	if done:
		_show_trade(world, trade)
	return done


## İki envanterin kopyasında dener; ikisi de sığıyorsa birlikte değiştirir.
func _exchange(world: GameWorld, trade: Trade) -> bool:
	var people: Array[WorldPlayer] = []
	var trials: Array[Inventory] = []
	var given: Array[Array] = []
	for side in trade.sides:
		var player := world.players[side.id]
		if not trade.is_sound(side.id, player.inventory, player.money):
			return false
		var places: Array = side.items.map(func(item: Item) -> int: return player.inventory.bag.find(item))
		var trial := player.inventory.copy()
		var items: Array = places.map(func(place: int) -> Item: return trial.bag[place])
		for item: Item in items:
			trial.bag.erase(item)
		people.append(player)
		trials.append(trial)
		given.append(items)
	for i in 2:
		for item: Item in given[1 - i]:
			item.is_insured = false
			if not trials[i].take(item, false):
				return false
		if world.load_of(trials[i]) > world.max_load:
			return false
	for i in 2:
		people[i].inventory.become(trials[i])
		people[i].money += trade.sides[1 - i].money - trade.sides[i].money
		world.sync_gear(trade.sides[i].id)
	return true


func _is_trade_alive(world: GameWorld, trade: Trade) -> bool:
	return _may_trade(world, trade.sides[0].id, trade.sides[1].id) and trade.sides.all(func(side: Trade.Stake) -> bool:
			return trade.is_sound(side.id, world.players[side.id].inventory, world.players[side.id].money))


func _may_trade(world: GameWorld, a: int, b: int) -> bool:
	var one := world.combat.fighters[a]
	var two := world.combat.fighters[b]
	return not (one.is_down() or two.is_down() or one.in_combat() or two.in_combat()) \
			and one.position.distance_to(two.position) <= _trade_range


func _end_trade(world: GameWorld, trade: Trade, note: Note) -> void:
	trades.erase(trade)
	_show_trade(world, trade)
	for side in trade.sides:
		if world.players.has(side.id):
			world.players[side.id].tell(note)


func _show_trade(world: GameWorld, trade: Trade) -> void:
	for side in trade.sides:
		if world.players.has(side.id):
			world.players[side.id].is_trade_changed = true


func refresh_stalls(world: GameWorld, kind: String) -> void:
	for player: WorldPlayer in world.players.values():
		if player.open_station >= 0 and world.layout.stations[player.open_station].kind == kind:
			player.is_stall_changed = true


func _is_at(world: GameWorld, id: int, station: int) -> bool:
	var at := world.combat.fighters[id].position
	return at.distance_to(world.layout.stations[station].position) <= _reach and world.layout.is_same_side(at, station)


## Yerleşimdeki dostluğun açık tezgâhtaki payı (B18).
func discount_at(world: GameWorld, player: WorldPlayer) -> float:
	return world.folk.discount(world.layout.stations[player.open_station].town, player.account) if player.open_station >= 0 else 0.0


func _merchant_near(world: GameWorld, id: int) -> Merchant:
	return merchants.get(world.layout.station_near(world.combat.fighters[id].position, _reach, MERCHANT)) \
			if is_near(world, id, MERCHANT) else null


## Yanında durulan terminalin yerleşimi.
func _town_at(world: GameWorld, id: int) -> String:
	return world.layout.stations[world.layout.station_near(world.combat.fighters[id].position, _reach, TERMINAL)].town


## Kamp, temel üretim için tezgâh ve kazan yerine geçer (10.12).
func is_near(world: GameWorld, id: int, kinds: Array[String]) -> bool:
	for tent: Campsites.Tent in world.camps.all.values():
		if tent.is_open_to(id) and _is_by_tent(world, id, tent) \
				and kinds.any(func(kind: String) -> bool: return Campsites.crafts(tent, kind)):
			return true
	if (kinds.has("forge") or kinds.has("bench")) and world.buildings.has_workshop(world, id):
		return true
	var station := world.layout.station_near(world.combat.fighters[id].position, _reach, kinds)
	return station >= 0 and not world.society.justice.is_barred(world, id, station)
