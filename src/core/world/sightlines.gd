class_name Sightlines
extends RefCounted
## Kapalı yerin içini dışarıya, dışını içeriye saklayan kural (docs/WORLD.md D.3). Yalnızca oyuncunun ve ötekinin yerine
## bakar; kamera bilgisi almaz, o yüzden hiçbir kamera açısı duvarın ardını göstermez. İki yönde aynı sonucu verir.

const EYE := 1.4
## Kapı kenarından bakan, gövdesinin iki yanından da görür; köşede beliren son anda belirmez.
const LEANS: PackedFloat32Array = [0.0, -0.9, 0.9]

var _arena: CombatArena
## Kapıdan geçerken titremesin diye görülen, bu kadar adım daha görülür.
var _keep := 0


func _init(arena: CombatArena, keep_ticks: int) -> void:
	_arena = arena
	_keep = keep_ticks


## Ayaklarının yeri verilen iki noktadan biri ötekini görür mü.
func is_open(a: Vector3, b: Vector3) -> bool:
	if _arena.enclosures.is_empty():
		return true
	return is_open_between(a, _arena.enclosure_at(a), b, _arena.enclosure_at(b))


## is_open, iki yerin kapalı yeri (yoksa null) önceden biliniyorsa.
func is_open_between(a: Vector3, mine: Enclosure, b: Vector3, other: Enclosure) -> bool:
	if mine == other:
		return true
	# Yana kayan çizgiler de ortadakinden bu kadar uzaklaşır; yakınında kapı yoksa hiçbiri geçmez.
	if mine and not mine.is_door_near(a, b, LEANS[2]) or other and not other.is_door_near(a, b, LEANS[2]):
		return false
	var from := a + Vector3.UP * EYE
	var to := b + Vector3.UP * EYE
	var side := (to - from).cross(Vector3.UP).normalized()
	for lean in LEANS:
		for reach in LEANS:
			if _is_clear(from + side * lean, to + side * reach, mine, other):
				return true
	return false


func _is_clear(from: Vector3, to: Vector3, mine: Enclosure, other: Enclosure) -> bool:
	# Kapıya bakmak ucuzdur; duvarlar yalnızca kapıdan geçen çizgide denenir.
	if mine and not mine.is_through_door(from, to) or other and not other.is_through_door(from, to):
		return false
	return not (mine and mine.is_blocked(from, to) or other and other.is_blocked(from, to))


## Savaşçı için: seen, bakanın gördüklerinin süresini tutar (numara -> son adım).
func keeps_seeing(seen: Dictionary[int, int], id: int, from: Vector3, mine: Enclosure, to: Vector3, other: Enclosure, tick: int) -> bool:
	if _arena.enclosures.is_empty():
		return true
	if is_open_between(from, mine, to, other):
		seen[id] = tick + _keep
		return true
	return seen.get(id, -1) >= tick
