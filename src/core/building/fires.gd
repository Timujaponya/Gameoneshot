class_name Fires
extends RefCounted
## Yangın ve elementin yapıya yayılması (9.52). Ahşap ısınır, tutuşur, yakındakini ısıtır; yakıtı bitince kömürleşir ve
## onarılana dek bir daha yanmaz. Şans yoktur: ısı malzeme, uzaklık, rüzgâr ve yağmurla belirlenir.

const SECOND := CombatRules.TICK_RATE
const Note := WorldPlayer.Note
const Status := Effects.Status

var _heat_per_damage := 0.0
var _tick_damage := 0.0
var _plated := 0.0
var _range := 0.0
var _heat_per_s := 0.0
var _cool_per_s := 0.0
var _rise := 0.0
var _wind := 0.0
var _burn_s := 0.0
var _loss := 0.0
var _rain_cool := 0.0
var _rain_shield := 0.0
var _mud_shield := 0.0
var _gust_s := 0.0
var _touch := 0.0
var _touch_ticks := 0
var _ward_loss := 0.0
var _elements: Dictionary[String, float] = {}


func _init(balance: Node) -> void:
	for key: String in ["heat_per_damage", "tick_damage", "plated", "range", "heat_per_s", "cool_per_s", "rise", "wind", "burn_s", "loss",
			"rain_cool", "rain_shield", "mud_shield", "gust_s", "touch", "ward_loss"]:
		set("_" + key, balance.num("fire." + key))
	for element: String in ["fire", "lightning", "cold"]:
		_elements[element] = balance.num("fire.elements." + element)
	_touch_ticks = CombatRules.to_ticks(balance.num("fire.touch_s"))


## Taş, metal ve toprağa gömülü temel yanmaz (9.52 malzeme).
static func is_fuel(thing: Mendable) -> bool:
	var piece := thing as Piece
	return piece == null or (piece.stuff == Piece.Stuff.WOOD and piece.kind != Piece.Kind.FOUNDATION)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for scorch in world.combat.scorches:
		_scorch(world, scorch)
	world.combat.scorches.clear()
	# Bölgesel tick: her yapı ve araç saniyede bir, kendi sırasında işlenir.
	for building: Building in world.buildings.all.values():
		if (world.combat.tick + building.id * 7) % SECOND == 0:
			_burn_building(world, building, events)
	for engine: SiegeEngine in world.engines.all.values():
		if (world.combat.tick + engine.id * 7 + 30) % SECOND == 0:
			_burn_engine(world, engine, events)


## Ateş ve yıldırım ısıtır, ayaz soğutur, rüzgâr yananı harlar.
func _scorch(world: GameWorld, scorch: Scorch) -> void:
	for building: Building in world.buildings.all.values():
		if not building.is_around(scorch.position, scorch.radius):
			continue
		for piece: Piece in building.pieces.values():
			var gap := building.distance_to(piece, scorch.position)
			if gap <= scorch.radius:
				_touch_with(world, building, piece, scorch, 1.0 - 0.6 * gap / maxf(scorch.radius, 0.1))
	for engine: SiegeEngine in world.engines.all.values():
		var gap := engine.distance_to(scorch.position)
		if gap <= scorch.radius:
			_touch_with(world, null, engine, scorch, 1.0 - 0.6 * gap / maxf(scorch.radius, 0.1))


func _touch_with(world: GameWorld, building: Building, thing: Mendable, scorch: Scorch, share: float) -> void:
	if not is_fuel(thing):
		return
	if scorch.element == "wind":
		if thing.is_burning:
			_spread(world, building, thing, _gust_s)
		return
	var damage := scorch.damage if scorch.damage > 0.0 else _tick_damage
	var heat := _elements[scorch.element] * damage * _heat_per_damage * share
	if heat > 0.0:
		_blame(world, building, thing, scorch.source)
	_warm(world, building, thing, heat)


## Yangını çıkaran, vurmuş gibi sorumludur (B15, B17).
func _blame(world: GameWorld, building: Building, thing: Mendable, source: int) -> void:
	var lord := world.combat.lord_of(source)
	if not world.players.has(lord):
		return
	if building == null:
		if not world.engines.is_owner(world, thing as SiegeEngine, lord):
			world.society.on_tamper(world, lord, thing as SiegeEngine)
	elif building.guild != 0 and not building.is_abandoned and building.guild != world.buildings.guild_id(world, lord):
		world.society.on_raid(world, lord, building)


## Isıyı ekler ya da alır. Yağmur ve ıslak zemin tutuşmayı zorlaştırır; levha arkasındaki duvarı, mühür aracı korur.
func _warm(world: GameWorld, building: Building, thing: Mendable, heat: float) -> void:
	var engine := thing as SiegeEngine
	if heat <= 0.0:
		if thing.heat > 0.0:
			thing.heat = maxf(0.0, thing.heat + heat)
			if thing.heat == 0.0:
				_put_out(building, thing)
		return
	if thing.is_burning or thing.fuel <= 0.0:
		return
	if engine and engine.ward > 0.0:
		engine.ward = maxf(0.0, engine.ward - heat * _ward_loss)
		return
	var sky := world.climate.sky_at(world.layout, engine.position if engine else building.origin)
	heat *= (1.0 - _rain_shield * sky.rain) * (1.0 - _mud_shield * sky.mud)
	var piece := thing as Piece
	if piece and piece.kind in [Piece.Kind.WALL, Piece.Kind.GATE] and building.is_plated(piece.slot):
		heat *= _plated
	thing.heat += heat
	if thing.heat >= 1.0:
		_ignite(world, building, thing)


