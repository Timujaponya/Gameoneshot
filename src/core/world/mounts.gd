class_name Mounts
extends RefCounted
## Binekler (B17): ahırdan para ya da kaynakla alınır, binilir, heybesiyle yük taşır. Güç vermez; sırtında dövüşülmez.
## Sahipsiz kalan binek olduğu yerde durur, saldırıya açıktır. Düşen kaybolmaz: yaralı olarak ahıra döner (B9 Binekler ölümde).

const FIRST_ID := 4400
const LAST_ID := 4499
const KEYS: Array[String] = ["horse", "mule", "goat", "strider"]
const NAMES: Array[String] = ["Binek atı", "Katır", "Dağ keçisi", "Bataklık yürüyeni"]
const DESK: Array[String] = ["stable"]
const Note := WorldPlayer.Note
const Op := GameWorld.Op
## Binicinin hızı bu kadar adımda bir zemine göre yenilenir.
const FEEL := 6
const SECOND := CombatRules.TICK_RATE

## AWAY: sahibiyle birlikte dünyadan ayrılmış.
enum State { STABLED, STANDING, RIDDEN, AWAY }

class Beast:
	var id := 0
	var account := ""
	var kind := 0
	var state := State.STABLED
	## Yanında durduğu, son bırakıldığı yerleşim.
	var town := ""
	## Yaralı: bakım ücreti ödenmeden iyileşmez.
	var is_hurt := false
	## Ücreti ödenmiş bakımın kalanı, adım.
	var healing := 0
	var bags: Inventory
	## Ayaktayken dünyadaki savaşçı numarası, değilse 0.
	var body := 0
	## Çağrıldı, sahibine geliyor.
	var is_coming := false
	var steering := Steering.new()


var all: Dictionary[int, Beast] = {}

var _balance: Node
var _next_id := 1


func _init(balance: Node) -> void:
	_balance = balance


func num(key: String) -> float:
	return _balance.num("mounts." + key)


func trait_of(kind: int, key: String) -> float:
	return num("kinds.%s.%s" % [KEYS[kind], key])


static func is_beast(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


func of(account: String) -> Array[Beast]:
	var found: Array[Beast] = []
	for one: Beast in all.values():
		if one.account == account:
			found.append(one)
	return found


func by_body(id: int) -> Beast:
	for one: Beast in all.values():
		if one.body == id and id != 0:
			return one
	return null


func ridden_by(account: String) -> Beast:
	for one in of(account):
		if one.state == State.RIDDEN:
			return one
	return null


## Yaratıklar onları da görür: yüklü katır çekici hedeftir.
func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for one: Beast in all.values():
		if one.body != 0:
			found.append(world.combat.fighters[one.body])
	return found


# ---- İstekler

func act(world: GameWorld, id: int, op: Op, amount: int, target: int) -> bool:
	if op == Op.RIDE:
		return _ride(world, id)
	var player := world.players[id]
	var desk := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), DESK)
	if desk < 0 or player.account.is_empty() or world.society.justice.is_barred(world, id, desk):
		return false
	var town := world.layout.stations[desk].town
	if op == Op.STABLE_BUY:
		return _buy(world, id, target, amount == 1, town)
	var beast: Beast = all.get(target)
	if beast == null or beast.account != player.account:
		return false
	match op:
		Op.STABLE_TAKE:
			if beast.state != State.STABLED or beast.is_hurt or beast.town != town:
				return false
			_stand(world, beast, _spot_by(world, id), world.combat.fighters[id].yaw)
			world.economy.refresh_stalls(world, "stable")
			return beast.body != 0
		Op.STABLE_LEAVE:
			if beast.state != State.STANDING or _position(world, beast).distance_to(world.layout.stations[desk].position) > num("stable_range"):
				return false
			_vanish(world, beast)
			beast.state = State.STABLED
			beast.town = town
			world.economy.refresh_stalls(world, "stable")
			return true
		Op.STABLE_CARE:
			if not beast.is_hurt or beast.healing > 0:
				return false
			if not player.pay(int(num("care"))):
				player.tell(Note.TOO_POOR, null, int(num("care")))
				return false
			beast.healing = CombatRules.to_ticks(num("heal_s"))
			world.economy.refresh_stalls(world, "stable")
			return true
	return false


