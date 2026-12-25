class_name ObjectViews
extends Node3D
## Yerde duran eşya ve cesetler (B10, 4.1-2). Durum istemciden okunur.

const TINTS: Dictionary[int, Color] = {
	ItemDef.Slot.NONE: Color(0.62, 0.56, 0.45), ItemDef.Slot.WEAPON: Color(0.62, 0.66, 0.7),
}

const POTION := preload("res://assets/models/prop_potion.glb")
const ORE := preload("res://assets/models/prop_ore.glb")
const ARROW := preload("res://assets/models/wpn_arrow.glb")
const BOLT := preload("res://assets/models/wpn_bolt.glb")
## Model ve ölçeği; gerçek boyuyla yukarıdaki kameradan seçilmeyenler büyütülür. Sonrası boyanan malzeme ve rengi.
const PROPS: Dictionary[String, Array] = {
	"bandage": [preload("res://assets/models/prop_bandage.glb"), 2.0],
	"essence_shard": [preload("res://assets/models/prop_essence_shard.glb"), 2.0],
	"small_potion": [POTION, 2.0], "large_potion": [POTION, 2.6],
	"stamina_tonic": [POTION, 2.0, "mat_liquid", Color(0.3, 0.5, 0.2)],
	"iron_ingot": [preload("res://assets/models/prop_ingot.glb"), 2.0],
	"iron_ore": [ORE, 2.0], "stone": [ORE, 2.0, "mat_ore", Color(0.36, 0.37, 0.38)],
	"hide": [preload("res://assets/models/prop_hide.glb"), 1.4],
	"wood": [preload("res://assets/models/prop_timber.glb"), 0.6],
	"iron_axe": [preload("res://assets/models/wpn_axe_iron.glb"), 1.0],
	"iron_pickaxe": [preload("res://assets/models/wpn_pickaxe_iron.glb"), 1.0],
	"wood_arrow": [ARROW, 1.2], "iron_arrow": [ARROW, 1.2], "ember_arrow": [ARROW, 1.2, "mat_tip", Color(0.85, 0.35, 0.1)],
	"iron_bolt": [BOLT, 1.6], "venom_bolt": [BOLT, 1.6, "mat_tip", Color(0.35, 0.6, 0.15)],
	"herb": [preload("res://assets/models/prop_herb.glb"), 0.7], "barley": [preload("res://assets/models/prop_barley.glb"), 0.8],
	"warm_broth": [preload("res://assets/models/prop_broth.glb"), 1.0], "mint_water": [preload("res://assets/models/prop_mint_water.glb"), 0.9], "barley_soup": [preload("res://assets/models/prop_barley_soup.glb"), 1.0],
	"camp_kit": [preload("res://assets/models/prop_camp_kit.glb"), 0.9], "repair_kit": [preload("res://assets/models/prop_repair_kit.glb"), 0.9],
	"parchment": [preload("res://assets/models/prop_parchment.glb"), 0.8], "map": [preload("res://assets/models/prop_map.glb"), 0.9],
	"compass": [preload("res://assets/models/prop_compass.glb"), 0.9], "rope": [preload("res://assets/models/prop_rope.glb"), 1.0],
	"bridge": [preload("res://assets/models/prop_bridge_folded.glb"), 1.0], "trail_kit": [preload("res://assets/models/prop_trail_kit.glb"), 0.9],
	"strong_tonic": [POTION, 2.0, "mat_liquid", Color(0.2, 0.42, 0.62)], "fish_stew": [preload("res://assets/models/prop_broth.glb"), 1.0],
	"sword_plan": [preload("res://assets/models/prop_map.glb"), 0.9], "warden_plan": [preload("res://assets/models/prop_map.glb"), 0.9],
	"ward_seal": [preload("res://assets/models/prop_ward_seal.glb"), 1.2],
	"dungeon_essence": [preload("res://assets/models/prop_dungeon_essence.glb"), 1.2], "legend_essence": [preload("res://assets/models/prop_legend_essence.glb"), 1.2],
	"meat": [preload("res://assets/models/prop_meat.glb"), 1.0], "grilled_meat": [preload("res://assets/models/prop_grilled_meat.glb"), 0.9],
	"fish": [preload("res://assets/models/prop_fish.glb"), 1.0], "beast_heart": [preload("res://assets/models/prop_beast_heart.glb"), 0.8],
	"moon_scale": [preload("res://assets/models/prop_moon_scale.glb"), 1.0],
	"hunting_knife": [preload("res://assets/models/wpn_hunting_knife.glb"), 1.5], "fishing_rod": [preload("res://assets/models/wpn_fishing_rod.glb"), 0.6],
	# Araç takımları küçük birer örneğiyle tanınır.
	"ballista_kit": [preload("res://assets/models/prop_ballista.glb"), 0.4], "catapult_part": [preload("res://assets/models/prop_catapult.glb"), 0.3],
	"ram_part": [preload("res://assets/models/prop_ram.glb"), 0.28], "tower_part": [preload("res://assets/models/prop_siege_tower.glb"), 0.22],
	"wagon_kit": [preload("res://assets/models/prop_wagon.glb"), 0.24], "siege_bolt": [preload("res://assets/models/prop_siege_bolt.glb"), 0.7],
}
## Işıyan malzemesi olan eşyalar.
const GLOWING: Array[String] = ["ward_seal", "dungeon_essence", "legend_essence", "moon_scale"]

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
			# Sürüklenen ceset yer değiştirir (B9 Ceset).
			_views[id].position = _views[id].position.lerp(object.position, 1.0 - exp(-12.0 * delta))
			_views[id].rotation.y = object.yaw
			var body: FighterState = bodies.get(object.owner_id)
			_views[id].visible = body == null or not body.is_dead()
			_views[id].get_node("Glint").visible = not object.items.is_empty()
		else:
			_views[id].get_node("Glint").rotation.y = _time * 1.2 if object.kind == WorldObject.Kind.ITEM else float(id)


