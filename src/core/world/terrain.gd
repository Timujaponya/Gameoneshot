class_name Terrain
extends RefCounted
## Tepelik zemin. Yükseklik kapalı bir formülden gelir; sunucu, istemci tahmini ve görünüm aynı sayıyı bulur.

class Flat:
	var center := Vector2.ZERO
	var radius := 0.0
	var level := 0.0


## Düzlükten araziye geçişin uzunluğu.
const BLEND := 16.0

var _flats: Array[Flat] = []


## Verilen dairenin içi level yüksekliğinde düz olur; çevresi araziye yumuşakça bağlanır.
func flatten(center: Vector3, radius: float, level: float) -> void:
	var flat := Flat.new()
	flat.center = Vector2(center.x, center.z)
	flat.radius = radius
	flat.level = level
	_flats.append(flat)


func height(x: float, z: float) -> float:
	var result := 1.7 * sin(x * 0.055 + 0.8) * cos(z * 0.048) + 0.8 * sin(x * 0.09 - z * 0.075) + 0.3 * sin(z * 0.17 + x * 0.05)
	for flat in _flats:
		var distance := flat.center.distance_to(Vector2(x, z)) - flat.radius
		if distance < BLEND:
			result = lerpf(flat.level, result, smoothstep(0.0, BLEND, distance))
	return result
