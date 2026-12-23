class_name Crews
extends RefCounted
## Parayla tutulan eğitimli kuşatma mürettebatı (9.60). Tutanı izler, gösterilen aracın başına geçer ve oyuncunun verdiği
## son ayarı sürdürür: hedef seçmez, nişanı düzeltmez. Asker değildir, dövüşmez; yaralanır ve ölebilir.

const FIRST_ID := 4700
const LAST_ID := 4899
const KIND := "crewman"
const DESK: Array[String] = ["registry"]
const Note := WorldPlayer.Note
const Press := CombatInput.Press
const SECOND := CombatRules.TICK_RATE

class Crewman:
	var id := 0
	var account := ""
	## Sözleşmenin kalanı, adım.
	var left := 0
	## Başına yollandığı araç; 0 tutanı izler.
	var engine := 0
	## Öldüyse bedenin kalacağı süre; sağken 0.
	var body_left := 0
	var steering := Steering.new()


var all: Dictionary[int, Crewman] = {}

var _balance: Node
var _def: FighterDef


func _init(balance: Node) -> void:
	_balance = balance
	_def = FighterDef.load_from(balance, KIND)


func num(key: String) -> float:
	return _balance.num("crews." + key)


static func is_crewman(id: int) -> bool:
	return id >= FIRST_ID and id <= LAST_ID


## Yaratıklar onları da görür.
func states(world: GameWorld) -> Array[FighterState]:
	var found: Array[FighterState] = []
	for id in all:
		found.append(world.combat.fighters[id])
	return found


func count_of(account: String) -> int:
	return all.values().filter(func(man: Crewman) -> bool: return man.account == account and man.body_left == 0).size()


## Lonca kâtibinde tutulur; loncası olmayan da tutabilir.
func hire(world: GameWorld, id: int) -> bool:
	var player := world.players[id]
	var s := world.combat.fighters[id]
	var desk := world.layout.station_near(s.position, _balance.num("stations.reach"), DESK)
	if desk < 0 or player.account.is_empty() or world.society.justice.is_barred(world, id, desk):
		return false
	if count_of(player.account) >= int(num("per_player")):
		player.tell(Note.CREW_LIMIT)
		return false
	if not player.pay(int(num("price"))):
		player.tell(Note.TOO_POOR, null, int(num("price")))
		return false
	var man := Crewman.new()
	man.account = player.account
	man.left = CombatRules.to_ticks(num("contract_s"))
	_enlist(world, man, s.position - s.forward() * 1.2 + s.forward().cross(Vector3.UP) * (0.7 if count_of(player.account) % 2 == 0 else -0.7), s.yaw)
	player.tell(Note.CREW_HIRED, null, roundi(num("contract_s") / 60.0))
	world.economy.refresh_stalls(world, "registry")
	return true


func _enlist(world: GameWorld, man: Crewman, at: Vector3, yaw: float) -> void:
	man.id = FIRST_ID
	while all.has(man.id):
		man.id += 1
	at = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(at + Vector3.UP * 0.5)
	all[man.id] = man
	world.combat.add_fighter(man.id, _def, at, yaw)


## Aracın başını en yakındaki boş mürettebata bırakır; yanındaki mühimmatı araca yükler. Yakında kimse yoksa false.
func relieve(world: GameWorld, engine: SiegeEngine, id: int) -> bool:
	var player := world.players[id]
	var best: Crewman = null
	var nearest := num("call_range")
	for man: Crewman in all.values():
		var s := world.combat.fighters[man.id]
		var distance := s.position.distance_to(engine.position)
		if man.account == player.account and man.engine == 0 and not s.is_down() and distance < nearest:
			nearest = distance
			best = man
	if best == null:
		player.tell(Note.NO_CREW)
		return false
	best.engine = engine.id
	engine.aim = engine.yaw
	world.engines.load_stock(world, engine, id)
	world.engines.leave(world, engine)
	player.tell(Note.CREW_TAKES_OVER)
	return true


