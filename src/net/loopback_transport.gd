class_name LoopbackTransport
extends NetTransport
## Aynı süreçteki sunucu ve istemciler arasında bellek içi taşıyıcı. Testler bununla gerçek
## saate bağlı olmadan, her koşuda aynı sonucu verir.

var _id := SERVER
var _others: Dictionary[int, LoopbackTransport] = {}
var _inbox: Array[Packet] = []
var _joined: PackedInt32Array = []
var _left: PackedInt32Array = []


## Bu sunucuya bağlı yeni bir istemci taşıyıcısı.
func connect_client(id: int) -> LoopbackTransport:
	var client := LoopbackTransport.new()
	client._id = id
	client._others[SERVER] = self
	client._joined.append(SERVER)
	_others[id] = client
	_joined.append(id)
	return client


func poll(_now: float) -> Array[Packet]:
	var joined := _joined.duplicate()
	var left := _left.duplicate()
	_joined.clear()
	_left.clear()
	for id in joined:
		peer_joined.emit(id)
	var packets := _inbox.duplicate()
	_inbox.clear()
	for id in left:
		peer_left.emit(id)
	return packets


func send(peer: int, data: PackedByteArray, _reliable: bool) -> void:
	if _others.has(peer):
		_others[peer]._inbox.append(Packet.new(_id, data))


func drop(peer: int) -> void:
	if _others.has(peer):
		_others[peer]._left.append(_id)
		_others[peer]._others.erase(_id)
		_others.erase(peer)
		_left.append(peer)


func close() -> void:
	for peer: int in _others.keys():
		drop(peer)
