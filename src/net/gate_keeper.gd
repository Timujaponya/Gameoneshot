class_name GateKeeper
extends RefCounted
## Kapı sürecinin işi: oyunculara açık şifreli taşıyıcıyı dünya sürecinin yerel hattına bağlar. Oyunun kurallarını bilmez.

## Oyunun istemcisi saniyede 60 girdi ve arada bir istek yollar; bunun çok üstü atılır.
const PACKETS_PER_S := 200
## İstemcinin yollayabileceği en büyük paket: metinli istekler bile bunun altındadır.
const MAX_PACKET := 4096

var link: GateLink

var _outside: EnetTransport
var _counts: Dictionary[int, int] = {}
var _second := 0


func _init(outside: EnetTransport, world_link: GateLink, port: int, secret: PackedByteArray) -> void:
	_outside = outside
	link = world_link
	link.put(GateLink.Op.SECRET, 0, secret)
	link.put(GateLink.Op.READY, port)
	outside.peer_joined.connect(func(peer: int) -> void: link.put(GateLink.Op.JOINED, peer, outside.address_of(peer).to_ascii_buffer()))
	outside.peer_left.connect(func(peer: int) -> void:
		_counts.erase(peer)
		link.put(GateLink.Op.LEFT, peer))


## now: saniye. Dünya kapandıysa false.
func step(now: float) -> bool:
	if int(now) != _second:
		_second = int(now)
		_counts.clear()
	for packet in _outside.poll(now):
		_counts[packet.peer] = _counts.get(packet.peer, 0) + 1
		if _counts[packet.peer] <= PACKETS_PER_S and packet.data.size() <= MAX_PACKET:
			link.put(GateLink.Op.DATA, packet.peer, packet.data)
	for frame in link.exchange():
		match frame.op:
			GateLink.Op.SEND:
				_outside.send(frame.peer, frame.body, true)
			GateLink.Op.SEND_FAST:
				_outside.send(frame.peer, frame.body, false)
			GateLink.Op.DROP:
				_outside.drop(frame.peer)
			GateLink.Op.GO:
				_outside.send(frame.peer, PackedByteArray([NetCodec.Kind.GO]) + frame.body, true)
	return link.is_open()


func close() -> void:
	link.close()
	_outside.close()
