class_name TownKit
extends RefCounted
## Şehirlerin sur, burç, ev, tezgâh ve çadırları (docs/WORLD.md D.4). Ölçü kuralların kutusundan, görünüş hazır parçalardan
## (prop_city_*, HouseParts) gelir; aynı karedekiler tek ağda toplanır. Aynı kutu her açılışta aynı görünür: rastgelelik yerinden türer.

const LOOKS: Array[String] = ["rampart", "bastion", "house", "stall", "tent", "lean_to", "well", "grave", "wreck", "altar", "hut", "broken_wall",
		"monument", "planter", "seat", "lamp", "flag", "trough", "cargo", "cart"]
## Bütün duran parçalar ve hangi kutu ölçüsü için yapıldıkları; boyu yazılmayanın yüksekliği değişmez.
const WHOLE: Dictionary[String, Array] = {
	"well": ["prop_city_well", Vector3(1.7, 0, 1.7)], "wreck": ["prop_city_wreck", Vector3(3.6, 0, 3.6)],
	"altar": ["prop_city_altar", Vector3(2.0, 1.6, 2.4)], "tent": ["prop_city_tent", Vector3(5.4, 2.7, 4.6)],
	"bastion": ["prop_city_bastion", Vector3(3.4, 6.0, 3.4)], "stall": ["prop_city_stall", Vector3(3.0, 0, 1.6)],
	# Meydan süsleri (tools/atlas/adorn.py); biyomdaki eşi HouseStyle.whole'dadır.
	"monument": ["prop_city_monument", Vector3(2.4, 0, 2.4)], "planter": ["prop_city_planter", Vector3(1.6, 0, 1.6)],
	"seat": ["prop_city_seat", Vector3(2.0, 0, 0.6)], "lamp": ["prop_city_lamp", Vector3(0.5, 0, 0.5)], "flag": ["prop_city_flag", Vector3(0.6, 0, 0.6)],
	"trough": ["prop_city_trough", Vector3(2.4, 0, 1.0)], "cargo": ["prop_city_cargo", Vector3(2.0, 0, 1.4)], "cart": ["prop_city_cart", Vector3(2.8, 0, 1.5)],
}
const GOODS: Array[String] = ["prop_city_goods_a", "prop_city_goods_b", "prop_city_goods_c"]
## Evin duvarının kutu boyuna payı; üstü damdır.
const EAVES := 0.68
## Düz damın korkuluğu ve üstteki odanın duvarı, m.
const PARAPET := 0.62
const UPPER := 2.35
## Geçidin altının burç boyuna payı.
const GATE_CLEAR := 0.74

var kit: MeshKit
var style: HouseStyle

## Çizilen kutu: ortası zeminde, kendi ekseninde.
var _frame := Transform3D.IDENTITY
var _size := Vector3.ZERO
var _seed := 0


func _init(into: MeshKit, built_as: HouseStyle = HouseStyle.of("")) -> void:
	kit = into
	style = built_as


func add(box: CombatArena.Box) -> void:
	_frame = Transform3D(Basis(Vector3.UP, box.yaw), Vector3(box.center.x, box.bottom() + RegionView.SUNK, box.center.z))
	_size = box.size
	kit.paints = style.paints
	_seed = absi(int(box.center.x * 13.0) * 31 + int(box.center.z * 17.0))
	if WHOLE.has(box.look):
		var made: Vector3 = WHOLE[box.look][1]
		var name: String = style.whole.get(box.look, WHOLE[box.look][0])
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
				HouseParts.put(kit, style.merlons[1 if fate < 0.3 else 0], face, Vector3(((i + 0.5) / merlons - 0.5) * plan.x, tall - 0.01, -0.05))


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


## Yaşanan ama girilmeyen ev. Beşik damlıda mahya uzun yandadır; düz damlının üstünde bazen ikinci bir oda durur.
func _house() -> void:
	var plan := _lay_along()
	var is_plank := _dice(1, 0.0, 1.0) < style.planks
	_core("mat_stone_dark", Vector3(0, -0.45, 0), Vector3(plan.x - 0.2, 0.9, plan.y - 0.2))
	if style.is_flat:
		_flat_house(plan)
		return
	var eaves := maxf(2.1, _tall() * EAVES)
	_storey(Vector3.ZERO, plan, 0.0, eaves, is_plank, true)
	_gable(eaves, plan.x * 0.5 + 0.35, plan.y * 0.5 + 0.4, plan.y * _dice(6, style.pitch.x, style.pitch.y), style.roofs[0 if _dice(7, 0.0, 1.0) < 0.6 else -1],
			"mat_wood" if is_plank else style.skin)
	if _dice(8, 0.0, 1.0) < 0.7:
		_put("prop_city_chimney", Vector3(_dice(9, -0.32, 0.32) * plan.x, eaves + 0.1, plan.y * 0.16), Vector3(0.9, (plan.y * 0.6 + 0.5) / 2.0, 0.9))


