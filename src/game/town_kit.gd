class_name TownKit
extends RefCounted
## Şehirlerin sur, burç, ev, tezgâh ve çadırları (docs/WORLD.md D.4). Ölçü kuralların kutusundan gelir, ayrıntı koddan;
## aynı karedekiler tek ağda toplanır. Aynı kutu her açılışta aynı görünür: rastgelelik yerinden türer.

const LOOKS: Array[String] = ["rampart", "bastion", "house", "stall", "tent", "lean_to", "well", "grave", "wreck", "altar", "hut", "broken_wall"]
const STONE := "mat_stone"
const WOOD := "mat_wood"
const DARK := "mat_wood_dark"
## Evin sıvalı duvarının kutu boyuna payı; üstü damdır.
const EAVES := 0.68

var kit: MeshKit

## Çizilen kutu: ortası zeminde, kendi ekseninde.
var _at := Vector3.ZERO
var _turn := Basis.IDENTITY
var _size := Vector3.ZERO
var _seed := 0


func _init(into: MeshKit) -> void:
	kit = into


func add(box: CombatArena.Box) -> void:
	_turn = Basis(Vector3.UP, box.yaw)
	_size = box.size
	_at = Vector3(box.center.x, box.bottom() + RegionView.SUNK, box.center.z)
	_seed = absi(int(box.center.x * 13.0) * 31 + int(box.center.z * 17.0))
	match box.look:
		"rampart":
			_rampart()
		"broken_wall":
			_broken_wall()
		"bastion":
			_bastion()
		"house", "hut":
			_house()
		"stall":
			_stall()
		"tent":
			_tent()
		"lean_to":
			_lean_to()
		"well":
			_well()
		"grave":
			_put(STONE, Vector3(0, _size.y * 0.5 - 0.35, 0), Vector3(_size.x, _size.y, _size.z), Basis(Vector3.RIGHT, _dice(1, -0.16, 0.1)) * Basis(Vector3.BACK, _dice(2, -0.12, 0.12)))
			_put(STONE, Vector3(0, 0.02, 0.75), Vector3(0.8, 0.18, 1.3), Basis(Vector3.UP, _dice(3, -0.1, 0.1)))
		"wreck":
			_wreck()
		"altar":
			for i in 3:
				_put(STONE, Vector3(0, 0.15 + i * 0.3, 0), Vector3(_size.x - i * 0.5, 0.36, _size.z - i * 0.5), Basis(Vector3.UP, _dice(i, -0.06, 0.06)))
			_put(STONE, Vector3(0, _size.y * 0.5, 0), Vector3(_size.x * 0.34, _size.y - 0.6, _size.z * 0.3), Basis(Vector3.BACK, 0.05))
			_put("mat_ember", Vector3(0, 0.95, 0), Vector3(_size.x * 0.4, 0.06, _size.z * 0.4), Basis.IDENTITY)


func _dice(salt: int, low: float, high: float) -> float:
	return lerpf(low, high, fposmod(sin(_seed * 0.137 + salt * 78.233) * 43758.5453, 1.0))


## Kutunun kendi ekseninde bir parça; y zeminden ölçülür.
func _put(name: String, at: Vector3, size: Vector3, tilt: Basis = Basis.IDENTITY) -> void:
	kit.box(name, _at + _turn * at, size, _turn * tilt)


func _point(x: float, y: float, z: float) -> Vector3:
	return _at + _turn * Vector3(x, y, z)


## Taş sur: kalın dip, aralıklı payanda, üstünde yürüme yolu ve mazgal.
func _rampart() -> void:
	var long := maxf(_size.x, _size.z)
	var deep := minf(_size.x, _size.z)
	if _size.z > _size.x:
		_turn = _turn * Basis(Vector3.UP, PI * 0.5)
	var tall := _size.y - RegionView.SUNK
	if deep < 1.0:
		_court_wall(long, deep, tall)
		return
	_put(STONE, Vector3(0, tall * 0.5 - 0.6, 0), Vector3(long, tall + 1.2, deep * 0.86))
	_put(STONE, Vector3(0, 0.1, 0), Vector3(long, 1.9, deep + 0.22))
	if long < 1.2:
		return
	_put(STONE, Vector3(0, tall - 0.12, 0), Vector3(long + 0.06, 0.24, deep + 0.16))
	# Dışarı taşan, sırası bozuk taşlar.
	for i in int(long * tall / 3.2):
		var side := -1.0 if i % 2 else 1.0
		_put(STONE, Vector3(_dice(i + 5, -0.5, 0.5) * (long - 1.0), _dice(i + 60, 1.0, tall - 0.6), side * deep * 0.43),
				Vector3(_dice(i + 90, 0.5, 1.1), _dice(i + 120, 0.28, 0.5), 0.14))
	var merlons := maxi(1, roundi(long / 1.7))
	for i in merlons:
		if _dice(i + 200, 0.0, 1.0) < 0.12:
			continue
		var along := ((i + 0.5) / merlons - 0.5) * long
		for side: float in [-1.0, 1.0]:
			_put(STONE, Vector3(along, tall + 0.28, side * (deep * 0.5 - 0.14)), Vector3(0.9, _dice(i + 240, 0.55, 0.85), 0.3))


