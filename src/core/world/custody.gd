class_name Custody
extends RefCounted
## Canlı yakalama ile ceset sürükleme ve inceleme (B9 Düşme ve yara, Ceset). Yerdeki biri bağlanır: kanaması durur,
## kalkamaz, bağlayanın peşinden sürüklenir ve aranıyorsa muhafız masasına teslim edilir. Ceset yerinden taşınabilir ve
## incelenir; inceleme ölümün nasıl olduğunu söyler, kimin yaptığını söylemez (B14). Hiçbiri kayda girmez: esir
## ayrılırsa ölür, bağlayan ayrılırsa bağ çözülür.

const Note := WorldPlayer.Note
const Type := CombatEvent.Type
const Mark := FighterState.Mark

class Captive:
	var captor := 0
	var left := 0


## Bağlı olan -> onu tutan.
var all: Dictionary[int, Captive] = {}

var _balance: Node
## Köklenmiş ya da sersemken düşenler.
var _subdued: Dictionary[int, bool] = {}
## Ceset incelemiş hesap -> delilin geçerli olduğu son adım.
var _proofs: Dictionary[String, int] = {}


func _init(balance: Node) -> void:
	_balance = balance


## Bağlanabilen: oyuncular ve test dünyasının dövüşçüleri. Yaratık ve yerleşim sakini bağlanmaz.
static func is_person(id: int) -> bool:
	return id < Creatures.FIRST_ID or id >= Admin.FIRST_ID and id <= Admin.LAST_ID


func is_bound(id: int) -> bool:
	return all.has(id)


func has_proof(account: String, tick: int) -> bool:
	return _proofs.get(account, -1) >= tick


func tie_ticks(target: int, ticks: int) -> int:
	return roundi(ticks * _balance.num("custody.subdued_factor")) if _subdued.has(target) else ticks


func tie(world: GameWorld, captor: int, target: int) -> void:
	var s: FighterState = world.combat.fighters.get(target)
	var me := world.combat.fighters[captor]
	if s == null or not s.is_down() or s.is_dead() or all.has(target) or me.tow != 0 or me.haul != 0:
		return
	var one := Captive.new()
	one.captor = captor
	one.left = CombatRules.to_ticks(_balance.num("custody.max_s"))
	all[target] = one
	me.tow = target
	s.mark |= Mark.BOUND
	s.channel_tick = 0
	s.channel_length = 0
	world.society.claim_fall(target, captor)
	_tell(world, captor, Note.CAPTIVE_TAKEN, world.players[target].number if world.players.has(target) else target)
	_tell(world, target, Note.CAPTIVE_YOU, world.players[captor].number)


## Bağı çözer: esir olduğu yerde yaralı kalır, kan kaybı baştan sayılır.
func release(world: GameWorld, target: int) -> void:
	if not all.has(target):
		return
	var captor := all[target].captor
	all.erase(target)
	if world.combat.fighters.has(captor):
		world.combat.fighters[captor].tow = 0
	var s: FighterState = world.combat.fighters.get(target)
	if s == null:
		return
	s.mark &= ~Mark.BOUND
	if s.is_down() and not s.is_dead():
		s.blood_ticks = world.combat.defs[target].bleed_ticks
		_tell(world, target, Note.CAPTIVE_FREED, 0)


## Aranan esiri masaya teslim eder; hedefteki ödüller getirenindir (B13).
func deliver(world: GameWorld, captor: int, target: int, events: Array[CombatEvent]) -> void:
	var desk := world.layout.station_near(world.combat.fighters[captor].position,
			world.reach + Interaction.STATION_EXTRA, Justice.POST)
	if desk < 0 or not all.has(target) or all[target].captor != captor:
		return
	var town := world.layout.stations[desk].town
	if not world.players.has(target) or not world.society.justice.law.is_wanted(town, world.players[target].account):
		_tell(world, captor, Note.CAPTIVE_UNWANTED, 0)
		return
	var number := world.players[target].number
	release(world, target)
	world.society.collect_alive(world, captor, target)
	world.society.justice.take_in(world, target, town, events)
	_tell(world, captor, Note.CAPTIVE_DELIVERED, number)


func carry(world: GameWorld, id: int, object_id: int) -> void:
	var s := world.combat.fighters[id]
	if s.tow != 0 or s.haul != 0 or not world.objects.all.has(object_id) \
			or world.combat.fighters.values().any(func(other: FighterState) -> bool: return other.haul == object_id):
		return
	s.haul = object_id


func inspect(world: GameWorld, id: int, body: WorldObject) -> void:
	var player := world.players[id]
	if body.number == 0:
		player.tell(Note.BODY_UNKNOWN)
		return
	player.tell(Note.BODY_WHOSE, null, body.number)
	player.tell(Note.BODY_AGE, null, roundi((world.combat.tick - body.born_tick) * CombatRules.DT / 60.0))
	player.tell([Note.BODY_BLED, Note.BODY_FINISHED, Note.BODY_GAVE_UP][body.manner])
	if body.wound_zone >= 0:
		player.tell([Note.BODY_HEAD, Note.BODY_TORSO, Note.BODY_ARMS, Note.BODY_LEGS][body.wound_zone])
	if player.account:
		_proofs[player.account] = world.combat.tick + CombatRules.to_ticks(_balance.num("custody.proof_s"))


## Ayrılan oyuncunun tuttuğu bağ çözülür; kendisi esirse ayrılmak ölümden kaçırmaz (GameWorld.remove_player).
func leave(world: GameWorld, id: int) -> void:
	for target: int in all.keys():
		if target == id or all[target].captor == id:
			release(world, target)


func step(world: GameWorld, events: Array[CombatEvent]) -> void:
	for event in events:
		if event.type == Type.DOWNED:
			if event.power > 0.0:
				_subdued[event.target] = true
			else:
				_subdued.erase(event.target)
		elif event.type == Type.REVIVED or event.type == Type.DIED:
			_subdued.erase(event.target)
			release(world, event.target)
	for target: int in all.keys():
		var one := all[target]
		var s: FighterState = world.combat.fighters.get(target)
		var me: FighterState = world.combat.fighters.get(one.captor)
		one.left -= 1
		if s == null or not s.is_down() or s.is_dead() or me == null or me.is_down() or me.crew != 0 or one.left <= 0 \
				or me.position.distance_to(s.position) > _balance.num("custody.lost_distance"):
			release(world, target)
			continue
		s.position = _behind(world, me)
		s.velocity = Vector3.ZERO
		s.mark |= Mark.BOUND
		me.tow = target
	for id in world.players:
		var me := world.combat.fighters[id]
		if me.haul == 0:
			continue
		var body: WorldObject = world.objects.all.get(me.haul)
		if body == null or me.is_down() or me.crew != 0 or me.position.distance_to(body.position) > _balance.num("custody.lost_distance"):
			me.haul = 0
			continue
		body.position = _behind(world, me)
		body.yaw = me.yaw


func _behind(world: GameWorld, me: FighterState) -> Vector3:
	var back: float = _balance.num("custody.drag_distance")
	var at := me.position - me.forward() * back
	at = world.layout.arena.push_out(at, BodyZones.RADIUS, BodyZones.HEIGHT)
	at.y = world.layout.arena.ground_height(Vector3(at.x, me.position.y + 0.5, at.z))
	return at


func _tell(world: GameWorld, id: int, note: Note, amount: int) -> void:
	if world.players.has(id):
		world.players[id].tell(note, null, amount)