## Dört yüz ve köşeleri; middle katın ortası, plan eni ve derinliği. Yerdeki katın taş dibi, kapısı ve duvarına dayanan süsleri vardır.
func _storey(middle: Vector3, plan: Vector2, low: float, high: float, is_plank: bool, is_ground: bool) -> void:
	var salt := 0 if is_ground else 900
	_core("mat_wood" if is_plank else style.skin, middle + Vector3.UP * (low + high) * 0.5, Vector3(plan.x - 0.4, high - low, plan.y - 0.4))
	for turn in 4:
		var wide := plan.x if turn % 2 == 0 else plan.y
		var face := _face(turn, (plan.y if turn % 2 == 0 else plan.x) * 0.5 - 0.1)
		face.origin += _frame.basis * middle
		var bays := HouseParts.bays_of(wide)
		var door := int(_dice(3, 0.0, bays - 0.01)) if turn == 0 and is_ground else -1
		var windows: Array[int] = []
		for i in bays:
			if _dice(i + turn * 7 + 20 + salt, 0.0, 1.0) < 0.55:
				windows.append(i)
		if is_ground:
			HouseParts.footing(kit, face, wide, style.foot, _seed + turn)
		HouseParts.wall(kit, face, wide, low + (style.foot - 0.06 if is_ground else 0.0), high, _seed + turn + salt, style, is_plank,
				"lit" if not is_ground or _dice(turn + 40, 0.0, 1.0) < 0.6 else "dark", windows, door)
		if is_ground:
			_lean_props(face, wide, bays, turn, windows, door)
		if style.corner:
			HouseParts.corner(kit, style, face, Vector3(wide * 0.5 - 0.12, 0, -0.12), low + (style.foot - 0.06 if is_ground and style.is_corner_stacked else 0.0), high, 1.0)
		elif not is_plank:
			HouseParts.put(kit, "prop_city_post", face, Vector3(wide * 0.5 - 0.12, low + (style.foot if is_ground else 0.0), -0.12), Vector3(1.55, (high - low - style.foot) * 0.5, 1.7))
		if style.is_flat and door >= 0 and _dice(44, 0.0, 1.0) < 0.6:
			HouseParts.put(kit, "prop_city_awning", face, Vector3(((door + 0.5) / bays - 0.5) * wide, 2.42, 0.08), Vector3(minf(1.0, wide / bays / 2.0), 1, 1))


## Kapısız, penceresiz göze dayanan süs: sıra, sarmaşık, küp, odun istifi.
func _lean_props(face: Transform3D, wide: float, bays: int, turn: int, windows: Array[int], door: int) -> void:
	for i in bays:
		if i == door or i in windows or wide / bays < 1.6 or _dice(i + turn * 11 + 600, 0.0, 1.0) > 0.42:
			continue
		var name := style.props[int(_dice(i + turn * 11 + 700, 0.0, style.props.size() - 0.01))]
		HouseParts.put(kit, name, face, Vector3(((i + 0.5) / bays - 0.5) * wide, 0, 0.1), Vector3.ONE * minf(1.0, wide / bays / 2.1))