## İnce avlu duvarı: ayaklar, kuşak taşı ve eğimli harpuşta.
func _court_wall(long: float, deep: float, tall: float) -> void:
	_put(STONE, Vector3(0, tall * 0.5 - 0.6, 0), Vector3(long, tall + 1.2, deep * 0.8))
	_put(STONE, Vector3(0, 0.1, 0), Vector3(long, 1.5, deep + 0.16))
	for up: float in [tall * 0.55, tall - 0.1]:
		_put(STONE, Vector3(0, up, 0), Vector3(long + 0.04, 0.2, deep + 0.14))
	_put("mat_shingle", Vector3(0, tall + 0.08, 0), Vector3(long + 0.1, 0.16, deep + 0.34))
	var bays := maxi(1, roundi(long / 3.4))
	for i in bays + 1:
		_put(STONE, Vector3((float(i) / bays - 0.5) * long, tall * 0.5 + 0.1, 0), Vector3(0.7, tall + 1.0, deep + 0.7))
	for i in int(long * tall / 3.6):
		_put(STONE, Vector3(_dice(i + 5, -0.5, 0.5) * maxf(0.0, long - 1.0), _dice(i + 60, 0.9, tall - 0.5), (-1.0 if i % 2 else 1.0) * deep * 0.4),
				Vector3(_dice(i + 90, 0.45, 0.95), _dice(i + 120, 0.24, 0.42), 0.12))


## Damı çökmüş dehlizin duvarı: üstü kırık kırık, eklerini kalın ayaklar örter.
func _broken_wall() -> void:
	if _size.z > _size.x:
		_turn = _turn * Basis(Vector3.UP, PI * 0.5)
	var long := maxf(_size.x, _size.z)
	var deep := minf(_size.x, _size.z)
	var tall := _size.y - RegionView.SUNK
	var parts := maxi(1, roundi(long / 1.5))
	for i in parts:
		var high := tall * _dice(i + 5, 0.8, 1.06)
		_put(STONE, Vector3(((i + 0.5) / parts - 0.5) * long, high * 0.5 - 0.5, 0), Vector3(long / parts + 0.02, high + 1.0, deep * _dice(i + 30, 0.86, 1.0)))
	_put(STONE, Vector3(0, 0.05, 0), Vector3(long, 1.3, deep + 0.2))
	for side: float in [-1.0, 1.0]:
		_put(STONE, Vector3(side * long * 0.5, tall * 0.5 - 0.3, 0), Vector3(deep * 1.15, tall * _dice(3 + int(side), 0.98, 1.14) + 0.6, deep * 1.12), Basis(Vector3.UP, _dice(8 + int(side), -0.2, 0.2)))
	for i in int(long * tall / 2.6):
		_put(STONE, Vector3(_dice(i + 60, -0.5, 0.5) * maxf(0.0, long - 0.8), _dice(i + 90, 0.8, tall * 0.8), (-1.0 if i % 2 else 1.0) * deep * 0.46),
				Vector3(_dice(i + 120, 0.45, 1.0), _dice(i + 150, 0.26, 0.46), 0.18), Basis(Vector3.BACK, _dice(i + 180, -0.05, 0.05)))


