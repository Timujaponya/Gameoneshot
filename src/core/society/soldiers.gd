class_name Soldiers
extends RefCounted
## Maaşlı lonca askerleri (B15): lonca kasasından tutulur, her oyun günü maaş alır. Komutanının yanında yürür ya da
## bırakıldığı yerde nöbet tutar; sancağın yanındaki asker hâkimiyette oyuncu gibi sayılır (9.65). Geçene saldırmaz:
## loncaya, üyesine ya da yapısına vurana, savaştaki ve sancağa el koyan tarafa, yaklaşan yaratığa karşı çıkar.
## Oyuncularla aynı savaş kurallarına uyar. Yakınında oyuncu ve düşman asker kalmayan nöbetçi uyur (docs/WORLD.md D.2).

const FIRST_ID := 6000
const LAST_ID := 6199
const KIND := "soldier"
const DESK: Array[String] = ["registry"]
const Note := WorldPlayer.Note
const Op := GameWorld.Op
const Type := CombatEvent.Type
const SECOND := CombatRules.TICK_RATE

class Soldier:
	var id := 0
	var guild := 0
	## Komutanın hesabı: vuruşu ve suçu onundur, yanında yürüdüğü odur.
	var by := ""
	var is_following := true
	## Nöbet yeri; yürürken son bulunduğu yer.
	var post := Vector3.ZERO
	var yaw := 0.0
	## Ödenmiş maaşın kalanı, adım.
	var paid := 0
	## Canlıyken savaşçısı var mı.
	var is_awake := false
	var hurt: Slumber
	## Öldüyse bedenin kalacağı süre; sağken 0.
	var body_left := 0
	var brain: CreatureBrain


var all: Dictionary[int, Soldier] = {}

var _balance: Node
var _def: FighterDef
var _random := RandomNumberGenerator.new()
## Lonca -> {vuran savaşçı: kinin bittiği adım}.
var _grudges: Dictionary[int, Dictionary] = {}
var _day := 0


