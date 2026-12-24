class_name Escorts
extends RefCounted
## Maaşlı yol muhafızları (B17): ahırda peşin ücretle tutulur, tutanın ya da sürdüğü arabanın yanında yürür. Kendiliğinden
## kimseye saldırmaz; tutana, arabasına ya da kendine vurana ve yaklaşan yaratığa karşı çıkar. Oyuncularla aynı kurallara uyar.

const FIRST_ID := 4550
const LAST_ID := 4649
const KIND := "escort"
const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const SECOND := CombatRules.TICK_RATE

class Escort:
	var id := 0
	var account := ""
	var left := 0
	var body_left := 0
	var brain: CreatureBrain
	## Vuran savaşçı -> kinin bittiği adım.
	var grudges: Dictionary[int, int] = {}


var all: Dictionary[int, Escort] = {}

var _balance: Node
var _random := RandomNumberGenerator.new()


func _init(balance: Node, random_seed: int) -> void:
	_balance = balance
	_random.seed = random_seed


func num(key: String) -> float:
	return _balance.num("escorts." + key)


static func is_escort(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for id in all:
		found.append(world.combat.fighters[id])
	return found


func count_of(account: String) -> int:
	return all.values().filter(func(man: Escort) -> bool: return man.account == account and man.body_left == 0).size()


func hire(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	var desk := world.layout.station_near(s.position, _balance.num("stations.reach"), Mounts.DESK)
	if desk < 0 or player.account.is_empty() or world.society.justice.is_barred(world, id, desk):
		return false
	if count_of(player.account) >= int(num("per_player")):
		player.tell(Note.ESCORT_LIMIT)
		return false
	if all.size() > LAST_ID - FIRST_ID or not player.pay(int(num("price"))):
		player.tell(Note.TOO_POOR, null, int(num("price")))
		return false
	var side := 1.2 if count_of(player.account) % 2 == 0 else -1.2
	_enlist(world, player.account, CombatRules.to_ticks(num("contract_s")), s.position + s.forward().cross(Vector3.UP) * side, s.yaw)
	player.tell(Note.ESCORT_HIRED, null, roundi(num("contract_s") / 60.0))
	world.economy.refresh_stalls(world, "stable")
	return true


func _enlist(world: GameWorld, account: String, left: int, at: Vector3, yaw: float) -> void:
	var man := Escort.new()
	man.account = account
	man.left = left
	man.id = FIRST_ID
	while all.has(man.id):
		man.id += 1
	at = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	man.brain = CreatureBrain.new(_balance, KIND, at, _random)
	man.brain.hurries = true
	all[man.id] = man
	world.combat.add_fighter(man.id, FighterDef.load_from(_balance, KIND), at, yaw)
	world.combat.sworn[man.id] = {}


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for man: Escort in all.values():
		var me := world.combat.fighters[man.id]
		var owner := world.find_account(man.account)
		var owner_id: Variant = world.players.find_key(owner) if owner else null
		me.master = owner_id if owner_id != null else 0
		me.party = world.combat.fighters[owner_id].party if owner_id != null else 0
		if me.is_down():
			continue
		if owner_id != null and owner.room < 0 and world.combat.fighters[owner_id].position.distance_to(me.position) < num("lost_range"):
			man.brain.home = _post(world, man, world.combat.fighters[owner_id])
		var foes: Array[FighterState] = []
		var allowed: Dictionary = {}
		for spot in world.creatures.spots:
			if spot.is_awake:
				_consider(world, man, world.combat.fighters[spot.id], foes, allowed)
		for s in world.world_events.states(world):
			_consider(world, man, s, foes, allowed)
		for id: int in man.grudges.keys():
			if man.grudges[id] <= world.combat.tick or not world.combat.fighters.has(id):
				man.grudges.erase(id)
			elif not world.combat.is_hidden(world.combat.fighters[id]):
				foes.append(world.combat.fighters[id])
				allowed[world.combat.lord_of(id)] = true
		world.combat.sworn[man.id] = allowed
		man.brain.senses = world.senses
		inputs[man.id] = man.brain.think(me, world.combat.defs[man.id], foes, world.combat.arena)


## Yaratığı kendi aramaz; koruduğunun dibine gelene çıkar.
func _consider(world: GameWorld, man: Escort, s: FighterState, foes: Array[FighterState], allowed: Dictionary) -> void:
	if not s.is_down() and s.position.distance_to(man.brain.home) < num("watch"):
		foes.append(s)
		allowed[s.id] = true


## Yan yana yürüyenlerin yeri: tutanın iki yanı, biraz gerisi; araba sürüyorsa arabanın iki yanı.
func _post(world: GameWorld, man: Escort, owner: FighterState) -> Vector3:
	var side := 1.0 if man.id % 2 == 0 else -1.0
	var engine: SiegeEngine = world.engines.all.get(owner.crew)
	if engine:
		return engine.position + Vector3((SiegeEngine.SIZES[engine.kind].x * 0.5 + 1.6) * side, 0, 1.5).rotated(Vector3.UP, engine.yaw)
	return owner.position - owner.forward() * 1.5 + owner.forward().cross(Vector3.UP) * num("follow") * 0.6 * side


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.HIT or event.type == Type.BLOCKED:
			_remember(world, event)
		elif event.type == Type.DIED and all.has(event.target) and all[event.target].body_left == 0:
			all[event.target].body_left = CombatRules.to_ticks(num("body_s"))
			world.combat.sworn.erase(event.target)
			world.tell_account(all[event.target].account, Note.ESCORT_DIED)
	for man: Escort in all.values().duplicate():
		if man.body_left > 0:
			man.body_left -= 1
			if man.body_left == 0:
				_dismiss(world, man)
			continue
		man.left -= 1
		if man.left <= 0:
			world.tell_account(man.account, Note.ESCORT_LEFT)
			_dismiss(world, man)


## Tutana, bineğine ya da adamlarına vuran düşmandır; önce tutan vurduysa da muhafız onun yanındadır.
func _remember(world: GameWorld, event: CombatEvent) -> void:
	var source := event.source
	if not world.combat.fighters.has(source) or not world.combat.fighters.has(event.target):
		return
	var victim := world.combat.lord_of(event.target)
	if world.combat.lord_of(source) == victim:
		return
	var account := world.players[victim].account if world.players.has(victim) else (all[event.target].account if all.has(event.target) else "")
	if account:
		anger(world, account, source)


func anger(world: GameWorld, account: String, source: int) -> void:
	for man: Escort in all.values():
		if man.account == account:
			man.grudges[source] = world.combat.tick + CombatRules.to_ticks(num("grudge_s"))


func _dismiss(world: GameWorld, man: Escort) -> void:
	all.erase(man.id)
	world.combat.sworn.erase(man.id)
	world.combat.remove_fighter(man.id)


func to_data(world: GameWorld) -> Array:
	return all.values().filter(func(man: Escort) -> bool: return man.body_left == 0).map(func(man: Escort) -> Dictionary:
		var s := world.combat.fighters[man.id]
		return {"account": man.account, "left": man.left, "at": [s.position.x, s.position.y, s.position.z], "yaw": s.yaw})


func apply_data(rows: Array, world: GameWorld) -> void:
	for row: Dictionary in rows:
		_enlist(world, row.account, int(row.left), Vector3(row.at[0], row.at[1], row.at[2]), row.yaw)