func _build(object: WorldObject) -> Node3D:
	var root := Node3D.new()
	if object.kind == WorldObject.Kind.CORPSE:
		root.add_child(_lying_body(not Census.is_player(object.owner_id)))
	var glint := Node3D.new()
	glint.name = "Glint"
	root.add_child(glint)
	var def: ItemDef = object.items[0].def if not object.items.is_empty() else null
	if object.kind != WorldObject.Kind.CORPSE and def:
		_build_item(glint, def)
	LookPaint.dress(root)
	if object.kind == WorldObject.Kind.PROP:
		return root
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
	FighterView.hang_arms(model)
	BodyMotion.lay_out(model.get_node("Body"))
	model.rotation.x = PI / 2
	model.position.y = 0.14
	return model


func _build_item(parent: Node3D, def: ItemDef) -> void:
	var model := model_of(def)
	if model:
		parent.add_child(model)
		return
	var tint: Color = TINTS.get(def.slot, Color(0.4, 0.42, 0.45) if def.material == "plate" else Color(0.4, 0.27, 0.17))
	var size := Vector3(0.3, 0.14, 0.3)
	_add(parent, _box(size), Vector3(0, 0.1 + size.y * 0.5, 0), tint)


## Eşyanın modeli; kuşanılan parçanınki takımından alınır.
static func model_of(def: ItemDef) -> Node3D:
	if PROPS.has(def.key):
		var entry: Array = PROPS[def.key]
		var prop: Node3D = (entry[0] as PackedScene).instantiate()
		prop.scale = Vector3.ONE * float(entry[1])
		if entry.size() > 2:
			ModelPaint.paint(prop, entry[2], entry[3])
		if def.key in GLOWING:
			ModelPaint.light_up(prop, "mat_glow", 0.6)
		if entry[0] == ARROW or entry[0] == BOLT or def.key == "siege_bolt":
			prop.position.y = 0.06
		elif def.tool != "":
			# Ağzı yana gelecek biçimde yatırılır.
			prop.transform = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.06, 0.42 if def.tool == Fishing.TOOL else 0.2))
		return prop
	if def.weapon == "bow":
		var bow := WeaponProps.bow()
		bow.transform = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.1, 0))
		return bow
	if def.slot == ItemDef.Slot.WEAPON:
		var weapon := WeaponProps.weapon(def.weapon)
		if weapon:
			weapon.position = Vector3(0, 0.08, 0.1 if Balance.has_value("weapons.%s.small" % def.weapon) else 0.4)
		return weapon
	if def.slot < ItemDef.Slot.HEAD:
		return null
	# Kuşanılan ağın aynısı, yere indirilmiş.
	var gear: Node3D = (FighterView.PLATE_GEAR if def.material == "plate"
			else (FighterView.FUR_GEAR if def.key.begins_with("fur_") else FighterView.LEATHER_GEAR)).instantiate()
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
