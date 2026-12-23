class_name RegionLayouts
extends RefCounted
## Hazır bölgeler. Sunucu sahne açmadan, istemci sunucunun söylediği numarayla aynı bölgeyi kurar.

enum Map { TRAINING, VALE }


static func build(map: Map) -> RegionLayout:
	match map:
		Map.TRAINING:
			return training()
		Map.VALE:
			return vale()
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


## Kül Vadisi: güneybatıda yerleşim, arada üç gulyabani yuvası ve bir ruh taşı, kuzeydoğuda Bekçi'nin
## yıkıntısı. Ağaç ve kayaların yeri sabit tohumdandır; sunucu ve istemci aynısını bulur.
static func vale() -> RegionLayout:
	var layout := RegionLayout.new()
	layout.name = "Kül Vadisi"
	var arena := CombatArena.new()
	arena.half_extent = 80.0
	layout.arena = arena
	var town := Vector3(-52, 0, 52)
	var stone := Vector3(12, 0, -14)
	var ruin := Vector3(48, 0, -48)
	var nests: Array[Vector3] = [Vector3(-18, 0, 26), Vector3(30, 0, 12), Vector3(-26, 0, -26)]
	var terrain := Terrain.new()
	arena.terrain = terrain
	terrain.flatten(town, 15.0, 0.0)
	terrain.flatten(stone, 6.0, 1.5)
	terrain.flatten(ruin, 17.0, 2.0)

	_build_town(arena, town)
	_build_ruin(arena, ruin)
	town.y = arena.base_height(town.x, town.z)
	stone.y = arena.base_height(stone.x, stone.z)
	arena.add_on_ground(town.x, town.z, Vector3(0.8, 2.6, 0.8), 0.6, "bind")
	arena.add_on_ground(stone.x, stone.z, Vector3(0.8, 2.6, 0.8), 0.3, "bind")
	layout.add_bind_point("Külkapı", town, 6, 3.2)
	layout.add_bind_point("Yalnız Taş", stone, 6, 3.0)
	# İlk yuva yerleşime en yakın ve en kolay olandır.
	for i in nests.size():
		layout.add_camp("ghoul", nests[i], 2 if i == 0 else 3, 3.5)
	layout.add_camp("warden", ruin, 1, 0.0)
	layout.add_place("Külkapı", town, 15.0)
	layout.add_place("Yalnız Taş", stone, 8.0)
	layout.add_place("Çürük Koru", nests[0], 11.0)
	layout.add_place("Kemik Çukuru", nests[1], 11.0)
	layout.add_place("Sessiz Yamaç", nests[2], 11.0)
	layout.add_place("Bekçi'nin Yıkıntısı", ruin, 18.0)

	var clear: Array[Vector4] = [_disc(town, 17.0), _disc(stone, 7.0), _disc(ruin, 19.0)]
	for nest in nests:
		clear.append(_disc(nest, 6.0))
	var random := RandomNumberGenerator.new()
	random.seed = 1207
	for i in 190:
		var at := Vector3(random.randf_range(-76, 76), 0, random.randf_range(-76, 76))
		var yaw := random.randf_range(0.0, PI)
		var size := random.randf()
		if clear.any(func(disc: Vector4) -> bool: return Vector2(at.x - disc.x, at.z - disc.z).length() < disc.w):
			continue
		clear.append(_disc(at, 3.2))
		if i % 4 == 0:
			arena.add_on_ground(at.x, at.z, Vector3(1.6 + size * 2.4, 1.6 + size * 2.0, 1.4 + size * 1.6), yaw, "rock")
		else:
			arena.add_on_ground(at.x, at.z, Vector3(0.5, 5.0 + size * 3.0, 0.5), yaw, "tree")
	return layout


static func _disc(at: Vector3, radius: float) -> Vector4:
	return Vector4(at.x, at.y, at.z, radius)


## Dört yapı ve doğuya açılan bir çit.
static func _build_town(arena: CombatArena, at: Vector3) -> void:
	for house: Vector3 in [Vector3(-9, 0, -4), Vector3(-7, 0, 7), Vector3(4, 0, 10), Vector3(-2, 0, -10)]:
		arena.add_on_ground(at.x + house.x, at.z + house.z, Vector3(5, 3.4, 4), house.x * 0.13, "house")
	for i in 14:
		var angle := deg_to_rad(20.0 + i * 24.0)
		if i == 0 or i == 13:
			continue
		var out := Vector3(cos(angle), 0, sin(angle)) * 15.0
		arena.add_on_ground(at.x + out.x, at.z + out.z, Vector3(0.4, 2.4, 6.0), -angle, "wood")


## Yıkık avlu: arkasına saklanılabilen sütunlar, güneybatıya açık duvarlar (B2 Fiziksel isabet).
static func _build_ruin(arena: CombatArena, at: Vector3) -> void:
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		arena.add_on_ground(at.x + cos(angle) * 8.0, at.z + sin(angle) * 8.0, Vector3(1.3, 4.5, 1.3), angle, "pillar")
	for i in 16:
		var angle := TAU * i / 16.0
		# Güneybatı (135 derece) girişi açık kalır.
		if absf(angle_difference(angle, deg_to_rad(135.0))) < 0.45:
			continue
		var tall := 2.2 + 1.6 * absf(sin(i * 2.3))
		arena.add_on_ground(at.x + cos(angle) * 15.5, at.z + sin(angle) * 15.5, Vector3(0.9, tall, 5.2), -angle, "ruin")