## Surun burcu: alttan yukarı daralan gövde, taşkın baş, sivri dam.
func _bastion() -> void:
	var tall := _size.y - RegionView.SUNK
	var wide := _size.x
	# Sekizgen gövde: yüzleri kutunun kenarlarına değer.
	_drum(-1.2, tall, wide * 0.5, wide * 0.5)
	_drum(-1.2, 1.5, wide * 0.5 + 0.28, wide * 0.5 + 0.1)
	for up: float in [tall * 0.45, tall * 0.8]:
		_drum(up, up + 0.24, wide * 0.5 + 0.12, wide * 0.5 + 0.12)
	for i in int(wide * tall / 1.6):
		var face := Basis(Vector3.UP, int(_dice(i + 300, 0.0, 7.99)) * PI * 0.25)
		_put(STONE, face * Vector3(_dice(i + 330, -0.14, 0.14) * wide, _dice(i + 360, 1.6, tall * 0.62 - 0.8), wide * 0.5), Vector3(_dice(i + 390, 0.45, 0.9), _dice(i + 420, 0.26, 0.44), 0.16), face)
	_put(DARK, Vector3(0, tall + 0.1, 0), Vector3(wide + 0.9, 0.24, wide + 0.9))
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		for side: float in [-1.0, 1.0]:
			_put(WOOD, turn * Vector3(side * (wide * 0.5 + 0.2), tall + 0.85, wide * 0.5 + 0.2), Vector3(0.2, 1.4, 0.2), turn)
		_put(DARK, turn * Vector3(0, tall + 0.6, wide * 0.5 + 0.26), Vector3(wide + 0.5, 0.75, 0.12), turn)
		_put("mat_iron", turn * Vector3(0, tall * 0.62, wide * 0.5), Vector3(0.22, 0.95, 0.12), turn)
	_spire(tall + 1.5, wide * 0.5 + 0.75, 2.6)
	_put("mat_glow", Vector3(0, tall + 0.55, 0), Vector3(0.24, 0.34, 0.24))


## Sekiz yüzlü gövde; low ve high, dip ve tepedeki yarı genişliktir.
func _drum(from: float, to: float, low: float, high: float) -> void:
	var reach := 1.0 / cos(PI / 8.0)
	for i in 8:
		var a := Vector2.from_angle((i - 0.5) * PI * 0.25) * reach
		var b := Vector2.from_angle((i + 0.5) * PI * 0.25) * reach
		kit.quad(STONE, _point(a.x * low, from, a.y * low), _point(b.x * low, from, b.y * low), _point(b.x * high, to, b.y * high), _point(a.x * high, to, a.y * high),
				_turn * Vector3(a.x + b.x, 0, a.y + b.y))
		kit.tri(STONE, _point(a.x * high, to, a.y * high), _point(b.x * high, to, b.y * high), _point(0, to, 0), Vector3.UP)


func _spire(from: float, half: float, rise: float) -> void:
	var tip := _point(0, from + rise, 0)
	var ring := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	for i in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 4]
		var out := _turn * Vector3(a.x + b.x, half, a.y + b.y)
		kit.tri("mat_shingle", _point(a.x, from, a.y), _point(b.x, from, b.y), tip, out)
		kit.tri(DARK, _point(a.x, from, a.y), _point(b.x, from, b.y), _point(0, from + 0.05, 0), Vector3.DOWN)


