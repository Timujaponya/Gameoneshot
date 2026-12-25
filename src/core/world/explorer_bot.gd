class_name ExplorerBot
extends RefCounted
## Bölgeyi kendi başına oynayan deneme oyuncusu: gezer, dövüşür, ganimet toplar, ölünce cesedine döner.
## Yalnızca oyuncunun da görebildiği duruma bakar ve CombatInput üretir (--bot, testler).

const Action := FighterState.Action
const Press := CombatInput.Press

## Sırayla gidilen yerler; bitince başa döner.
var route: Array[Vector3] = []
var reach := 1.9
var heavy_wound := 0.75
## Surlu haritada yolu bulan; verilmezse düz yürür.
var pilot: Pilot

var _place := 0
var _ticks := 0
var _steering := Steering.new()
var _corpse := Vector3.INF
var _was_down := false


func _init(balance: Node, places: Array[Vector3]) -> void:
	route = places
	reach = balance.num("world_objects.reach")
	heavy_wound = balance.num("downed.heavy_wound")


func think(me: FighterState, fighters: Dictionary[int, FighterState], defs: Dictionary[int, FighterDef],
		objects: Dictionary[int, WorldObject], arena: CombatArena) -> CombatInput:
	_ticks += 1
	var input := CombatInput.new()
	input.aim_yaw = me.yaw
	if me.is_down():
		_corpse = me.position
		_was_down = true
		# Ağır yarada ve yalnızsa beklemez, vazgeçer.
		input.buttons = Press.INTERACT if me.worst_wound() < heavy_wound else Press.FINISH
		return input
	if _was_down:
		_was_down = false
		if _corpse.distance_to(me.position) < 3.0:
			_corpse = Vector3.INF
	var foe := _nearest_foe(me, fighters)
	if foe:
		_fight(input, me, foe, fighters, defs, arena)
		return input
	var scene := Interaction.Scene.new()
	scene.fighters = fighters
	scene.defs = defs
	scene.reach = reach
	var friend := Interaction.for_interact(me, scene)
	if friend.kind == Interaction.Kind.HELP:
		input.buttons = Press.INTERACT
		return input
	var loot := _nearest_loot(me, objects)
	if loot:
		_steering.walk(input, me, loot.position, 0.8, 1.0, arena)
		if me.position.distance_to(loot.position) < reach * 0.8 and _ticks % 12 == 0:
			input.buttons = Press.INTERACT
		return input
	if me.health < 70.0 and me.fatigue_ticks == 0 and _corpse == Vector3.INF:
		return input
	var goal := _corpse if _corpse != Vector3.INF else route[_place % route.size()]
	var flat := Vector2(goal.x - me.position.x, goal.z - me.position.z)
	if flat.length() < 2.5:
		if _corpse != Vector3.INF:
			_corpse = Vector3.INF
		else:
			_place += 1
	_steering.walk(input, me, pilot.next(me.position, goal) if pilot else goal, 0.5, 1.0, arena)
	if me.stamina > 50.0:
		input.buttons |= Press.SPRINT
	return input


func _nearest_foe(me: FighterState, fighters: Dictionary[int, FighterState]) -> FighterState:
	var best: FighterState = null
	for id in fighters:
		var s := fighters[id]
		if s.party >= 0 or Wildlife.is_one(id) or s.is_down() or s.position.distance_to(me.position) > 9.0:
			continue
		if best == null or s.position.distance_to(me.position) < best.position.distance_to(me.position):
			best = s
	return best


func _fight(input: CombatInput, me: FighterState, near: FighterState, fighters: Dictionary[int, FighterState],
		defs: Dictionary[int, FighterDef], arena: CombatArena) -> void:
	# Önce vurmaya hazırlanana döner, yoksa en yakındakine.
	var foe := near
	for id in fighters:
		var s := fighters[id]
		if s.party < 0 and s.action == Action.ATTACK and s.position.distance_to(me.position) < 4.5 * defs[id].scale \
				and s.action_tick < defs[id].attacks[s.attack_index].windup + 6:
			foe = s
	var foe_def := defs[foe.id]
	var near_foe := BodyShape.nearest(foe, me.position)
	var offset := near_foe - me.position
	var distance := Vector2(offset.x, offset.z).length()
	var gap := 1.35 + (foe_def.scale - 1.0) * 0.8
	_steering.walk(input, me, near_foe, gap, 1.0, arena)
	input.aim_yaw = atan2(-offset.x, -offset.z)
	if foe != near or (foe.action == Action.ATTACK and distance < 4.5 * foe_def.scale):
		var attack := foe_def.attacks[foe.attack_index]
		var left := attack.windup - foe.action_tick
		if attack.is_area():
			# Yer işaretinden yana kaçar; darbeden hemen önce atılır.
			var away := Vector2(-offset.z, offset.x).normalized() - Vector2(offset.x, offset.z).normalized() * 0.5
			input.move = away.normalized()
			input.buttons = Press.DODGE if left > 0 and left < 9 else 0
			return
		if left > -attack.active and left < 26:
			input.move = Vector2.ZERO
			input.buttons = Press.PARRY if left > 1 and left <= 6 else 0
			return
	if distance < gap + 0.4 and me.stamina > 40.0 and _ticks % 8 < 2:
		input.buttons = Press.LIGHT


func _nearest_loot(me: FighterState, objects: Dictionary[int, WorldObject]) -> WorldObject:
	var best: WorldObject = null
	for id in objects:
		var one := objects[id]
		if one.items.is_empty() or one.kind == WorldObject.Kind.PROP or one.position.distance_to(me.position) > 12.0:
			continue
		if best == null or one.position.distance_to(me.position) < best.position.distance_to(me.position):
			best = one
	return best
