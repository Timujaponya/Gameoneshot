class_name FirstSteps
extends RefCounted
## İlk otuz dakika (B19): yeni oyuncuya sırayla önerilen işler. Zorunlu değildir, ödül vermez, hiçbir işi kilitlemez;
## sırası gelmeden yapılan iş de sayılır. Yapılanlar WorldPlayer.steps bitlerindedir ve kayda girer.

enum Step { PATH, WALK, CAMERA, DODGE, ABILITY, FIGHT, FALL, GATHER, CRAFT, DOMAIN, BOARD, BORDER }

const ALL := (1 << Step.BORDER + 1) - 1
const EVERY_TICKS := 15
const NONE := -1

## Yalnızca adı geçen yerleri olan haritada işler.
var is_on := false

var _layout: RegionLayout
var _first_nest := -1
var _grave := -1
var _grave_camp := -1
var _stone := -1
var _walk := 0.0
var _border := 0.0


func _init(balance: Node, layout: RegionLayout) -> void:
	_layout = layout
	_walk = balance.num("first_steps.walk")
	_border = balance.num("first_steps.border")
	_first_nest = _place(balance.text("first_steps.fight"))
	_grave = _place(balance.text("first_steps.fall"))
	_stone = _place(balance.text("first_steps.stone"))
	is_on = _first_nest >= 0 and _grave >= 0 and _stone >= 0
	if is_on:
		_grave_camp = layout.camps.find_custom(func(camp: RegionLayout.Camp) -> bool:
			return camp.spots[0].distance_to(layout.places[_grave].position) < layout.places[_grave].radius)


## Sıradaki iş; hepsi bittiyse NONE.
static func current(steps: int) -> int:
	for step in Step.size():
		if steps & 1 << step == 0:
			return step
	return NONE


## İşin yapılacağı RegionLayout.places sırası; belli bir yeri yoksa NONE. Rehber yeni geleni buraya bedava götürür.
func place_of(step: int) -> int:
	match step:
		Step.FIGHT:
			return _first_nest
		Step.FALL:
			return _grave
		Step.BORDER:
			return _stone
	return NONE


## İşin yapılacağı en yakın nokta; yoksa null.
func target(step: int, from: Vector3) -> Variant:
	if not is_on:
		return null
	if place_of(step) != NONE:
		return _layout.places[place_of(step)].position
	var spots: Array[Vector3] = []
	if step == Step.GATHER:
		for site in _layout.sites:
			if site.kind == "herb":
				spots.append(site.position)
	elif step == Step.DOMAIN or step == Step.BOARD:
		for station in _layout.stations:
			if station.kind == ("gate" if step == Step.DOMAIN else "board"):
				spots.append(station.position)
	var best: Variant = null
	for spot in spots:
		if best == null or spot.distance_to(from) < from.distance_to(best):
			best = spot
	return best


func mark(player: WorldPlayer, step: Step) -> void:
	if is_on and player.steps & 1 << step == 0:
		player.steps |= 1 << step
		player.is_growth_changed = true


## Rehber, sıradaki işin yerine giden yeni gelenden para istemez.
func is_free_trip(player: WorldPlayer, place: int) -> bool:
	return is_on and place != NONE and place_of(current(player.steps)) == place


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	if not is_on:
		return
	for event in events:
		match event.type:
			CombatEvent.Type.DODGED:
				_mark(world, event.source, Step.DODGE)
			CombatEvent.Type.CAST:
				_mark(world, event.source, Step.ABILITY)
			CombatEvent.Type.GATHERED:
				_mark(world, event.source, Step.GATHER)
			CombatEvent.Type.DIED:
				_mark(world, event.target, Step.FALL)
				if event.target >= Creatures.FIRST_ID and event.target < Creatures.FIRST_ID + world.creatures.spots.size():
					var killer := world.combat.lord_of(event.source)
					_mark(world, killer, Step.FIGHT)
					# Ölmeden bütün yuvayı temizleyen de tehlikeyi öğrenmiştir.
					if _layout.places[_grave].position.distance_to(event.position) < _layout.places[_grave].radius * 2.0 \
							and not world.creatures.is_nest_alive(_grave_camp):
						_mark(world, killer, Step.FALL)
	if world.combat.tick % EVERY_TICKS == 0:
		for id in world.players:
			if world.players[id].steps != ALL:
				_look(world, id)


func _look(world: GameWorld, id: int) -> void:
	var player := world.players[id]
	var at := world.combat.fighters[id].position
	if player.growth.path != 0:
		mark(player, Step.PATH)
	if at.distance_to(_layout.bind_points[player.bound].position) > _walk:
		mark(player, Step.WALK)
	if world.is_home(player):
		mark(player, Step.DOMAIN)
	if player.open_station >= 0 and _layout.stations[player.open_station].kind == "board":
		mark(player, Step.BOARD)
	if player.room < 0:
		for i in 8:
			if world.risk.at(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * _border) > 0:
				mark(player, Step.BORDER)
				break


func _mark(world: GameWorld, id: int, step: Step) -> void:
	if world.players.has(id):
		mark(world.players[id], step)


func _place(name: String) -> int:
	return _layout.places.find_custom(func(place: RegionLayout.Place) -> bool: return place.name == name)
