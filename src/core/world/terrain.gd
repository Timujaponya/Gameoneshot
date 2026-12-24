class_name Terrain
extends RefCounted
## Tepelik zemin. Yükseklik kapalı bir formülden ya da pişmiş ızgaradan gelir; sunucu, istemci tahmini ve görünüm aynı
## sayıyı bulur.

class Flat:
	var center := Vector2.ZERO
	var radius := 0.0
	var level := 0.0


class Hill:
	var center := Vector2.ZERO
	var radius := 0.0
	var rise := 0.0


class Pit:
	var center := Vector2.ZERO
	var radius := 0.0
	var depth := 0.0


## Düzlükten araziye geçişin uzunluğu.
const BLEND := 16.0
## Düzlük ve tepeler kaba ızgaraya yazılır; her sorguda hepsi taranmaz.
const CELL := 32.0

## Doluysa yükseklik yalnızca buradan okunur; düzlük, tepe ve çukurlar tools/atlas/ içinde zemine işlenir.
var grid: GroundGrid

var _flats: Dictionary[Vector2i, Array] = {}
var _hills: Dictionary[Vector2i, Array] = {}
var _pits: Dictionary[Vector2i, Array] = {}


## Verilen dairenin içi level yüksekliğinde düz olur; çevresi araziye yumuşakça bağlanır.
func flatten(center: Vector3, radius: float, level: float) -> void:
	var flat := Flat.new()
	flat.center = Vector2(center.x, center.z)
	flat.radius = radius
	flat.level = level
	_enlist(_flats, flat, flat.center, radius + BLEND)


## Düzlüğü arazinin o noktadaki yüksekliğine kurar.
func settle(center: Vector3, radius: float) -> void:
	flatten(center, radius, height(center.x, center.z))


## Ortası rise kadar yükselen geniş tepe. flatten'dan önce çağrılmalıdır ki düzlükler onun üstüne otursun.
func raise(center: Vector3, radius: float, rise: float) -> void:
	var hill := Hill.new()
	hill.center = Vector2(center.x, center.z)
	hill.radius = radius
	hill.rise = rise
	_enlist(_hills, hill, hill.center, radius)


## Kenarı bozulmayan, ortası depth kadar çöken çanak: göletin yatağı.
func dig(center: Vector3, radius: float, depth: float) -> void:
	var pit := Pit.new()
	pit.center = Vector2(center.x, center.z)
	pit.radius = radius
	pit.depth = depth
	_enlist(_pits, pit, pit.center, radius)


func height(x: float, z: float) -> float:
	if grid:
		return grid.height(x, z)
	var result := 1.7 * sin(x * 0.055 + 0.8) * cos(z * 0.048) + 0.8 * sin(x * 0.09 - z * 0.075) + 0.3 * sin(z * 0.17 + x * 0.05)
	var cell := Vector2i(floori(x / CELL), floori(z / CELL))
	for hill: Hill in _hills.get(cell, []):
		result += hill.rise * (1.0 - smoothstep(0.0, hill.radius, hill.center.distance_to(Vector2(x, z))))
	for flat: Flat in _flats.get(cell, []):
		var distance := flat.center.distance_to(Vector2(x, z)) - flat.radius
		if distance < BLEND:
			result = lerpf(flat.level, result, smoothstep(0.0, BLEND, distance))
	for pit: Pit in _pits.get(cell, []):
		result -= pit.depth * (1.0 - smoothstep(0.2 * pit.radius, pit.radius, pit.center.distance_to(Vector2(x, z))))
	return result


func _enlist(cells: Dictionary[Vector2i, Array], what: RefCounted, center: Vector2, reach: float) -> void:
	assert(grid == null, "pişmiş zemin burada değiştirilemez")
	for x in range(floori((center.x - reach) / CELL), floori((center.x + reach) / CELL) + 1):
		for z in range(floori((center.y - reach) / CELL), floori((center.y + reach) / CELL) + 1):
			cells.get_or_add(Vector2i(x, z), []).append(what)