## Yaşanan ama girilmeyen ev: taş dip, sıva, çatkı, beşik dam. Damın mahyası uzun yandadır.
func _house() -> void:
	if _size.z > _size.x:
		_turn = _turn * Basis(Vector3.UP, PI * 0.5)
	var long := maxf(_size.x, _size.z)
	var deep := minf(_size.x, _size.z)
	var eaves := maxf(2.1, (_size.y - RegionView.SUNK) * EAVES)
	var skin := "mat_plaster" if _dice(1, 0.0, 1.0) < 0.72 else WOOD
	_put(STONE, Vector3(0, -0.2, 0), Vector3(long, 1.5, deep))
	_put(skin, Vector3(0, eaves * 0.5 + 0.2, 0), Vector3(long - 0.14, eaves - 0.4, deep - 0.14))
	for up: float in [0.62, eaves - 0.1]:
		_put(DARK, Vector3(0, up, 0), Vector3(long + 0.02, 0.18, deep + 0.02))
	var bays := maxi(2, roundi(long / 2.0))
	for side: float in [-1.0, 1.0]:
		for i in bays + 1:
			_put(WOOD, Vector3((float(i) / bays - 0.5) * (long - 0.2), eaves * 0.5 + 0.2, side * (deep * 0.5 - 0.05)), Vector3(0.2, eaves - 0.5, 0.16))
		_put(WOOD, Vector3(side * (long * 0.5 - 0.05), eaves * 0.5 + 0.2, 0), Vector3(0.16, eaves - 0.5, 0.2))
		var door := int(_dice(3, 0.0, bays - 0.01)) if side > 0.0 else -1
		for i in bays:
			var along := ((i + 0.5) / bays - 0.5) * (long - 0.2)
			if i == door:
				_put(DARK, Vector3(along, 0.95, side * deep * 0.5), Vector3(1.05, 2.0, 0.18))
				_put(WOOD, Vector3(along, 0.92, side * (deep * 0.5 + 0.05)), Vector3(0.82, 1.8, 0.14))
				_put(STONE, Vector3(along, -0.05, side * (deep * 0.5 + 0.35)), Vector3(1.3, 0.24, 0.7))
			elif _dice(i + int(side) * 7 + 20, 0.0, 1.0) < 0.6:
				_window(Vector3(along, minf(1.55, eaves - 0.75), side * deep * 0.5), Basis.IDENTITY)
	var rise := deep * _dice(6, 0.42, 0.56)
	for side: float in [-1.0, 1.0]:
		var end := Basis(Vector3.UP, PI * 0.5)
		for spot: float in ([-0.24, 0.24] if deep > 5.0 else [0.2 * side]):
			_window(Vector3(side * long * 0.5, minf(1.55, eaves - 0.75), deep * spot), end)
		# Alındaki çatkı ve tavan arası penceresi.
		_put(WOOD, Vector3(side * (long * 0.5 - 0.02), eaves + rise * 0.42, 0), Vector3(0.12, rise * 0.84, 0.18))
		if rise > 1.8:
			_window(Vector3(side * long * 0.5, eaves + rise * 0.36, 0), end)
	_gable(eaves, long * 0.5 + 0.35, deep * 0.5 + 0.4, rise, "mat_shingle" if _dice(7, 0.0, 1.0) < 0.6 else "mat_straw", skin)
	if _dice(8, 0.0, 1.0) < 0.7:
		var spot := _dice(9, -0.32, 0.32) * long
		_put(STONE, Vector3(spot, eaves + deep * 0.3, deep * 0.16), Vector3(0.7, deep * 0.62 + 0.9, 0.7))


func _window(at: Vector3, tilt: Basis) -> void:
	_put(WOOD, at, Vector3(0.84, 0.9, 0.18), tilt)
	_put("mat_pane" if _dice(int(at.x * 9.0) + 40, 0.0, 1.0) < 0.6 else "mat_iron", at, Vector3(0.6, 0.66, 0.22), tilt)
	_put(DARK, at, Vector3(0.07, 0.74, 0.26), tilt)


## Beşik dam: iki yüz, iki üçgen alın, saçak tahtası.
func _gable(from: float, half_long: float, half_deep: float, rise: float, name: String, skin: String) -> void:
	var sag := _dice(12, 0.0, 0.18)
	for side: float in [-1.0, 1.0]:
		var out := _turn * Vector3(0, half_deep, side * rise)
		# Yaşlı mahya ortasından çöker.
		for part: float in [-1.0, 1.0]:
			kit.quad(name, _point(part * half_long, from, side * half_deep), _point(0, from, side * half_deep), _point(0, from + rise - sag, 0), _point(part * half_long, from + rise, 0), out)
			kit.quad(DARK, _point(part * half_long, from - 0.14, side * half_deep), _point(0, from - 0.14, side * half_deep), _point(0, from, side * half_deep), _point(part * half_long, from, side * half_deep), _turn * Vector3(0, 0, side))
		kit.quad(DARK, _point(-half_long, from - 0.14, side * half_deep), _point(half_long, from - 0.14, side * half_deep), _point(half_long, from - 0.02, 0), _point(-half_long, from - 0.02, 0), Vector3.DOWN)
		# Damın altı: saçaktan bakınca gök görünmez.
		kit.quad(DARK, _point(-half_long, from - 0.12, side * half_deep), _point(half_long, from - 0.12, side * half_deep), _point(half_long, from + rise - 0.12, 0), _point(-half_long, from + rise - 0.12, 0), -out)
		var end := side * (half_long - 0.4)
		kit.tri(skin, _point(end, from, -half_deep), _point(end, from, half_deep), _point(end, from + rise - 0.03, 0), _turn * Vector3(side, 0, 0))
		var slope := atan2(rise, half_deep)
		for lean: float in [-1.0, 1.0]:
			_put(DARK, Vector3(side * half_long, from + rise * 0.5, lean * half_deep * 0.5), Vector3(0.12, 0.2, Vector2(rise, half_deep).length() + 0.1), Basis(Vector3.RIGHT, lean * slope))
	_put(DARK, Vector3(0, from + rise - sag * 0.5, 0), Vector3(half_long * 2.0 + 0.1, 0.14, 0.2))