func _init(balance: Node, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed
	_def = FighterDef.load_from(balance, KIND)
	_day = CombatRules.to_ticks(balance.num("climate.day_s"))


func num(key: String) -> float:
	return _balance.num("soldiers." + key)


static func is_soldier(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


## Ayaktakiler; yaratıklar bunları da görür.
func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for one: Soldier in all.values():
		if one.is_awake:
			found.append(world.combat.fighters[one.id])
	return found


func of(guild: int) -> Array[Soldier]:
	var found: Array[Soldier] = []
	for one: Soldier in all.values():
		if one.guild == guild and one.body_left == 0:
			found.append(one)
	return found


func position_of(world: GameWorld, one: Soldier) -> Vector3:
	return world.combat.fighters[one.id].position if one.is_awake else one.post


## Sancağın yanında ayakta duran askerleri (B15 fiilî kontrol). Yerdeki sayılmaz.
func holding(world: GameWorld, guild: int, at: Vector3, reach: float) -> int:
	var found := 0
	for one in of(guild):
		if not (one.is_awake and world.combat.fighters[one.id].is_down()) and position_of(world, one).distance_to(at) <= reach:
			found += 1
	return found


func act(world: GameWorld, id: int, op: Op, target: int) -> bool:
	var player := world.players[id]
	var guilds := world.society.hall.guilds
	var guild := guilds.of(player.account)
	if guild == null:
		return false
	if op == Op.ORDER_SOLDIER:
		return _order(world, id, guild, target)
	if not world.economy.is_near(world, id, DESK):
		return false
	if not guilds.may(guild, player.account, guild.charter.build, world.combat.tick):
		player.tell(Note.NO_RIGHT)
		return false
	var is_done := false
	match op:
		Op.HIRE_SOLDIER:
			is_done = _hire(world, id, guild)
		Op.LEAD_SOLDIERS:
			for one in of(guild.id):
				one.by = player.account
			is_done = true
		Op.DISMISS_SOLDIER:
			var one: Soldier = all.get(target)
			if one and one.guild == guild.id and one.body_left == 0:
				_remove(world, one)
				is_done = true
	if is_done:
		world.economy.refresh_stalls(world, "registry")
	return is_done


func _hire(world: GameWorld, id: int, guild: Guilds.Guild) -> bool:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	var desk := world.layout.station_near(s.position, _balance.num("stations.reach"), DESK)
	if desk < 0 or world.society.justice.is_barred(world, id, desk):
		return false
	if of(guild.id).size() >= int(num("per_guild")) or all.size() > LAST_ID - FIRST_ID:
		player.tell(Note.SOLDIER_LIMIT)
		return false
	var price := int(num("price")) + int(num("wage"))
	if guild.purse < price:
		player.tell(Note.TOO_POOR, null, price)
		return false
	# Para dünyadan silinir (B11 Para giderleri).
	guild.purse -= price
	var side := 1.1 * (1 + of(guild.id).size() / 2) * (1.0 if of(guild.id).size() % 2 == 0 else -1.0)
	enlist(world, guild.id, player.account, s.position - s.forward() + s.forward().cross(Vector3.UP) * side, s.yaw)
	player.tell(Note.SOLDIER_HIRED)
	return true


## Asker dünyaya katılır; parasını çağıran almış olmalı.
func enlist(world: GameWorld, guild: int, account: String, at: Vector3, yaw: float) -> Soldier:
	var one := Soldier.new()
	one.guild = guild
	one.by = account
	one.paid = _day
	one.id = FIRST_ID
	while all.has(one.id):
		one.id += 1
	at = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	one.post = at
	one.yaw = yaw
	all[one.id] = one
	_wake(world, one)
	return one


## Komutan yanındaki askerine dokunur: yürüyorsa orada bırakır, nöbetteyse peşine alır.
func _order(world: GameWorld, id: int, guild: Guilds.Guild, target: int) -> bool:
	var player := world.players[id]
	var one: Soldier = all.get(target)
	if one == null or one.guild != guild.id or one.by != player.account or one.body_left > 0 or not one.is_awake:
		return false
	var me := world.combat.fighters[one.id]
	if me.is_down() or me.position.distance_to(world.combat.fighters[id].position) > _balance.num("stations.reach"):
		return false
	if one.is_following:
		if _in_town(world, me.position):
			player.tell(Note.SOLDIER_NOT_HERE)
			return false
		one.is_following = false
		one.post = me.position
		one.brain.home = me.position
		player.tell(Note.SOLDIER_HOLDS)
	else:
		one.is_following = true
		player.tell(Note.SOLDIER_FOLLOWS)
	return true


## Yerleşimde nöbet tutulmaz; orası muhafızındır (B14).
func _in_town(world: GameWorld, at: Vector3) -> bool:
	var reach := _balance.num("building.town_distance") as float
	return world.layout.stations.any(func(station: RegionLayout.Station) -> bool:
		return station.room < 0 and not station.town.is_empty() and station.position.distance_to(at) < reach)


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for one: Soldier in all.values():
		if one.body_left == 0 and world.combat.tick % Creatures.TEND_EVERY == 0:
			_tend_sleep(world, one)
		if not one.is_awake:
			continue
		var me := world.combat.fighters[one.id]
		var commander := world.find_account(one.by)
		var commander_id: Variant = world.players.find_key(commander) if commander else null
		me.master = commander_id if commander_id != null else 0
		me.party = world.combat.fighters[commander_id].party if commander_id != null else 0
		if me.is_down():
			continue
		if one.is_following:
			if commander_id != null and commander.room < 0 and world.combat.fighters[commander_id].position.distance_to(me.position) < num("lost_range"):
				one.brain.home = _beside(world, one, world.combat.fighters[commander_id])
			one.post = me.position
		var foes: Array[FighterState] = []
		var allowed: Dictionary = {}
		_gather_foes(world, one, foes, allowed)
		world.combat.sworn[one.id] = allowed
		one.brain.senses = world.senses
		inputs[one.id] = one.brain.think(me, world.combat.defs[one.id], foes, world.combat.arena)


func _gather_foes(world: GameWorld, one: Soldier, foes: Array[FighterState], allowed: Dictionary) -> void:
	var combat := world.combat
	var home := one.brain.home
	var watch := num("watch")
	for spot in world.creatures.spots:
		if spot.is_awake:
			_consider(combat.fighters[spot.id], home, watch, foes, allowed)
	for s in world.world_events.states(world):
		_consider(s, home, watch, foes, allowed)
	for id in world.players:
		if _is_enemy(world, one.guild, _guild_of(world, id), combat.fighters[id].position, home):
			_consider(combat.fighters[id], home, watch, foes, allowed)
	for other: Soldier in all.values():
		if other.is_awake and _is_enemy(world, one.guild, other.guild, combat.fighters[other.id].position, home):
			_consider(combat.fighters[other.id], home, watch, foes, allowed)
	var grudges: Dictionary = _grudges.get(one.guild, {})
	for id: int in grudges.keys():
		if grudges[id] <= combat.tick or not combat.fighters.has(id):
			grudges.erase(id)
			continue
		var s := combat.fighters[id]
		if not s.is_down() and not combat.is_hidden(s) and s.position.distance_to(home) < num("chase"):
			foes.append(s)
			allowed[combat.lord_of(id)] = true


func _consider(s: FighterState, home: Vector3, watch: float, foes: Array[FighterState], allowed: Dictionary) -> void:
	if not s.is_down() and s.position.distance_to(home) < watch and not foes.has(s):
		foes.append(s)
		allowed[s.master if s.master != 0 else s.id] = true


## Savaşta olunan lonca, ya da loncanın bir yapısının sancağında karşı karşıya gelinen taraf. Kendi ve müttefik asla.
func _is_enemy(world: GameWorld, mine: int, theirs: int, at: Vector3, home: Vector3) -> bool:
	var diplomacy := world.society.diplomacy
	if theirs == mine or theirs != 0 and diplomacy.are_allied(mine, theirs):
		return false
	if theirs != 0 and diplomacy.are_at_war(mine, theirs):
		return true
	if theirs == 0:
		return false
	for building: Building in world.buildings.all.values():
		if building.claimant == 0 or not building.is_around(home, num("watch")):
			continue
		if (building.guild == mine and building.claimant == theirs) or (building.claimant == mine and building.guild == theirs):
			var banner := building.find(Piece.Kind.BANNER)
			if banner and building.center_of(banner).distance_to(at) < _balance.num("building.claim_range"):
				return true
	return false


func _guild_of(world: GameWorld, id: int) -> int:
	var guild := world.society.hall.guilds.of(world.players[id].account)
	return guild.id if guild else 0


## Komutanın iki yanında, sıra sıra gerisinde.
func _beside(world: GameWorld, one: Soldier, commander: FighterState) -> Vector3:
	var place := of(one.guild).find(one)
	var side := 1.0 if place % 2 == 0 else -1.0
	var back := 1.5 + 1.2 * (place / 2)
	return commander.position - commander.forward() * back + commander.forward().cross(Vector3.UP) * num("follow") * 0.6 * side


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.HIT or event.type == Type.BLOCKED:
			_remember(world, event)
		elif event.type == Type.DIED and all.has(event.target) and all[event.target].body_left == 0:
			var fallen := all[event.target]
			fallen.body_left = CombatRules.to_ticks(num("body_s"))
			world.combat.sworn.erase(fallen.id)
			_tell(world, fallen.guild, Note.SOLDIER_DIED)
			world.economy.refresh_stalls(world, "registry")
	var is_second := world.combat.tick % SECOND == 0
	for one: Soldier in all.values().duplicate():
		if one.body_left > 0:
			one.body_left -= 1
			if one.body_left == 0:
				_remove(world, one)
		elif is_second:
			_pay(world, one)


## Gün dolunca maaş kasadan ödenir; kasa yetmezse asker ayrılır.
func _pay(world: GameWorld, one: Soldier) -> void:
	var guild: Guilds.Guild = world.society.hall.guilds.all.get(one.guild)
	if guild == null:
		_remove(world, one)
		return
	one.paid -= SECOND
	if one.paid > 0:
		return
	if guild.purse < int(num("wage")):
		_tell(world, one.guild, Note.SOLDIER_UNPAID)
		_remove(world, one)
		world.economy.refresh_stalls(world, "registry")
		return
	guild.purse -= int(num("wage"))
	one.paid = _day


## Lonca üyesine ya da askerine vuran düşmandır; loncanın kendisi ve müttefiki sayılmaz.
func _remember(world: GameWorld, event: CombatEvent) -> void:
	var combat := world.combat
	if not combat.fighters.has(event.source) or not combat.fighters.has(event.target):
		return
	var victim := 0
	if all.has(event.target):
		victim = all[event.target].guild
	else:
		var lord := combat.lord_of(event.target)
		if world.players.has(lord) and not of(_guild_of(world, lord)).is_empty():
			victim = _guild_of(world, lord)
	if victim != 0:
		anger(world, victim, event.source)


func anger(world: GameWorld, guild: int, source: int) -> void:
	var lord := world.combat.lord_of(source)
	var theirs := all[source].guild if all.has(source) else _guild_of(world, lord) if world.players.has(lord) else 0
	if theirs == guild or theirs != 0 and world.society.diplomacy.are_allied(guild, theirs):
		return
	_grudges.get_or_add(guild, {})[source] = world.combat.tick + CombatRules.to_ticks(num("grudge_s"))


func _tell(world: GameWorld, guild: int, note: Note) -> void:
	world.society.hall.tell_guild(world, guild, note)


func _tend_sleep(world: GameWorld, one: Soldier) -> void:
	var at := position_of(world, one)
	var reach := num("wake_range")
	var is_needed := false
	for id in world.players:
		var away := world.combat.fighters[id].position.distance_to(at)
		if away < reach * (Creatures.SLEEP_FACTOR if one.is_awake else 1.0):
			is_needed = true
			break
	if not is_needed:
		is_needed = all.values().any(func(other: Soldier) -> bool:
			return other.guild != one.guild and other.body_left == 0 and position_of(world, other).distance_to(at) < num("watch"))
	if is_needed:
		if not one.is_awake:
			_wake(world, one)
		return
	if not one.is_awake:
		return
	var me := world.combat.fighters[one.id]
	if me.is_down() or me.in_combat():
		return
	# Komutanından uzak kalan olduğu yerde nöbete geçer.
	one.is_following = false
	one.post = me.position
	one.yaw = me.yaw
	one.is_awake = false
	world.combat.sworn.erase(one.id)
	one.hurt = Slumber.begin(world.combat, one.id)


func _wake(world: GameWorld, one: Soldier) -> void:
	one.is_awake = true
	one.brain = CreatureBrain.new(_balance, KIND, one.post, _random)
	one.brain.hurries = true
	world.combat.add_fighter(one.id, _def, one.post, one.yaw)
	world.combat.sworn[one.id] = {}
	if one.hurt:
		one.hurt.end(world.combat, one.id)
		one.hurt = null


func _remove(world: GameWorld, one: Soldier) -> void:
	all.erase(one.id)
	world.combat.sworn.erase(one.id)
	if world.combat.fighters.has(one.id):
		world.combat.remove_fighter(one.id)


## Kâtipte görünen: yalnızca kendi loncasının askerleri.
func view(world: GameWorld, player: WorldPlayer) -> Dictionary:
	var guild := world.society.hall.guilds.of(player.account)
	if guild == null:
		return {}
	return {"price": int(num("price")) + int(num("wage")), "wage": int(num("wage")), "most": int(num("per_guild")),
			"may": world.society.hall.guilds.may(guild, player.account, guild.charter.build, world.combat.tick),
			"rows": of(guild.id).map(func(one: Soldier) -> Dictionary:
				var at := position_of(world, one)
				return {"id": one.id, "by": world.number_of(one.by), "following": one.is_following,
						"place": world.layout.place_name_at(at)})}


func to_data(world: GameWorld) -> Array:
	return all.values().filter(func(one: Soldier) -> bool: return one.body_left == 0).map(func(one: Soldier) -> Dictionary:
		var at := position_of(world, one)
		return {"guild": one.guild, "by": one.by, "following": one.is_following, "paid": one.paid, "at": [at.x, at.y, at.z],
				"yaw": world.combat.fighters[one.id].yaw if one.is_awake else one.yaw})


## Loncalardan sonra çağrılır.
func apply_data(rows: Array, world: GameWorld) -> void:
	for row: Dictionary in rows:
		if not world.society.hall.guilds.all.has(int(row.guild)):
			continue
		var one := enlist(world, int(row.guild), row.by, Vector3(row.at[0], row.at[1], row.at[2]), row.yaw)
		one.is_following = row.following
		one.paid = int(row.paid)
