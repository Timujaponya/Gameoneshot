class_name RegionLayout
extends RefCounted
## Bir bölgenin kurallarca bilinen kısmı: alan, ruh bağı noktaları, yaratık yuvaları. Sahne bilmez; sunucu ve istemci
## aynısını kurar.

class BindPoint:
	## Ölenin yeniden doğduğu yer (11.1): yerleşim ya da ruh bağı taşı.
	var name := ""
	var position := Vector3.ZERO
	var spawns: Array[Transform3D] = []


class Camp:
	## Yaratık yuvası (B18). Her yer bir yaratığındır.
	var creature := ""
	var spots: Array[Vector3] = []


class Place:
	var name := ""
	var position := Vector3.ZERO
	var radius := 0.0


var name := ""
var arena: CombatArena
## İlki yerleşimdir; yeni oyuncu ona bağlı başlar.
var bind_points: Array[BindPoint] = []
var camps: Array[Camp] = []
## Adı olan yerler; oyuncu girince ekranda yazar.
var places: Array[Place] = []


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


func add_camp(creature: String, at: Vector3, count: int, radius: float) -> void:
	var camp := Camp.new()
	camp.creature = creature
	for i in count:
		var spot := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count) * radius
		spot.y = arena.base_height(spot.x, spot.z)
		camp.spots.append(spot)
	camps.append(camp)


func add_place(place_name: String, at: Vector3, radius: float) -> void:
	var place := Place.new()
	place.name = place_name
	place.position = at
	place.radius = radius
	places.append(place)


## Bulunulan yerin adı; adsız araziyse bölgenin adı.
func place_name_at(at: Vector3) -> String:
	for place in places:
		if Vector2(at.x - place.position.x, at.z - place.position.z).length() < place.radius:
			return place.name
	return name