## Kerpiç ev: korkuluklu düz dam. Uzun evin bir ucunda ikinci kat vardır; boyu, beşik damlı evin mahyasını geçmez.
func _flat_house(plan: Vector2) -> void:
	var top := maxf(2.7, _tall() * _dice(5, 0.72, 0.86))
	_storey(Vector3.ZERO, plan, 0.0, top, false, true)
	_flat_roof(Vector3.ZERO, plan, top)
	var side := -1.0 if _dice(6, 0.0, 1.0) < 0.5 else 1.0
	# Damın yaşanan ucu: yalnız katlı evde yarısı, ötekinde tamamı boştur.
	var free := Vector2(-plan.x * 0.5, plan.x * 0.5)
	if plan.x > 6.0 and _dice(7, 0.0, 1.0) < 0.6:
		var room := Vector2(plan.x * _dice(10, 0.38, 0.48), plan.y * _dice(11, 0.72, 0.9))
		var middle := Vector3(side * (plan.x - room.x) * 0.5 - side * 0.02, 0, (room.y - plan.y) * 0.5 + 0.02)
		_storey(middle, room, top - 0.05, top + UPPER, false, false)
		_flat_roof(middle, room, top + UPPER)
		if side > 0.0:
			free.y -= room.x
		else:
			free.x += room.x
	elif _dice(8, 0.0, 1.0) < 0.55:
		_put("prop_city_windcatcher", Vector3(side * (plan.x * 0.5 - 0.85), top - 0.02, 0.85 - plan.y * 0.5), Vector3(0.95, _dice(9, 0.8, 1.1), 0.95))
		if side > 0.0:
			free.y -= 1.3
		else:
			free.x += 1.3
	if free.y - free.x > 3.2 and plan.y > 3.0:
		_put("prop_city_rooftop_" + ["a", "b", "c"][int(_dice(12, 0.0, 2.99))], Vector3((free.x + free.y) * 0.5 + _dice(13, -0.2, 0.2), top + 0.01, _dice(14, -0.3, 0.3)),
				Vector3.ONE * minf(1.0, (plan.y - 1.0) / 2.0), Basis(Vector3.UP, _dice(15, -0.15, 0.15) + (PI if _dice(16, 0.0, 1.0) < 0.5 else 0.0)))


## Sıkıştırılmış toprak dam ve çevresindeki korkuluk.
func _flat_roof(middle: Vector3, plan: Vector2, top: float) -> void:
	_core("mat_adobe_dark", middle + Vector3.UP * (top - 0.09), Vector3(plan.x - 0.3, 0.2, plan.y - 0.3))
	for turn in 4:
		var wide := (plan.x if turn % 2 == 0 else plan.y) - 0.2
		var edge := _face(turn, (plan.y if turn % 2 == 0 else plan.x) * 0.5 - 0.26)
		edge.origin += _frame.basis * (middle + Vector3.UP * top)
		HouseParts.parapet(kit, edge, wide, _seed + turn)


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
			HouseParts.slope(kit, "prop_city_roof_" + name, _frame * top, point.call(x, from, side * (half_deep + 0.02)), _frame.basis.x, half_long * 2.0 / cols + 0.02, _seed + i * 3 + int(side), style.is_snowy)
		var eave := _face(0 if side > 0.0 else 2, half_deep - 0.12)
		HouseParts.beam(kit, eave, half_long * 2.0, from - 0.05, _seed, 0.8)
		if style.fringe:
			for i in cols:
				if _dice(i + 60 + int(side) * 9, 0.0, 1.0) < 0.7:
					HouseParts.put(kit, style.fringe, eave, Vector3(((i + 0.5) / cols - 0.5) * half_long * 2.0, from - 0.02, 0.15), Vector3(half_long / cols, _dice(i + 80, 0.7, 1.3), 1))
		var end := side * (half_long - 0.42)
		kit.tri(skin, point.call(end, from, -half_deep), point.call(end, from, half_deep), point.call(end, from + rise - 0.05, 0.0), _frame.basis.x * side)
		var gable := _face(1 if side > 0.0 else 3, half_long - 0.42)
		if style.gable:
			var rows := maxi(1, roundi((rise - 0.3) / 0.28))
			for row in rows:
				HouseParts.put(kit, style.gable, gable, Vector3(0, from + (row + 0.5) * 0.28, 0), Vector3(half_deep * (1.0 - (row + 1.0) * 0.28 / rise), 1, 1))
		else:
			HouseParts.put(kit, "prop_city_stud", gable, Vector3(0, from, 0), Vector3(0.9, rise * 0.48, 0.8))
			HouseParts.put(kit, "prop_city_beam", gable, Vector3(0, from + rise * 0.42, 0), Vector3(half_deep * 0.56, 0.8, 0.8))
		if style.crest:
			HouseParts.put(kit, style.crest, _face(1 if side > 0.0 else 3, half_long + 0.02), Vector3(0, from + rise - sag, 0))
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
