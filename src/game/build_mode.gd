class_name BuildMode
extends Node3D
## İnşa kipi (B15): seçilen parça karakterin önünde saydam görünür. Yeri kurallarla aynı hesap bulur (Building.slot_ahead);
## konup konmadığına sunucu karar verir.

const FITS := Color(0.5, 0.75, 0.5, 0.4)
const BLOCKED := Color(0.8, 0.35, 0.25, 0.4)

var is_on := false:
	set(value):
		is_on = value
		visible = value

var _piece := Piece.new()
var _material := StandardMaterial3D.new()
var _boxes: Array[MeshInstance3D] = []


func _ready() -> void:
	visible = false
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func next_kind(step: int) -> void:
	_piece.kind = posmod(_piece.kind + step, Piece.KEYS.size()) as Piece.Kind
	if not Buildings.is_made_of(_piece.kind, _piece.stuff):
		next_stuff()


func next_stuff() -> void:
	for i in Piece.STUFFS.size():
		_piece.stuff = posmod(_piece.stuff + 1, Piece.STUFFS.size()) as Piece.Stuff
		if Buildings.is_made_of(_piece.kind, _piece.stuff):
			return


## Op.BUILD hedefi.
func code() -> int:
	return _piece.kind | _piece.stuff << 4


func text(buildings: Buildings, belongings: NetMessages.Belongings) -> String:
	var material := ItemCatalog.shared(Balance).by_key(Buildings.MATERIALS[_piece.stuff])
	var have := 0
	for item in belongings.bag:
		have += item.count if item.def == material else 0
	return "İnşa: %s, %s %d/%d\n[attack_light]: koy   [zoom_in], [zoom_out]: parça   [build_stuff]: malzeme   [dismantle]: önündekini sök   [toggle_build]: bitir" % [
			Piece.NAMES[_piece.kind], material.name.to_lower(), have, buildings.cost_of(_piece.kind)]


func show_ghost(me: FighterState, buildings: Buildings) -> void:
	var building := buildings.nearest(me.position, 4.0)
	var is_new := building == null
	if is_new:
		building = buildings.plan(me)
	_piece.slot = Vector4i.ZERO if is_new else building.slot_ahead(me, _piece.kind)
	_piece.turn = posmod(roundi((me.yaw - building.yaw) / (PI * 0.5)), 4)
	var fits := building.accepts(_piece.kind, _piece.slot) and (is_new or building.is_mine)
	_material.albedo_color = FITS if fits else BLOCKED
	var shape := _piece.shape()
	while _boxes.size() < shape.size():
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = _material
		add_child(part)
		_boxes.append(part)
	for i in _boxes.size():
		_boxes[i].visible = i < shape.size()
		if i < shape.size():
			_boxes[i].mesh.size = shape[i][1] * 1.02
			_boxes[i].position = building.to_world(shape[i][0])
			_boxes[i].rotation.y = building.yaw
