class_name NetTransport
extends RefCounted
## Paket taşıyıcı. Sunucu ve istemci mantığı yalnızca bunu görür; altında ENet, bellek içi
## kuyruk (testler) ya da kötü bağlantı benzetimi olabilir. İstemcide karşı taraf hep SERVER'dır.

signal peer_joined(peer: int)
signal peer_left(peer: int)

const SERVER := 1

class Packet:
	var peer := 0
	var data: PackedByteArray

	func _init(from: int, bytes: PackedByteArray) -> void:
		peer = from
		data = bytes


## Gelen paketleri toplar, bağlanma ve kopma sinyallerini verir. now: saniye.
func poll(_now: float) -> Array[Packet]:
	return []


func send(_peer: int, _data: PackedByteArray, _reliable: bool) -> void:
	pass


## Karşı tarafın ağ adresi; bilinmiyorsa boş.
func address_of(_peer: int) -> String:
	return ""


## Tek bir karşı tarafla bağlantıyı keser.
func drop(_peer: int) -> void:
	pass


## Bekleyenleri hemen yollar; taşıyıcının kendisi biriktirmiyorsa iş yapmaz.
func flush() -> void:
	pass


func close() -> void:
	pass
