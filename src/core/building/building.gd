class_name Building
extends RefCounted
## Fiilen inşa edilmiş bir yapı (B15): parçaları, enkazı, sahibi ve sahiplik geçmişi. Çevresindeki toprak kimsenin değildir.

const Side := Piece.Side
const Kind := Piece.Kind
const REACH_CELLS := 12

class Rubble:
	## Büyük enkaz siperdir ve temizlenince malzeme verir (9.53).
	var position := Vector3.ZERO
	var yaw := 0.0
	var stuff := Piece.Stuff.WOOD
	var left := 0
	var box: CombatArena.Box


class Owner:
	var guild := 0
	var day := 0


var id := 0
## Sahip lonca (Guilds); 0 sahipsiz.
var guild := 0
var origin := Vector3.ZERO
var yaw := 0.0
var pieces: Dictionary[Vector4i, Piece] = {}
var rubble: Array[Rubble] = []
## 9.65 sahiplik kaydı; sonuncusu şimdiki sahiptir.
var history: Array[Owner] = []
## Bakım için yatırılan para; süreyle erir.
var funds := 0.0
var unpaid_ticks := 0
var is_abandoned := false
## Sancağı ele geçirmeye çalışan lonca ve sürdürdüğü hâkimiyet (9.65).
var claimant := 0
var claim_ticks := 0
## Görünümü değiştikçe artar; istemci yenisini böyle bilir.
var revision := 1
## Yalnızca istemcide: yapı bakanın loncasının mı.
var is_mine := false


func to_local(point: Vector3) -> Vector3:
	return (point - origin).rotated(Vector3.UP, -yaw)


func to_world(point: Vector3) -> Vector3:
	return origin + point.rotated(Vector3.UP, yaw)


func center_of(piece: Piece) -> Vector3:
	return to_world(Piece.place_of(piece.slot) + Vector3.UP * (1.0 if piece.slot.w != Side.BASE else 0.0))


## Nokta yapının herhangi bir parçasına bu kadar yakın olabilir mi; kaba ön eleme.
func is_around(point: Vector3, reach: float) -> bool:
	return origin.distance_to(point) < (REACH_CELLS + 2) * Piece.CELL * 1.5 + reach


## Taşıyıcısı kalmayan parçalar (9.54). Desteği temelden başlayarak yayar.
func unsupported() -> Array[Piece]:
	var held: Dictionary[Vector4i, bool] = {}
	var is_growing := true
	while is_growing:
		is_growing = false
		for slot in pieces:
			if not held.has(slot) and _is_held(pieces[slot], held):
				held[slot] = true
				is_growing = true
	var loose: Array[Piece] = []
	for slot in pieces:
		if not held.has(slot):
			loose.append(pieces[slot])
	return loose


## Yuvaya bu parça konabilir mi: boş, sınırlar içinde ve tutanı var.
func accepts(kind: Kind, slot: Vector4i) -> bool:
	if pieces.has(slot) or absi(slot.x) > REACH_CELLS or absi(slot.y) > REACH_CELLS or slot.z < 0 or slot.z > 7:
		return false
	if kind == Kind.FOUNDATION:
		return slot.z == 0 and (pieces.is_empty() or [Vector4i(1, 0, 0, 0), Vector4i(-1, 0, 0, 0), Vector4i(0, 1, 0, 0), Vector4i(0, -1, 0, 0)].any(
				func(step: Vector4i) -> bool: return pieces.has(slot + step)))
	if kind == Kind.FLOOR and (slot.z == 0 or _is_stair(Vector4i(slot.x, slot.y, slot.z - 1, Side.INSIDE))):
		return false
	# Merdivenin üstü açık kalır.
	if kind == Kind.STAIR and pieces.has(Vector4i(slot.x, slot.y, slot.z + 1, Side.BASE)):
		return false
	return Piece.supports_of(kind, slot, false).any(func(under: Vector4i) -> bool: return pieces.has(under))


## Karakterin baktığı yerde bu türden parçanın gireceği yuva. Sunucu da istemcinin önizlemesi de bunu kullanır.
func slot_ahead(s: FighterState, kind: Kind) -> Vector4i:
	var feet := to_local(s.position)
	var ahead := to_local(s.position + s.forward() * 1.7)
	var level := clampi(roundi(feet.y / Piece.LEVEL), 0, 7)
	var cell := Vector2i(roundi(ahead.x / Piece.CELL), roundi(ahead.z / Piece.CELL))
	match kind:
		Kind.FOUNDATION:
			return Vector4i(cell.x, cell.y, 0, Side.BASE)
		Kind.FLOOR:
			return Vector4i(cell.x, cell.y, level + 1, Side.BASE)
		Kind.PILLAR:
			return Vector4i(floori(ahead.x / Piece.CELL + 1.0), floori(ahead.z / Piece.CELL + 1.0), level, Side.CORNER)
		Kind.WALL, Kind.GATE, Kind.PLATE:
			var edge := _nearest_edge(ahead, level)
			if kind == Kind.PLATE:
				edge.w = Side.PLATE_NORTH if edge.w == Side.NORTH else Side.PLATE_WEST
			return edge
	return Vector4i(cell.x, cell.y, level, Side.INSIDE)


