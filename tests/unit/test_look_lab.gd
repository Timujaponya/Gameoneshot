extends TestCase
## Grafik denemesi sahnesi (B20): iki görünüm aynı bölgeyi çizer, oyunun açılışı değişmez.


func _box(at: Vector3, size: Vector3) -> Array:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] += at
	return [points, arrays[Mesh.ARRAY_INDEX]]


func test_separate_pieces_get_their_own_tone_and_axis() -> void:
	var plank := _box(Vector3.ZERO, Vector3(3, 0.2, 0.2))
	var post := _box(Vector3(5, 0, 0), Vector3(0.2, 2, 0.2))
	var points: PackedVector3Array = plank[0] + post[0]
	var indices: PackedInt32Array = plank[1]
	for index: int in post[1]:
		indices.append(index + (plank[0] as PackedVector3Array).size())
	var colors := ModelIslands.colors_of(points, indices)
	check_eq([colors[0].g, colors[-1].g], [0.0, 0.5], "uzun eksen x ve y")
	check(colors[0].r != colors[-1].r, "parçaların tonu ayrı")
	for i in (plank[0] as PackedVector3Array).size():
		check_eq(colors[i], colors[0], "tahta tek parça")


func test_both_looks_open_and_swap() -> void:
	var lab: LookLab = (load("res://scenes/look_lab.tscn") as PackedScene).instantiate()
	tree.root.add_child(lab)
	await tree.physics_frame
	var rich := lab.get_node("WorldEnvironment").environment as Environment
	check(rich.volumetric_fog_enabled, "yeni görünümle açılır")
	var press := InputEventKey.new()
	press.pressed = true
	press.physical_keycode = KEY_F1
	lab._unhandled_input(press)
	var plain := lab.get_node("WorldEnvironment").environment as Environment
	check(plain != rich and not plain.volumetric_fog_enabled, "F1 bugünkü görünüme geçer")
	check(lab._region.visible and not lab._rich.visible, "yalnızca biri çizilir")
	press.physical_keycode = KEY_F2
	for i in LookLab.HOURS.size():
		lab._unhandled_input(press)
	check_eq(lab._hour, 0, "saat başa döner")
	lab.queue_free()
	await tree.process_frame


func test_grass_stays_low_and_off_the_road() -> void:
	check(RichLook._tuft().get_aabb().size.y < 0.4, "ot savaşçıyı örtmez (B2)")
	check(RichLook._trodden(Vector2(RichLook.TOWN.x, RichLook.TOWN.z)) > 0.0, "meydan basılmış")
	check(RichLook._trodden(Vector2(60, 60)) < -5.0, "uzak çayır")
