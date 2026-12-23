class_name EnetTransport
extends NetTransport
## Gerçek UDP bağlantısı (Godot ENet).

var _peer := ENetMultiplayerPeer.new()
var _timeout_ms := 0
var _open_peers: Dictionary[int, bool] = {}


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
	_peer.peer_disconnected.connect(_on_disconnected)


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
	if not _is_open(peer):
		return
	_peer.set_target_peer(peer)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.put_packet(data)


func drop(peer: int) -> void:
	if _is_open(peer):
		_peer.disconnect_peer(peer)


func is_closed() -> bool:
	return _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED


func close() -> void:
	_peer.close()


func _on_connected(id: int) -> void:
	# Varsayılan 30 sn'ye kadar bekler; kopan karakter o süre boyunca savunmasız kalırdı.
	_peer.get_peer(id).set_timeout(0, _timeout_ms, _timeout_ms)
	_open_peers[id] = true
	peer_joined.emit(id)


func _on_disconnected(id: int) -> void:
	_open_peers.erase(id)
	peer_left.emit(id)


## Kapanmakta olan bağlantı listede kalır ama paket almaz.
func _is_open(id: int) -> bool:
	return _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and _open_peers.has(id) \
			and _peer.get_peer(id).get_state() == ENetPacketPeer.STATE_CONNECTED
