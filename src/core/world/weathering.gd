class_name Weathering
extends RefCounted
## Havanın açıktakilere yaptıkları: üşüme, bunalma ve ıslanma (B17 Sıcaklık, 9.5), çamur, takımın yıpranması (4.1-3), sönen ateş (10.12).
## İz, algı, atış ve yapılar havayı Climate'ten kendileri okur.

const SECOND := 60
## Sıcaklık yavaş değişir; her oyuncununki bu kadar adımda bir yeniden hesaplanır.
const FEEL_EVERY := 6
const Status := Effects.Status
## Takım bu kadar kötü hava saniyesi biriktikçe bir kez aşınır; çanta her saniye yeniden gönderilmez.
const LUMP_S := 60.0

var _balance: Node
var _wet_from := 0.0
var _soak_every := 0
var _soak := 0
var _wet_cold := 0.0
var _gear := 0.0
var _fire := 0.0
var _shelter := 0.0
var _roof := 0.0
var _indoors := 0.0
## Oyuncu -> birikmiş kötü hava saniyesi.
var _weathered: Dictionary[int, float] = {}
var _shade := 0.0
var _soaked := 0.0
var _campfire := 0.0
## Oyuncu -> varacağı üşüme (x) ve bunalma (y).
var _goals: Dictionary[int, Vector2] = {}


func _init(balance: Node) -> void:
	_balance = balance
	_wet_from = balance.num("exposure.wet_from")
	_soak_every = CombatRules.to_ticks(balance.num("exposure.soak_every_s"))
	_soak = CombatRules.to_ticks(balance.num("exposure.soak_s"))
	_wet_cold = balance.num("exposure.wet_cold")
	_gear = balance.num("exposure.gear_per_hour") * LUMP_S / 3600.0
	_fire = balance.num("exposure.fire")
	_shelter = balance.num("exposure.shelter")
	_roof = balance.num("exposure.roof")
	_indoors = balance.num("exposure.indoors")
	_shade = balance.num("climate.shade")
	_soaked = balance.num("climate.soaked")
	_campfire = balance.num("climate.fire")


func step(world: GameWorld) -> void:
	for id in world.players:
		_feel(world, id)
	var tick := world.combat.tick
	if tick % SECOND == 0:
		for id in world.players:
			weigh_down(world, id)
			_wear(world, id)
		for id: int in _goals.keys():
			if not world.players.has(id):
				_goals.erase(id)
		for id: int in _weathered.keys():
			if not world.players.has(id):
				_weathered.erase(id)
		for tent: Campsites.Tent in world.camps.all.values():
			tent.fuel_ticks = maxi(0, tent.fuel_ticks - roundi(world.climate.sky_at(world.layout, tent.position).rain * _fire * SECOND))
	if tick % _soak_every == 0:
		for id in world.combat.fighters:
			_wet(world, world.combat.fighters[id])


## Yağmur ve toz bu savaşçıya ulaşıyor mu: yerleşim, çadırın yanı, kapalı yer ve çatının altı korur.
func is_exposed(world: GameWorld, s: FighterState) -> bool:
	if world.layout.arena.is_in_room(s.position) or world.is_in_town(s.position) or world.camps.near(s.position, _shelter):
		return false
	return not world.layout.arena.enclosure_at(s.position) and not _has_roof(world, s)


func _has_roof(world: GameWorld, s: FighterState) -> bool:
	var head := s.position + Vector3.UP * (BodyZones.HEIGHT + 0.1)
	return world.layout.arena.first_hit(head, head + Vector3.UP * _roof) != null


## Soğuk ve sıcak (B17 Sıcaklık). Ateş, yerleşim ve ocaklı yapı ısıtır; ocaksız dam ve mağara soğuğu kırar. Islak olan daha çok üşür.
func _feel(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	if s.is_down():
		return
	if not _goals.has(id) or (world.combat.tick + id) % FEEL_EVERY == 0:
		_goals[id] = Vector2(_goal_of(world, id, s), _heat_of(world, id, s))
	world.climate.apply(s, _goals[id].x, _goals[id].y)


func _goal_of(world: GameWorld, id: int, s: FighterState) -> float:
	var shell := world.layout.arena.enclosure_at(s.position)
	if not world.is_in_town(s.position) and not world.camps.is_warm(s.position) and not (shell and shell.has_hearth):
		var degrees := world.climate.temperature(world.layout, s.position) - (_wet_cold if s.effects[Status.WET] > 0 else 0.0) \
				+ (_indoors if shell else 0.0)
		return world.climate.chill_at(degrees, Climate.warmth_of(world.players[id].inventory.worn, _balance))
	return 0.0


## Yerleşim, kapalı yer ve su serindir. Gölge, ıslaklık ve gece bunalmayı azaltır; kürk, ağır zırh ve ateş artırır.
func _heat_of(world: GameWorld, id: int, s: FighterState) -> float:
	var warmth := Climate.warmth_of(world.players[id].inventory.worn, _balance)
	var weight := world.combat.defs[id].armor_weight
	var degrees := world.climate.temperature(world.layout, s.position) + (_campfire if world.camps.is_warm(s.position) else 0.0) \
			- (_soaked if s.effects[Status.WET] > 0 else 0.0)
	# Çoğu yerde burada biter; gölge ve su yalnızca sıcakta aranır.
	if world.climate.heat_at(degrees, warmth, weight) <= 0.0:
		return 0.0
	if world.layout.arena.is_in_room(s.position) or world.is_in_town(s.position) or world.layout.arena.enclosure_at(s.position) \
			or world.layout.is_in_water(s.position):
		return 0.0
	if world.camps.near(s.position, _shelter) or _has_roof(world, s):
		degrees -= _shade
	return world.climate.heat_at(degrees, warmth, weight)


## Çamur ve taze kar yolcuyu yavaşlatır; taş, köprü ve yerleşim yolu kuru sayılır. Binicininkini Mounts hesaplar.
func weigh_down(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	if s.mount == 0:
		s.footing = 1.0 - (mud_at(world, s.position) if world.tracks.is_soft(world, s) else 0.0)


## Çamurun burada yürüyüşten götürdüğü pay.
func mud_at(world: GameWorld, at: Vector3) -> float:
	var mud := world.climate.sky_at(world.layout, at).mud
	return mud * _balance.num("exposure.mud." + world.layout.biome_at(at)) if mud > 0.0 else 0.0


func _wear(world: GameWorld, id: int) -> void:
	var s := world.combat.fighters[id]
	var harsh := world.climate.sky_at(world.layout, s.position).harsh()
	if harsh <= 0.0 or s.is_dead() or not is_exposed(world, s):
		return
	_weathered[id] = _weathered.get(id, 0.0) + harsh
	if _weathered[id] < LUMP_S:
		return
	_weathered[id] -= LUMP_S
	for item in world.players[id].inventory.worn:
		if item:
			WearRules.wear(item, _gear, _balance)
	world.sync_gear(id)


## Yağmur ıslatır ve yanan ateşi söndürür (9.5); kar ıslatmaz.
func _wet(world: GameWorld, s: FighterState) -> void:
	if world.climate.sky_at(world.layout, s.position).rain < _wet_from or s.is_dead() \
			or world.climate.is_snow(world.layout, s.position) or not is_exposed(world, s):
		return
	s.effects[Status.BURN] = 0
	s.effects[Status.WET] = maxi(s.effects[Status.WET], _soak)
