class_name MatchServer
extends RefCounted
## Yetkili sunucu: girdileri toplar, savaşı ilerletir, durumu yayınlar. Sahne ve düğüm bilmez.
## İsabet, hasar ve ölüm yalnızca burada kararlaştırılır.

## Bir oyuncudan adım başına işlenen en çok paket; fazlası atılır.
const PACKETS_PER_TICK := 12
const EVENT_KEEP_TICKS := 90
const PARTY := 1

class Session:
	var fighter_id := 0
	## Bağlı değilse 0.
	var peer := 0
	var token: PackedByteArray
	var commands := CommandQueue.new()
	var last_event := 0
	var linger_ticks := 0
	var down_ticks := 0
	var packets := 0


var world: CombatWorld
var tick_events: Array[CombatEvent] = []

var _transport: NetTransport
var _def: FighterDef
var _spawns: Array[Transform3D] = []
var _sessions: Array[Session] = []
var _same_party := false
var _events: Array[NetMessages.NumberedEvent] = []
var _event_number := 0
var _next_id := 1

var _max_players := 0
var _snapshot_every := 1
var _repeat_ticks := 0
var _linger_ticks := 0
var _respawn_ticks := 0


## zone: B17 bölgesi (dost ateşi çarpanı için). same_party: bütün oyuncular tek partide mi.
func _init(transport: NetTransport, balance: Node, arena: CombatArena, spawns: Array[Transform3D],
		zone: String = "red", same_party: bool = false) -> void:
	_transport = transport
	_spawns = spawns
	_same_party = same_party
	_def = FighterDef.load_from(balance, "player")
	_max_players = int(balance.num("net.max_players"))
	_snapshot_every = int(balance.num("net.snapshot_every_ticks"))
	_repeat_ticks = CombatRules.to_ticks(balance.num("net.input_repeat_s"))
	_linger_ticks = CombatRules.to_ticks(balance.num("net.linger_s"))
	_respawn_ticks = CombatRules.to_ticks(balance.num("net.respawn_s"))
	world = CombatWorld.new(CombatRules.load_from(balance), arena)
	world.history = CombatHistory.new(CombatRules.to_ticks(balance.num("net.max_rewind_s")))
	world.friendly_fire = balance.num("friendly_fire." + zone)
	transport.peer_left.connect(_on_peer_left)


## Bir 60 Hz sunucu adımı. now: saniye.
func tick(now: float) -> void:
	for session in _sessions:
		session.packets = 0
	for packet in _transport.poll(now):
		_receive(packet)

	var inputs: Dictionary[int, CombatInput] = {}
	var seen: Dictionary[int, float] = {}
	for session in _sessions:
		var command := session.commands.take() if session.peer != 0 else null
		if command == null or session.commands.starved_ticks > _repeat_ticks:
			inputs[session.fighter_id] = PassiveDefence.think(world.fighters[session.fighter_id])
		else:
			inputs[session.fighter_id] = command.input
			seen[session.fighter_id] = command.seen_tick
	tick_events = world.step(inputs, seen)
	for event in tick_events:
		_log(event)
	_respawn_fallen()
	_remove_lingering()
	if world.tick % _snapshot_every == 0:
		_broadcast()


func player_count() -> int:
	return _sessions.filter(func(s: Session) -> bool: return s.peer != 0).size()


func close() -> void:
	_transport.close()


func _receive(packet: NetTransport.Packet) -> void:
	var session := _session_of(packet.peer)
	match NetCodec.kind_of(packet.data):
		NetCodec.Kind.HELLO:
			if session == null:
				_greet(packet.peer, NetCodec.read_hello(packet.data))
		NetCodec.Kind.INPUT:
			if session == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var batch := NetCodec.read_input_batch(packet.data)
			if batch:
				session.last_event = clampi(batch.last_event, session.last_event, _event_number)
				session.commands.add(batch.commands)


