extends Node3D
## Referans sayfasının stüdyo kareleri: düz zeminde, ortografik ön, yan, arka ve çapraz; ayrıca ölçü ve renkler (measure.json).
## tools/ref_sheets.sh çağırır; tek başına: xvfb-run -a godot --path . res://tools/ref_sheets/studio.tscn -- --only=warden

const BACKDROP := Color("#b9bec2")
const TALL := 1500
const DETAIL := Vector2i(1260, 1500)
## Kare adı, modelin dönüşü (derece). Model -Z'ye, kamera da -Z'ye bakar.
const TURNS: Dictionary[String, float] = {"front": 180.0, "side": 90.0, "back": 0.0, "three_quarter": 145.0}
## Kolların yana açıldığı açı: gövdeden ayrı görünsün, modelin arkasını örtmesin.
const A_POSE := 0.62

var _rules: CombatRules
var _screen := SubViewport.new()
var _eye := Camera3D.new()
var _stage := Node3D.new()


func _ready() -> void:
	_rules = CombatRules.load_from(Balance)
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_screen.msaa_3d = Viewport.MSAA_4X
	add_child(_screen)
	_screen.add_child(_stage)
	_build_light()
	for asset in RefList.wanted():
		if asset.has("object"):
			await _shoot_object(asset)
		else:
			await _shoot(asset)
	get_tree().quit()