## Para ya da kaynak: ikisi de emekle kazanılır, satın alınabilir güç değildir.
func _buy(world: GameWorld, id: int, kind: int, with_goods: bool, town: String) -> bool:
	var player := world.players[id]
	if kind < 0 or kind >= KEYS.size():
		return false
	if of(player.account).size() >= int(num("per_player")):
		player.tell(Note.MOUNT_LIMIT)
		return false
	var path := "mounts.kinds.%s." % KEYS[kind]
	if with_goods:
		var catalog := ItemCatalog.shared(_balance)
		var goods: PackedStringArray = _balance.keys(path + "goods")
		for key in goods:
			if player.inventory.count_of(catalog.by_key(key)) < int(_balance.num(path + "goods." + key)):
				player.tell(Note.NO_MATERIAL)
				return false
		for key in goods:
			player.inventory.consume(catalog.by_key(key), int(_balance.num(path + "goods." + key)))
		world.sync_gear(id)
	elif not player.pay(int(_balance.num(path + "price"))):
		player.tell(Note.TOO_POOR, null, int(_balance.num(path + "price")))
		return false
	_own(player, kind, town)
	player.tell(Note.MOUNT_BOUGHT, null, kind)
	world.economy.refresh_stalls(world, "stable")
	return true


func _own(player: WorldPlayer, kind: int, town: String) -> Beast:
	var beast := Beast.new()
	beast.id = _next_id
	_next_id += 1
	beast.account = player.account
	beast.kind = kind
	beast.town = town
	beast.bags = new_bags(kind)
	all[beast.id] = beast
	return beast


## Bedelsiz binek, sahibinin yanında durur (Admin). Kişi başına sınır burada da geçerlidir.
func grant(world: GameWorld, id: int, kind: int) -> bool:
	var player := world.players[id]
	if kind < 0 or kind >= KEYS.size() or player.account.is_empty() or player.room >= 0 or of(player.account).size() >= int(num("per_player")):
		return false
	var beast := _own(player, kind, world.layout.first_town())
	_stand(world, beast, _spot_by(world, id), world.combat.fighters[id].yaw)
	return true


func new_bags(kind: int) -> Inventory:
	var grid: Array = _balance.list("mounts.kinds.%s.bags" % KEYS[kind])
	var bags := Inventory.new(Vector2i(grid[0], grid[1]))
	bags.limit_kg = trait_of(kind, "carry_kg")
	return bags


