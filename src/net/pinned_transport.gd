class_name PinnedTransport
extends NetTransport
## İstemcinin sunucuya bağlanışı. Tanımadığı sunucudan önce sertifikasını ister, sonra yalnızca o sertifikanın
## sahibine yeniden bağlanır; anahtar ve parola ancak o ikinci, kimliği sınanmış bağlantıdan gider.

## Sunucunun sertifikası öğrenildi; saklanmalıdır.
signal learned(text: String)
## Karşıdaki, bilinen ya da kodu yazılan sunucu değil. Bağlantı kurulmaz.
signal refused

enum Step { ASKING, KNOWN, DOUBTING, REFUSED }

var _address := ""
var _port := 0
var _timeout_s := 0.0
var _pin: ServerPin
var _link: EnetTransport
var _step := Step.KNOWN
var _is_joined := false


## Bağlantı açılamazsa null.
static func join(address: String, port: int, timeout_s: float, pin: ServerPin) -> PinnedTransport:
	var transport := PinnedTransport.new()
	transport._address = address
	transport._port = port
	transport._timeout_s = timeout_s
	transport._pin = pin
	transport._open(Step.KNOWN if pin.text else Step.ASKING)
	return transport if transport._link else null


func poll(now: float) -> Array[Packet]:
	if _link == null:
		return []
	var packets := _link.poll(now)
	match _step:
		Step.KNOWN:
			if not _is_joined and _link and _link.is_closed():
				# El sıkışma olmadı: sertifika başkasının olabilir. Şimdi kim olduğu sorulur.
				_open(Step.DOUBTING)
			return packets
		Step.ASKING, Step.DOUBTING:
			for packet in packets:
				if NetCodec.kind_of(packet.data) == NetCodec.Kind.WHO:
					_meet(packet.data)
					break
	return []


func send(peer: int, data: PackedByteArray, reliable: bool) -> void:
	if _step == Step.KNOWN and _link:
		_link.send(peer, data, reliable)


func close() -> void:
	if _link:
		_link.close()


func _open(step: Step) -> void:
	_step = step
	close()
	var certificate: X509Certificate = null
	if step == Step.KNOWN:
		certificate = X509Certificate.new()
		if certificate.load_from_string(_pin.text) != OK:
			_link = null
			return
	_link = EnetTransport.join(_address, _port, _timeout_s, certificate)
	if _link:
		_link.peer_joined.connect(_on_joined)
		_link.peer_left.connect(_on_left)


func _meet(data: PackedByteArray) -> void:
	var text := data.slice(1).get_string_from_ascii() if data.size() <= ServerKey.MAX_TEXT else ""
	if _step == Step.DOUBTING or not _pin.accepts(text) or X509Certificate.new().load_from_string(text) != OK:
		if _step == Step.DOUBTING and text == _pin.text:
			# Sunucu aynı; ilk deneme başka bir nedenle olmamış.
			_open(Step.KNOWN)
			return
		_step = Step.REFUSED
		close()
		refused.emit()
		return
	_pin.text = text
	learned.emit(text)
	_open(Step.KNOWN)


func _on_joined(peer: int) -> void:
	if _step == Step.KNOWN:
		_is_joined = true
		peer_joined.emit(peer)
	else:
		_link.send(peer, PackedByteArray([NetCodec.Kind.WHO]), true)


func _on_left(peer: int) -> void:
	if _step == Step.KNOWN and _is_joined:
		peer_left.emit(peer)
