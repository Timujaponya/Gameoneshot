class_name TownKit
extends RefCounted
## Şehirlerin sur, burç, ev, tezgâh ve çadırları (docs/WORLD.md D.4). Ölçü kuralların kutusundan, görünüş hazır parçalardan
## (prop_city_*, HouseParts) gelir; aynı karedekiler tek ağda toplanır. Aynı kutu her açılışta aynı görünür: rastgelelik yerinden türer.

const LOOKS: Array[String] = ["rampart", "bastion", "house", "stall", "tent", "lean_to", "well", "grave", "wreck", "altar", "hut", "broken_wall"]
## Bütün duran parçalar ve hangi kutu ölçüsü için yapıldıkları; boyu yazılmayanın yüksekliği değişmez.
const WHOLE: Dictionary[String, Array] = {
	"well": ["prop_city_well", Vector3(1.7, 0, 1.7)], "wreck": ["prop_city_wreck", Vector3(3.6, 0, 3.6)],
	"altar": ["prop_city_altar", Vector3(2.0, 1.6, 2.4)], "tent": ["prop_city_tent", Vector3(5.4, 2.7, 4.6)],
	"bastion": ["prop_city_bastion", Vector3(3.4, 6.0, 3.4)], "stall": ["prop_city_stall", Vector3(3.0, 0, 1.6)],
}
const GOODS: Array[String] = ["prop_city_goods_a", "prop_city_goods_b", "prop_city_goods_c"]
## Evin duvarının kutu boyuna payı; üstü damdır.
const EAVES := 0.68
## Geçidin altının burç boyuna payı.
const GATE_CLEAR := 0.74

var kit: MeshKit

## Çizilen kutu: ortası zeminde, kendi ekseninde.
var _frame := Transform3D.IDENTITY
var _size := Vector3.ZERO
var _seed := 0


func _init(into: MeshKit) -> void:
	kit = into


func add(box: CombatArena.Box) -> void:
	_frame = Transform3D(Basis(Vector3.UP, box.yaw), Vector3(box.center.x, box.bottom() + RegionView.SUNK, box.center.z))
	_size = box.size
	_seed = absi(int(box.center.x * 13.0) * 31 + int(box.center.z * 17.0))
	if WHOLE.has(box.look):
		var made: Vector3 = WHOLE[box.look][1]
		var name: String = WHOLE[box.look][0]
		if box.look == "stall":
			name += "_food" if _dice(1, 0.0, 1.0) < 0.5 else "_goods"
		_put(name, Vector3.ZERO, Vector3(_size.x / made.x, _tall() / made.y if made.y > 0.0 else 1.0, _size.z / made.z))
		return
	match box.look:
		"rampart":
			_rampart()
		"broken_wall":
			_broken_wall()
		"house", "hut":
			_house()
		"lean_to":
			_lean_to()
		"grave":
			_put("prop_city_grave_a" if _dice(1, 0.0, 1.0) < 0.6 else "prop_city_grave_b", Vector3.ZERO, Vector3(_size.x / 0.8, _tall() / 0.95, 1.0),
					Basis(Vector3.UP, _dice(3, -0.1, 0.1)) * Basis(Vector3.BACK, _dice(2, -0.08, 0.08)))
		"gate_bridge":
			var bays := maxi(1, roundi(_size.x / 2.0))
			for i in bays:
				_put("prop_city_gate_bay", Vector3(((i + 0.5) / bays - 0.5) * _size.x, _tall() * GATE_CLEAR, 0), Vector3(_size.x / bays / 2.0, 1, 1))


func _dice(salt: int, low: float, high: float) -> float:
	return HouseParts.dice(_seed, salt, low, high)


## Kutunun yerden yüksekliği; altı gömülüdür.
func _tall() -> float:
	return _size.y - RegionView.SUNK


## Kutunun kendi ekseninde hazır bir parça; y zeminden ölçülür.
func _put(name: String, at: Vector3, size: Vector3 = Vector3.ONE, tilt: Basis = Basis.IDENTITY) -> void:
	HouseParts.put(kit, name, _frame, at, size, tilt)


func _core(name: String, at: Vector3, size: Vector3) -> void:
	kit.box(name, _frame * at, size, _frame.basis)


