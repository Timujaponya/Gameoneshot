class_name GameWorld
extends RefCounted
## Bölgenin bütün kuralları: savaş, yerdeki nesneler, envanterler, ölüm ve yeniden doğuş.
## step() bir 60 Hz adımdır. Sunucu bunu çalıştırır; tek başına oyun da aynı sunucudur (TECH.md).

const Type := CombatEvent.Type
const Press := CombatInput.Press
const PLAYER_KIND := "player"
## B17 Risk bölgeleri, artan riskle.
const ZONES: Array[String] = ["green", "yellow", "red", "black"]

## Envanterde yapılan işler; istemciden ileti olarak gelir.
enum Op { WEAR, DROP, USE }

class Player:
	var inventory: Inventory
	## Ölünce doğacağı RegionLayout.bind_points sırası (11.1).
	var bound := 0
	var respawn_ticks := 0
	var held_buttons := 0
	var job := Interaction.new()
	## İstemciye yeniden gönderilmesi gerekiyor.
	var is_changed := true


var combat: CombatWorld
var objects: WorldObjects
var creatures: Creatures
var layout: RegionLayout
var players: Dictionary[int, Player] = {}
var random := RandomNumberGenerator.new()
var reach := 0.0

var _balance: Node
var _starter: Array[ItemDef] = []
var _bag_size := 0
var _loss_share := Vector2.ZERO
var _respawn_ticks := 0
var _fatigue_ticks := 0
var _rest_wounds := 0.0
var _rest_fatigue := 0.0
var _job_ticks: Dictionary[Interaction.Kind, int] = {}
var _help_heavy_ticks := 0
## Adımlar arasında, iletiyle olan şeyler.
var _queued: Array[CombatEvent] = []

const REST_RANGE := 7.0


## zone: B17 risk bölgesi; ekipman kaybı ve dost ateşi oranını belirler.
func _init(balance: Node, region: RegionLayout, zone: String, random_seed: int) -> void:
	_balance = balance
	layout = region
	random.seed = random_seed
	combat = CombatWorld.new(CombatRules.load_from(balance), region.arena)
	combat.friendly_fire = balance.num("friendly_fire." + zone)
	objects = WorldObjects.new(balance, random)
	creatures = Creatures.new(balance, region, combat, objects, random)
	reach = balance.num("world_objects.reach")
	_starter = FighterDef.starter_gear(balance, PLAYER_KIND)
	_bag_size = int(balance.num("bag.size"))
	_loss_share = balance.num_range("equipment_loss." + zone)
	var ticks := func(path: String) -> int: return CombatRules.to_ticks(balance.num(path))
	_respawn_ticks = ticks.call("downed.respawn_s")
	_fatigue_ticks = ticks.call("fatigue.duration_s")
	_rest_wounds = balance.num("wounds.rest_factor") - 1.0
	_rest_fatigue = balance.num("fatigue.rest_factor") - 1.0
	_job_ticks = {
		Interaction.Kind.SELF_HELP: ticks.call("downed.self_help_s"),
		Interaction.Kind.HELP: ticks.call("downed.help_light_s"),
		Interaction.Kind.FINISH: ticks.call("downed.finish_s"),
		Interaction.Kind.GIVE_UP: ticks.call("downed.give_up_s"),
	}
	_help_heavy_ticks = ticks.call("downed.help_heavy_s")


func add_player(id: int) -> FighterState:
	var player := Player.new()
	player.inventory = Inventory.new(_bag_size)
	player.inventory.fill_with(_starter)
	players[id] = player
	var spawn := _free_spawn(player.bound)
	return combat.add_fighter(id, _def_of(player), spawn.origin, spawn.basis.get_euler().y)


## Ayrılan oyuncu. Yerdeyken ayrılmak ölümden kaçırmaz (B9 Bağlantı kopması).
func remove_player(id: int) -> void:
	if combat.fighters[id].is_down() and players[id].respawn_ticks == 0:
		_queued.append(combat.kill(id, -1))
		_die(id)
	players.erase(id)
	combat.remove_fighter(id)


