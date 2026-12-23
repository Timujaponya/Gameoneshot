class_name RegionLayout
extends RefCounted
## Bir bölgenin kurallarca bilinen kısmı: alan, ruh bağı noktaları. Sahne bilmez; sunucu ve istemci
## aynısını kurar.

class BindPoint:
	## Ölenin yeniden doğduğu yer (11.1): yerleşim ya da ruh bağı taşı.
	var name := ""
	var position := Vector3.ZERO
	var spawns: Array[Transform3D] = []


var name := ""
var arena: CombatArena
## İlki yerleşimdir; yeni oyuncu ona bağlı başlar.
var bind_points: Array[BindPoint] = []


## Çevresinde count doğuş yeri olan nokta; doğanlar dışarı bakar.
func add_bind_point(point_name: String, at: Vector3, count: int, radius: float) -> void:
	var point := BindPoint.new()
	point.name = point_name
	point.position = at
	for i in count:
		var angle := TAU * i / count
		var away := Vector3(-sin(angle), 0, -cos(angle))
		point.spawns.append(Transform3D(Basis(Vector3.UP, angle), at + away * radius))
	bind_points.append(point)
