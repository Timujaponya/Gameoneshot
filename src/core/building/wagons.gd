class_name Wagons
extends RefCounted
## Yük arabası (B17 Kaynaklar ve lojistik): tekerlekli bir SiegeEngine'dir, kasası ağır yük taşır. Yanında yürüyen sürücü
## elle sürer ya da araba seçilen yerleşime giden yolu kendisi izler. Bırakıldığı yerde kalır; ahıra teslim edilen korunur.

const Kind := SiegeEngine.Kind
const Note := WorldPlayer.Note
const Op := GameWorld.Op
## Açık kasa: WorldPlayer.open_worker'da bu sayı + araç numarası.
const BED_PLACE := 10000
const NEXT_POINT := 2.6
## Yol köşelerinde burnunu çevirmeden ilerlemez.
const TURN_FIRST := 0.5

## Ahırdaki arabalar; dünyada değildir.
var stabled: Array[SiegeEngine] = []

var _balance: Node
var _bed := Vector2i.ZERO


func _init(balance: Node) -> void:
	_balance = balance
	var grid: Array = balance.list("wagons.bed")
	_bed = Vector2i(grid[0], grid[1])


func num(key: String) -> float:
	return _balance.num("wagons." + key)


func new_bed() -> Inventory:
	var bed := Inventory.new(_bed)
	bed.limit_kg = num("carry_kg")
	return bed


## Dolu kasa yavaşlatır.
func pace_of(engine: SiegeEngine) -> float:
	return 1.0 - num("loaded") * engine.bed.kg() / engine.bed.limit_kg


func count_of(world: GameWorld, account: String) -> int:
	return (world.engines.all.values() + stabled).filter(func(one: SiegeEngine) -> bool: return one.kind == Kind.WAGON and one.account == account).size()


func act(world: GameWorld, id: int, op: Op, target: int) -> bool:
	if op == Op.SEND_WAGON:
		return _send(world, id, target)
	var player := world.players[id]
	var desk := world.layout.station_near(world.combat.fighters[id].position, _balance.num("stations.reach"), Mounts.DESK)
	if desk < 0 or player.account.is_empty() or world.society.justice.is_barred(world, id, desk):
		return false
	var station := world.layout.stations[desk]
	if op == Op.WAGON_IN:
		var engine: SiegeEngine = world.engines.all.get(target)
		if engine == null or engine.kind != Kind.WAGON or not world.engines.is_owner(world, engine, id) or engine.crew != 0 \
				or engine.is_burning or engine.gap_to(station.position) > num("near"):
			return false
		world.engines.remove(engine)
		engine.route.clear()
		engine.stable = station.town
		stabled.append(engine)
		player.tell(Note.WAGON_STABLED)
	else:
		var i := stabled.find_custom(func(one: SiegeEngine) -> bool: return one.id == target)
		if i < 0 or stabled[i].account != player.account or stabled[i].stable != station.town:
			return false
		if not _roll_out(world, stabled[i], station):
			player.tell(Note.ENGINE_BAD_GROUND)
			return false
		stabled.remove_at(i)
	world.economy.refresh_stalls(world, "stable")
	return true


## Ahırın çevresinde arabanın sığdığı ilk yer.
func _roll_out(world: GameWorld, engine: SiegeEngine, station: RegionLayout.Station) -> bool:
	var arena := world.layout.arena
	for ring: float in [6.0, 9.0, 12.0, 16.0]:
		for i in 12:
			var angle := TAU * i / 12.0
			var at := station.position + Vector3(cos(angle), 0, sin(angle)) * ring
			at.y = arena.base_height(at.x, at.z)
			var yaw := atan2(-cos(angle), -sin(angle))
			if world.engines.has_room(at, yaw, Kind.WAGON):
				engine.position = at
				engine.base_yaw = yaw
				engine.yaw = yaw
				engine.stable = ""
				world.engines.add(engine)
				return true
	return false


# ---- Yol