func step(inputs: Dictionary[int, CombatInput], seen_ticks: Dictionary[int, float] = {}) -> Array[CombatEvent]:
	var people := _people()
	var all_inputs := inputs.duplicate()
	creatures.think(all_inputs, people)
	var events := _queued.duplicate()
	_queued.clear()
	events.append_array(combat.step(all_inputs, seen_ticks))
	var disturbed: Dictionary[int, bool] = {}
	for event: CombatEvent in events:
		if event.type == Type.HIT or event.type == Type.BLOCKED:
			disturbed[event.target] = true
	for id: int in players:
		var input: CombatInput = inputs.get(id)
		_interact(id, input.buttons if input else 0, disturbed.has(id), events)
		_rest(id)
	for event: CombatEvent in events.duplicate():
		if event.type == Type.DIED and players.has(event.target):
			_die(event.target)
	creatures.after_step(events, people)
	_respawn_dead(events)
	objects.clean(combat.tick, people)
	return events


## Envanter isteği. item_id, istemcinin o yerde gördüğü eşyadır; tutmuyorsa istek eskimiştir.
func act(id: int, op: Op, bag_index: int, item_id: int) -> bool:
	var player: Player = players.get(id)
	if player == null or combat.fighters[id].is_down():
		return false
	var s := combat.fighters[id]
	var item := player.inventory.in_bag(bag_index)
	if item == null or item.def.id != item_id:
		return false
	match op:
		Op.WEAR:
			# 9.13: bütün envanter savaşta serbest değildir.
			if s.in_combat() or not player.inventory.wear(bag_index):
				return false
			_refresh(id)
		Op.DROP:
			objects.drop_item(player.inventory.remove_from_bag(bag_index), s.position + s.forward() * 0.6, combat.tick)
			player.is_changed = true
		Op.USE:
			if s.in_combat() or item.def.heals_wound <= 0.0 or s.worst_wound() <= 0.0:
				return false
			_treat(id, bag_index)
			_queue(Type.TREATED, id, item.def.id)
		_:
			return false
	return true


func is_heavily_wounded(s: FighterState) -> bool:
	return s.worst_wound() >= combat.rules.heavy_wound


## Tuşa basılı tutulan işleri ilerletir, ganimeti ve ruh bağını tek basışta yapar.
func _interact(id: int, buttons: int, is_disturbed: bool, events: Array[CombatEvent]) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var pressed := buttons & ~player.held_buttons
	player.held_buttons = buttons
	var job := Interaction.new()
	if buttons & Press.FINISH:
		job = Interaction.for_finish(s, combat.fighters, combat.defs, reach)
	elif buttons & Press.INTERACT:
		job = Interaction.for_interact(s, combat.fighters, combat.defs, objects.all, layout.bind_points, reach)
	if job.kind == Interaction.Kind.LOOT or job.kind == Interaction.Kind.BIND:
		if pressed & Press.INTERACT:
			if job.kind == Interaction.Kind.LOOT:
				_loot(id, objects.all[job.target], events)
			else:
				player.bound = job.target
				player.is_changed = true
				events.append(CombatEvent.create(Type.BOUND, id, s.position))
		job = Interaction.new()
	if not _may_continue(id, job, is_disturbed):
		job = Interaction.new()
	if job.kind != player.job.kind or job.target != player.job.target:
		s.channel_tick = 0
	player.job = job
	if job.kind == Interaction.Kind.NONE:
		s.channel_tick = 0
		s.channel_length = 0
		return
	var target := combat.fighters[job.target]
	s.channel_length = _job_ticks[job.kind]
	if job.kind == Interaction.Kind.HELP:
		# Yardım eden kanamayı durdurur; süre yetmediği için ölünmesin.
		target.blood_ticks += 1
		if is_heavily_wounded(target):
			s.channel_length = _help_heavy_ticks
	s.channel_tick += 1
	if s.channel_tick >= s.channel_length:
		_finish_job(id, job, events)


func _may_continue(id: int, job: Interaction, is_disturbed: bool) -> bool:
	var s := combat.fighters[id]
	match job.kind:
		Interaction.Kind.HELP, Interaction.Kind.FINISH:
			return not is_disturbed and s.action == FighterState.Action.FREE and s.grounded \
					and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
		Interaction.Kind.SELF_HELP:
			# Ağır yarada müdahale şart: sargı yoksa başkası yardım etmeli (B9 Yardım).
			return not is_heavily_wounded(s) or _find_bandage(id) >= 0
	return true