## Duvarın bir yanındaki yüz: out kutunun ortasından uzaklığı, turn yönü (0 ön, 2 arka, 1 ve 3 uçlar).
func _face(turn: int, out: float) -> Transform3D:
	var way := Basis(Vector3.UP, turn * PI * 0.5)
	return _frame * Transform3D(way, way * Vector3(0, 0, out))


## Kutunun uzun yanını x'e çevirir; (uzunluk, kalınlık) döner.
func _lay_along() -> Vector2:
	if _size.z > _size.x:
		_frame.basis = _frame.basis * Basis(Vector3.UP, PI * 0.5)
	return Vector2(maxf(_size.x, _size.z), minf(_size.x, _size.z))


## Taş sur: eğimli dip, kenetli taş yüz, üstünde yürüme yolu ve mazgal.
func _rampart() -> void:
	var plan := _lay_along()
	var tall := _tall()
	if plan.y < 1.0:
		_court_wall(plan.x, plan.y, tall)
		return
	_core("mat_stone_dark", Vector3(0, tall * 0.5 - 0.65, 0), Vector3(plan.x, tall + 1.2, plan.y - 0.3))
	var feet := maxi(1, roundi(plan.x / 3.0))
	var merlons := maxi(1, roundi(plan.x / 1.7))
	for turn: int in [0, 2]:
		var face := _face(turn, plan.y * 0.5 - 0.13)
		HouseParts.masonry(kit, face, plan.x, 0.0, tall - 0.2, _seed + turn)
		for i in feet:
			var x := ((i + 0.5) / feet - 0.5) * plan.x
			HouseParts.put(kit, "prop_city_rampart_foot", face, Vector3(x, 0, 0), Vector3(plan.x / feet / 3.0, 1, 1))
			HouseParts.put(kit, "prop_city_coping", face, Vector3(x, tall, 0.12), Vector3(plan.x / feet / 3.0, 1, 1))
		# Yandaki surla birleşen uç.
		HouseParts.put(kit, "prop_city_buttress", face, Vector3(plan.x * (0.5 - turn * 0.5), 0, 0), Vector3(1.1, (tall - 0.2) / 5.0, 0.85))
		for i in merlons:
			var fate := _dice(i + turn * 50 + 200, 0.0, 1.0)
			if fate > 0.1:
				HouseParts.put(kit, "prop_city_merlon_b" if fate < 0.3 else "prop_city_merlon_a", face, Vector3(((i + 0.5) / merlons - 0.5) * plan.x, tall - 0.01, -0.05))


## İnce avlu duvarı: iki taş yüz, ayaklar ve harpuşta.
func _court_wall(long: float, deep: float, tall: float) -> void:
	_core("mat_stone_dark", Vector3(0, tall * 0.5 - 0.65, 0), Vector3(long, tall + 1.1, maxf(0.1, deep - 0.3)))
	var feet := maxi(1, roundi(long / 3.0))
	var bays := maxi(1, roundi(long / 3.4))
	for turn: int in [0, 2]:
		var face := _face(turn, deep * 0.5 - 0.1)
		HouseParts.masonry(kit, face, long, 0.0, tall - 0.1, _seed + turn)
		for i in bays + 1:
			HouseParts.put(kit, "prop_city_buttress", face, Vector3((float(i) / bays - 0.5) * long, 0, 0), Vector3(1, tall / 5.0, 0.8))
	for i in feet:
		_put("prop_city_coping", Vector3(((i + 0.5) / feet - 0.5) * long, tall + 0.1, 0.06 * (deep + 0.34) / 0.52), Vector3(long / feet / 3.0, 1, (deep + 0.34) / 0.52))


