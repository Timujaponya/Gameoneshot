class_name Workers
extends RefCounted
## Mesleğine göre tutulan NPC işçiler (B12 NPC emeği). Yerleşimdeki ortak üretim alanında ya da loncanın atölyesinde durur,
## kendi sandığındaki malzemeyi yatırılan ücretle işler. Tutan bağlı değilken de çalışır; onu stok, ücret, vardiya, sandığın
## yeri ve güvenlik sınırlar. Kalitesi oyuncu ustalığının altında kalır.

const FIRST_ID := 4900
const LAST_ID := 4999
const KIND := "laborer"
const DESK: Array[String] = ["registry"]
## Tutulabilen meslekler; ağda ve kayıtta sırası gider.
const TRADES: Array[String] = ["smithing", "leatherwork", "medicine"]
const Note := WorldPlayer.Note
const Op := GameWorld.Op
const Type := CombatEvent.Type
const SECOND := CombatRules.TICK_RATE
const NOTHING := -1
## İşçilerin iş yerinin çevresindeki yerleri: yana ve öne, metre.
const SPOTS: Array[Vector2] = [Vector2(1.5, 0.3), Vector2(-1.5, 0.3), Vector2(1.3, 1.4), Vector2(-1.3, 1.4)]

enum State { NO_ORDER, WORKING, OFF_SHIFT, NO_STOCK, NO_WAGE, NO_ROOM, AFRAID }

class Worker:
	var id := 0
	var account := ""
	## TRADES sırası.
	var trade := 0
	var town := ""
	## Yerleşimde değilse atölyenin yapısı, yuvası ve o günkü sahibi.
	var building := 0
	var slot := Vector4i.ZERO
	var guild := 0
	var spot := 0
	var yaw := 0.0
	var box: Inventory
	## Yatırılan ücret; her bitmiş işte bir kısmı harcanır.
	var purse := 0
	## RecipeBook sırası; NOTHING ise iş verilmemiş.
	var recipe := NOTHING
	var state := State.NO_ORDER
	## Süren işin yapılan kısmı ve iş yapamadan geçen süre, adım.
	var done := 0
	var idle := 0
	var fright := 0
	## Öldüyse bedenin kalacağı süre; sağken 0.
	var body_left := 0


var all: Dictionary[int, Worker] = {}

var _balance: Node
var _def: FighterDef
var _recipes: RecipeBook


func _init(balance: Node) -> void:
	_balance = balance
	_def = FighterDef.load_from(balance, KIND)
	_recipes = RecipeBook.shared(balance)


func num(key: String) -> float:
	return _balance.num("workers." + key)


