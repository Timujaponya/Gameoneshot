class_name ObjectViews
extends Node3D
## Yerde duran eşya ve cesetler (B10, 4.1-2). Durum istemciden okunur.

const TINTS: Dictionary[int, Color] = {
	ItemDef.Slot.NONE: Color(0.62, 0.56, 0.45), ItemDef.Slot.WEAPON: Color(0.62, 0.66, 0.7),
}

const PROPS: Dictionary[String, PackedScene] = {
	"bandage": preload("res://assets/models/prop_bandage.glb"),
	"essence_shard": preload("res://assets/models/prop_essence_shard.glb"),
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
		root.add_child(_lying_body(object.owner_id >= Creatures.FIRST_ID))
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


## Yere düşen savaşçıyla aynı duruş: sırtüstü, ayaklar düştüğü yerde.
static func _lying_body(is_beast: bool) -> Node3D:
	var model: Node3D = (FighterView.BEAST_MODEL if is_beast else FighterView.BODY_MODEL).instantiate()
	for part in model.find_children("Armor_*", "MeshInstance3D") + model.find_children("Shoulder_*", "MeshInstance3D"):
		part.visible = false
	for side: String in ["L", "R"]:
		var out := -1.0 if side == "L" else 1.0
		var shoulder := Vector3(0.29 * out, 1.38, 0)
		var elbow := shoulder + Vector3(0.12 * out, -0.31, 0.02)
		for limb: Array in [["UpperArm_", shoulder, elbow], ["Forearm_", elbow, elbow + Vector3(0.05 * out, -0.33, -0.04)]]:
			model.get_node(limb[0] + side).transform = Transform3D(Basis.looking_at(limb[2] - limb[1], Vector3.BACK), limb[1])
	model.rotation.x = PI / 2
	model.position.y = 0.14
	return model


func _build_item(parent: Node3D, def: ItemDef) -> void:
	var model := _model_of(def)
	if model:
		parent.add_child(model)
		return
	var tint: Color = TINTS.get(def.slot, Color(0.4, 0.42, 0.45) if def.material == "plate" else Color(0.4, 0.27, 0.17))
	var size := Vector3(0.3, 0.14, 0.3)
	_add(parent, _box(size), Vector3(0, 0.1 + size.y * 0.5, 0), tint)


## Modeli hazır eşya; ötekiler geçici kutudur (ASSETS_TODO.md).
static func _model_of(def: ItemDef) -> Node3D:
	if PROPS.has(def.key):
		var prop: Node3D = PROPS[def.key].instantiate()
		# Gerçek boyuyla yukarıdaki kameradan seçilmez.
		prop.scale = Vector3.ONE * 2.0
		return prop
	if def.slot == ItemDef.Slot.WEAPON and FighterView.WEAPONS.has(def.weapon):
		var weapon: Node3D = (FighterView.WEAPONS[def.weapon][0] as PackedScene).instantiate()
		weapon.position = Vector3(0, 0.08, 0.5)
		return weapon
	if def.weapon == "bow":
		var bow := WeaponProps.bow()
		bow.transform = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.1, 0))
		return bow
	if def.slot < ItemDef.Slot.HEAD:
		return null
	# Kuşanılan ağın aynısı, yere indirilmiş.
	var gear: Node3D = (FighterView.PLATE_GEAR if def.material == "plate" else FighterView.LEATHER_GEAR).instantiate()
	var root := Node3D.new()
	for path: String in FighterView.GEAR_PARTS[def.slot - ItemDef.Slot.HEAD]:
		var part := MeshInstance3D.new()
		part.mesh = (gear.get_node("Body").get_node(path) as MeshInstance3D).mesh
		var bounds := part.mesh.get_aabb()
		var side := -0.16 if path.ends_with("_L") else (0.16 if path.ends_with("_R") else 0.0)
		part.position = Vector3(side, 0.02, 0.0) - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
		root.add_child(part)
	gear.free()
	return root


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
