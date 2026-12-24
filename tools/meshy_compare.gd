extends SceneTree
## Şimdiki modelleri Meshy örnekleriyle yan yana çizer (docs/reference/meshy/models.json).
## Kullanım: xvfb-run -a godot --path . -s res://tools/meshy_compare.gd  -> out/meshy/<id>.png

const LIST := "res://docs/reference/meshy/models.json"
const OUT := "res://out/meshy/"
## İki model aynı boya getirilir; gerçek boy etikette yazar.
const HEIGHT := 2.0
const GAP := 1.6


func _initialize() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#2a2f33")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#8d98a3")
	environment.environment.ambient_light_energy = 0.7
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	view.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(60, 60)
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("#3b3f36")
	ground.roughness = 0.95
	floor_mesh.material_override = ground
	view.add_child(floor_mesh)
	var camera := Camera3D.new()
	camera.fov = 35.0
	view.add_child(camera)

	for item: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(LIST)):
		var shown: Array[Node3D] = []
		var sides := [["Şimdiki", item.current], ["Meshy 6 Lite", [item.meshy]]]
		var widths: Array[float] = []
		for side: Array in sides:
			var holder := Node3D.new()
			var model := Node3D.new()
			holder.add_child(model)
			var triangles := 0
			for path: String in side[1]:
				if not FileAccess.file_exists(path):
					continue
				var document := GLTFDocument.new()
				var state := GLTFState.new()
				if document.append_from_file(path, state) != OK:
					push_error("Okunamadı: " + path)
					continue
				model.add_child(document.generate_scene(state))
			_hang_arms(model)
			view.add_child(holder)
			var box := AABB()
			var is_first := true
			for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				var own := part.global_transform * part.get_aabb()
				box = own if is_first else box.merge(own)
				is_first = false
				for i in part.mesh.get_surface_count():
					var arrays := part.mesh.surface_get_arrays(i)
					var indices: Variant = arrays[Mesh.ARRAY_INDEX]
					triangles += (indices.size() if indices != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
			var factor := HEIGHT / maxf(box.size.y, 0.01)
			# Uzun ve alçak modeller kareden taşmasın.
			factor = minf(factor, 3.0 / maxf(maxf(box.size.x, box.size.z), 0.01))
			model.scale = Vector3.ONE * factor
			model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * factor
			# Oyun modelleri -Z'ye, Meshy'ninkiler +Z'ye bakar.
			holder.rotation_degrees.y = 150.0 if side[0] == "Şimdiki" else -30.0
			if item.id == "05_weapon":
				holder.rotation_degrees.y = 60.0
			widths.append(maxf(box.size.x, box.size.z) * factor)
			var label := Label3D.new()
			label.text = "%s\n%s" % [side[0], "%d üçgen, %.1f m" % [triangles, box.get_longest_axis_size()] if triangles > 0 else "henüz yok"]
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.pixel_size = 0.004
			label.font_size = 40
			view.add_child(label)
			shown.append(holder)
			shown.append(label)
		var span := maxf(widths[0] + widths[1], 2.0)
		var half := span / 4.0 + GAP / 2.0 + 0.2
		for i in 2:
			var x := half * (-1.0 if i == 0 else 1.0)
			shown[i * 2].position = Vector3(x, 0, 0)
			shown[i * 2 + 1].position = Vector3(x, HEIGHT + 0.6, 0)
		var far := maxf((half * 2.0 + widths[0]) * 1.15, 6.5)
		camera.position = Vector3(0, 2.6, far)
		camera.look_at(Vector3(0, 1.2, 0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(OUT + item.id + ".png")
		for node in shown:
			node.free()
		print(item.id)
	quit()


## Karakterlerin kolları oyunda kodla konur; burada yana sarkıtılır.
func _hang_arms(model: Node3D) -> void:
	for side: String in ["L", "R"]:
		var x := -0.27 if side == "L" else 0.27
		for part: Array in [["UpperArm_", 1.45], ["Forearm_", 1.11]]:
			for arm: Node3D in model.find_children(part[0] + side + "*", "Node3D", true, false):
				arm.position = Vector3(x, part[1], 0)
				arm.rotation_degrees = Vector3(-90, 0, 0)