func _finish_job(id: int, job: Interaction, events: Array[CombatEvent]) -> void:
	var s := combat.fighters[id]
	s.channel_tick = 0
	s.channel_length = 0
	match job.kind:
		Interaction.Kind.HELP:
			events.append(combat.revive(job.target, id))
		Interaction.Kind.SELF_HELP:
			if is_heavily_wounded(s):
				_treat(id, _find_bandage(id))
			events.append(combat.revive(id, id))
		Interaction.Kind.FINISH, Interaction.Kind.GIVE_UP:
			events.append(combat.kill(job.target, id))


func _loot(id: int, object: WorldObject, events: Array[CombatEvent]) -> void:
	var player := players[id]
	var s := combat.fighters[id]
	var event := CombatEvent.create(Type.PICKED_UP, id, object.position)
	event.item = object.items[0].def.id
	if player.inventory.take(object.items[0], not s.in_combat()):
		objects.take_from(object)
		_refresh(id)
	else:
		event.type = Type.BAG_FULL
	events.append(event)


func _find_bandage(id: int) -> int:
	return players[id].inventory.find_in_bag(func(item: Item) -> bool: return item.def.heals_wound > 0.0)


## Sargı en ağır bölge yarasını azaltır.
func _treat(id: int, bag_index: int) -> void:
	var item := players[id].inventory.remove_from_bag(bag_index)
	players[id].is_changed = true
	var s := combat.fighters[id]
	var zone := Array(s.wounds).find(s.worst_wound())
	s.wounds[zone] = maxf(0.0, s.wounds[zone] - item.def.heals_wound)


## Yerleşimde veya ruh bağı taşının yanında dinlenmek yarayı ve yorgunluğu daha çabuk geçirir (B9, 11.2).
func _rest(id: int) -> void:
	var s := combat.fighters[id]
	if s.in_combat() or s.is_down():
		return
	for point in layout.bind_points:
		if s.position.distance_to(point.position) < REST_RANGE:
			FighterStep.recover(s, _rest_wounds, roundi(_rest_fatigue), combat.rules)
			return


func _die(id: int) -> void:
	var s := combat.fighters[id]
	var lost := DeathRules.take_losses(players[id].inventory, _loss_share, random)
	objects.leave_corpse(lost, s.position, s.yaw, id, combat.tick)
	players[id].respawn_ticks = _respawn_ticks
	_refresh(id)


func _respawn_dead(events: Array[CombatEvent]) -> void:
	for id: int in players:
		var player := players[id]
		if player.respawn_ticks == 0:
			continue
		player.respawn_ticks -= 1
		if player.respawn_ticks > 0:
			continue
		player.inventory.fill_with(_starter)
		_refresh(id)
		var spawn := _free_spawn(player.bound)
		combat.reset_fighter(id, spawn.origin, spawn.basis.get_euler().y)
		var s := combat.fighters[id]
		s.fatigue_ticks = _fatigue_ticks
		s.health = FighterStep.max_health(s, combat.defs[id], combat.rules)
		events.append(CombatEvent.create(Type.RESPAWNED, id, s.position))


## Ayaktaki savaşçılara en uzak doğuş yeri.
func _free_spawn(bound: int) -> Transform3D:
	var spawns := layout.bind_points[bound].spawns
	var best := spawns[0]
	var best_distance := -1.0
	for spawn in spawns:
		var nearest := INF
		for s: FighterState in combat.fighters.values():
			if not s.is_down():
				nearest = minf(nearest, s.position.distance_to(spawn.origin))
		if nearest > best_distance:
			best = spawn
			best_distance = nearest
	best.origin.y = layout.arena.ground_height(best.origin + Vector3.UP * 50.0)
	return best


func _refresh(id: int) -> void:
	players[id].is_changed = true
	combat.change_def(id, _def_of(players[id]))


func _def_of(player: Player) -> FighterDef:
	return FighterDef.for_gear(_balance, FighterDef.KINDS.find(PLAYER_KIND), player.inventory.gear())


func _people() -> Array[FighterState]:
	var people: Array[FighterState] = []
	for id: int in players:
		people.append(combat.fighters[id])
	return people


func _queue(type: CombatEvent.Type, id: int, item: int) -> void:
	var event := CombatEvent.create(type, id, combat.fighters[id].position)
	event.item = item
	_queued.append(event)
