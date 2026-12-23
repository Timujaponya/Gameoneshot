class_name Piece
extends RefCounted
## Bir yapının tek parçası (9.51). Yeri, yapının 3 metrelik ızgarasındaki yuvasıdır; aynı yuvaya ikinci parça konmaz.

enum Kind { FOUNDATION, WALL, GATE, FLOOR, STAIR, PILLAR, PLATE, CHEST, BANNER, WORKSHOP }
enum Stuff { WOOD, STONE, METAL }
## Yuvanın hücredeki yeri: taban, kuzey ve batı kenarı, kuzeybatı köşesi, içi, kenarlara çakılan levhalar.
enum Side { BASE, NORTH, WEST, CORNER, INSIDE, PLATE_NORTH, PLATE_WEST }

const KEYS: Array[String] = ["foundation", "wall", "gate", "floor", "stair", "pillar", "plate", "chest", "banner", "workshop"]
const NAMES: Array[String] = ["Temel", "Duvar", "Kapı", "Kat döşemesi", "Merdiven", "Payanda", "Levha", "Sandık", "Sancak", "Atölye"]
const STUFFS: Array[String] = ["wood", "stone", "metal"]
const CELL := 3.0
const LEVEL := 2.8
const STEPS := 10

var kind := Kind.FOUNDATION
var stuff := Stuff.WOOD
## (x, z, kat, Side)
var slot := Vector4i.ZERO
## Merdivenin çıktığı, sandık ve atölyenin baktığı yön: 0-3.
var turn := 0
## 4.1-3: 0 kırık, 1 sağlam; tavan onarımla düşer ve geri gelmez.
var durability := 1.0
var ceiling := 1.0
var patches := 0
var is_open := false
## Kilidi zorlanmış sandık ya da kapı.
var is_forced := false
var chest: Inventory
## Alandaki kutuları; açık kapıda boştur.
var boxes: Array[CombatArena.Box] = []


## Gözle görülen hâli (9.55): 0 sağlam, 1 çatlak, 2 çökmek üzere.
func band() -> int:
	return 0 if durability > 0.66 else (1 if durability > 0.33 else 2)


## Yapının köşesine göre parçanın alt ortası.
static func place_of(at: Vector4i) -> Vector3:
	var spot := Vector3(at.x * CELL, at.z * LEVEL, at.y * CELL)
	match at.w:
		Side.NORTH, Side.PLATE_NORTH:
			spot.z -= CELL * 0.5
		Side.WEST, Side.PLATE_WEST:
			spot.x -= CELL * 0.5
		Side.CORNER:
			spot -= Vector3(CELL * 0.5, 0, CELL * 0.5)
	return spot


## Parçanın kutuları, yapının köşesine göre: [orta, boy].
func shape() -> Array[Array]:
	var at := place_of(slot)
	var is_west := slot.w == Side.WEST or slot.w == Side.PLATE_WEST
	var across := func(size: Vector3) -> Vector3: return Vector3(size.z, size.y, size.x) if is_west else size
	match kind:
		Kind.FOUNDATION:
			return [[at + Vector3.DOWN * 0.6, Vector3(CELL, 1.2, CELL)]]
		Kind.FLOOR:
			return [[at + Vector3.DOWN * 0.1, Vector3(CELL, 0.2, CELL)]]
		Kind.WALL:
			return [[at + Vector3.UP * 1.3, across.call(Vector3(CELL, 2.6, 0.3))]]
		Kind.GATE:
			if is_open:
				return []
			return [[at + Vector3.UP * 1.3, across.call(Vector3(CELL, 2.6, 0.24))]]
		Kind.PLATE:
			return [[at + Vector3.UP * 1.3, across.call(Vector3(2.4, 1.8, 0.46))]]
		Kind.PILLAR:
			return [[at + Vector3.UP * 1.3, Vector3(0.45, 2.6, 0.45)]]
		Kind.CHEST:
			return [[at + Vector3.UP * 0.35, Vector3(1.1, 0.7, 0.7) if turn % 2 == 0 else Vector3(0.7, 0.7, 1.1)]]
		Kind.BANNER:
			return [[at + Vector3.UP * 1.5, Vector3(0.2, 3.0, 0.2)]]
		Kind.WORKSHOP:
			return [[at + Vector3.UP * 0.5, Vector3(1.8, 1.0, 0.9) if turn % 2 == 0 else Vector3(0.9, 1.0, 1.8)]]
	# Merdiven: her basamak zemine kadar doludur.
	var steps: Array[Array] = []
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, turn * PI * 0.5)
	for i in STEPS:
		var height := LEVEL * (i + 1) / STEPS
		var depth := CELL / STEPS
		var size := Vector3(1.6, height, depth) if turn % 2 == 0 else Vector3(depth, height, 1.6)
		steps.append([at + ahead * (depth * (i + 0.5) - CELL * 0.5) + Vector3.UP * height * 0.5, size])
	return steps


