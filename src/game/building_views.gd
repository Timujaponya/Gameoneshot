class_name BuildingViews
extends Node3D
## Oyuncu yapıları (B15): parçalar, gözle görülen hasarları (9.55) ve enkaz (9.53). Modeller geçici şekildir (ASSETS_TODO.md).

const COLORS: Array[Color] = [Color(0.27, 0.2, 0.13), Color(0.34, 0.34, 0.35), Color(0.36, 0.38, 0.42)]
const CHAR := Color(0.07, 0.06, 0.055)
const CRACK := Color(0.05, 0.045, 0.04)
const CLOTH := Color(0.42, 0.12, 0.1)
const CLOTH_ENEMY := Color(0.2, 0.24, 0.34)
const CLOTH_OLD := Color(0.26, 0.25, 0.22)

var _views: Dictionary[int, Node3D] = {}
var _materials: Dictionary[Color, StandardMaterial3D] = {}


func clear() -> void:
	for id: int in _views.keys():
		_views[id].queue_free()
	_views.clear()


func show_building(id: int, buildings: Buildings) -> void:
	if _views.has(id):
		_views[id].queue_free()
		_views.erase(id)
	if not buildings.all.has(id):
		return
	var building: Building = buildings.all[id]
	var root := Node3D.new()
	add_child(root)
	_views[id] = root
	root.position = building.origin
	root.rotation.y = building.yaw
	for slot in building.pieces:
		_add_piece(root, building, building.pieces[slot])
	for one in building.rubble:
		_add_rubble(root, building, one)


func _add_piece(root: Node3D, building: Building, piece: Piece) -> void:
	var color := COLORS[piece.stuff].lerp(CHAR, 0.8 if piece.is_charred() else 0.0)
	var at := Piece.place_of(piece.slot)
	var shape := piece.shape()
	if piece.kind == Piece.Kind.GATE and piece.is_open:
		_add_open_gate(root, piece, color)
		return
	# Komşu parçalar tek renk kütle olmasın.
	var shade := 0.05 * (posmod(piece.slot.x * 7 + piece.slot.y * 5 + piece.slot.z * 3, 4) - 1.5)
	color = color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	for part in shape:
		_add(root, part[1], part[0], color)
	match piece.kind:
		Piece.Kind.WALL:
			_add_lines(root, shape[0], piece.stuff, color.darkened(0.3))
		Piece.Kind.GATE:
			for height: float in [0.6, 2.0]:
				_add(root, shape[0][1] * Vector3(1, 0.06, 1) + _thin(shape[0][1]) * 0.08, at + Vector3.UP * height, COLORS[2])
		Piece.Kind.CHEST:
			_add(root, shape[0][1] * Vector3(1.04, 0.12, 1.04), at + Vector3.UP * 0.5, COLORS[2] if not piece.is_forced else CRACK)
		Piece.Kind.BANNER:
			_add(root, Vector3(0.95, 1.3, 0.05), at + Vector3(0.52, 2.2, 0),
					CLOTH_OLD if building.is_abandoned else (CLOTH if building.is_mine else CLOTH_ENEMY))
		Piece.Kind.WORKSHOP:
			_add(root, Vector3(0.5, 0.3, 0.3), at + Vector3.UP * 1.15, COLORS[2])
	if piece.is_burning and not shape.is_empty():
		# Merdivenin alevi orta basamaktadır.
		var part: Array = shape[shape.size() / 2]
		root.add_child(Blaze.over(part[0], part[1], (piece.slot.x + piece.slot.y + piece.slot.w) % 2 == 0))
	if piece.band() > 0 and not shape.is_empty():
		_add_cracks(root, shape[0], piece)


## Taşın sıraları ya da ahşabın dikmeleri.
func _add_lines(root: Node3D, part: Array, stuff: Piece.Stuff, color: Color) -> void:
	var size: Vector3 = part[1]
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	for i in 4:
		if stuff == Piece.Stuff.STONE:
			_add(root, Vector3(size.x, 0.05, size.z) + _thin(size) * 0.03, part[0] + Vector3.UP * (i * 0.6 - 0.9), color)
		else:
			_add(root, Vector3(0.05, size.y, 0.05) + _thin(size) * 0.3, part[0] + along * (i * 0.75 - 1.1), color)


## Çatlak hasarı, çökme yakınlığını eğik ve daha çok çatlak gösterir (9.55).
func _add_cracks(root: Node3D, part: Array, piece: Piece) -> void:
	var size: Vector3 = part[1]
	var is_flat := size.y < 0.5
	for i in 3 if piece.band() == 1 else 7:
		var at := Vector3(fposmod(i * 0.37 + 0.15, 1.0) - 0.5, fposmod(i * 0.61 + 0.2, 1.0) - 0.5, fposmod(i * 0.43 + 0.3, 1.0) - 0.5) * size * 0.75
		var crack: MeshInstance3D
		if is_flat:
			at.y = size.y * 0.5
			crack = _add(root, Vector3(1.1, 0.04, 0.09), part[0] + at, CRACK)
			crack.rotation.y = i * 1.1
		elif size.x > size.z:
			at.z = 0.0
			crack = _add(root, Vector3(0.09, 0.9, size.z + 0.08), part[0] + at, CRACK)
			crack.rotation.z = 0.5 * (1 if i % 2 == 0 else -1) + i * 0.2
		else:
			at.x = 0.0
			crack = _add(root, Vector3(size.x + 0.08, 0.9, 0.09), part[0] + at, CRACK)
			crack.rotation.x = 0.5 * (1 if i % 2 == 0 else -1) + i * 0.2
		crack.scale.y = minf(1.0, size.y / 1.2)


## Açık kapı kenarına yaslanır.
func _add_open_gate(root: Node3D, piece: Piece, color: Color) -> void:
	var at := Piece.place_of(piece.slot) + Vector3.UP * 1.3
	if piece.slot.w == Piece.Side.WEST:
		_add(root, Vector3(1.4, 2.6, 0.12), at + Vector3(0.7, 0, -1.4), color)
	else:
		_add(root, Vector3(0.12, 2.6, 1.4), at + Vector3(-1.4, 0, 0.7), color)


func _add_rubble(root: Node3D, building: Building, one: Building.Rubble) -> void:
	var at := building.to_local(one.position)
	for i in 6:
		var chunk := _add(root, Vector3(0.9 - i * 0.07, 0.42, 0.55), at + Vector3(cos(i * 2.1) * 0.55, 0.2 + 0.09 * i, sin(i * 2.1) * 0.35)
				.rotated(Vector3.UP, one.yaw - building.yaw), COLORS[one.stuff].darkened(0.06 * i))
		chunk.rotation = Vector3(0.3 * sin(i * 1.7), one.yaw - building.yaw + i * 0.9, 0.35 * cos(i * 2.3))


## Kutunun ince ekseni yönünde birim vektör.
static func _thin(size: Vector3) -> Vector3:
	return Vector3.BACK if size.x > size.z else Vector3.RIGHT


func _add(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	part.material_override = _materials[color]
	part.position = at
	root.add_child(part)
	return part
