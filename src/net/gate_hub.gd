class_name GateHub
extends NetTransport
## Dünya sürecinin taşıyıcısı: oyuncular ona kapı süreçleri üzerinden gelir. Kapılar şifrelemeyi, el sıkışmayı ve paket
## selini üstlenir; kural ve kayıt yalnızca dünyadadır. Bütün kapılar aynı tek dünyaya açılır (B1 Dünya modeli).

const HOST := "127.0.0.1"
const SECRET_SIZE := 32
## Kapılar arasında bundan büyük fark olunca yeni gelen boş olana yönlendirilir.
const UNEVEN := 2

class Door:
	var link: GateLink
	## Dışarıya açık kapı numarası; kendini tanıtana dek 0, tanıtıp henüz açılmadıysa -1.
	var port := 0
	## Kapıdaki bağlantı -> dünyadaki numarası.
	var peers: Dictionary[int, int] = {}


class Guest:
	var gate: Door
	var peer := 0
	var address := ""


## Bağlanan kapının bilmesi gereken, süreçler arası gizli anahtar.
var secret: PackedByteArray

var _listener := TCPServer.new()
var _gates: Array[Door] = []
var _guests: Dictionary[int, Guest] = {}
var _next_id := 2
var _per_address := 0


## Yerel hat açılamazsa null. per_address: bir adresten, bütün kapılarda birlikte en çok bağlantı; 0 sınırsız.
static func open(per_address: int = 0) -> GateHub:
	var hub := GateHub.new()
	hub.secret = Crypto.new().generate_random_bytes(SECRET_SIZE)
	hub._per_address = per_address
	return hub if hub._listener.listen(0, HOST) == OK else null


func link_port() -> int:
	return _listener.get_local_port()


## Dışarıya açılmış kapıların numaraları.
func open_ports() -> PackedInt32Array:
	var ports: PackedInt32Array = []
	for gate in _gates:
		if gate.port > 0:
			ports.append(gate.port)
	return ports


func guests() -> PackedInt32Array:
	return PackedInt32Array(_guests.keys())


## Bu kapıdan bağlı olanların sayısı.
func crowd_of(port: int) -> int:
	for gate in _gates:
		if gate.port == port:
			return gate.peers.size()
	return 0


func poll(_now: float) -> Array[Packet]:
	while _listener.is_connection_available():
		var stream := _listener.take_connection()
		stream.set_no_delay(true)
		var gate := Door.new()
		gate.link = GateLink.new(stream)
		_gates.append(gate)
	var packets: Array[Packet] = []
	for gate: Door in _gates.duplicate():
		for frame in gate.link.exchange():
			_take(gate, frame, packets)
		if not gate.link.is_open():
			# Kapı süreci öldü: oyuncuları kopmuş sayılır, başka kapıdan dönerler.
			_gates.erase(gate)
			for peer: int in gate.peers.keys():
				_leave(gate, peer)
	return packets


func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
	var guest: Guest = _guests.get(peer)
	if guest:
		guest.gate.link.put(GateLink.Op.SEND if reliable else GateLink.Op.SEND_FAST, guest.peer, data)


## Adımın sonunda çağrılır: yanıtlar sonraki adımı beklemesin.
func flush() -> void:
	for gate in _gates:
		gate.link.flush()


func address_of(peer: int) -> String:
	return _guests[peer].address if _guests.has(peer) else ""


func drop(peer: int) -> void:
	var guest: Guest = _guests.get(peer)
	if guest:
		guest.gate.link.put(GateLink.Op.DROP, guest.peer)


func close() -> void:
	flush()
	for gate in _gates:
		gate.link.close()
	_listener.stop()


func _take(gate: Door, frame: GateLink.Frame, packets: Array[Packet]) -> void:
	if gate.port == 0:
		# Kendini tanıtmayan hat dinlenmez.
		if frame.op == GateLink.Op.SECRET and Crypto.new().constant_time_compare(secret, frame.body):
			gate.port = -1
		else:
			gate.link.close()
		return
	match frame.op:
		GateLink.Op.READY:
			gate.port = clampi(frame.peer, 1, 65535)
		GateLink.Op.JOINED:
			_join(gate, frame.peer, frame.body.get_string_from_ascii())
		GateLink.Op.LEFT:
			_leave(gate, frame.peer)
		GateLink.Op.DATA:
			if gate.peers.has(frame.peer):
				packets.append(Packet.new(gate.peers[frame.peer], frame.body))


func _join(gate: Door, peer: int, address: String) -> void:
	var emptiest := gate
	for other in _gates:
		if other.port > 0 and other.peers.size() < emptiest.peers.size():
			emptiest = other
	if gate.peers.size() - emptiest.peers.size() >= UNEVEN:
		var body := PackedByteArray([0, 0])
		body.encode_u16(0, emptiest.port)
		# Bir öneridir: öteki kapıya ulaşamayan oyuncu burada da oynar.
		gate.link.put(GateLink.Op.GO, peer, body)
	var guest := Guest.new()
	guest.gate = gate
	guest.peer = peer
	guest.address = address
	var id := _next_id
	_next_id += 1
	_guests[id] = guest
	gate.peers[peer] = id
	peer_joined.emit(id)
	if _per_address > 0 and _guests.values().filter(func(g: Guest) -> bool: return g.address == address).size() > _per_address:
		drop(id)


func _leave(gate: Door, peer: int) -> void:
	if not gate.peers.has(peer):
		return
	var id := gate.peers[peer]
	gate.peers.erase(peer)
	_guests.erase(id)
	peer_left.emit(id)