func _greet(peer: int, hello: Array) -> void:
	if hello.is_empty() or hello[0] != NetCodec.VERSION:
		_transport.send(peer, NetCodec.reject(NetMessages.Reject.VERSION), true)
		return
	var session := _session_with_token(hello[1])
	if session:
		# Kopan oyuncu karakterine döner; eski bağlantı hâlâ açık görünüyorsa kapatılır.
		var old := session.peer
		session.peer = peer
		session.commands = CommandQueue.new()
		if old != 0:
			_transport.drop(old)
	elif _sessions.size() >= _max_players:
		_transport.send(peer, NetCodec.reject(NetMessages.Reject.FULL), true)
		return
	else:
		session = Session.new()
		session.fighter_id = _next_id
		_next_id += 1
		session.peer = peer
		session.token = Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
		_sessions.append(session)
		var spawn := _free_spawn()
		world.add_fighter(session.fighter_id, _def, spawn.origin, spawn.basis.get_euler().y)
		world.parties[session.fighter_id] = PARTY if _same_party else 0
	session.last_event = _event_number

	var welcome := NetMessages.Welcome.new()
	welcome.id = session.fighter_id
	welcome.tick = world.tick
	welcome.last_event = _event_number
	welcome.party = world.parties[session.fighter_id]
	welcome.friendly_fire = world.friendly_fire
	welcome.token = session.token
	_transport.send(peer, NetCodec.welcome(welcome), true)


func _on_peer_left(peer: int) -> void:
	var session := _session_of(peer)
	if session:
		session.peer = 0
		# Savaşta güvenli çıkış yoktur; savaş dışında karakter hemen ayrılır (B9).
		var s := world.fighters[session.fighter_id]
		session.linger_ticks = _linger_ticks if s.in_combat() or s.is_down() else 0


func _remove_lingering() -> void:
	for session: Session in _sessions.duplicate():
		if session.peer != 0:
			continue
		session.linger_ticks -= 1
		if session.linger_ticks <= 0:
			world.remove_fighter(session.fighter_id)
			_sessions.erase(session)


## Aşama 3'e dek ölüm yoktur: düşen kısa süre sonra yeniden başlar (V-13).
func _respawn_fallen() -> void:
	for session in _sessions:
		var s := world.fighters[session.fighter_id]
		session.down_ticks = session.down_ticks + 1 if s.is_down() else 0
		if session.down_ticks >= _respawn_ticks:
			var spawn := _free_spawn()
			world.reset_fighter(session.fighter_id, spawn.origin, spawn.basis.get_euler().y)


## Ayaktaki savaşçılara en uzak başlangıç noktası.
func _free_spawn() -> Transform3D:
	var best := _spawns[0]
	var best_distance := -1.0
	for spawn in _spawns:
		var nearest := INF
		for s: FighterState in world.fighters.values():
			if not s.is_down():
				nearest = minf(nearest, s.position.distance_to(spawn.origin))
		if nearest > best_distance:
			best = spawn
			best_distance = nearest
	return best


func _log(event: CombatEvent) -> void:
	_event_number += 1
	var numbered := NetMessages.NumberedEvent.new()
	numbered.number = _event_number
	numbered.tick = world.tick
	numbered.event = event
	_events.append(numbered)
	while _events[0].tick < world.tick - EVENT_KEEP_TICKS:
		_events.pop_front()


func _broadcast() -> void:
	for session in _sessions:
		if session.peer == 0:
			continue
		var message := NetMessages.Snapshot.new()
		message.tick = world.tick
		message.last_command = session.commands.last_number
		message.own = world.fighters[session.fighter_id]
		for id in world.fighters:
			if id != session.fighter_id:
				message.others.append(world.fighters[id])
		for numbered in _events:
			# Reddedilen tuş rakibin staminasını ele verir; yalnızca sahibine gider.
			var is_private := numbered.event.type == CombatEvent.Type.DENIED \
					and numbered.event.source != session.fighter_id
			if numbered.number > session.last_event and not is_private:
				message.events.append(numbered)
		_transport.send(session.peer, NetCodec.snapshot(message), false)


func _session_of(peer: int) -> Session:
	for session in _sessions:
		if session.peer == peer:
			return session
	return null


func _session_with_token(token: PackedByteArray) -> Session:
	for session in _sessions:
		if not token.is_empty() and session.token == token:
			return session
	return null
