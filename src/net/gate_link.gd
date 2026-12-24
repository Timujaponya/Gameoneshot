class_name GateLink
extends RefCounted
## Dünya süreci ile bir kapı süreci arasındaki yerel hat (TCP, yalnızca 127.0.0.1). Paketleri çerçeveler halinde taşır.
## Çerçeve: boy (u32), tür (u8), oyuncu bağlantısı (u32), içerik.

## SECRET: kapının kendini tanıtması. READY: kapı dışarıya açıldı. GO: bu bağlantı şu kapıya geçsin (u16 kapı numarası).
enum Op { SECRET, READY, JOINED, LEFT, DATA, SEND, SEND_FAST, DROP, GO }

const HEADER := 9
const MAX_FRAME := 1 << 24
## Karşı taraf okumuyorsa: bundan sonra kaybolabilir paketler atılır, ötekinden sonra hat kapanır.
const CROWDED := 1 << 20
const CHOKED := 1 << 25

class Frame:
	var op := Op.DATA
	var peer := 0
	var body: PackedByteArray


var _stream: StreamPeerTCP
var _out: PackedByteArray = []
var _in: PackedByteArray = []


func _init(stream: StreamPeerTCP) -> void:
	_stream = stream


func is_open() -> bool:
	return _stream.get_status() in [StreamPeerTCP.STATUS_CONNECTED, StreamPeerTCP.STATUS_CONNECTING]


func put(op: Op, peer: int, body: PackedByteArray = []) -> void:
	if op == Op.SEND_FAST and _out.size() > CROWDED:
		return
	var header := PackedByteArray()
	header.resize(HEADER)
	header.encode_u32(0, body.size())
	header.encode_u8(4, op)
	header.encode_u32(5, peer)
	_out.append_array(header)
	_out.append_array(body)


## Bekleyenleri yollar, gelen bütün çerçeveleri verir. Bozuk ya da tıkanmış hat kapanır.
func exchange() -> Array[Frame]:
	_stream.poll()
	var frames: Array[Frame] = []
	if _stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return frames
	flush()
	var waiting := _stream.get_available_bytes()
	if waiting > 0:
		_in.append_array(_stream.get_partial_data(waiting)[1])
	var at := 0
	while _in.size() - at >= HEADER:
		var size := _in.decode_u32(at)
		if size > MAX_FRAME or _in[at + 4] >= Op.size():
			close()
			return frames
		if _in.size() - at - HEADER < size:
			break
		var frame := Frame.new()
		frame.op = _in[at + 4] as Op
		frame.peer = _in.decode_u32(at + 5)
		frame.body = _in.slice(at + HEADER, at + HEADER + size)
		frames.append(frame)
		at += HEADER + size
	if at > 0:
		_in = _in.slice(at)
	return frames


## Hat dolduysa kalanı sonraki çağrıya kalır; sunucu adımı hiç beklemez.
func flush() -> void:
	if _out.is_empty() or _stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return
	var sent := _stream.put_partial_data(_out)
	if sent[0] == OK and sent[1] > 0:
		_out = _out.slice(sent[1])
	if _out.size() > CHOKED:
		close()


func close() -> void:
	_stream.disconnect_from_host()