## Sürücü başa geçer, araba yolu kendisi izler. target: varılacak yerleşimin ahırı (iş yeri sırası).
func _send(world: GameWorld, id: int, target: int) -> bool:
	var engine := opened_by(world, id)
	var layout := world.layout
	if engine == null or target < 0 or target >= layout.stations.size() or not Mounts.DESK.has(layout.stations[target].kind):
		return false
	var wish := Roads.Wish.new()
	wish.margin = SiegeEngine.SIZES[Kind.WAGON].x * 0.5 + 1.1
	wish.climb = world.engines.num("slope") * 0.7
	wish.nest_gap = _balance.num("guides.nest_gap")
	wish.except = engine
	var station := layout.stations[target]
	var route := Roads.path(world, engine.position, station.position + station.facing * 7.0, wish)
	if route.size() < 2 or not (engine.crew == id or world.engines.man(world, id, engine)):
		world.players[id].tell(Note.WAGON_NO_WAY)
		return false
	engine.route = route
	engine.next_point = 0
	engine.blocked = 0
	world.players[id].open_worker = 0
	world.players[id].is_stall_changed = true
	world.players[id].tell(Note.WAGON_ROLLS)
	return true


## Kendi giden arabanın bu adımdaki dümeni: (gidilecek yön, itiş). Sürücü hareket tuşuna basınca dizgini eline alır; yol
## bittiyse ya da yoksa y NAN.
func steer(world: GameWorld, engine: SiegeEngine, input: CombatInput) -> Vector2:
	if engine.route.is_empty():
		return Vector2(0, NAN)
	if input and input.move.length() > 0.3:
		_stop(world, engine, Note.WAGON_TAKEN)
		return Vector2(0, NAN)
	var here := Vector2(engine.position.x, engine.position.z)
	while engine.next_point < engine.route.size() and here.distance_to(engine.route[engine.next_point]) < NEXT_POINT:
		engine.next_point += 1
	if engine.next_point >= engine.route.size():
		_stop(world, engine, Note.WAGON_ARRIVED)
		return Vector2(0, NAN)
	var way := engine.route[engine.next_point] - here
	var yaw := atan2(-way.x, -way.y)
	return Vector2(yaw, 1.0 if absf(angle_difference(engine.yaw, yaw)) < TURN_FIRST else 0.0)


## Önü kapanan araba bir süre bekler, sonra sürücüsüne bırakır.
func watch(world: GameWorld, engine: SiegeEngine, has_moved: bool) -> void:
	engine.blocked = 0 if has_moved else engine.blocked + 1
	if engine.blocked > CombatRules.to_ticks(num("blocked_s")):
		_stop(world, engine, Note.WAGON_BLOCKED)


func _stop(world: GameWorld, engine: SiegeEngine, note: Note) -> void:
	engine.route.clear()
	engine.blocked = 0
	if world.players.has(engine.crew):
		world.players[engine.crew].tell(note)


# ---- Kasa

func opened_by(world: GameWorld, id: int) -> SiegeEngine:
	var engine: SiegeEngine = world.engines.all.get(world.players[id].open_worker - BED_PLACE)
	return engine if engine and _may_open(world, id, engine) else null


func open(world: GameWorld, id: int, place: int) -> bool:
	var engine: SiegeEngine = world.engines.all.get(place - BED_PLACE)
	if engine == null or not _may_open(world, id, engine):
		return false
	world.players[id].open_worker = place
	world.players[id].is_stall_changed = true
	return true


func _may_open(world: GameWorld, id: int, engine: SiegeEngine) -> bool:
	return engine.kind == Kind.WAGON and world.engines.is_owner(world, engine, id) \
			and engine.gap_to(world.combat.fighters[id].position) < _balance.num("stations.reach")


## Ahır masasındaki satırlar: buradaki arabalar ve yanına getirilmiş olanlar.
func rows(world: GameWorld, player: WorldPlayer, station: RegionLayout.Station) -> Array:
	var id: int = world.players.find_key(player)
	var found: Array = []
	for one in stabled:
		if one.account == player.account:
			found.append({"id": one.id, "in": true, "town": one.stable, "kg": roundi(one.bed.kg()), "band": one.band()})
	for one: SiegeEngine in world.engines.all.values():
		if one.kind == Kind.WAGON and one.gap_to(station.position) < num("near") and world.engines.is_owner(world, one, id):
			found.append({"id": one.id, "in": false, "town": station.town, "kg": roundi(one.bed.kg()), "band": one.band()})
	return found


## Açık kasanın yazılı kısmı: gidilebilecek ahırlar.
func view(world: GameWorld, engine: SiegeEngine) -> Dictionary:
	var places: Array = []
	for i in world.layout.stations.size():
		var station := world.layout.stations[i]
		if Mounts.DESK.has(station.kind) and station.position.distance_to(engine.position) > num("near"):
			places.append(i)
	return {"limit": roundi(engine.bed.limit_kg), "places": places}
