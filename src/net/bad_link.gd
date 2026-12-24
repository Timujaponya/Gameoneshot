class_name BadLink
extends NetTransport
## Kötü bağlantı benzetimi: başka bir taşıyıcıyı sarar, iki yönde gecikme, dalgalanma ve kayıp ekler.
## Güvenilir paket kaybolmaz ve sırası bozulmaz; kaybolsaydı yeniden gönderileceği için ek gecikme alır.
## Rastgelelik yalnızca ağ benzetimindedir, tohumu verilir.

class Held:
	var due := 0.0
	var peer := 0
	var data: PackedByteArray
	var reliable := false


## Gidiş dönüş gecikmesi ve ona eklenen en büyük sapma, saniye.
var round_trip := 0.0
var jitter := 0.0
## 0..1 arası paket kaybı, her yönde.
var loss := 0.0

var _inner: NetTransport
var _random := RandomNumberGenerator.new()
var _outgoing: Array[Held] = []
var _incoming: Array[Held] = []
var _now := 0.0
var _last_reliable := 0.0


func _init(inner: NetTransport, round_trip_s: float, jitter_s: float, loss_fraction: float, random_seed: int = 1) -> void:
	_inner = inner
	round_trip = round_trip_s
	jitter = jitter_s
	loss = loss_fraction
	_random.seed = random_seed
	inner.peer_joined.connect(peer_joined.emit)
	inner.peer_left.connect(peer_left.emit)


func poll(now: float) -> Array[Packet]:
	_now = now
	for held in _take_due(_outgoing):
		_inner.send(held.peer, held.data, held.reliable)
	for packet in _inner.poll(now):
		# Gelen paketin hangi kipte yollandığı görünmez; ileti türünden anlaşılır.
		_hold(_incoming, packet.peer, packet.data, NetCodec.is_reliable(packet.data))
	var packets: Array[Packet] = []
	for held in _take_due(_incoming):
		packets.append(Packet.new(held.peer, held.data))
	return packets


func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
	_hold(_outgoing, peer, data, reliable)


func address_of(peer: int) -> String:
	return _inner.address_of(peer)


func drop(peer: int) -> void:
	_inner.drop(peer)


func close() -> void:
	_inner.close()


func _hold(queue: Array[Held], peer: int, data: PackedByteArray, reliable: bool) -> void:
	var lost := _random.randf() < loss
	if lost and not reliable:
		return
	var held := Held.new()
	held.peer = peer
	held.data = data
	held.reliable = reliable
	held.due = _now + round_trip * 0.5 + _random.randf() * jitter
	if reliable:
		held.due = maxf(held.due + (round_trip if lost else 0.0), _last_reliable)
		_last_reliable = held.due
	queue.append(held)


func _take_due(queue: Array[Held]) -> Array[Held]:
	var due: Array[Held] = []
	due.assign(queue.filter(func(held: Held) -> bool: return held.due <= _now))
	queue.assign(queue.filter(func(held: Held) -> bool: return held.due > _now))
	due.sort_custom(func(a: Held, b: Held) -> bool: return a.due < b.due)
	return due