## Tezgâh: tahta, dikmeler, renkli tente ve mal.
func _stall() -> void:
	var long := _size.x
	var deep := _size.z
	_put(WOOD, Vector3(0, 0.82, 0), Vector3(long, 0.1, deep))
	_put(DARK, Vector3(0, 0.4, -deep * 0.1), Vector3(long - 0.2, 0.76, deep * 0.6))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_put(WOOD, Vector3(x * (long * 0.5 - 0.06), (_awning(z * deep * 0.5, deep) - 0.12) * 0.5, z * (deep * 0.5 - 0.06)), Vector3(0.11, _awning(z * deep * 0.5, deep) + 0.08, 0.11))
	var strips := maxi(3, roundi(long / 0.55))
	var dyes: Array[String] = ["mat_cloth" if _dice(1, 0.0, 1.0) < 0.65 else "mat_straw", "mat_cloth_pale"]
	for i in strips:
		var from := (float(i) / strips - 0.5) * (long + 0.5)
		var to := (float(i + 1) / strips - 0.5) * (long + 0.5)
		var drop := 0.24 + 0.06 * (i % 2)
		for out: Vector3 in [Vector3.UP, Vector3.DOWN]:
			kit.quad(dyes[i % 2], _point(from, 2.24, -deep * 0.5 - 0.2), _point(to, 2.24, -deep * 0.5 - 0.2), _point(to, 2.5, deep * 0.5 + 0.4), _point(from, 2.5, deep * 0.5 + 0.4), out)
		for way: float in [-1.0, 1.0]:
			kit.quad(dyes[i % 2], _point(from, 2.5, deep * 0.5 + 0.4), _point(to, 2.5, deep * 0.5 + 0.4), _point(to, 2.5 - drop, deep * 0.5 + 0.42), _point(from, 2.5 - drop, deep * 0.5 + 0.42), _turn * Vector3(0, 0, way))
	for i in int(long / 0.42):
		var tall := _dice(i + 30, 0.12, 0.34)
		_put(["mat_straw", DARK, "mat_cloth", STONE, "mat_cloth_pale"][int(_dice(i + 50, 0.0, 4.99))],
				Vector3((i + 0.5) * 0.42 - long * 0.5, 0.87 + tall * 0.5, _dice(i + 70, -0.25, 0.25) * deep), Vector3(0.28, tall, 0.3), Basis(Vector3.UP, _dice(i + 90, -0.5, 0.5)))


## Tentenin z'deki yüksekliği: arkada 2,24, önde 2,5.
static func _awning(z: float, deep: float) -> float:
	return lerpf(2.24, 2.5, (z + deep * 0.5 + 0.2) / (deep + 0.6))


## Otağ: çok direkli, kat kat bezli büyük çadır.
func _tent() -> void:
	var half := Vector2(_size.x, _size.z) * 0.5
	var tall := _size.y - RegionView.SUNK
	var ring: PackedVector2Array = []
	for i in 10:
		ring.append(Vector2.from_angle(TAU * i / 10.0) * half * 1.06)
	var low := tall * 0.5
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var name := "mat_cloth" if i % 2 else "mat_cloth_pale"
		var out := _turn * Vector3(a.x + b.x, 0.0, a.y + b.y)
		kit.quad("mat_cloth_pale" if i % 2 else "mat_straw", _point(a.x, -0.3, a.y), _point(b.x, -0.3, b.y), _point(b.x * 0.94, low, b.y * 0.94), _point(a.x * 0.94, low, a.y * 0.94), out)
		kit.quad(name, _point(a.x * 1.04, low - 0.12, a.y * 1.04), _point(b.x * 1.04, low - 0.12, b.y * 1.04), _point(b.x * 0.3, tall * 0.92, b.y * 0.3), _point(a.x * 0.3, tall * 0.92, a.y * 0.3), out + Vector3.UP * 3.0)
		kit.tri("mat_cloth", _point(a.x * 0.34, tall * 0.9, a.y * 0.34), _point(b.x * 0.34, tall * 0.9, b.y * 0.34), _point(0, tall + 0.7, 0), out + Vector3.UP * 3.0)
		# Gergi ipi ve kazığı.
		var peg := a.normalized() * (a.length() + 0.9)
		_put(DARK, Vector3(peg.x, 0.1, peg.y), Vector3(0.09, 0.45, 0.09), Basis(Vector3.UP, i))
	_put(DARK, Vector3(0, tall * 0.5 + 0.5, 0), Vector3(0.16, tall + 1.6, 0.16))
	# Girişin perdesi önde aralıktır.
	_put(DARK, Vector3(0, low * 0.45, half.y * 1.02), Vector3(1.1, low * 0.95, 0.1))


