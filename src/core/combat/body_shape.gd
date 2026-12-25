class_name BodyShape
extends RefCounted
## İnsana benzemeyen bedenin yeri: önü arkası uzun yaratık (dört ayaklı boss). Ölçüsü combat.json `body`dendir, modelden okunmaz;
## görünüm modeli buna oturtur (PreyShape.fit). Yazmayan türün bedeni BodyZones'un daireyle ve insan bölgeleriyle anlatılan bedenidir.

## Beden, türün tanımı kurulurken buraya yazılır: isabet, itişme ve beyin savaşçının yalnızca türünü bilir.
static var _of_kind: Dictionary[int, BodyShape] = {}

## BodyZones.CAPSULES biçiminde, ölçeksiz.
var zones: Array[Array] = []
## Burnun ve arkanın merkezden uzaklığı, ölçekli.
var front := 0.0
var back := 0.0
## Omurganın iki ucu: bedenin yarıçapı eklenince burna ve arkaya varır.
var _fore := 0.0
var _hind := 0.0


static func read(balance: Node, path: String, kind: int, scale: float) -> BodyShape:
	var shape := BodyShape.new()
	for row: Array in balance.list(path + ".zones"):
		var zone := BodyZones.KEYS.find(row[0])
		if zone < 0 or row.size() != 4:
			push_error("Beden bölgesi [ad, alt uç, üst uç, yarıçap] olmalı: %s" % [row])
			continue
		var ends: Array[Vector3] = [_point(row[1]), _point(row[2])]
		shape.zones.append([zone, ends[0], ends[1], float(row[3])])
		for end in ends:
			shape.front = maxf(shape.front, (row[3] - end.z) * scale)
			shape.back = maxf(shape.back, (row[3] + end.z) * scale)
	shape._fore = maxf(0.0, shape.front - BodyZones.RADIUS * scale)
	shape._hind = maxf(0.0, shape.back - BodyZones.RADIUS * scale)
	_of_kind[kind] = shape
	return shape


## Uzun bedenliyse bedeni, değilse null.
static func of(s: FighterState) -> BodyShape:
	return _of_kind.get(s.kind)


static func zones_of(s: FighterState) -> Array[Array]:
	var shape: BodyShape = _of_kind.get(s.kind)
	return shape.zones if shape else BodyZones.CAPSULES


## Omurganın verilen yere en yakın noktası; daire bedende savaşçının kendi yeri. Uzaklık buradan ölçülür.
static func nearest(s: FighterState, to: Vector3) -> Vector3:
	var shape: BodyShape = _of_kind.get(s.kind)
	if shape == null:
		return s.position
	var way := s.forward()
	return s.position + way * clampf((to - s.position).dot(way), -shape._hind, shape._fore)


## İki omurganın birbirine en yakın noktaları, yerde.
static func closest(a: FighterState, b: FighterState) -> PackedVector3Array:
	var long_a: BodyShape = _of_kind.get(a.kind)
	var long_b: BodyShape = _of_kind.get(b.kind)
	if long_a and long_b:
		var at := Vector3(b.position.x, a.position.y, b.position.z)
		return Geometry3D.get_closest_points_between_segments(a.position - a.forward() * long_a._hind, a.position + a.forward() * long_a._fore,
				at - b.forward() * long_b._hind, at + b.forward() * long_b._fore)
	return [nearest(a, b.position), nearest(b, a.position)]


static func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
