class_name RiskZones
extends RefCounted
## B17 Risk bölgeleri. Bölgeler merkezden dışa uzanan eşit dilimlerdir (B17 Harita iskeleti); tek bölgeli haritada bir
## dilim vardır. Kayıp ve dost ateşi oranı, olayın geçtiği yerden okunur.

## Artan riskle; ağda ve arayüzde bu sıra numarası kullanılır.
const KEYS: Array[String] = ["green", "yellow", "red", "black"]

## +X yönünden +Z yönüne doğru dilimlerin KEYS sırası.
var slices: PackedInt32Array = []

var _friendly_fire: PackedFloat32Array = []
var _loss: Array[Vector2] = []


func _init(balance: Node, zone_slices: PackedInt32Array) -> void:
	slices = zone_slices
	for key in KEYS:
		_friendly_fire.append(balance.num("friendly_fire." + key))
		_loss.append(balance.num_range("equipment_loss." + key))


func at(position: Vector3) -> int:
	return slice_at(slices, position)


## Parti içi hasarın hedefin durduğu yerdeki çarpanı (B4 Dost ateşi).
func friendly_fire_at(position: Vector3) -> float:
	return _friendly_fire[at(position)]


## Ölünce kuşanılanlardan düşen pay (B9 Ekipman kaybı).
func loss_at(position: Vector3) -> Vector2:
	return _loss[at(position)]


static func slice_at(zone_slices: PackedInt32Array, position: Vector3) -> int:
	if zone_slices.size() == 1:
		return zone_slices[0]
	var angle := fposmod(atan2(position.z, position.x), TAU)
	return zone_slices[mini(int(angle / TAU * zone_slices.size()), zone_slices.size() - 1)]
