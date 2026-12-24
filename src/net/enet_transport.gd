class_name EnetTransport
extends NetTransport
## Gerçek UDP bağlantısı: Godot ENet, hep DTLS ile şifreli. Sunucu kendi sertifikasını soran bağlanana verir (WHO);
## istemcide sertifikaya ne zaman güvenileceğine PinnedTransport karar verir.

var _peer := ENetMultiplayerPeer.new()
var _timeout_ms := 0
var _open_peers: Dictionary[int, bool] = {}
## Bağlantı -> ağ adresi.
var _addresses: Dictionary[int, String] = {}
var _per_address := 0
var _certificate_text := ""


## Hata olursa null döner; ayrıntı çağırana error ile değil, null ile bildirilir. per_address: bir adresten en çok bağlantı.
static func host(port: int, max_players: int, timeout_s: float, key: ServerKey, per_address: int = 0) -> EnetTransport:
	var transport := EnetTransport.new(timeout_s)
	if transport._peer.create_server(port, max_players) != OK \
			or transport._peer.host.dtls_server_setup(TLSOptions.server(key.key, key.certificate)) != OK:
		return null
	transport._per_address = per_address
	transport._certificate_text = key.text
	return transport


## certificate verilirse yalnızca onun sahibine bağlanır. Verilmezse bağlantı şifrelidir ama karşıdaki tanınmaz.
static func join(address: String, port: int, timeout_s: float, certificate: X509Certificate) -> EnetTransport:
	var transport := EnetTransport.new(timeout_s)
	if transport._peer.create_client(address, port) != OK \
			or transport._peer.host.dtls_client_setup(address, TLSOptions.client_unsafe(certificate)) != OK:
		return null
	return transport


func _init(timeout_s: float) -> void:
	_timeout_ms = int(timeout_s * 1000.0)
	_peer.peer_connected.connect(_on_connected)
	_peer.peer_disconnected.connect(_on_disconnected)


func poll(_now: float) -> Array[Packet]:
	var packets: Array[Packet] = []
	if is_closed():
		return packets
	_peer.poll()
	if is_closed():
		# Karşı süreç birden ölürse ENet yalnızca hata yazıp kapanır, kopma sinyali vermez.
		for id: int in _open_peers.keys():
			_on_disconnected(id)
		return packets
	while _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var data := _peer.get_packet()
		if _certificate_text and NetCodec.kind_of(data) == NetCodec.Kind.WHO:
			if data.size() == 1:
				send(from, data + _certificate_text.to_utf8_buffer(), true)
			continue
		packets.append(Packet.new(from, data))
	return packets


func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
	if not _is_open(peer):
		return
	_peer.set_target_peer(peer)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.put_packet(data)


func address_of(peer: int) -> String:
	return _addresses.get(peer, "")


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
	_addresses[id] = _peer.get_peer(id).get_remote_address()
	peer_joined.emit(id)
	if _per_address > 0 and _addresses.values().count(_addresses[id]) > _per_address:
		drop(id)


func _on_disconnected(id: int) -> void:
	_open_peers.erase(id)
	_addresses.erase(id)
	peer_left.emit(id)


## Kapanmakta olan bağlantı listede kalır ama paket almaz.
func _is_open(id: int) -> bool:
	return _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and _open_peers.has(id) \
			and _peer.get_peer(id).get_state() == ENetPacketPeer.STATE_CONNECTED