## Damı çökmüş dehlizin duvarı: üstü kırık kırık, bir ucunu kalın ayak kapatır (öteki ucunu komşusu).
func _broken_wall() -> void:
	var plan := _lay_along()
	var tall := _tall() * 0.86
	_core("mat_stone_dark", Vector3(0, tall * 0.5 - 0.55, 0), Vector3(plan.x, tall + 1.0, plan.y - 0.3))
	for turn: int in [0, 2]:
		HouseParts.masonry(kit, _face(turn, plan.y * 0.5 - 0.12), plan.x, 0.0, tall, _seed + turn, 2.4, 2.1)
	var tops := maxi(1, roundi(plan.x / 1.25))
	for i in tops:
		for row in 2:
			var salt := i * 2 + row
			var tilt := Basis(Vector3.UP, _dice(salt + 20, -0.35, 0.35)) * Basis(Vector3.BACK, _dice(salt + 40, -0.07, 0.07))
			_put("prop_city_merlon_b" if _dice(salt + 60, 0.0, 1.0) < 0.6 else "prop_city_merlon_a", Vector3(((i + 0.5) / tops - 0.5) * plan.x, tall - 0.06, (row - 0.5) * plan.y * 0.52),
					Vector3(1.2, _dice(salt + 80, 0.5, 1.15), _dice(salt + 100, 1.7, 2.2)), tilt)
	var pier := _frame * Transform3D(Basis(Vector3.UP, _dice(9, -0.2, 0.2)), Vector3(plan.x * 0.5, 0, 0))
	HouseParts.shaft(kit, pier, Vector3(plan.y * 1.14, _tall() * _dice(3, 0.96, 1.08), plan.y * 1.14), _seed)
	pier.origin.y += _tall() * _dice(3, 0.96, 1.08)
	HouseParts.put(kit, "prop_city_merlon_b", pier, Vector3(0, -0.04, 0), Vector3(1.5, 0.8, 3.6))


## Yaşanan ama girilmeyen ev: taş dip, çatkılı duvar, beşik dam. Damın mahyası uzun yandadır.
func _house() -> void:
	var plan := _lay_along()
	var long := plan.x
	var deep := plan.y
	var eaves := maxf(2.1, _tall() * EAVES)
	var is_plank := _dice(1, 0.0, 1.0) > 0.72
	var skin := "mat_wood" if is_plank else "mat_plaster"
	_core("mat_stone_dark", Vector3(0, -0.45, 0), Vector3(long - 0.2, 0.9, deep - 0.2))
	_core(skin, Vector3(0, eaves * 0.5, 0), Vector3(long - 0.4, eaves, deep - 0.4))
	for turn in 4:
		var wide := long if turn % 2 == 0 else deep
		var face := _face(turn, (deep if turn % 2 == 0 else long) * 0.5 - 0.1)
		var bays := HouseParts.bays_of(wide)
		var door := int(_dice(3, 0.0, bays - 0.01)) if turn == 0 else -1
		var windows: Array[int] = []
		for i in bays:
			if _dice(i + turn * 7 + 20, 0.0, 1.0) < 0.55:
				windows.append(i)
		HouseParts.footing(kit, face, wide, HouseParts.FOOT, _seed + turn)
		HouseParts.wall(kit, face, wide, HouseParts.FOOT - 0.06, eaves, _seed + turn, is_plank,
				"prop_city_window_lit" if _dice(turn + 40, 0.0, 1.0) < 0.6 else "prop_city_window_dark", windows, door)
	_gable(eaves, long * 0.5 + 0.35, deep * 0.5 + 0.4, deep * _dice(6, 0.42, 0.56), "shingle" if _dice(7, 0.0, 1.0) < 0.6 else "straw", skin)
	if _dice(8, 0.0, 1.0) < 0.7:
		_put("prop_city_chimney", Vector3(_dice(9, -0.32, 0.32) * long, eaves + 0.1, deep * 0.16), Vector3(0.9, (deep * 0.6 + 0.5) / 2.0, 0.9))


