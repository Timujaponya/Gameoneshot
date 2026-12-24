class_name BuildingViews
extends Node3D
## Oyuncu yapıları (B15): parçalar, gözle görülen hasarları (9.55) ve enkaz (9.53).

## Piece.Kind sırası; altısı malzemeye göre ayrı modeldir (Piece.Stuff sırası).
const MODELS: Array[Array] = [
	[preload("res://assets/models/prop_build_foundation_wood.glb"), preload("res://assets/models/prop_build_foundation_stone.glb"), preload("res://assets/models/prop_build_foundation_metal.glb")],
	[preload("res://assets/models/prop_build_wall_wood.glb"), preload("res://assets/models/prop_build_wall_stone.glb"), preload("res://assets/models/prop_build_wall_metal.glb")],
	[preload("res://assets/models/prop_build_gate_wood.glb"), preload("res://assets/models/prop_build_gate_stone.glb"), preload("res://assets/models/prop_build_gate_metal.glb")],
	[preload("res://assets/models/prop_build_floor_wood.glb"), preload("res://assets/models/prop_build_floor_stone.glb"), preload("res://assets/models/prop_build_floor_metal.glb")],
	[preload("res://assets/models/prop_build_stair_wood.glb"), preload("res://assets/models/prop_build_stair_stone.glb"), preload("res://assets/models/prop_build_stair_metal.glb")],
	[preload("res://assets/models/prop_build_pillar_wood.glb"), preload("res://assets/models/prop_build_pillar_stone.glb"), preload("res://assets/models/prop_build_pillar_metal.glb")],
	[preload("res://assets/models/prop_build_plate.glb")],
	[preload("res://assets/models/prop_build_chest.glb")],
	[preload("res://assets/models/prop_build_banner.glb")],
	[preload("res://assets/models/prop_build_workshop.glb")],
]
const RUBBLE: Array[PackedScene] = [
	preload("res://assets/models/prop_rubble_wood.glb"),
	preload("res://assets/models/prop_rubble_stone.glb"),
	preload("res://assets/models/prop_rubble_metal.glb"),
]
const CLOTH := Color(0.42, 0.12, 0.1)
const CLOTH_ENEMY := Color(0.2, 0.24, 0.34)
const CLOTH_OLD := Color(0.26, 0.25, 0.22)

var _views: Dictionary[int, Node3D] = {}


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
	LookPaint.dress(root)


func _add_piece(root: Node3D, building: Building, piece: Piece) -> void:
	var models := MODELS[piece.kind]
	var model: Node3D = (models[piece.stuff] if models.size() > 1 else models[0]).instantiate()
	root.add_child(model)
	model.position = Piece.place_of(piece.slot)
	if piece.slot.w == Piece.Side.WEST or piece.slot.w == Piece.Side.PLATE_WEST:
		model.rotation.y = PI * 0.5
	elif piece.kind in [Piece.Kind.STAIR, Piece.Kind.CHEST, Piece.Kind.WORKSHOP]:
		model.rotation.y = piece.turn * PI * 0.5
	if piece.kind == Piece.Kind.BANNER:
		ModelPaint.paint(model, "mat_cloth", CLOTH_OLD if building.is_abandoned else (CLOTH if building.is_mine else CLOTH_ENEMY))
	else:
		# Komşu parçalar tek renk kütle olmasın.
		ModelPaint.shade(model, 0.05 * (posmod(piece.slot.x * 7 + piece.slot.y * 5 + piece.slot.z * 3, 4) - 1.5))
	if piece.kind == Piece.Kind.GATE and piece.is_open:
		(model.find_child("Leaf_L") as Node3D).rotation.y = -PI * 0.5
		(model.find_child("Leaf_R") as Node3D).rotation.y = PI * 0.5
	if piece.is_forced and piece.kind == Piece.Kind.CHEST:
		ModelPaint.paint(model, "mat_iron", Color(0.05, 0.045, 0.04))
	Wear.show_on(model, piece.band(), piece.is_charred())
	var shape := piece.shape()
	if piece.is_burning and not shape.is_empty():
		# Merdivenin alevi orta basamaktadır.
		var part: Array = shape[shape.size() / 2]
		root.add_child(Blaze.over(part[0], part[1], (piece.slot.x + piece.slot.y + piece.slot.w) % 2 == 0))


func _add_rubble(root: Node3D, building: Building, one: Building.Rubble) -> void:
	var model: Node3D = RUBBLE[one.stuff].instantiate()
	root.add_child(model)
	model.position = building.to_local(one.position)
	model.rotation.y = one.yaw - building.yaw
