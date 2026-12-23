class_name RegionLayouts
extends RefCounted
## Hazır bölgeler. Sunucu sahne açmadan, istemci sunucunun söylediği numarayla aynı bölgeyi kurar.

enum Map { TRAINING }


static func build(map: Map) -> RegionLayout:
	match map:
		Map.TRAINING:
			return training()
	return null


static func training() -> RegionLayout:
	var layout := RegionLayout.new()
	layout.name = "Antrenman alanı"
	var arena := CombatArena.new()
	layout.arena = arena
	arena.half_extent = 16.0
	arena.add_box(Vector3(-6, 1.5, -5), Vector3(5, 3, 0.7), 0.35)
	arena.add_box(Vector3(6.5, 1.1, -4), Vector3(0.8, 2.2, 5), 0.2)
	arena.add_box(Vector3(-5.5, 1.6, 3), Vector3(0.9, 3.2, 0.9), 0.4)
	arena.add_box(Vector3(5.5, 1.6, 3.5), Vector3(0.9, 3.2, 0.9), -0.2)
	arena.add_box(Vector3(0, 0.12, -9), Vector3(7, 0.24, 4))
	arena.add_box(Vector3(3, 0.35, 8.5), Vector3(1.2, 0.7, 1.2), 0.5)
	for side: float in [-1.0, 1.0]:
		arena.add_box(Vector3(side * 16.2, 1.0, 0), Vector3(0.8, 2.0, 33))
		arena.add_box(Vector3(0, 1.0, side * 16.2), Vector3(33, 2.0, 0.8))
	# Doğuş yerlerinin hepsi alanın ortasına bakar.
	var point := RegionLayout.BindPoint.new()
	point.name = layout.name
	# Taşı yoktur; burada bağ kurulmaz ve dinlenilmez.
	point.position = Vector3(0, -100, 0)
	for place: Vector3 in [Vector3(0, 0, 5), Vector3(0, 0, -5), Vector3(9, 0, 1), Vector3(-9, 0, 1)]:
		point.spawns.append(Transform3D(Basis(Vector3.UP, atan2(place.x, place.z)), place))
	layout.bind_points.append(point)
	return layout