## Beşik dam: iki yüzde kiremit ya da saz sıraları, alında çatkı ve havalandırma.
func _gable(from: float, half_long: float, half_deep: float, rise: float, name: String, skin: String) -> void:
	var sag := _dice(12, 0.02, 0.2)
	var cols := maxi(2, roundi(half_long))
	# Yaşlı mahya ortasından çöker.
	var crest := func(x: float) -> Vector3: return Vector3(x, from + rise - sag * (1.0 - absf(x) / half_long), 0)
	var point := func(x: float, y: float, z: float) -> Vector3: return _frame * Vector3(x, y, z)
	for side: float in [-1.0, 1.0]:
		var out := _frame.basis * Vector3(0, half_deep, side * rise)
		var foot := half_deep - 0.04
		for part: float in [-1.0, 1.0]:
			var top: Vector3 = crest.call(0.0)
			kit.quad("mat_wood_dark", point.call(part * half_long, from - 0.05, side * foot), point.call(0.0, from - 0.05, side * foot), _frame * (top + Vector3.DOWN * 0.05),
					point.call(part * half_long, from + rise - 0.05, 0.0), out)
			kit.quad("mat_wood_dark", point.call(part * half_long, from - 0.1, side * foot), point.call(0.0, from - 0.1, side * foot), _frame * (top + Vector3.DOWN * 0.1),
					point.call(part * half_long, from + rise - 0.1, 0.0), -out)
		for i in cols:
			var x := ((i + 0.5) / cols - 0.5) * half_long * 2.0
			var top: Vector3 = crest.call(x)
			HouseParts.slope(kit, "prop_city_roof_" + name, _frame * top, point.call(x, from, side * (half_deep + 0.02)), _frame.basis.x, half_long * 2.0 / cols + 0.02, _seed + i * 3 + int(side))
		HouseParts.beam(kit, _face(0 if side > 0.0 else 2, half_deep - 0.12), half_long * 2.0, from - 0.05, _seed, 0.8)
		var end := side * (half_long - 0.42)
		kit.tri(skin, point.call(end, from, -half_deep), point.call(end, from, half_deep), point.call(end, from + rise - 0.05, 0.0), _frame.basis.x * side)
		var gable := _face(1 if side > 0.0 else 3, half_long - 0.42)
		HouseParts.put(kit, "prop_city_stud", gable, Vector3(0, from, 0), Vector3(0.9, rise * 0.48, 0.8))
		HouseParts.put(kit, "prop_city_beam", gable, Vector3(0, from + rise * 0.42, 0), Vector3(half_deep * 0.56, 0.8, 0.8))
		if rise > 1.7:
			HouseParts.put(kit, "prop_city_vent", gable, Vector3(0, from + rise * 0.6, 0.06), Vector3.ONE * 0.85)
		# Alın tahtası damın kenarını kapatır.
		var lean := atan2(rise, half_deep)
		var slant := Vector2(rise, half_deep).length()
		for way: float in [-1.0, 1.0]:
			HouseParts.put(kit, "prop_city_beam", _face(1 if side > 0.0 else 3, half_long - 0.02), Vector3(way * half_deep * 0.5, from + rise * 0.5 - 0.06, 0),
					Vector3(slant * 0.5 + 0.04, 1.0, 0.5), Basis(Vector3.BACK, -way * lean))
	for part: float in [-1.0, 1.0]:
		var end: Vector3 = crest.call(part * half_long)
		var middle: Vector3 = crest.call(0.0)
		HouseParts.ridge(kit, "prop_city_ridge_" + name, _frame * (end + Vector3.UP * 0.1), _frame * (middle + Vector3.UP * 0.1))


## Sundurma: arkası kapalı, önü açık; altında mal ve odun.
func _lean_to() -> void:
	var bays := maxi(1, roundi(_size.x / 3.0))
	var fit := Vector3(_size.x / bays / 3.0, maxf(1.7, _tall()) / 2.5, _size.z / 3.0)
	for i in bays:
		_put("prop_city_shed_bay", Vector3(((i + 0.5) / bays - 0.5) * _size.x, 0, 0), fit)
	_put("prop_city_post", Vector3(_size.x * 0.5 - 0.1, 0, 1.29 * fit.z), Vector3(0.9, 1.25 * fit.y, 0.9))
	var stacks := maxi(1, int(_size.x / 1.15))
	for i in stacks:
		_put(GOODS[int(_dice(i + 30, 0.0, 2.99))], Vector3(((i + 0.5) / stacks - 0.5) * (_size.x - 0.3), 0, -_size.z * 0.18 + _dice(i + 50, -0.15, 0.15)),
				Vector3.ONE * minf(1.1, _size.z / 1.8), Basis(Vector3.UP, _dice(i + 70, -0.35, 0.35)))