## Bu parçayı tutabilecek yuvalar; biri ayaktaysa yeter (9.54). Temel yere oturur.
## links: levhanın eklediği yan bağlar da sayılsın mı (9.58).
static func supports_of(what: Kind, at: Vector4i, is_plated: bool) -> Array[Vector4i]:
	var x := at.x
	var z := at.y
	var level := at.z
	var found: Array[Vector4i] = []
	match what:
		Kind.FLOOR:
			for edge: Vector4i in [Vector4i(x, z, 0, Side.NORTH), Vector4i(x, z + 1, 0, Side.NORTH), Vector4i(x, z, 0, Side.WEST),
					Vector4i(x + 1, z, 0, Side.WEST), Vector4i(x, z, 0, Side.CORNER), Vector4i(x + 1, z, 0, Side.CORNER),
					Vector4i(x, z + 1, 0, Side.CORNER), Vector4i(x + 1, z + 1, 0, Side.CORNER)]:
				found.append(Vector4i(edge.x, edge.y, level - 1, edge.w))
		Kind.WALL, Kind.GATE:
			var is_north := at.w == Side.NORTH
			found = [Vector4i(x, z, level, Side.BASE), Vector4i(x, z - 1, level, Side.BASE) if is_north else Vector4i(x - 1, z, level, Side.BASE),
					Vector4i(x, z, level - 1, at.w)]
			if is_plated and is_north:
				found.append_array([Vector4i(x - 1, z, level, Side.NORTH), Vector4i(x + 1, z, level, Side.NORTH),
						Vector4i(x, z, level, Side.WEST), Vector4i(x, z - 1, level, Side.WEST),
						Vector4i(x + 1, z, level, Side.WEST), Vector4i(x + 1, z - 1, level, Side.WEST)])
			elif is_plated:
				found.append_array([Vector4i(x, z - 1, level, Side.WEST), Vector4i(x, z + 1, level, Side.WEST),
						Vector4i(x, z, level, Side.NORTH), Vector4i(x - 1, z, level, Side.NORTH),
						Vector4i(x, z + 1, level, Side.NORTH), Vector4i(x - 1, z + 1, level, Side.NORTH)])
		Kind.PILLAR:
			found = [Vector4i(x, z, level, Side.BASE), Vector4i(x - 1, z, level, Side.BASE), Vector4i(x, z - 1, level, Side.BASE),
					Vector4i(x - 1, z - 1, level, Side.BASE), Vector4i(x, z, level - 1, Side.CORNER)]
		Kind.PLATE:
			found = [Vector4i(x, z, level, Side.NORTH if at.w == Side.PLATE_NORTH else Side.WEST)]
		Kind.STAIR, Kind.CHEST, Kind.BANNER, Kind.WORKSHOP:
			found = [Vector4i(x, z, level, Side.BASE)]
	return found