## Sundurma: arkası kapalı, önü açık; altında çuval ve odun.
func _lean_to() -> void:
	var long := _size.x
	var deep := _size.z
	var tall := maxf(1.7, _size.y - RegionView.SUNK)
	_put(WOOD, Vector3(0, tall * 0.45, -deep * 0.5 + 0.08), Vector3(long, tall * 0.9, 0.14))
	var posts := maxi(1, roundi(long / 3.0))
	for i in posts + 1:
		_put(DARK, Vector3((float(i) / posts - 0.5) * (long - 0.2), tall * 0.52, deep * 0.5 - 0.1), Vector3(0.18, tall * 1.08, 0.18))
	var slope := atan2(tall * 0.2, deep)
	_put("mat_shingle", Vector3(0, tall * 0.98, 0), Vector3(long + 0.5, 0.14, deep + 0.8), Basis(Vector3.RIGHT, -slope))
	for i in int(long / 0.9):
		var high := _dice(i + 10, 0.35, 0.8)
		_put(["mat_straw", DARK, "mat_cloth_pale", WOOD][int(_dice(i + 30, 0.0, 3.99))],
				Vector3((i + 0.5) * 0.9 - long * 0.5, high * 0.5 - 0.05, -deep * 0.15 + _dice(i + 50, -0.2, 0.2)), Vector3(0.62, high, minf(0.7, deep * 0.6)), Basis(Vector3.UP, _dice(i + 70, -0.3, 0.3)))


func _well() -> void:
	for i in 8:
		var angle := TAU * i / 8.0
		_put(STONE, Vector3(cos(angle) * 0.66, 0.3, sin(angle) * 0.66), Vector3(0.58, 0.95 + _dice(i, -0.05, 0.05), 0.3), Basis(Vector3.UP, PI * 0.5 - angle))
	_put("mat_iron", Vector3(0, 0.35, 0), Vector3(0.9, 0.04, 0.9))
	for side: float in [-1.0, 1.0]:
		_put(WOOD, Vector3(side * 0.82, 1.1, 0), Vector3(0.14, 2.2, 0.14))
	_put(DARK, Vector3(0, 1.75, 0), Vector3(1.7, 0.13, 0.13))
	_gable(2.15, 1.15, 0.75, 0.55, "mat_shingle", WOOD)


## Devrilmiş, talan edilmiş araba.
func _wreck() -> void:
	var lean := Basis(Vector3.BACK, 0.42)
	_put(WOOD, Vector3(0, 0.75, 0), Vector3(1.9, 0.12, 3.2), lean)
	for side: float in [-1.0, 1.0]:
		_put(DARK, Vector3(side * 0.85, 1.0 + side * 0.38, 0), Vector3(0.1, 0.55, 3.2), lean)
	for i in 6:
		_put(DARK, Vector3(-1.05, 0.55, 1.0), Vector3(0.12, 1.25, 0.13), Basis(Vector3.RIGHT, i * PI / 6.0))
		_put(DARK, Vector3(1.55, 0.1, -1.2), Vector3(1.25, 0.12, 0.13), Basis(Vector3.UP, i * PI / 6.0))
	for i in 7:
		_put([WOOD, "mat_cloth", "mat_straw"][i % 3], Vector3(_dice(i, -1.7, 1.7), 0.14, _dice(i + 9, -1.7, 1.7)), Vector3(_dice(i + 20, 0.2, 0.9), 0.2, _dice(i + 30, 0.15, 0.5)), Basis(Vector3.UP, _dice(i + 40, 0.0, 3.0)))
