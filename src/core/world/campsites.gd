class_name Campsites
extends RefCounted
## Oyuncuların kurduğu kamplar (B16 Kamp). Ömrü 4.1-2'ye uyar: aktif, terk edilmiş, temizlenmiş. Eşya kendiliğinden
## sahibine dönmez (10.15).

class Tent:
	var id := 0
	var account := ""
	## Sahibi bağlıysa savaşçı numarası, değilse 0.
	var owner_id := 0
	var position := Vector3.ZERO
	var yaw := 0.0
	var fuel_ticks := 0
	## Bu aşamanın bitmesine kalan süre.
	var left_ticks := 0
	var is_abandoned := false
	var is_forced := false
	var chest: Inventory
	var alarm_tick := -1

	func is_burning() -> bool:
		return fuel_ticks > 0

	## Sandığı kilitsiz mi (10.14).
	func is_open_to(fighter_id: int) -> bool:
		return is_forced or is_abandoned or owner_id == fighter_id


enum Refusal { NONE, BAD_GROUND, TOO_MANY }

const RADIUS := 1.7
## Kampın verdiği temel üretim (10.12); kazan işi yanan ateş ister.
const CRAFTS: Array[String] = ["bench", "cauldron"]

var all: Dictionary[int, Tent] = {}

var _next_id := 1
var _active := 0
var _abandoned := 0
var _owner_range := 0.0
var _limits: PackedInt32Array = []
var _town_distance := 0.0
var _spacing := 0.0
var _slope := 0.0
var _fuel := 0
var _fuel_max := 0
var _fuel_start := 0
var _heat_range := 0.0
var _alarm_every := 0
var _grid := Vector2i.ZERO


func _init(balance: Node) -> void:
	var ticks := func(key: String) -> int: return CombatRules.to_ticks(balance.num("camp." + key))
	_active = ticks.call("active_s")
	_abandoned = ticks.call("abandoned_s")
	_fuel = ticks.call("fuel_s")
	_fuel_max = ticks.call("fuel_max_s")
	_fuel_start = ticks.call("fuel_start_s")
	_alarm_every = ticks.call("alarm_every_s")
	_owner_range = balance.num("camp.owner_range")
	_town_distance = balance.num("camp.town_distance")
	_spacing = balance.num("camp.spacing")
	_slope = balance.num("camp.slope")
	_heat_range = balance.num("camp.heat_range")
	for zone in RiskZones.KEYS:
		_limits.append(int(balance.num("camp.limit." + zone)))
	var grid: Array = balance.list("camp.chest")
	_grid = Vector2i(grid[0], grid[1])


## Ömrü biten kampları ilerletir. Kaldırılanların numaralarını döndürür.
func step(people: Dictionary[int, FighterState]) -> PackedInt32Array:
	var removed: PackedInt32Array = []
	for id: int in all.keys():
		var tent := all[id]
		tent.fuel_ticks = maxi(0, tent.fuel_ticks - 1)
		var owner: FighterState = people.get(tent.owner_id)
		if not tent.is_abandoned and owner and owner.position.distance_to(tent.position) < _owner_range:
			tent.left_ticks = _active
			continue
		tent.left_ticks -= 1
		if tent.left_ticks > 0:
			continue
		if tent.is_abandoned:
			all.erase(id)
			removed.append(id)
		else:
			abandon(tent)
	return removed


## Kamp kurulabilir mi (10.12 uygun arazi).
func refusal_at(at: Vector3, layout: RegionLayout, risk: RiskZones) -> Refusal:
	var arena := layout.arena
	if maxf(absf(at.x), absf(at.z)) > arena.half_extent - RADIUS or layout.station_near(at, _town_distance) >= 0:
		return Refusal.BAD_GROUND
	if arena.enclosure_at(at):
		return Refusal.BAD_GROUND
	var low := INF
	var high := -INF
	for i in 8:
		var edge := at + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * RADIUS
		edge.y = arena.base_height(edge.x, edge.z)
		low = minf(low, edge.y)
		high = maxf(high, edge.y)
		if arena.push_out(edge, 0.3, 1.8).distance_to(edge) > 0.01:
			return Refusal.BAD_GROUND
	if high - low > _slope:
		return Refusal.BAD_GROUND
	for point in layout.bind_points:
		if point.position.distance_to(at) < _spacing:
			return Refusal.BAD_GROUND
	var zone := risk.at(at)
	var same: Array[Tent] = []
	for tent: Tent in all.values():
		if tent.position.distance_to(at) < _spacing:
			return Refusal.BAD_GROUND
		if risk.at(tent.position) == zone:
			same.append(tent)
	if same.size() < _limits[zone]:
		return Refusal.NONE
	# 4.1-2: sınır dolunca yer açabilecek tek şey terk edilmiş olandır.
	return Refusal.NONE if same.any(func(tent: Tent) -> bool: return tent.is_abandoned) else Refusal.TOO_MANY


## Kampı kurar. Bir oyuncunun tek aktif kampı olur; eskisi terk edilir. Sınır doluysa en eski terk edilmiş kalkar.
func pitch(at: Vector3, yaw: float, account: String, owner_id: int, risk: RiskZones) -> Tent:
	var zone := risk.at(at)
	var same := all.values().filter(func(tent: Tent) -> bool: return risk.at(tent.position) == zone)
	if same.size() >= _limits[zone]:
		var gone := same.filter(func(tent: Tent) -> bool: return tent.is_abandoned)
		gone.sort_custom(func(one: Tent, two: Tent) -> bool: return one.left_ticks < two.left_ticks)
		all.erase(gone[0].id)
	for other: Tent in all.values():
		if other.owner_id == owner_id and not other.is_abandoned:
			abandon(other)
	var tent := Tent.new()
	tent.account = account
	tent.owner_id = owner_id
	tent.position = at
	tent.yaw = yaw
	tent.fuel_ticks = _fuel_start
	tent.left_ticks = _active
	tent.chest = Inventory.new(_grid)
	add(tent)
	return tent


func add(tent: Tent) -> void:
	tent.id = _next_id
	_next_id += 1
	all[tent.id] = tent


## Kilidi kalkar, kısa bir kurtarma süresi başlar (10.15).
func abandon(tent: Tent) -> void:
	tent.is_abandoned = true
	tent.left_ticks = _abandoned


func add_fuel(tent: Tent) -> bool:
	if tent.fuel_ticks + _fuel > _fuel_max:
		return false
	tent.fuel_ticks += _fuel
	return true


## Sahibine haber verilsin mi; aynı zorlama sürerken yinelenmez.
func alarm(tent: Tent, tick: int) -> bool:
	if tent.owner_id == 0 or (tent.alarm_tick >= 0 and tick - tent.alarm_tick < _alarm_every):
		return false
	tent.alarm_tick = tick
	return true


func link(account: String, owner_id: int) -> void:
	for tent: Tent in all.values():
		if account and tent.account == account:
			tent.owner_id = owner_id


func near(at: Vector3, reach: float) -> Tent:
	var best: Tent = null
	for tent: Tent in all.values():
		if tent.position.distance_to(at) < reach:
			best = tent
			reach = tent.position.distance_to(at)
	return best


func is_warm(at: Vector3) -> bool:
	return all.values().any(func(tent: Tent) -> bool:
		return tent.is_burning() and tent.position.distance_to(at) < _heat_range)


func empty_chest() -> Inventory:
	return Inventory.new(_grid)


static func crafts(tent: Tent, kind: String) -> bool:
	return kind == "bench" or (kind == "cauldron" and tent.is_burning())
