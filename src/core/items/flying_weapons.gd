class_name FlyingWeapons
extends RefCounted
## Fırlatılan ve düşürülen silahlar (9.45-9.49): elden çıkan silah uçarken burada durur, uçuş nasıl biterse
## bitsin yere düşer; hiçbir yolda kaybolmaz.

const Type := CombatEvent.Type


class Flight:
	var shot: Projectile
	var item: Item
	var owner_id := 0


var flights: Array[Flight] = []

var _wear := 0.0
var _toss := 0.0


func _init(balance: Node) -> void:
	_wear = balance.num("condition.throw_wear")
	_toss = balance.num("grapple.disarm_toss")


func step(world: GameWorld, events: Array[CombatEvent], balance: Node) -> void:
	for event in events:
		if event.type == Type.THROWN and world.players.has(event.source):
			_let_fly(world, event)
		elif event.type == Type.DISARMED and world.players.has(event.target):
			var item := _take_from_hand(world, event.target)
			if item:
				var s := world.combat.fighters[event.target]
				# Yana savrulur: iki taraf da koşup alabilir (9.46).
				var side := s.forward().cross(Vector3.UP) * (1.0 if world.random.randf() < 0.5 else -1.0)
				_drop(world, item, s.position + side * _toss, event.target)
	for i in range(flights.size() - 1, -1, -1):
		var flight := flights[i]
		if world.combat.projectiles.get(flight.shot.id) == flight.shot:
			continue
		flights.remove_at(i)
		WearRules.wear(flight.item, _wear, balance)
		_drop(world, flight.item, flight.shot.position, flight.owner_id)


func _let_fly(world: GameWorld, event: CombatEvent) -> void:
	var flight := Flight.new()
	for shot: Projectile in world.combat.projectiles.values():
		if shot.item != 0 and shot.source == event.source and not flights.any(func(one: Flight) -> bool: return one.shot == shot):
			flight.shot = shot
	flight.item = _take_from_hand(world, event.source)
	flight.owner_id = event.source
	if flight.item == null:
		return
	if flight.shot == null:
		_drop(world, flight.item, event.position, event.source)
		return
	flights.append(flight)
	# Çantadaki aynı silah hemen ele gelir; fırlatma baltası böyle peş peşe atılır (9.49).
	var inventory := world.players[event.source].inventory
	var next := inventory.find_in_bag(func(one: Item) -> bool: return one.def == flight.item.def)
	if next >= 0:
		inventory.wear(next)
		world.sync_gear(event.source)


func _take_from_hand(world: GameWorld, id: int) -> Item:
	var worn := world.players[id].inventory.worn
	var item := worn[ItemDef.Slot.WEAPON]
	if item:
		worn[ItemDef.Slot.WEAPON] = null
		item.is_insured = false
		world.sync_gear(id)
	return item


func _drop(world: GameWorld, item: Item, at: Vector3, owner_id: int) -> void:
	var arena := world.layout.arena
	# Oda sahibiyle kapanır; orada yerde kalan kaybolurdu.
	if arena.is_in_room(at) and world.players.has(owner_id) and world.give(owner_id, item):
		return
	var spot := arena.push_out(at, 0.3, 0.6)
	spot.y = arena.ground_height(Vector3(spot.x, at.y + 0.5, spot.z))
	world.objects.drop_item(item, spot, world.combat.tick)
