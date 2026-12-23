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
	var packets := 0


var game: GameWorld
## Kısayol: game.combat.
var world: CombatWorld
var tick_events: Array[CombatEvent] = []

var _transport: NetTransport
var _map: RegionLayouts.Map
var _zone := 0
var _sessions: Array[Session] = []
var _same_party := false
var _events: Array[NetMessages.NumberedEvent] = []
var _event_number := 0
var _next_id := 1

var _max_players := 0
var _snapshot_every := 1
var _repeat_ticks := 0
var _linger_ticks := 0
var _view_range := 0.0
var _object_range := 0.0
var _max_objects := 0


## zone: B17 bölgesi (dost ateşi ve ekipman kaybı oranı). same_party: bütün oyuncular tek partide mi.
func _init(transport: NetTransport, balance: Node, map: RegionLayouts.Map, zone: String = "red",
		same_party: bool = false, random_seed: int = 1) -> void:
	_transport = transport
	_map = map
	_zone = GameWorld.ZONES.find(zone)
	_same_party = same_party
	_max_players = int(balance.num("net.max_players"))
	_snapshot_every = int(balance.num("net.snapshot_every_ticks"))
	_repeat_ticks = CombatRules.to_ticks(balance.num("net.input_repeat_s"))
	_linger_ticks = CombatRules.to_ticks(balance.num("net.linger_s"))
	_view_range = balance.num("net.view_range")
	_object_range = balance.num("net.object_range")
	_max_objects = int(balance.num("net.max_objects"))
	game = GameWorld.new(balance, RegionLayouts.build(map), zone, random_seed)
	world = game.combat
	world.history = CombatHistory.new(CombatRules.to_ticks(balance.num("net.max_rewind_s")))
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
	tick_events = game.step(inputs, seen)
	for event in tick_events:
		_log(event)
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
		NetCodec.Kind.ACTION:
			if session == null or session.packets >= PACKETS_PER_TICK:
				return
			session.packets += 1
			var request := NetCodec.read_action(packet.data)
			if request:
				game.act(session.fighter_id, request.op, request.bag_index, request.item_id)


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
		game.add_player(session.fighter_id)
		world.parties[session.fighter_id] = PARTY if _same_party else 0
	session.last_event = _event_number
	game.players[session.fighter_id].is_changed = true

	var welcome := NetMessages.Welcome.new()
	welcome.id = session.fighter_id
	welcome.tick = world.tick
	welcome.last_event = _event_number
	welcome.party = world.parties[session.fighter_id]
	welcome.map = _map
	welcome.zone = _zone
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
			game.remove_player(session.fighter_id)
			_sessions.erase(session)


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
			if id != session.fighter_id and world.fighters[id].position.distance_to(message.own.position) < _view_range:
				message.others.append(world.fighters[id])
		for numbered in _events:
			# Reddedilen tuş rakibin staminasını ele verir; yalnızca sahibine gider.
			var is_private := numbered.event.type == CombatEvent.Type.DENIED \
					and numbered.event.source != session.fighter_id
			var is_near := numbered.event.position.distance_to(message.own.position) < _view_range
			if numbered.number > session.last_event and not is_private and is_near:
				message.events.append(numbered)
		message.objects = _near_objects(message.own.position)
		_transport.send(session.peer, NetCodec.snapshot(message), false)
		var player := game.players[session.fighter_id]
		if player.is_changed:
			player.is_changed = false
			_transport.send(session.peer, NetCodec.belongings(player.inventory, player.bound), true)


func _near_objects(at: Vector3) -> Array[WorldObject]:
	var near: Array[WorldObject] = []
	for object: WorldObject in game.objects.all.values():
		if object.position.distance_to(at) < _object_range:
			near.append(object)
	near.sort_custom(func(a: WorldObject, b: WorldObject) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return near.slice(0, _max_objects)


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
