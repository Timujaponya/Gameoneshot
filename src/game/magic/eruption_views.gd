class_name EruptionViews
extends Node3D
## Yerden kabaran yeteneklerin (AbilityDef.erupts) çıkardığı kök, buz ve taş: fırlar, bir an durur, geri çöker.
## Ne çizileceği data/look/effects.json'dan, yeri ve yarıçapı kuralın olayından gelir.

const RISE_S := 0.1
const LIFE_S := 1.1
const SINK_S := 0.45

static var _meshes: Dictionary[String, Mesh] = {}

var _alive: Array[Node3D] = []


func erupt(key: String, at: Vector3, radius: float, arena: CombatArena) -> void:
	var entry: Dictionary = LookBook.section("effects", "eruptions").get(key, {})
	if entry.is_empty():
		return
	var root := Node3D.new()
	add_child(root)
	root.position = at
	var count: int = entry["count"]
	# Yer rastgele değil: aynı kabarma her istemcide aynı görünür.
	var turn := at.x * 2.7 + at.z * 4.1
	for i in count:
		var angle := turn + i * TAU / count
		var away := Vector3(sin(angle), 0, cos(angle)) * radius * (0.3 + 0.35 * (i % 2))
		var piece := _piece(entry, 0.75 + 0.25 * ((i * 2) % 3))
		var stand := Node3D.new()
		root.add_child(stand)
		stand.position = away
		if arena:
			stand.position.y = arena.ground_height(at + away) - at.y
		stand.basis = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(entry.get("lean", 0.0)))
		stand.add_child(piece)
	LookPaint.dress(root)
	root.set_meta(&"height", entry["height"])
	root.set_meta(&"age", 0.0)
	_alive.append(root)
	_place(root)


func age(delta: float) -> void:
	for root: Node3D in _alive.duplicate():
		root.set_meta(&"age", root.get_meta(&"age") + delta)
		if root.get_meta(&"age") >= LIFE_S:
			_alive.erase(root)
			root.queue_free()
		else:
			_place(root)


static func _place(root: Node3D) -> void:
	var now: float = root.get_meta(&"age")
	var out := minf(clampf(now / RISE_S, 0.15, 1.0), clampf((LIFE_S - now) / SINK_S, 0.0, 1.0))
	for stand: Node3D in root.get_children():
		(stand.get_child(0) as Node3D).position.y = (out - 1.0) * root.get_meta(&"height") * 1.1


## Boyu height olan, dibi yerde duran tek parça.
static func _piece(entry: Dictionary, share: float) -> Node3D:
	var holder := Node3D.new()
	var height: float = entry["height"] * share
	if not entry.has("model"):
		var part := MeshInstance3D.new()
		part.mesh = _spike(LookBook.color(entry["color"]), entry.get("bend", 1.0))
		var wide: float = entry.get("wide", 1.0)
		part.scale = Vector3(wide, 1.0, wide) * height
		holder.add_child(part)
		return holder
	var model: Node3D = LookBook.model(entry["model"]).instantiate()
	holder.add_child(model)
	model.rotation.x = deg_to_rad(entry.get("turn", 0.0))
	var box := _box_of(holder)
	var size := height / box.size.y
	model.scale = Vector3.ONE * size
	model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * size
	if entry.has("color"):
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var source := part.mesh.surface_get_material(i) as StandardMaterial3D
				if source:
					part.set_surface_override_material(i, ModelPaint.painted(source, LookBook.color(entry["color"])))
	return holder


## Modelin kutusu, holder'a göre; sahneye girmeden ölçülür.
static func _box_of(holder: Node3D) -> AABB:
	var box := AABB()
	var is_first := true
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var node: Node3D = part
		while node != holder:
			place = node.transform * place
			node = node.get_parent()
		var one := place * part.get_aabb()
		box = one if is_first else box.merge(one)
		is_first = false
	return box


## Boyu 1 olan diken; kendi modeli gelene kadar kıvrığı kök, düzü (bend 0) köşeli taştır.
static func _spike(color: Color, bend: float) -> Mesh:
	var key := "%s %s" % [color.to_html(), bend]
	if _meshes.has(key):
		return _meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 6
	const SIDES := 6
	for ring in RINGS + 1:
		var up := float(ring) / RINGS
		var middle := Vector3(0.1 * sin(up * 5.0) * bend, up, 0.34 * up * up * bend)
		for side in SIDES:
			var angle := side * TAU / SIDES + up * 1.4 * bend
			var wide := 0.11 * (1.0 - up) * (1.0 + 0.25 * (side % 2)) + 0.004
			tool.add_vertex(middle + Vector3(cos(angle), 0, sin(angle)) * wide)
	for ring in RINGS:
		for side in SIDES:
			var a := ring * SIDES + side
			var b := ring * SIDES + (side + 1) % SIDES
			for index: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				tool.add_index(index)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.resource_name = "mat_bark" if bend > 0.0 else "mat_slab"
	material.albedo_color = color
	material.roughness = 0.95
	tool.set_material(material)
	_meshes[key] = tool.commit()
	return _meshes[key]