## Tek tuş: sırtındaysan in, yanındaysa bin, uzaktaysa çağır.
func _ride(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	if s.mount != 0:
		s.mount = 0
		_let_down(world, id)
		return true
	if s.in_combat() or player.account.is_empty():
		player.tell(Note.MOUNT_NOT_NOW)
		return false
	var best: Beast = null
	var nearest := num("call_range")
	for one in of(player.account):
		if one.state == State.STANDING and _position(world, one).distance_to(s.position) < nearest:
			nearest = _position(world, one).distance_to(s.position)
			best = one
	if best == null:
		player.tell(Note.MOUNT_NONE)
		return false
	if nearest > num("reach"):
		best.is_coming = true
		player.tell(Note.MOUNT_COMES, null, best.kind)
		return true
	if s.action != FighterState.Action.FREE or not s.grounded or s.crew != 0 or player.room >= 0:
		return false
	_vanish(world, best)
	best.state = State.RIDDEN
	s.mount = best.kind + 1
	_feel(world, id, best)
	return true


# ---- Akış

func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for one: Beast in all.values():
		if one.body == 0:
			continue
		var me := world.combat.fighters[one.body]
		var owner := world.find_account(one.account)
		var owner_id: Variant = world.players.find_key(owner) if owner else null
		# Ona vuran, sahibine vurmuş sayılır (B14); sahibi ona vuramaz.
		me.master = owner_id if owner_id != null else 0
		me.party = world.combat.fighters[owner_id].party if owner_id != null else 0
		var input := CombatInput.new()
		input.aim_yaw = me.yaw
		inputs[one.body] = input
		if not one.is_coming:
			continue
		if owner_id == null or owner.room >= 0 or me.position.distance_to(world.combat.fighters[owner_id].position) < num("reach") * 0.7:
			one.is_coming = false
			continue
		one.steering.walk(input, me, world.combat.fighters[owner_id].position, num("reach") * 0.6, 1.0, world.layout.arena)
		input.buttons = CombatInput.Press.SPRINT


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type != CombatEvent.Type.DIED:
			continue
		var fallen := by_body(event.target)
		if fallen:
			_fall(world, fallen)
		elif world.players.has(event.target):
			# Sahibi ölünce yanındaki binek de yaralanır (B9 Binekler ölümde).
			for one in of(world.players[event.target].account):
				if one.body != 0 and _position(world, one).distance_to(event.position) < num("with_owner"):
					_fall(world, one)
	for id in world.players:
		var beast := ridden_by(world.players[id].account)
		if beast == null:
			continue
		if world.combat.fighters[id].mount == 0:
			_let_down(world, id)
		elif world.combat.tick % FEEL == 0:
			_feel(world, id, beast)
	for one: Beast in all.values():
		if one.healing > 0:
			one.healing -= 1
			if one.healing == 0:
				one.is_hurt = false
				world.tell_account(one.account, Note.MOUNT_HEALED, one.kind)


## Binilenin bu zemindeki hızı: yamaç, çamur ve heybe.
func pace_at(world: GameWorld, at: Vector3, beast: Beast) -> float:
	var arena := world.layout.arena
	var mud := world.weathering.mud_at(world, at)
	var pace := trait_of(beast.kind, "pace")
	var wet := trait_of(beast.kind, "wet")
	if wet > 0.0 and (mud > 0.0 or world.layout.biome_at(at) == "swamp"):
		pace = wet
	var rise := Vector2(arena.base_height(at.x + 1.0, at.z) - arena.base_height(at.x - 1.0, at.z),
			arena.base_height(at.x, at.z + 1.0) - arena.base_height(at.x, at.z - 1.0)).length() * 0.5
	var steep := clampf(inverse_lerp(num("steep_from"), num("steep_to"), rise), 0.0, 1.0)
	return pace * (1.0 - trait_of(beast.kind, "steep") * steep) * (1.0 - trait_of(beast.kind, "mud") * mud) \
			* (1.0 - num("loaded") * beast.bags.kg() / beast.bags.limit_kg)


func _feel(world: GameWorld, id: int, beast: Beast) -> void:
	world.combat.fighters[id].footing = pace_at(world, world.combat.fighters[id].position, beast)


## Binici yaya kaldı: bineği yanında bekler.
func _let_down(world: GameWorld, id: int) -> void:
	var beast := ridden_by(world.players[id].account)
	if beast:
		_stand(world, beast, _spot_by(world, id), world.combat.fighters[id].yaw)
	world.weathering.weigh_down(world, id)


func _spot_by(world: GameWorld, id: int) -> Vector3:
	var s := world.combat.fighters[id]
	return s.position + s.forward().cross(Vector3.UP) * 1.3


func _stand(world: GameWorld, beast: Beast, at: Vector3, yaw: float) -> void:
	var body := FIRST_ID
	while world.combat.fighters.has(body):
		body += 1
	if body > LAST_ID:
		beast.state = State.STABLED
		return
	at = world.layout.arena.push_out(at, 0.6, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	beast.body = body
	beast.state = State.STANDING
	beast.is_coming = false
	var s := world.combat.add_fighter(body, FighterDef.load_from(_balance, KEYS[beast.kind]), at, yaw)
	s.master = maxi(0, _owner_id(world, beast))


func _vanish(world: GameWorld, beast: Beast) -> void:
	if beast.body != 0:
		world.combat.remove_fighter(beast.body)
	beast.body = 0
	beast.is_coming = false


func _owner_id(world: GameWorld, beast: Beast) -> int:
	for id in world.players:
		if world.players[id].account == beast.account:
			return id
	return -1


func _position(world: GameWorld, beast: Beast) -> Vector3:
	return world.combat.fighters[beast.body].position


## Düşen binek yaralı olarak ahırına döner; kayıplı bölgede heybesi olduğu yere saçılır.
func _fall(world: GameWorld, beast: Beast) -> void:
	var at := _position(world, beast)
	if world.risk.loss_at(at) != Vector2.ZERO:
		spill(world, beast.bags, at)
	_vanish(world, beast)
	beast.state = State.STABLED
	beast.is_hurt = true
	beast.healing = 0
	world.tell_account(beast.account, Note.MOUNT_HURT, beast.kind)


## Yük yere saçılır; ilk gelen alır (B17 yağma).
static func spill(world: GameWorld, box: Inventory, at: Vector3) -> void:
	for i in box.bag.size():
		var angle := i * 2.4
		var place := at + Vector3(cos(angle), 0, sin(angle)) * (0.5 + 0.22 * sqrt(i))
		place.y = world.layout.arena.base_height(place.x, place.z)
		world.objects.drop_item(box.bag[i], place, world.combat.tick)
	box.bag.clear()


## Sahibi dünyadan ayrılırken yanındaki binek onunla gider; uzakta kalan dünyada bekler.
func leave(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	s.mount = 0
	for one in of(world.players[id].account):
		if one.state == State.RIDDEN or (one.body != 0 and _position(world, one).distance_to(s.position) < num("with_owner")):
			_vanish(world, one)
			one.state = State.AWAY


func welcome(world: GameWorld, id: int) -> void:
	for one in of(world.players[id].account):
		if one.state == State.AWAY:
			_stand(world, one, _spot_by(world, id), world.combat.fighters[id].yaw)


# ---- Heybe

func opened_by(world: GameWorld, id: int) -> Beast:
	var beast := by_body(world.players[id].open_worker)
	return beast if beast and beast.account == world.players[id].account and _is_by(world, id, beast) else null


func open(world: GameWorld, id: int, body: int) -> bool:
	var beast := by_body(body)
	if beast == null or beast.account != world.players[id].account or not _is_by(world, id, beast):
		return false
	world.players[id].open_worker = body
	world.players[id].is_stall_changed = true
	return true


func _is_by(world: GameWorld, id: int, beast: Beast) -> bool:
	return _position(world, beast).distance_to(world.combat.fighters[id].position) < _balance.num("stations.reach")


## Ahırdaki masa: bineklerin, araçların ve tutulabilecek muhafızlar.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var station := world.layout.stations[player.open_station]
	return {
		"beasts": of(player.account).map(func(one: Beast) -> Dictionary:
			var is_near := one.body != 0 and _position(world, one).distance_to(station.position) < num("stable_range")
			return {"id": one.id, "kind": one.kind, "state": one.state, "town": one.town, "here": one.town == station.town, "near": is_near,
					"hurt": one.is_hurt, "left": ceili(one.healing / float(SECOND)), "kg": roundi(one.bags.kg())}),
		"wagons": world.wagons.rows(world, player, station),
		"town": station.town,
		"escorts": world.escorts.count_of(player.account),
	}


# ---- Kayıt

func to_data(world: GameWorld) -> Array:
	return all.values().map(func(one: Beast) -> Dictionary:
		var row := {"id": one.id, "account": one.account, "kind": KEYS[one.kind], "state": one.state, "town": one.town,
				"hurt": one.is_hurt, "healing": one.healing, "bags": ItemData.write_all(one.bags.bag)}
		# Binilen binek, kayıttan dönünce sahibiyle birlikte gelir.
		if one.state == State.RIDDEN or (one.state == State.STANDING and world.find_account(one.account) in world.players.values() \
				and _position(world, one).distance_to(world.combat.fighters[_owner_id(world, one)].position) < num("with_owner")):
			row.state = State.AWAY
		elif one.state == State.STANDING:
			var s := world.combat.fighters[one.body]
			row["at"] = [s.position.x, s.position.y, s.position.z]
			row["yaw"] = s.yaw
		return row)


func apply_data(rows: Array, world: GameWorld, is_same_map: bool) -> void:
	for row: Dictionary in rows:
		if not KEYS.has(row.kind):
			continue
		var one := Beast.new()
		one.id = int(row.id)
		one.account = row.account
		one.kind = KEYS.find(row.kind)
		one.state = int(row.state) as State
		one.town = row.town
		one.is_hurt = row.hurt
		one.healing = int(row.healing)
		one.bags = new_bags(one.kind)
		refill(one.bags, row.bags, _balance)
		all[one.id] = one
		_next_id = maxi(_next_id, one.id + 1)
		if one.state == State.STANDING:
			one.state = State.STABLED
			if is_same_map:
				_stand(world, one, Vector3(row.at[0], row.at[1], row.at[2]), row.yaw)


static func refill(box: Inventory, rows: Array, balance: Node) -> void:
	for item in ItemData.read_all(rows, ItemCatalog.shared(balance)):
		if item and box.fits(item.def, item.cell):
			box.bag.append(item)
		elif item:
			box.take(item, false)
