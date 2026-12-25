extends TestCase
## Asset değiştirme (docs/ART_GUIDE.md "Asset değiştirme"): dosyalar rehbere uyar, veri dosyaları var olan modeli söyler, kurallar
## modele bakmaz (9.11, 9.23) ve dokulu model de dokusuz kadar yer bulur.


func _errors(found: PackedStringArray) -> Array:
	return Array(found).filter(func(line: String) -> bool: return line.begins_with("hata"))


func test_every_model_still_does_its_job() -> void:
	var specs := AssetCheck.specs()
	for name: String in specs:
		if not check_file(AssetCheck.SPECS, name):
			continue
		for line in _errors(AssetCheck.model(LookBook.model(name), name, specs[name])):
			check(false, "%s: %s" % [name, line])
	for file in DirAccess.get_files_at("res://assets/models"):
		if file.get_extension() == "glb":
			check(specs.has(file.get_basename()), "%s kaydı yok: tools/check_asset.sh --write" % file.get_basename())


func check_file(from: String, name: String) -> bool:
	var is_there := ResourceLoader.exists(LookBook.MODELS % name)
	check(is_there, "%s: %s.glb yok" % [from, name])
	return is_there


func test_textures_fit() -> void:
	for file in DirAccess.get_files_at(LookBook.TEXTURES):
		if file.get_extension() in LookBook.IMAGES:
			check_eq(_errors(AssetCheck.texture(load(LookBook.TEXTURES.path_join(file)), file)), [], file)


func test_look_files_name_real_assets() -> void:
	for part: String in ["bodies", "gear"]:
		for name: String in LookBook.section("fighters", part).values():
			check_file(part, name)
	var kinds := LookBook.section("fighters", "kinds")
	for key: String in kinds:
		for field: String in ["body", "outfit", "machine", "prey", "mount"]:
			if kinds[key].has(field):
				check_file(key, kinds[key][field])
	for key: String in LookBook.section("fighters", "weapons"):
		check_file(key, LookBook.section("fighters", "weapons")[key]["model"])
	for key: String in LookBook.section("rigs", "models"):
		check_file("rigs", key)
	var book := AbilityBook.shared((Engine.get_main_loop() as SceneTree).root.get_node("Balance"))
	var eruptions := LookBook.section("effects", "eruptions")
	for key: String in eruptions:
		check(book.by_key(key) != null and book.by_key(key).erupts, "%s kabaran bir yetenek değil" % key)
		check(eruptions[key].has("model") or eruptions[key].has("color"), "%s neyle çizilecek" % key)
		if eruptions[key].has("model"):
			check_file(key, eruptions[key]["model"])
	for ground: Dictionary in LookBook.section("surfaces", "grounds").values():
		check(LookBook.texture(ground["map"], "albedo") != null, "%s dokusu yok" % ground["map"])
	for kind: Dictionary in LookBook.section("surfaces", "kinds").values():
		check(not kind.has("maps") or LookBook.texture(kind["maps"], "albedo") != null, "%s dokusu yok" % kind.get("maps", ""))


func test_checker_tells_a_fitting_model_from_a_wrong_one() -> void:
	var specs := AssetCheck.specs()
	check_eq(_errors(AssetCheck.model(SkinnedModel.person(true), "chr_wanderer", specs["chr_wanderer"])), [], "iskeletli gezgin")
	check(not _errors(AssetCheck.model(LookBook.model("chr_boar"), "chr_wanderer", specs["chr_wanderer"])).is_empty(), "domuz gezgin yerine geçti")
	check(not _errors(AssetCheck.model(LookBook.model("wpn_axe_throwing"), "wpn_sword_iron", specs["wpn_sword_iron"])).is_empty(), "balta kılıç yerine geçti")
	check(not _errors(AssetCheck.model(LookBook.model("chr_wanderer"), "yeni", {"triangles": 100, "min": [-1, 0, -1], "max": [1, 2, 1]})).is_empty(), "üçgen sınırı işlemedi")


func test_rules_never_look_at_a_model() -> void:
	# Savaş, isabet ve nişan çizimden bağımsızdır: çekirdek ve ağ hiçbir model, klip ya da görünüm dosyası bilmez.
	var folders: Array[String] = ["res://src/core", "res://src/net"]
	var words: Array[String] = ["res://assets", "data/look", "LookBook", "SkinRig", "BodyClips", "BodyFrame", "FighterView", "Skeleton3D", "AnimationPlayer", "MeshInstance3D"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var text := FileAccess.get_file_as_string(folder.path_join(file))
				for word in words:
					check(word not in text, "%s: %s" % [file, word])


func test_machines_come_from_the_file() -> void:
	for kind: String in ["turret", "barricade"]:
		var view := FighterView.for_name(kind, Color.WHITE)
		tree.root.add_child(view)
		view.setup(FighterDef.load_from(tree.root.get_node("Balance"), kind))
		check(view.is_machine, kind + " makine değil")
		check_eq(view._bow != null, kind == "turret", kind + " kirişi")
		view.queue_free()


func test_textured_leg_keeps_its_picture_when_cut() -> void:
	var leg := MeshInstance3D.new()
	leg.name = "Leg_L"
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.8, 0.2)
	var tool := SurfaceTool.new()
	tool.create_from(box, 0)
	var arrays := tool.commit_to_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y -= 0.4
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	leg.mesh = mesh
	var shin: MeshInstance3D = KneeCut.split(leg)
	for half: MeshInstance3D in [leg, shin]:
		var made := half.mesh.surface_get_arrays(0)
		check(made[Mesh.ARRAY_TEX_UV] != null and made[Mesh.ARRAY_TANGENT] != null, "parçada doku yeri ya da teğet yok")
		check_eq((made[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), (made[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "doku yeri sayısı")
	leg.free()


func test_mean_colour_counts_the_whole_picture() -> void:
	# Ortası siyah, dörtte üçü beyaz: tek noktaya bakan ortalama siyah derdi.
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	image.fill(Color.WHITE)
	image.fill_rect(Rect2i(16, 16, 32, 32), Color.BLACK)
	check_near(LookBook.mean(ImageTexture.create_from_image(image)).r, 0.75, "ortalama", 0.02)


func test_sounds_are_found_by_name() -> void:
	check(SoundBank.SOUNDS[&"block"].size() >= 3, "sfx_block_1..3 bulunmadı")
	check_eq(SoundBank.SOUNDS[&"cast"].size(), 1, "tek kayıt")
	check(SoundBank.SOUNDS.has(&"fish_bite"), "adında alt çizgi olan ses")


func test_every_ranged_weapon_has_its_string() -> void:
	var balance: Node = tree.root.get_node("Balance")
	for kind: String in ["raider_archer", "turret"]:
		var view := FighterView.for_name(kind, Color.WHITE)
		tree.root.add_child(view)
		view.setup(FighterDef.load_from(balance, kind))
		check(view._bow != null, kind + " kirişsiz")
		view.queue_free()
