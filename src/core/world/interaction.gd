class_name Interaction
extends RefCounted
## Karakterin yanında ne yapılabileceği. Sunucu karar için, istemci ekrandaki ipucu için aynı hesabı kullanır.

enum Kind { NONE, SELF_HELP, HELP, LOOT, BIND, FINISH, GIVE_UP, STATION, GATHER }

## İş yerleri büyüktür; reach'e eklenen pay (toplamı stations.reach'i aşmaz).
const STATION_EXTRA := 0.6

var kind := Kind.NONE
## Savaşçı, nesne, ruh bağı noktası, iş yeri veya damar numarası.
var target := -1


## Etkileşim tuşunun yapacağı iş: önce yaralıya yardım, sonra ganimet, iş yeri, kaynak, ruh bağı.
static func for_interact(me: FighterState, fighters: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef],
		objects: Dictionary[int, WorldObject], veins: Dictionary[int, ResourceNodes.Vein], layout: RegionLayout,
		reach: float) -> Interaction:
	if me.is_dead():
		return Interaction.new()
	if me.is_down():
		return _create(Kind.SELF_HELP, me.id)
	var wounded := _nearest_downed(me, fighters, defs, reach)
	if wounded >= 0:
		return _create(Kind.HELP, wounded)
	var best := -1
	var best_distance := reach
	for id in objects:
		var distance := me.position.distance_to(objects[id].position)
		if distance < best_distance and not objects[id].items.is_empty():
			best = id
			best_distance = distance
	if best >= 0:
		return _create(Kind.LOOT, best)
	var station := layout.station_near(me.position, reach + STATION_EXTRA)
	if station >= 0:
		return _create(Kind.STATION, station)
	best_distance = reach
	for site in veins:
		var distance := me.position.distance_to(layout.sites[site].position)
		if distance < best_distance:
			best = site
			best_distance = distance
	if best >= 0:
		return _create(Kind.GATHER, best)
	for i in layout.bind_points.size():
		if me.position.distance_to(layout.bind_points[i].position) < reach + 0.6:
			return _create(Kind.BIND, i)
	return Interaction.new()


## Bitirme tuşunun yapacağı iş: ayaktayken yerdekini bitirmek, yerdeyken vazgeçmek (B9 Düşme ve yara).
static func for_finish(me: FighterState, fighters: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef],
		reach: float) -> Interaction:
	if me.is_dead():
		return Interaction.new()
	if me.is_down():
		return _create(Kind.GIVE_UP, me.id)
	var wounded := _nearest_downed(me, fighters, defs, reach)
	return _create(Kind.FINISH, wounded) if wounded >= 0 else Interaction.new()


static func _nearest_downed(me: FighterState, fighters: Dictionary[int, FighterState],
		defs: Dictionary[int, FighterDef], reach: float) -> int:
	var best := -1
	var best_distance := reach
	for id in fighters:
		var s := fighters[id]
		if id == me.id or not s.is_down() or s.is_dead() or not defs.has(id) or not defs[id].bleeds:
			continue
		var distance := me.position.distance_to(s.position)
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


static func _create(what: Kind, at: int) -> Interaction:
	var interaction := Interaction.new()
	interaction.kind = what
	interaction.target = at
	return interaction
