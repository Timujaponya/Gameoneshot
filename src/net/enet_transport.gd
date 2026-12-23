class_name EnetTransport
extends NetTransport
## Gerçek UDP bağlantısı (Godot ENet).

var _peer := ENetMultiplayerPeer.new()
var _timeout_ms := 0


## Hata olursa null döner; ayrıntı çağırana error ile değil, null ile bildirilir.
static func host(port: int, max_players: int, timeout_s: float) -> EnetTransport:
	var transport := EnetTransport.new(timeout_s)
	return transport if transport._peer.create_server(port, max_players) == OK else null


static func join(address: String, port: int, timeout_s: float) -> EnetTransport:
	var transport := EnetTransport.new(timeout_s)
	return transport if transport._peer.create_client(address, port) == OK else null


func _init(timeout_s: float) -> void:
	_timeout_ms = int(timeout_s * 1000.0)
	_peer.peer_connected.connect(_on_connected)
	_peer.peer_disconnected.connect(peer_left.emit)


func poll(_now: float) -> Array[Packet]:
	var packets: Array[Packet] = []
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return packets
	_peer.poll()
	while _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		packets.append(Packet.new(from, _peer.get_packet()))
	return packets


func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
	if _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or _peer.get_peer(peer) == null:
		return
	_peer.set_target_peer(peer)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.put_packet(data)


func drop(peer: int) -> void:
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_peer.disconnect_peer(peer)


func is_closed() -> bool:
	return _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED


func close() -> void:
	_peer.close()


func _on_connected(id: int) -> void:
	# Varsayılan 30 sn'ye kadar bekler; kopan karakter o süre boyunca savunmasız kalırdı.
	_peer.get_peer(id).set_timeout(0, _timeout_ms, _timeout_ms)
	peer_joined.emit(id)