## Oyuncu başa geçince mürettebat yardımcı olur (9.60 devralma).
func step_aside(engine: SiegeEngine) -> void:
	for man: Crewman in all.values():
		if man.engine == engine.id:
			man.engine = 0


func think(world: GameWorld, inputs: Dictionary[int, CombatInput]) -> void:
	for man: Crewman in all.values():
		var me := world.combat.fighters[man.id]
		var owner := world.find_account(man.account)
		var owner_id: Variant = world.players.find_key(owner) if owner else null
		# Vuruşu ve suçu tutanındır; o yokken kimse adına atmaz.
		me.master = owner_id if owner_id != null else 0
		me.party = world.combat.fighters[owner_id].party if owner_id != null else 0
		if me.is_down():
			continue
		var input := CombatInput.new()
		input.aim_yaw = me.yaw
		inputs[man.id] = input
		var engine: SiegeEngine = world.engines.all.get(man.engine)
		if engine == null:
			man.engine = 0
			if owner_id != null and owner.room < 0 and world.combat.fighters[owner_id].position.distance_to(me.position) < num("lost_range"):
				man.steering.walk(input, me, world.combat.fighters[owner_id].position, num("follow"), 1.0, world.layout.arena)
		elif engine.crew == man.id:
			_serve(world, engine, input, owner_id != null)
		elif engine.crew == 0 and not engine.is_burning:
			if me.position.distance_to(engine.post()) > 1.0 or not world.engines.man(world, man.id, engine):
				man.steering.walk(input, me, engine.post(), 0.3, 1.0, world.layout.arena)


## Namlunun yönü ve yükselişi ile aracın gidiş yönü oyuncunun bıraktığı gibidir.
func _serve(world: GameWorld, engine: SiegeEngine, input: CombatInput, is_led: bool) -> void:
	input.aim_yaw = engine.yaw
	if not is_led:
		return
	if engine.is_wheeled() and not world.engines.is_stuck(world, engine):
		input.move = Vector2(engine.forward().x, engine.forward().z)
	# Koçbaşı ancak önünde bir şey varken vurur.
	if engine.reload_ticks <= 1 and world.combat.tick % 2 == 0 and (engine.kind != SiegeEngine.Kind.RAM or world.engines.has_target(world, engine)):
		input.buttons = Press.LIGHT


func after_step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == CombatEvent.Type.DIED and all.has(event.target) and all[event.target].body_left == 0:
			all[event.target].body_left = CombatRules.to_ticks(num("body_s"))
			all[event.target].engine = 0
			world.tell_account(all[event.target].account, Note.CREW_DIED)
	for man: Crewman in all.values().duplicate():
		if man.body_left > 0:
			man.body_left -= 1
			if man.body_left == 0:
				_dismiss(world, man)
			continue
		man.left -= 1
		if man.left <= 0:
			world.tell_account(man.account, Note.CREW_LEFT)
			_dismiss(world, man)


func _dismiss(world: GameWorld, man: Crewman) -> void:
	for engine: SiegeEngine in world.engines.all.values():
		if engine.crew == man.id:
			world.engines.leave(world, engine)
	all.erase(man.id)
	world.combat.remove_fighter(man.id)


func to_data(world: GameWorld) -> Array:
	return all.values().filter(func(man: Crewman) -> bool: return man.body_left == 0).map(func(man: Crewman) -> Dictionary:
		var s := world.combat.fighters[man.id]
		return {"account": man.account, "left": man.left, "engine": man.engine, "at": [s.position.x, s.position.y, s.position.z], "yaw": s.yaw})


func apply_data(rows: Array, world: GameWorld) -> void:
	for row: Dictionary in rows:
		var man := Crewman.new()
		man.account = row.account
		man.left = int(row.left)
		man.engine = int(row.engine)
		_enlist(world, man, Vector3(row.at[0], row.at[1], row.at[2]), row.yaw)
