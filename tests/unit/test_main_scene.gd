extends TestCase
## Boş projenin açıldığını doğrular: giriş sahnesi kurulur ve etkin kamerası vardır.


func test_main_scene_opens() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	check(tree.root.get_camera_3d() != null, "etkin kamera yok")
	check((scene.get_node("%Info") as Label).text.contains("v"), "sürüm yazısı yok")
	scene.queue_free()
	await tree.process_frame