static func is_worker(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


## Yaratıklar onları da görür.
func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for id in all:
		found.append(world.combat.fighters[id])
	return found


func of(account: String) -> Array[Worker]:
	var found: Array[Worker] = []
	for one: Worker in all.values():
		if one.account == account and one.body_left == 0:
			found.append(one)
	return found


## İşçinin yapabildiği tarif mi: kendi mesleği, bilinen malzeme. Öz kırığı işlemek oyuncu ustalarına kalır.
static func can_make(trade: int, recipe: RecipeBook.Recipe, balance: Node) -> bool:
	return recipe.trade == TRADES[trade] and recipe.plan == null and not recipe.needs_trust and not recipe.inputs.any(func(def: ItemDef) -> bool:
		return balance.list("workers.refuses").has(def.key))


static func wage_for(recipe: RecipeBook.Recipe, balance: Node) -> int:
	return maxi(1, ceili(recipe.output.value * recipe.count * balance.num("workers.wage_share")))


static func seconds_for(recipe: RecipeBook.Recipe, balance: Node) -> float:
	return balance.num("workers.base_s") + balance.num("workers.per_value_s") * recipe.output.value * recipe.count


func act(world: GameWorld, id: int, op: Op, amount: int, target: int) -> bool:
	if op == Op.HIRE_WORKER:
		return _hire(world, id, target)
	var one := opened_by(world, id)
	if one == null or world.combat.fighters[id].in_combat():
		return false
	var player := world.players[id]
	match op:
		Op.SET_WORK:
			var recipe := _recipes.by_id(target)
			if recipe == null or not can_make(one.trade, recipe, _balance):
				return false
			if recipe.is_rare and not player.lore.known.has(recipe.output.key):
				player.tell(Note.RECIPE_UNKNOWN, recipe.output)
				return false
			if one.recipe != recipe.id:
				one.recipe = recipe.id
				one.done = 0
			_check(world, one)
		Op.PAY_WORKER:
			if amount <= 0 or one.purse + amount > int(num("purse_max")):
				return false
			if not player.pay(amount):
				player.tell(Note.TOO_POOR, null, amount)
				return false
			one.purse += amount
			_check(world, one)
		Op.DISMISS_WORKER:
			if not one.box.bag.is_empty():
				player.tell(Note.CAMP_NOT_EMPTY)
				return false
			_refund(world, one)
			player.tell(Note.WORKER_LEFT)
			_remove(world, one)
	_show(world, one)
	return true


## Kâtipte yerleşimin işçisi, loncanın atölyesinde oranın işçisi tutulur.
func _hire(world: GameWorld, id: int, trade: int) -> bool:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	if player.account.is_empty() or trade < 0 or trade >= TRADES.size() or all.size() > LAST_ID - FIRST_ID:
		return false
	var one := Worker.new()
	one.account = player.account
	one.trade = trade
	if player.open_piece:
		var building := world.economy.open_structure(world, id)
		if building == null or player.open_piece.kind != Piece.Kind.WORKSHOP or building.guild == 0 or building.is_abandoned \
				or building.guild != world.buildings.guild_id(world, id) or not may_work_in_shop(trade, _balance):
			return false
		one.building = building.id
		one.slot = player.open_piece.slot
		one.guild = building.guild
	else:
		var desk := world.layout.station_near(s.position, _balance.num("stations.reach"), DESK)
		if desk < 0 or world.society.justice.is_barred(world, id, desk):
			return false
		one.town = world.layout.stations[desk].town
		if _station_of(world, one) < 0:
			return false
	one.spot = _free_spot(one)
	if of(player.account).size() >= int(num("per_player")) or one.spot < 0:
		player.tell(Note.WORKER_LIMIT if one.spot >= 0 else Note.WORKER_NO_PLACE)
		return false
	if not player.pay(int(num("hire_price"))):
		player.tell(Note.TOO_POOR, null, int(num("hire_price")))
		return false
	one.box = world.new_chest("workers.chest")
	_settle(world, one)
	player.tell(Note.WORKER_HIRED)
	_show(world, one)
	return true


## Atölyede ocak ve tezgâh vardır, kazan yoktur.
static func may_work_in_shop(trade: int, balance: Node) -> bool:
	return balance.text("workers.trades." + TRADES[trade]) in ["forge", "bench"]


func _station_of(world: GameWorld, one: Worker) -> int:
	var kind: String = _balance.text("workers.trades." + TRADES[one.trade])
	for i in world.layout.stations.size():
		if world.layout.stations[i].kind == kind and world.layout.stations[i].town == one.town and world.layout.stations[i].room < 0:
			return i
	return -1


## Aynı iş yerindeki işçilerin almadığı yer; doluysa -1.
func _free_spot(one: Worker) -> int:
	for i in mini(SPOTS.size(), int(num("per_place"))):
		if not all.values().any(func(other: Worker) -> bool:
				return other.spot == i and other.town == one.town and other.building == one.building and other.slot == one.slot \
						and (one.building != 0 or other.trade == one.trade)):
			return i
	return -1


func _settle(world: GameWorld, one: Worker) -> void:
	var at := Vector3.ZERO
	var facing := Vector3.FORWARD
	if one.building != 0:
		var building: Building = world.buildings.all[one.building]
		var piece := building.pieces[one.slot]
		at = building.center_of(piece)
		facing = Vector3.FORWARD.rotated(Vector3.UP, building.yaw + piece.turn * PI * 0.5)
	else:
		var station := world.layout.stations[_station_of(world, one)]
		at = station.position
		facing = station.facing
	var out := SPOTS[one.spot]
	at += facing.cross(Vector3.UP) * out.x + facing * out.y
	at = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	one.yaw = atan2(-facing.x, -facing.z)
	one.id = FIRST_ID
	while all.has(one.id):
		one.id += 1
	all[one.id] = one
	world.combat.add_fighter(one.id, _def, at, one.yaw)


## Oyuncunun başında durduğu, kendi tuttuğu işçi; uzaklaştıysa null.
func opened_by(world: GameWorld, id: int) -> Worker:
	var one: Worker = all.get(world.players[id].open_worker)
	return one if one and _may_open(world, id, one) else null


func open(world: GameWorld, id: int, worker: int) -> bool:
	var one: Worker = all.get(worker)
	if one == null or not _may_open(world, id, one):
		return false
	world.players[id].open_worker = worker
	world.players[id].is_stall_changed = true
	return true


func _may_open(world: GameWorld, id: int, one: Worker) -> bool:
	return one.account == world.players[id].account and one.body_left == 0 \
			and world.combat.fighters[id].position.distance_to(world.combat.fighters[one.id].position) <= _balance.num("stations.reach")


## Vuruşu ve suçu tutanındır; yerinden ayrılmaz.
func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for one: Worker in all.values():
		var me := world.combat.fighters[one.id]
		var employer := world.find_account(one.account)
		var employer_id: Variant = world.players.find_key(employer) if employer else null
		me.master = employer_id if employer_id != null else 0
		me.party = world.combat.fighters[employer_id].party if employer_id != null else 0
		var input := CombatInput.new()
		input.aim_yaw = one.yaw
		inputs[one.id] = input


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.DIED and all.has(event.target) and all[event.target].body_left == 0:
			_die(world, all[event.target])
		elif event.type == Type.HIT:
			_frighten(world, event.position)
	for one: Worker in all.values().duplicate():
		if one.body_left > 0:
			one.body_left -= 1
			if one.body_left == 0:
				_remove(world, one)
			continue
		if one.state == State.WORKING:
			one.done += 1
		if (world.combat.tick + one.id) % SECOND == 0:
			_tend(world, one)


## Yakında dövüş varken kimse örsün başında durmaz (B12 güvenlik).
func _frighten(world: GameWorld, at: Vector3) -> void:
	for one: Worker in all.values():
		if one.body_left == 0 and world.combat.fighters[one.id].position.distance_to(at) < num("fear_range"):
			one.fright = CombatRules.to_ticks(num("fright_s"))


## Saniyede bir: iş yeri duruyor mu, sıradaki işe geçilebiliyor mu.
func _tend(world: GameWorld, one: Worker) -> void:
	one.fright = maxi(0, one.fright - SECOND)
	if one.building != 0 and not _is_shop_sound(world, one):
		return
	var recipe := _recipes.by_id(one.recipe)
	if one.state == State.WORKING and one.done >= CombatRules.to_ticks(seconds_for(recipe, _balance)):
		_finish(world, one, recipe)
	_check(world, one)
	if one.state in [State.WORKING, State.OFF_SHIFT, State.AFRAID]:
		one.idle = 0
		if one.state == State.OFF_SHIFT:
			var s := world.combat.fighters[one.id]
			s.health = _def.health
		return
	one.idle += SECOND
	if one.idle >= CombatRules.to_ticks(num("idle_s")):
		_send_goods(world, one)
		world.tell_account(one.account, Note.WORKER_LEFT)
		_remove(world, one)


## Yıkılan, terk edilen ya da el değiştiren atölyede kalan mal yere saçılır; loncasından ayrılanınki terminale gider.
func _is_shop_sound(world: GameWorld, one: Worker) -> bool:
	var building: Building = world.buildings.all.get(one.building)
	var piece: Piece = building.pieces.get(one.slot) if building else null
	if piece == null or piece.kind != Piece.Kind.WORKSHOP or building.is_abandoned or building.guild != one.guild:
		for item in one.box.bag:
			world.objects.drop_item(item, world.combat.fighters[one.id].position, world.combat.tick)
		one.box.bag.clear()
	else:
		if piece.is_burning:
			one.fright = CombatRules.to_ticks(num("fright_s"))
		var guild := world.society.hall.guilds.of(one.account)
		if guild and guild.id == one.guild:
			return true
	_send_goods(world, one)
	world.tell_account(one.account, Note.WORKER_LEFT)
	_remove(world, one)
	return false


func _finish(world: GameWorld, one: Worker, recipe: RecipeBook.Recipe) -> void:
	one.done = 0
	if one.purse >= wage_for(recipe, _balance) and Crafting.hired(recipe, one.box, _balance) == Crafting.Result.DONE:
		# Ücret işçiye gider ve dünyadan silinir (B11 Para giderleri).
		one.purse -= wage_for(recipe, _balance)
	_show(world, one)


## İşçinin ne yaptığını yeniden belirler; duran iş kaldığı yerden sürer.
func _check(world: GameWorld, one: Worker) -> void:
	var before := one.state
	one.state = _state_of(world, one)
	if one.state == before:
		return
	if before == State.WORKING and one.state in [State.NO_STOCK, State.NO_WAGE, State.NO_ROOM]:
		world.tell_account(one.account, Note.WORKER_STOPPED, one.state)
	_show(world, one)


func _state_of(world: GameWorld, one: Worker) -> State:
	var recipe := _recipes.by_id(one.recipe)
	if one.fright > 0:
		return State.AFRAID
	if recipe == null:
		return State.NO_ORDER
	var shift: Array = _balance.list("workers.shift")
	if world.climate.day < shift[0] or world.climate.day >= shift[1]:
		return State.OFF_SHIFT
	if one.purse < wage_for(recipe, _balance):
		return State.NO_WAGE
	match Crafting.hired(recipe, one.box.copy(), _balance):
		Crafting.Result.NO_MATERIAL:
			return State.NO_STOCK
		Crafting.Result.NO_ROOM:
			return State.NO_ROOM
	return State.WORKING


func _die(world: GameWorld, one: Worker) -> void:
	one.body_left = CombatRules.to_ticks(num("body_s"))
	var s := world.combat.fighters[one.id]
	if not one.box.bag.is_empty():
		var items: Array[Item] = one.box.bag.duplicate()
		one.box.bag.clear()
		world.objects.leave_corpse(items, s.position, s.yaw, one.id, world.combat.tick)
	_refund(world, one)
	world.tell_account(one.account, Note.WORKER_DIED)
	_show(world, one)


func _refund(world: GameWorld, one: Worker) -> void:
	world.pay(one.account, one.purse, Note.WORKER_REFUND)
	one.purse = 0


## Sandıktakiler ve artan ücret sahibine döner; mal kendi yerleşiminin terminalinde bekler, ışınlanmaz (4.1-1).
func _send_goods(world: GameWorld, one: Worker) -> void:
	var employer := world.find_account(one.account)
	if employer:
		for item in one.box.bag:
			world.economy.deliver(employer, item, one.town if one.town else _nearest_town(world, one), world.combat.tick)
	one.box.bag.clear()
	_refund(world, one)


func _nearest_town(world: GameWorld, one: Worker) -> String:
	var best := world.layout.first_town()
	var nearest := INF
	for station in world.layout.stations:
		var distance := station.position.distance_to(world.combat.fighters[one.id].position)
		if station.kind == "terminal" and station.room < 0 and distance < nearest:
			best = station.town
			nearest = distance
	return best


func _remove(world: GameWorld, one: Worker) -> void:
	all.erase(one.id)
	world.combat.remove_fighter(one.id)
	_show(world, one)


## Sandığına dokunulan işçi hemen yeniden bakar.
func on_box_changed(world: GameWorld, id: int) -> void:
	var one: Worker = all.get(id)
	if one:
		_check(world, one)


## Açık panelleri yeniler: işçinin başındaki tutanını, kâtipteki ya da atölyedeki listeyi.
func _show(world: GameWorld, one: Worker) -> void:
	for player: WorldPlayer in world.players.values():
		if player.open_worker == one.id or (player.account == one.account and (player.open_station >= 0 or player.open_piece)):
			player.is_stall_changed = true


## Kâtipte ve atölyede: tuttukların ve burada tutabileceklerin.
func view_hire(world: GameWorld, player: WorldPlayer, is_shop: bool) -> Dictionary:
	return {"price": int(num("hire_price")), "most": int(num("per_player")),
			"trades": range(TRADES.size()).filter(func(i: int) -> bool: return not is_shop or may_work_in_shop(i, _balance)),
			"mine": of(player.account).map(func(one: Worker) -> Dictionary:
				return {"trade": one.trade, "town": one.town, "state": one.state, "purse": one.purse})}


func view(one: Worker) -> Dictionary:
	return {"trade": one.trade, "state": one.state, "recipe": one.recipe, "purse": one.purse, "done": one.done / SECOND, "town": one.town}


func to_data() -> Array:
	return all.values().filter(func(one: Worker) -> bool: return one.body_left == 0).map(func(one: Worker) -> Dictionary:
		return {"account": one.account, "trade": TRADES[one.trade], "town": one.town, "building": one.building,
				"slot": [one.slot.x, one.slot.y, one.slot.z, one.slot.w], "guild": one.guild, "purse": one.purse, "done": one.done, "idle": one.idle,
				"recipe": _recipes.by_id(one.recipe).output.key if one.recipe != NOTHING else "", "box": ItemData.write_all(one.box.bag)})


## Yapılardan sonra çağrılır. İş yeri kalmayan (harita değişmiş) işçinin malı ve parası sahibine döner.
func apply_data(rows: Array, world: GameWorld, is_same_map: bool) -> void:
	for row: Dictionary in rows:
		var one := Worker.new()
		one.account = row.account
		one.trade = TRADES.find(row.trade)
		one.town = row.town
		one.building = int(row.building)
		one.slot = Vector4i(int(row.slot[0]), int(row.slot[1]), int(row.slot[2]), int(row.slot[3]))
		one.guild = int(row.guild)
		one.purse = int(row.purse)
		one.done = int(row.done)
		one.idle = int(row.idle)
		var recipe := _recipes.for_item(row.recipe)
		one.recipe = recipe.id if recipe and one.trade >= 0 and can_make(one.trade, recipe, _balance) else NOTHING
		one.box = world.new_chest("workers.chest")
		for item in ItemData.read_all(row.box, ItemCatalog.shared(_balance)):
			if item:
				one.box.bag.append(item)
		one.spot = _free_spot(one)
		var building: Building = world.buildings.all.get(one.building)
		var has_place := one.trade >= 0 and one.spot >= 0 and is_same_map \
				and (building != null and building.pieces.has(one.slot) if one.building != 0 else _station_of(world, one) >= 0)
		if has_place:
			_settle(world, one)
		else:
			_give_up(world, one)


## Dünyada yeri olmayan işçi: mal terminale, para sahibine.
func _give_up(world: GameWorld, one: Worker) -> void:
	var employer := world.find_account(one.account)
	if employer == null:
		return
	var town := one.town if world.layout.stations[world.layout.terminal_in(one.town)].town == one.town else world.layout.first_town()
	for item in one.box.bag:
		world.economy.deliver(employer, item, town, world.combat.tick)
	_refund(world, one)
