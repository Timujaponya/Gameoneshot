class_name SiegeEngine
extends Mendable
## Yere kurulmuş kuşatma aracı (9.59–9.64). Balista ve mancınık kurulduğu yönün çevresinde dar bir yaya döner; koçbaşı ve
## kule tekerleklidir, başındaki iter. Yük arabası da aynı kurallarla yürür (Wagons, B17).

enum Kind { BALLISTA, CATAPULT, RAM, TOWER, WAGON }

const KEYS: Array[String] = ["ballista", "catapult", "ram", "tower", "wagon"]
const NAMES: Array[String] = ["Balista", "Mancınık", "Koçbaşı", "Kuşatma kulesi", "Yük arabası"]
## Duranların tabanı karedir: namlu dönse de engel dönmez.
const SIZES: Array[Vector3] = [Vector3(1.3, 1.1, 1.3), Vector3(2.0, 1.5, 2.0), Vector3(1.6, 1.9, 3.0), Vector3(2.2, 3.0, 4.2), Vector3(1.7, 1.5, 4.4)]
## Kulenin arkasındaki basamaklar ve önündeki sahanlık. Sahanlık bir kat döşemesinin biraz üstündedir.
const TOWER_STEPS := 11
const TOWER_DECK := 1.2
const HALF_BUILT := 0.9

var id := 0
var kind := Kind.BALLISTA
## Sahibi; loncası varsa bütün lonca kullanır.
var account := ""
var guild := 0
var position := Vector3.ZERO
## Kurulduğu yön ve namlunun şimdiki yönü ile yükselişi. Tekerleklide ikisi birdir.
var base_yaw := 0.0
var yaw := 0.0
var pitch := 0.0
## Büyük araç parça parça kurulur (9.61).
var parts := 1
var is_whole := true
## Mekanizması bozuk; onarılana dek atmaz ve yürümez (9.64).
var is_sabotaged := false
var reload_ticks := 0
## Başındaki savaşçı; 0 boş.
var crew := 0
## Araca yüklenmiş mühimmat; mürettebat bundan atar (9.60).
var stock := 0
## Mürettebatın koruduğu yön; oyuncu devrederken neredeyse odur.
var aim := 0.0
## Büyülü korumanın kalanı, 0 yok (9.62).
var ward := 0.0
var held_buttons := 0
var boxes: Array[CombatArena.Box] = []
## Yük arabasının kasası; ötekilerde null (B17).
var bed: Inventory
## Kendi izlediği yol, sıradaki nokta ve önünün kapalı kaldığı süre (Wagons).
var route: PackedVector2Array = []
var next_point := 0
var blocked := 0
## Durduğu ahırın yerleşimi; dünyadayken boş.
var stable := ""
## Yalnızca istemcide.
var is_mine := false


func is_wheeled() -> bool:
	return kind >= Kind.RAM


func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


func to_local(point: Vector3) -> Vector3:
	return (point - position).rotated(Vector3.UP, -base_yaw)


## Başındakinin yeri: arkası; kulede basamaklar arkada olduğundan yanı; arabada koşum hayvanının yanı.
func post() -> Vector3:
	return post_at(position, base_yaw)


func post_at(at: Vector3, facing: float) -> Vector3:
	if kind == Kind.WAGON:
		return at + Vector3(SIZES[kind].x * 0.5 + 0.6, 0, -1.2).rotated(Vector3.UP, facing)
	var spot := Vector3(0, 0, SIZES[kind].z * 0.5 + 0.7) if kind != Kind.TOWER else Vector3(SIZES[kind].x * 0.5 + 0.6, 0, 0.6)
	return at + spot.rotated(Vector3.UP, facing)


## Kutuları, tabanın ortasına göre: [orta, boy].
func shape() -> Array[Array]:
	var size := SIZES[kind]
	if is_wheeled() and not is_whole:
		size.y = HALF_BUILT
	elif kind == Kind.TOWER:
		var found: Array[Array] = [[Vector3(0, size.y * 0.5, (TOWER_DECK - size.z) * 0.5), Vector3(size.x, size.y, TOWER_DECK)]]
		var depth := (size.z - TOWER_DECK) / TOWER_STEPS
		for i in TOWER_STEPS:
			var height := size.y * (i + 1) / TOWER_STEPS
			found.append([Vector3(0, height * 0.5, size.z * 0.5 - depth * (i + 0.5)), Vector3(size.x, height, depth)])
		return found
	return [[Vector3.UP * size.y * 0.5, size]]


## Karakterin tabana uzaklığı; üstündeki, yerdekinden uzak sayılır.
func gap_to(point: Vector3) -> float:
	var local := to_local(point)
	var half := SIZES[kind] * 0.5
	return local.distance_to(Vector3(clampf(local.x, -half.x, half.x), 0, clampf(local.z, -half.z, half.z)))


## Noktanın aracın yüzeyine uzaklığı.
func distance_to(point: Vector3) -> float:
	var local := to_local(point)
	var nearest := INF
	for part in shape():
		var half: Vector3 = part[1] * 0.5
		nearest = minf(nearest, local.distance_to(local.clamp(part[0] - half, part[0] + half)))
	return nearest


func is_over_base(point: Vector3, margin: float = 0.0) -> bool:
	var local := to_local(point)
	return absf(local.x) < SIZES[kind].x * 0.5 + margin and absf(local.z) < SIZES[kind].z * 0.5 + margin


func raise(arena: CombatArena) -> void:
	lower(arena)
	for part in shape():
		var box := arena.add_box(position + (part[0] as Vector3).rotated(Vector3.UP, base_yaw), part[1], base_yaw, "engine")
		box.owner = self
		boxes.append(box)


func lower(arena: CombatArena) -> void:
	for box in boxes:
		arena.remove_box(box)
	boxes.clear()


## Kutularını şimdiki yerine taşır.
func shift_boxes(arena: CombatArena) -> void:
	var parts_now := shape()
	for i in boxes.size():
		arena.move_box(boxes[i], position + (parts_now[i][0] as Vector3).rotated(Vector3.UP, base_yaw), base_yaw)