func _build_light() -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = BACKDROP
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.86, 0.9, 1.0)
	air.environment.ambient_light_energy = 0.62
	_screen.add_child(air)
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_screen.add_child(_eye)
	# Işık kamerayla sabittir; model döner, her yan aynı aydınlanır.
	for lamp: Array in [[Vector3(-42, -38, 0), 1.15, true], [Vector3(-15, 60, 0), 0.35, false], [Vector3(-30, 165, 0), 0.6, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_energy = lamp[1]
		sun.shadow_enabled = lamp[2]
		_screen.add_child(sun)


func _shoot(asset: Dictionary) -> void:
	var folder := RefList.folder_of(asset)
	var def := RefList.def_of(asset)
	var view := RefList.view_of(asset, def, _stage, true)
	# Hareket kodu işlemeden: gövde ve bacaklar modelin dosyasındaki gibi düz durur.
	view.hide_weapons()
	if view._spare_claw:
		view._spare_claw.visible = false
	_spread_arms(view)
	var box := _box_of(view)
	_write_measure(asset, def, view, box, folder)
	var around := maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) * 2.0
	_frame(around, box.end.y)
	for name in TURNS:
		view.rotation_degrees.y = TURNS[name]
		await _save(folder.path_join(name + ".png"))
	# Üst yarının yakını: yüz ve omuz.
	view.rotation_degrees.y = 155.0
	_screen.size = DETAIL
	_eye.size = box.size.y * 0.6
	if asset.rig == "quadruped":
		# Başı ortalar; gövdenin arkası kareden çıkar.
		_eye.size = maxf(box.size.y * 0.9, box.size.x * 1.2 * DETAIL.y / DETAIL.x)
		_eye.position.x = box.position.z * 0.75 * sin(deg_to_rad(155.0))
	_eye.position.y = box.end.y - _eye.size * 0.46
	await _save(folder.path_join("detail.png"))
	view.rotation = Vector3.ZERO
	_export(view, folder.path_join("model.glb"))
	view.free()
	await _shoot_scale(asset, def, box, folder)


## Yanında oyuncunun gölgesi ve metre çizgileri, dövüş duruşunda.
func _shoot_scale(asset: Dictionary, def: FighterDef, box: AABB, folder: String) -> void:
	var view := RefList.view_of(asset, def, _stage, true)
	RefList.stand(view, def, _rules, Vector3.ZERO, deg_to_rad(150.0))
	var posed := _box_of(view)
	await _save_beside(posed, box.end.y, folder)
	view.free()


## Modelin solunda oyuncunun gölgesi, arkasında metre çizgileri; scale.png.
func _save_beside(posed: AABB, tall: float, folder: String) -> void:
	var human_def := FighterDef.load_from(Balance, "player")
	var human := FighterView.for_name("player", RefList.CLOAK)
	_stage.add_child(human)
	human.setup(human_def)
	human.hide_weapons()
	var x := posed.position.x - 0.75
	human.position.x = x
	human.rotation.y = PI
	_spread_arms(human)
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.albedo_color = Color("#6d757b")
	for part: MeshInstance3D in human.find_children("*", "MeshInstance3D", true, false):
		part.material_override = flat
	var right := posed.end.x + 0.3
	var top := maxf(maxf(posed.end.y, tall), 2.2)
	var marks := Node3D.new()
	_stage.add_child(marks)
	# Yazı, kare ne kadar geniş olursa olsun aynı boyda okunur.
	var big := maxf(top, (right - x + 1.15) * 0.62) / 2.2
	# Büyük yazı gölgenin üstüne binmesin.
	var left := x - 0.55 - 0.6 * big
	for half in int((top - 0.12) * 2.0) + 1:
		var line := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(right - left, 0.012 if half % 2 == 0 else 0.005, 0.01)
		bar.material = flat
		line.mesh = bar
		line.position = Vector3((left + right) * 0.5, half * 0.5, -6.0)
		marks.add_child(line)
		if half % 2 == 0:
			var label := Label3D.new()
			label.text = "%d m" % (half / 2)
			label.modulate = Color("#2b3135")
			label.outline_size = 0
			label.font_size = 64
			label.pixel_size = 0.0024 * big
			label.position = Vector3(left + 0.16 * big, half * 0.5 + 0.09 * big, -5.9)
			marks.add_child(label)
	_frame(right - left, top)
	_eye.position.x = (left + right) * 0.5
	await _save(folder.path_join("scale.png"))
	for one: Node in [human, marks]:
		one.free()


## Silah dik durur (yassı yüzü öne), yapı yerde. Bütün kareler aynı ölçektedir.
func _shoot_object(asset: Dictionary) -> void:
	var folder := RefList.folder_of(asset)
	var parts: Array[String] = []
	var model := RefObject.build(asset, parts)
	var turner := Node3D.new()
	var mover := Node3D.new()
	turner.add_child(mover)
	mover.add_child(model)
	_stage.add_child(turner)
	var stand: Array = asset.get("stand", [0, 0, 0])
	model.basis = Basis.from_euler(Vector3(deg_to_rad(stand[0]), deg_to_rad(stand[1]), deg_to_rad(stand[2])))
	var meshes := RefObject.meshes(model)
	# Dizilen yapının sıfırın altı toprağa gömülür: kareler onu gizler, GLB'de durur.
	var is_sunk: bool = asset.object.has("town")
	if is_sunk:
		var earth := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(34, 6, 24)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = BACKDROP
		slab.material = paint
		earth.mesh = slab
		earth.position.y = -3.01
		earth.name = MeshKit.SHADE
		mover.add_child(earth)
	_write_object(asset, meshes, parts, folder)
	var front := float(asset.get("front", 0))
	# Yapıya yukarıdan da bakılır; silaha bakılmaz.
	var tilt: float = 0.0 if asset.rig == "weapon" else 25.0
	var turns: Dictionary[String, Basis] = {
		"front": Basis(Vector3.UP, deg_to_rad(front)),
		"side": Basis(Vector3.UP, deg_to_rad(front - 90.0)),
		"back": Basis(Vector3.UP, deg_to_rad(front + 180.0)),
		"three_quarter": Basis(Vector3.RIGHT, deg_to_rad(tilt)) * Basis(Vector3.UP, deg_to_rad(front - 35.0)),
	}
	var around := 0.0
	var tall := 0.0
	var boxes: Dictionary[String, AABB] = {}
	for name in turns:
		turner.basis = turns[name]
		mover.position = Vector3.ZERO
		boxes[name] = _seen(meshes, mover, is_sunk)
		around = maxf(around, maxf(boxes[name].size.x, 0.4))
		tall = maxf(tall, boxes[name].size.y)
	_frame(around, tall)
	for name in turns:
		turner.basis = turns[name]
		var box: AABB = boxes[name]
		# Ortalanır ve yere oturtulur; dönüş turner'da olduğundan kayma ekran eksenindedir.
		turner.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
		await _save(folder.path_join(name + ".png"))
	turner.basis = turns.three_quarter
	var close: AABB = boxes.three_quarter
	turner.position = -Vector3(close.get_center().x, close.position.y, close.get_center().z)
	_screen.size = DETAIL
	_eye.size = maxf(close.size.y * float(asset.get("zoom", 0.55)), 0.3)
	_eye.position = Vector3(0, close.size.y * float(asset.get("focus", 0.35)), 20.0)
	await _save(folder.path_join("detail.png"))
	turner.transform = Transform3D.IDENTITY
	_export_meshes(meshes, folder.path_join("model.glb"))
	turner.basis = Basis(Vector3.UP, deg_to_rad(front - 25.0))
	var posed := _seen(meshes, mover, is_sunk)
	turner.position = -Vector3(posed.get_center().x, posed.position.y, posed.get_center().z)
	await _save_beside(_seen(meshes, mover, is_sunk), posed.size.y, folder)
	turner.free()


## Karede görünen kutu: modelin kendi sıfırının altı (gömülü kısım) sayılmaz; eğik bakışta da doğrudur.
func _seen(meshes: Array[MeshInstance3D], ground: Node3D, is_sunk: bool) -> AABB:
	if not is_sunk:
		return RefObject.box_of(meshes)
	var to_ground := ground.global_transform.affine_inverse()
	var box := AABB()
	var is_first := true
	for part in meshes:
		for corner in part.mesh.get_faces():
			var local := to_ground * (part.global_transform * corner)
			local.y = maxf(local.y, 0.0)
			var at := ground.global_transform * local
			if is_first:
				box = AABB(at, Vector3.ZERO)
				is_first = false
			box = box.expand(at)
	return box


func _write_object(asset: Dictionary, meshes: Array[MeshInstance3D], parts: Array[String], folder: String) -> void:
	var box := RefObject.box_of(meshes)
	if asset.object.has("town"):
		box.size.y = box.end.y
		box.position.y = 0.0
	var list: Array[Dictionary] = []
	for name in parts:
		var holder := RefObject.build({"object": {"glb": name}})
		_stage.add_child(holder)
		var found := RefObject.meshes(holder)
		var size := RefObject.box_of(found).size
		list.append({"name": name, "width": size.x, "height": size.y, "depth": size.z, "triangles": RefObject.triangles_of(found)})
		holder.free()
	var colors := _colors_of(meshes)
	var report := {"id": asset.id, "scale": 1.0, "height": box.size.y, "width": box.size.x, "depth": box.size.z,
		"file_height": box.size.y, "file_width": box.size.x, "file_depth": box.size.z, "weapon": "",
		"triangles": RefObject.triangles_of(meshes), "colors": colors.shown, "textured": colors.textured, "parts": list}
	FileAccess.open(folder.path_join("measure.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))


## Kurulu nesnenin GLB'si. Köşe rengi atılır: oyunda ton bilgisidir, başka programda modeli boyar.
func _export_meshes(meshes: Array[MeshInstance3D], path: String) -> void:
	var root := Node3D.new()
	root.name = "Reference"
	for part in meshes:
		var mesh := ArrayMesh.new()
		for i in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			arrays[Mesh.ARRAY_COLOR] = null
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(i, part.get_active_material(i))
		var copy := MeshInstance3D.new()
		copy.name = part.name
		copy.mesh = mesh
		copy.transform = part.global_transform
		root.add_child(copy)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_scene(root, state) != OK or document.write_to_filesystem(state, path) != OK:
		push_error("Yazılamadı: " + path)
	root.free()


func _frame(wide: float, tall: float) -> void:
	_eye.size = tall * 1.1
	_eye.position = Vector3(0, tall * 0.5, 20.0)
	_screen.size = Vector2i(clampi(int(wide * 1.12 / _eye.size * TALL), 1000, 2600), TALL)
	# Çok geniş modelde yükseklik değil genişlik sınırlar.
	_eye.size = maxf(_eye.size, wide * 1.08 * TALL / _screen.size.x)


func _save(path: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	_screen.get_texture().get_image().save_png(path)
	print(path)


## Oyunun kolu iki sert parçadır; omuzdan aşağı ve yana düz indirilir.
func _spread_arms(view: FighterView) -> void:
	for i in view._model_arms.size():
		var side := -1.0 if i == 0 else 1.0
		var shoulder := view._motion.shoulder(side)
		var way := Vector3(sin(A_POSE) * side, -cos(A_POSE), -0.04).normalized()
		view._aim_bone(view._model_arms[i][0], shoulder, shoulder + way, 1.0)
		view._aim_bone(view._model_arms[i][1], shoulder + way * FighterView.ARM_PART, shoulder + way, 1.0)


## Takımıyla kurulu, kolları açık beden; 3D programında çevirip bakmak için. Ölçüsü dosyanınkidir, oyunun büyütmesi yoktur.
func _export(view: FighterView, path: String) -> void:
	var root := Node3D.new()
	root.name = "Reference"
	for part in _parts_of(view):
		var copy := MeshInstance3D.new()
		copy.name = part.name
		copy.mesh = part.mesh.duplicate()
		for i in copy.mesh.get_surface_count():
			copy.mesh.surface_set_material(i, part.get_active_material(i))
		copy.transform = Transform3D(Basis.from_scale(Vector3.ONE / view.scale)) * part.global_transform
		root.add_child(copy)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_scene(root, state) != OK or document.write_to_filesystem(state, path) != OK:
		push_error("Yazılamadı: " + path)
	root.free()


func _parts_of(view: FighterView) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	for part: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		if part.mesh and part.is_visible_in_tree() and part != view._trail:
			parts.append(part)
	return parts


func _box_of(view: FighterView) -> AABB:
	var box := AABB()
	var is_first := true
	for part in _parts_of(view):
		for corner in part.mesh.get_faces():
			var at := part.global_transform * corner
			if is_first:
				box = AABB(at, Vector3.ZERO)
				is_first = false
			box = box.expand(at)
	return box


## Yüzeyin renklere payı ve üçgen sayısı. Dokulu malzemenin rengi sayılmaz.
func _colors_of(parts: Array[MeshInstance3D]) -> Dictionary:
	var triangles := 0
	var colors: Dictionary[String, Dictionary] = {}
	var whole := 0.0
	var textured := false
	for part in parts:
		for i in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			var area := 0.0
			for at in range(0, order.size(), 3):
				area += (points[order[at + 1]] - points[order[at]]).cross(points[order[at + 2]] - points[order[at]]).length()
			triangles += order.size() / 3
			var material := part.get_active_material(i) as StandardMaterial3D
			if material.albedo_texture:
				textured = true
				continue
			whole += area
			var hex := "#" + material.albedo_color.to_html(false)
			if not colors.has(hex):
				colors[hex] = {"hex": hex, "area": 0.0, "metal": material.metallic, "rough": material.roughness, "names": []}
			colors[hex].area += area
			var name := material.resource_name.trim_prefix("mat_")
			if name and name not in colors[hex].names:
				colors[hex].names.append(name)
	var shown := colors.values()
	for one: Dictionary in shown:
		one.area = snappedf(one.area / whole, 0.001)
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.area > b.area)
	return {"shown": shown, "triangles": triangles, "textured": textured}


## Oyundaki boy, üçgen sayısı ve renklerin yüzeydeki payı. Silah sayılmaz.
func _write_measure(asset: Dictionary, def: FighterDef, view: FighterView, box: AABB, folder: String) -> void:
	var colors := _colors_of(_parts_of(view))
	var size := view.scale.x
	var report := {"id": asset.id, "scale": size, "height": box.end.y, "width": box.size.x, "depth": box.size.z,
		"file_height": box.end.y / size, "file_width": box.size.x / size, "file_depth": box.size.z / size,
		"triangles": colors.triangles, "colors": colors.shown, "weapon": def.weapon, "blade": def.blade_length}
	FileAccess.open(folder.path_join("measure.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