## En yakın kenar; iki yanından birinde taban olan öncelikli.
func _nearest_edge(ahead: Vector3, level: int) -> Vector4i:
	var x := roundi(ahead.x / Piece.CELL)
	var z := roundi(ahead.z / Piece.CELL)
	var best := Vector4i(x, z, level, Side.NORTH)
	var best_distance := INF
	for edge: Vector4i in [best, Vector4i(x, z + 1, level, Side.NORTH), Vector4i(x, z, level, Side.WEST), Vector4i(x + 1, z, level, Side.WEST)]:
		var spot := Piece.place_of(edge)
		var distance := Vector2(spot.x - ahead.x, spot.z - ahead.z).length()
		if not Piece.supports_of(Kind.WALL, edge, false).any(func(under: Vector4i) -> bool: return pieces.has(under)):
			distance += 10.0
		if distance < best_distance:
			best = edge
			best_distance = distance
	return best


## Karakterin önündeki, uygun parçalardan en yakını; yoksa null.
func piece_ahead(s: FighterState, reach: float, fits: Callable) -> Piece:
	var from := s.position + s.forward() * 0.8 + Vector3.UP
	var best: Piece = null
	for slot in pieces:
		var piece := pieces[slot]
		if not fits.call(piece):
			continue
		var distance := distance_to(piece, from)
		if distance < reach:
			reach = distance
			best = piece
	return best


## Noktanın parçanın yüzeyine uzaklığı.
func distance_to(piece: Piece, point: Vector3) -> float:
	var local := to_local(point)
	var nearest := INF
	var shape := piece.shape()
	if shape.is_empty():
		return local.distance_to(Piece.place_of(piece.slot) + Vector3.UP)
	for box in shape:
		var half: Vector3 = box[1] * 0.5
		nearest = minf(nearest, local.distance_to(local.clamp(box[0] - half, box[0] + half)))
	return nearest


func add(piece: Piece, arena: CombatArena) -> void:
	pieces[piece.slot] = piece
	raise(piece, arena)
	revision += 1


func remove(piece: Piece, arena: CombatArena) -> void:
	lower(piece, arena)
	pieces.erase(piece.slot)
	revision += 1


func raise(piece: Piece, arena: CombatArena) -> void:
	lower(piece, arena)
	for part in piece.shape():
		var box := arena.add_box(to_world(part[0]), part[1], yaw, "piece")
		box.owner = piece
		piece.boxes.append(box)


func lower(piece: Piece, arena: CombatArena) -> void:
	for box in piece.boxes:
		arena.remove_box(box)
	piece.boxes.clear()


func add_rubble(one: Rubble, arena: CombatArena) -> void:
	one.box = arena.add_box(one.position + Vector3.UP * 0.4, Vector3(2.0, 0.9, 1.1), one.yaw, "piece")
	rubble.append(one)
	revision += 1


func remove_rubble(one: Rubble, arena: CombatArena) -> void:
	arena.remove_box(one.box)
	rubble.erase(one)
	revision += 1


## Bütün kutularını alandan kaldırır.
func vanish(arena: CombatArena) -> void:
	for slot in pieces:
		lower(pieces[slot], arena)
	for one in rubble:
		arena.remove_box(one.box)


func find(kind: Kind) -> Piece:
	for slot in pieces:
		if pieces[slot].kind == kind:
			return pieces[slot]
	return null


func is_plated(slot: Vector4i) -> bool:
	return pieces.has(plate_of(slot))


static func plate_of(slot: Vector4i) -> Vector4i:
	return Vector4i(slot.x, slot.y, slot.z, Side.PLATE_NORTH if slot.w == Side.NORTH else Side.PLATE_WEST)


func _is_stair(slot: Vector4i) -> bool:
	return pieces.has(slot) and pieces[slot].kind == Kind.STAIR


func _is_held(piece: Piece, held: Dictionary[Vector4i, bool]) -> bool:
	return piece.kind == Kind.FOUNDATION or Piece.supports_of(piece.kind, piece.slot, is_plated(piece.slot)).any(
			func(under: Vector4i) -> bool: return held.has(under))