func _ignite(world: GameWorld, building: Building, thing: Mendable) -> void:
	if building == null:
		world.tell_account((thing as SiegeEngine).account, Note.ENGINE_ON_FIRE)
	elif not building.pieces.values().any(func(piece: Piece) -> bool: return piece.is_burning):
		world.society.hall.tell_guild(world, building.guild, Note.BUILDING_ON_FIRE)
	thing.is_burning = true
	thing.heat = 1.0
	if building:
		building.revision += 1


func _put_out(building: Building, thing: Mendable) -> void:
	thing.heat = 0.0
	if thing.is_burning:
		thing.is_burning = false
		if building:
			building.revision += 1


func _burn_building(world: GameWorld, building: Building, events: Array[CombatEvent]) -> void:
	for piece: Piece in building.pieces.values().duplicate():
		if building.pieces.get(piece.slot) != piece:
			continue
		if not piece.is_burning:
			piece.heat = maxf(0.0, piece.heat - _cool_per_s)
			continue
		_singe(world, func(at: Vector3) -> float: return building.distance_to(piece, at), events)
		_spread(world, building, piece, 1.0)
		var before := piece.band()
		if _consume(world, building, piece, building.origin):
			world.buildings.wreck(world, building, piece, -1, events)
		elif piece.band() != before:
			building.revision += 1


func _burn_engine(world: GameWorld, engine: SiegeEngine, events: Array[CombatEvent]) -> void:
	if not engine.is_burning:
		engine.heat = maxf(0.0, engine.heat - _cool_per_s)
		return
	_singe(world, engine.distance_to, events)
	_spread(world, null, engine, 1.0)
	if _consume(world, null, engine, engine.position):
		world.engines.wreck(world, engine, -1, events)


## Bir saniyelik yanma: yağmur söndürür, yakıt ve dayanıklılık erir. Dağıldıysa true.
func _consume(world: GameWorld, building: Building, thing: Mendable, at: Vector3) -> bool:
	thing.heat = minf(1.0, thing.heat + _cool_per_s) - world.climate.sky_at(world.layout, at).rain * _rain_cool
	thing.fuel -= 1.0 / _burn_s
	thing.durability -= _loss / _burn_s
	if thing.fuel <= 0.001:
		thing.fuel = 0.0
	if thing.heat <= 0.0 or thing.fuel == 0.0:
		_put_out(building, thing)
	return thing.durability <= 0.0


## Yanandan çevresine geçen ısı: uzaklıkla azalır, yukarı ve rüzgâr altına artar.
func _spread(world: GameWorld, building: Building, thing: Mendable, seconds: float) -> void:
	var from := building.center_of(thing as Piece) if building else (thing as SiegeEngine).position + Vector3.UP
	var wind := world.climate.sky_at(world.layout, from).wind
	for other: Building in world.buildings.all.values():
		if not other.is_around(from, _range):
			continue
		for piece: Piece in other.pieces.values():
			if piece != thing and is_fuel(piece):
				var heat := _reaching(from, other.center_of(piece), other.distance_to(piece, from), wind)
				if heat > 0.0:
					_warm(world, other, piece, heat * seconds)
	for engine: SiegeEngine in world.engines.all.values():
		if engine != thing:
			var heat := _reaching(from, engine.position + Vector3.UP, engine.distance_to(from), wind)
			if heat > 0.0:
				_warm(world, null, engine, heat * seconds)


func _reaching(from: Vector3, to: Vector3, gap: float, wind: Vector2) -> float:
	if gap >= _range:
		return 0.0
	var way := (to - from).normalized()
	return _heat_per_s * (1.0 - gap / _range) * (1.0 + _rise * way.y) * clampf(1.0 + _wind * wind.dot(Vector2(way.x, way.z)), 0.2, 3.0)


## Aleve değen tutuşur.
func _singe(world: GameWorld, gap: Callable, events: Array[CombatEvent]) -> void:
	for s: FighterState in world.combat.fighters.values():
		if not s.is_down() and gap.call(s.position + Vector3.UP * 0.9) < _touch:
			world.combat.afflict(s, {Status.BURN: _touch_ticks}, -1, events)


## Karakterin söndürebileceği, önündeki yanan şey: [Building ya da null, Mendable]; yoksa boş.
static func burning_ahead(s: FighterState, buildings: Buildings, engines: Engines, reach: float) -> Array:
	var found := buildings.aimed(s, func(piece: Piece) -> bool: return piece.is_burning)
	if not found.is_empty():
		return found
	var engine := engines.near(s.position, reach, func(one: SiegeEngine) -> bool: return one.is_burning)
	return [null, engine] if engine else []


## Söndürmek malzeme istemez, zaman ve ateşin dibinde durmak ister. Kimin olduğu fark etmez.
func douse(world: GameWorld, id: int) -> void:
	var found := burning_ahead(world.combat.fighters[id], world.buildings, world.engines, world.reach)
	if not found.is_empty():
		_put_out(found[0], found[1])
