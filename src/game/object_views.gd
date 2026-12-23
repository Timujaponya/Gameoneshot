class_name ObjectViews
extends Node3D
## Yerde duran eşya ve cesetler (B10, 4.1-2). Durum istemciden okunur.

const TINTS: Dictionary[int, Color] = {
	ItemDef.Slot.NONE: Color(0.62, 0.56, 0.45), ItemDef.Slot.WEAPON: Color(0.62, 0.66, 0.7),
}

var _views: Dictionary[int, Node3D] = {}
var _time := 0.0


## bodies: hâlâ ayakta çizilen bedenler; sahibinin ölü bedeni görünürken ceset ayrıca çizilmez.
func show_objects(objects: Dictionary[int, WorldObject], bodies: Dictionary[int, FighterState], delta: float) -> void:
	_time += delta
	for id: int in _views.keys():
		if not objects.has(id):
			_views[id].queue_free()
			_views.erase(id)
	for id in objects:
		var object := objects[id]
		if not _views.has(id):
			_views[id] = _build(object)
			add_child(_views[id])
			_views[id].position = object.position
			_views[id].rotation.y = object.yaw
		if object.kind == WorldObject.Kind.CORPSE:
			var body: FighterState = bodies.get(object.owner_id)
			_views[id].visible = body == null or not body.is_dead()
			_views[id].get_node("Glint").visible = not object.items.is_empty()
		else:
			_views[id].get_node("Glint").rotation.y = _time * 1.2


func _build(object: WorldObject) -> Node3D:
	var root := Node3D.new()
	if object.kind == WorldObject.Kind.CORPSE:
		var cloth := Color(0.17, 0.16, 0.15)
		var torso := CapsuleMesh.new()
		torso.radius = 0.24
		torso.height = 1.0
		_add(root, torso, Vector3(0, 0.2, 0), cloth).rotation.x = PI / 2
		for side: float in [-1.0, 1.0]:
			var leg := CapsuleMesh.new()
			leg.radius = 0.1
			leg.height = 0.85
			_add(root, leg, Vector3(0.14 * side, 0.12, 0.8), cloth).rotation = Vector3(PI / 2, 0.15 * side, 0)
		var head := SphereMesh.new()
		head.radius = 0.15
		head.height = 0.3
		_add(root, head, Vector3(0, 0.17, -0.68), Color(0.42, 0.36, 0.32))
	var glint := Node3D.new()
	glint.name = "Glint"
	root.add_child(glint)
	var def: ItemDef = object.items[0].def if not object.items.is_empty() else null
	if object.kind == WorldObject.Kind.ITEM and def:
		_build_item(glint, def)
	# Ganimet karanlıkta seçilsin: altın tonu değerli eşyaya ayrılmış nadir vurgudur (B20).
	var beam := CylinderMesh.new()
	beam.top_radius = 0.0
	beam.bottom_radius = 0.07
	beam.height = 1.3
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color(0.8, 0.6, 0.25, 0.35)
	_add(glint, beam, Vector3(0, 0.85, 0), Color.WHITE).material_override = shine
	return root


func _build_item(parent: Node3D, def: ItemDef) -> void:
	var tint: Color = TINTS.get(def.slot, Color(0.4, 0.42, 0.45) if def.material == "plate" else Color(0.4, 0.27, 0.17))
	var size := Vector3(0.3, 0.14, 0.3)
	match def.slot:
		ItemDef.Slot.WEAPON:
			size = Vector3(0.08, 0.05, 1.1 if def.weapon == "longsword" else 1.5)
			_add(parent, _box(Vector3(0.3, 0.06, 0.06)), Vector3(0, 0.12, size.z * 0.3), Color(0.35, 0.25, 0.14))
		ItemDef.Slot.HEAD:
			size = Vector3(0.28, 0.3, 0.3)
		ItemDef.Slot.TORSO:
			size = Vector3(0.5, 0.2, 0.55)
	_add(parent, _box(size), Vector3(0, 0.1 + size.y * 0.5, 0), tint)


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
