extends Node
## Çanta simgelerini eşyaların oyundaki modellerinden çizer: assets/icons/item_<anahtar>.png, kare başına 64 px.
## Model ya da ızgara boyu değişince yeniden çalıştırılır: tools/bake_item_icons.sh

const CELL := 64
const MARGIN := 5
const SHOT := 768
## Duruşu genel kuraldan ayrılanlar: modelin dönüşü, derece.
const POSES: Dictionary[String, Vector3] = {
	"throwing_axe": Vector3(90, 0, 90), "parchment": Vector3(70, 0, 12), "map": Vector3(70, 0, 12), "sword_plan": Vector3(70, 0, 12), "warden_plan": Vector3(70, 0, 12), "fish": Vector3(80, 0, 14), "beast_heart": Vector3(10, 180, 0), "moon_scale": Vector3(62, 0, 0), "meat": Vector3(38, 0, 18), "grilled_meat": Vector3(50, 0, 32), "mint_water": Vector3(14, 150, 0), "compass": Vector3(68, 0, 0),
	"ward_seal": Vector3(68, 0, 0), "bridge": Vector3(62, 0, 90), "wood": Vector3(62, 0, 62), "rope": Vector3(60, 0, 0),
}
## Oyunda aynı modeli paylaşanlar çantada tonuyla ayrılır.
const TONES: Dictionary[String, Color] = {"worn_": Color(0.86, 0.68, 0.55), "warden_": Color(1.4, 1.05, 0.78), "barley_": Color(1.0, 0.9, 0.6), "tempered_": Color(0.72, 0.86, 1.25), "heartwood_": Color(1.35, 0.8, 0.7),
	"scale_": Color(0.62, 0.95, 1.05), "sword_plan": Color(0.72, 0.86, 1.25), "moon_": Color(0.82, 0.85, 0.9), "fish_": Color(0.8, 0.95, 1.1)}


func _ready() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SHOT, SHOT)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	world.environment.ambient_light_energy = 0.75
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_energy = 1.7
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 0, 20)
	view.add_child(camera)
	var catalog := ItemCatalog.shared(Balance)
	for id in range(1, catalog.size() + 1):
		var def := catalog.by_id(id)
		if def == null:
			continue
		var model := ObjectViews.model_of(def)
		if model == null:
			push_error("Modeli yok: " + def.key)
			continue
		if def.weapon == "sword_shield":
			var shield := WeaponProps.shield(0.36)
			shield.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -0.25, -0.05))
			model.add_child(shield)
		var pose := Node3D.new()
		pose.add_child(model)
		pose.rotation_degrees = POSES.get(def.key, _pose_of(def))
		if def.is_ammo():
			# İnce gövde küçük karede kaybolur; çapı büyütülür.
			model.scale *= Vector3(2.6, 2.6, 1.0)
		elif def.tool == Fishing.TOOL:
			model.scale *= Vector3(2.0, 2.0, 1.0)
		view.add_child(pose)
		var bounds := _bounds(pose)
		pose.position -= bounds.get_center()
		camera.size = maxf(bounds.size.x, bounds.size.y) * 1.05
		for i in 3:
			await RenderingServer.frame_post_draw
		_save(def, view.get_texture().get_image())
		pose.free()
	get_tree().quit()


## Silahlar ve oklar yere yatık durur: tepeden bakılır, ucu yukarı gelir. Ötekiler önden, hafif yukarıdan görünür.
static func _pose_of(def: ItemDef) -> Vector3:
	if def.slot == ItemDef.Slot.WEAPON or def.tool != "" or def.key.ends_with("arrow") or def.key.ends_with("bolt"):
		return Vector3(90, 0, 0)
	if def.is_wearable():
		return Vector3(12, 205, 0)
	return Vector3(28, 215, 0)


static func _bounds(root: Node3D) -> AABB:
	var all := AABB()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree():
			continue
		var box := part.global_transform * part.get_aabb()
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all


static func _save(def: ItemDef, shot: Image) -> void:
	shot.convert(Image.FORMAT_RGBA8)
	var cut := shot.get_region(shot.get_used_rect())
	var page := def.grid * CELL
	var room := Vector2(page - Vector2i.ONE * MARGIN * 2)
	var factor := minf(room.x / cut.get_width(), room.y / cut.get_height())
	var fit := Vector2i((Vector2(cut.get_size()) * factor).max(Vector2.ONE))
	cut.resize(fit.x, fit.y, Image.INTERPOLATE_LANCZOS)
	for start in TONES:
		if def.key.begins_with(start):
			for x in fit.x:
				for y in fit.y:
					cut.set_pixel(x, y, cut.get_pixel(x, y) * TONES[start])
	var icon := Image.create_empty(page.x, page.y, false, Image.FORMAT_RGBA8)
	icon.blit_rect(cut, Rect2i(Vector2i.ZERO, fit), (page - fit) / 2)
	icon.save_png("res://assets/icons/item_%s.png" % def.key)
	print("ICON ", def.key)
