extends TestCase
## Zengin görünüm (B20) ve kalite seçeneği: her kalitede aynı dünya, geri dönüşü olan geçiş, okunabilirlik sınırları.


func after_each() -> void:
	Settings.current = Settings.new()
	LookPaint.set_rich(tree, false)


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


func test_quality_follows_the_graphics_card() -> void:
	check_eq([Settings.fitting_quality(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "NVIDIA GeForce RTX 5070"),
			Settings.fitting_quality(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "NVIDIA GeForce GTX 1060"),
			Settings.fitting_quality(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "AMD Radeon Graphics"),
			Settings.fitting_quality(RenderingDevice.DEVICE_TYPE_CPU, "llvmpipe")], [2, 1, 1, 0], "kart ve kalite")


func test_quality_changes_while_playing_and_comes_back() -> void:
	Settings.current.quality = 0
	var game: TrainingGround = (load(LaunchOptions.TRAINING_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	var sun: DirectionalLight3D = game.get_node("Sun")
	var plain := (game.get_node("WorldEnvironment") as WorldEnvironment).environment
	var before := sun.transform
	var parts := tree.get_nodes_in_group(LookPaint.GROUP).filter(func(one: Node) -> bool: return one is MeshInstance3D and game.is_ancestor_of(one))
	check(parts.size() > 5, "giydirilecek parça yok")
	var own: Array = parts.map(func(one: MeshInstance3D) -> Array: return [one.mesh, one.get_active_material(0)])
	for quality: int in [3, 1, 2]:
		Settings.current.change(&"quality", quality, tree.root)
		var air := (game.get_node("WorldEnvironment") as WorldEnvironment).environment
		check(air != plain and sun.transform != before, "%d: ışık değişmedi" % quality)
		check_eq([air.volumetric_fog_enabled, air.ssr_enabled], [quality >= 2, quality >= 3], "%d: pahalı işler" % quality)
		check(parts.any(func(one: MeshInstance3D) -> bool: return one.get_active_material(0) is ShaderMaterial), "%d: malzeme değişmedi" % quality)
	Settings.current.change(&"quality", 0, tree.root)
	check_eq((game.get_node("WorldEnvironment") as WorldEnvironment).environment, plain, "gök geri gelmedi")
	check_eq(sun.transform, before, "güneş geri gelmedi")
	check_eq(parts.map(func(one: MeshInstance3D) -> Array: return [one.mesh, one.get_active_material(0)]), own, "model geri gelmedi")
	game.queue_free()
	await tree.process_frame


func test_quality_does_not_change_how_far_you_see() -> void:
	# Düşük ayar rakibi daha uzaktan göstermez (B2 Okunabilirlik).
	var sun := DirectionalLight3D.new()
	var climate := Climate.new(tree.root.get_node("Balance"))
	for kind in Climate.KINDS.size():
		climate.hold(kind)
		var sky := climate.sky_of("steppe")
		var plain := Environment.new()
		DaySky.apply(sun, plain, climate, sky)
		for quality: int in [1, 2, 3]:
			var air := LookAir.new()
			air.set_quality(quality)
			air.light(sun, climate.darkness(), sky)
			var total := air.environment.fog_density + (air.environment.volumetric_fog_density if air.environment.volumetric_fog_enabled else 0.0)
			check_near(total, plain.fog_density, "%s, kalite %d" % [Climate.KINDS[kind], quality], 0.001)
	sun.free()


func test_nights_stay_readable_in_every_weather() -> void:
	var sun := DirectionalLight3D.new()
	var climate := Climate.new(tree.root.get_node("Balance"))
	var air := LookAir.new()
	air.set_quality(2)
	air.light(sun, 1.0, Climate.Air.new())
	var clear := sun.light_energy * 0.4 + air.environment.ambient_light_energy
	for kind in Climate.KINDS.size():
		climate.hold(kind)
		air.light(sun, 1.0, climate.sky_of("volcanic"))
		check(sun.light_energy * 0.4 + air.environment.ambient_light_energy >= clear * 0.95, "%s gecesi açık geceden karanlık" % Climate.KINDS[kind])
	sun.free()


func test_grass_stays_low_and_off_trodden_ground() -> void:
	for blades: int in [7, 4]:
		check(LookGrass.tuft(blades, blades == 7).get_aabb().size.y < 0.4, "ot savaşçıyı örtmez (B2)")
	var layout := RegionLayouts.vale()
	var land := LookLand.plan(layout)
	check(land.worn_at(layout.bind_points[0].position) > 3.0, "meydan basılmış")
	check(land.worn_at(layout.ponds[0].position) > 3.0, "göletin içinde ot")
	check(land.worn_at(Vector3(60, 0, 60)) < -5.0, "uzak çayır")


func test_the_link_lives_while_the_rich_world_is_drawn() -> void:
	Settings.current.quality = 3
	var options := LaunchOptions.new()
	options.is_host = true
	options.world = ""
	options.port = 24877
	options.map = RegionLayouts.Map.WORLD
	options.character_name = "Deneme"
	LaunchOptions.current = options
	var saved := Settings.current
	var game: OnlineGame = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	Settings.current = saved
	var longest := 0
	var last := Time.get_ticks_msec()
	for i in 6000:
		await tree.physics_frame
		var now := Time.get_ticks_msec()
		if i > 5:
			longest = maxi(longest, now - last)
		last = now
		if game._views.has(game.player_id):
			break
	check(game._views.has(game.player_id), "dünya açılmadı")
	check_eq(game._retries, 0, "bağlantı koptu")
	check(game._look._land != null and game._look._extras != null, "zengin görünüm kurulmadı")
	print("    en uzun kare %d ms" % longest)
	game.queue_free()
	await tree.process_frame
	LaunchOptions.current = LaunchOptions.new()


func test_quality_may_change_while_the_surroundings_are_built() -> void:
	Settings.current.quality = 0
	var lab: LookLab = (load("res://scenes/look_lab.tscn") as PackedScene).instantiate()
	tree.root.add_child(lab)
	await tree.physics_frame
	lab._choose(1)
	var waited := 0
	while lab._look._planned == null and waited < 10000:
		OS.delay_msec(5)
		waited += 5
	check(lab._look._planned != null, "arka plan işi arazi haritasını yazdı")
	lab._choose(2)
	lab._choose(0)
	lab._choose(3)
	while not lab._look.is_ready():
		await tree.process_frame
	check(lab._look._extras.visible and lab._look._planned == null, "son seçilen kalite kuruldu")
	Settings.current.quality = 0
	lab.queue_free()
	await tree.process_frame


func test_the_lab_opens_and_steps_through_qualities() -> void:
	var lab: LookLab = (load("res://scenes/look_lab.tscn") as PackedScene).instantiate()
	tree.root.add_child(lab)
	await tree.physics_frame
	var press := InputEventKey.new()
	press.pressed = true
	press.physical_keycode = KEY_F1
	var first := lab._look.quality
	for i in LookLab.QUALITIES.size():
		lab._unhandled_input(press)
	check_eq(lab._look.quality, first, "kalite başa döner")
	press.physical_keycode = KEY_F4
	for shot in LookLab.SHOTS:
		lab._unhandled_input(press)
		await tree.process_frame
	lab.queue_free()
	await tree.process_frame


## Basılan parçalar (D.4, B7): her parça bulunur, seyrek eşi vardır, rengi MeshKit'indir.
func test_stamped_parts_are_stamped_with_a_lighter_far_twin() -> void:
	var parts := Array(DirAccess.get_files_at("res://assets/models")).filter(func(one: String) -> bool:
		return MeshKit.STAMPED.any(func(kind: String) -> bool: return one.begins_with(kind)) and one.ends_with(".glb"))
	for kind in MeshKit.STAMPED:
		check(parts.any(func(one: String) -> bool: return one.begins_with(kind)), kind + ": parça yok")
	check(parts.size() > 60, "parça yok")
	for file: String in parts:
		var near := 0
		var far := 0
		for part: MeshKit.Stamp in MeshKit._stamps_of(file.trim_suffix(".glb")):
			check(MeshKit.COLORS.has(part.material), "%s: %s rengi yok" % [file, part.material])
			if part.is_far:
				far += part.points.size()
			else:
				near += part.points.size()
		check(far > 0 and far <= near, "%s: seyrek eşi ağır (%d / %d)" % [file, far, near])


## Inner Domain (B7, V-117): her basamak yalnızca basılan parçalardan kurulur, her sınıfın heykeli vardır, zemin gölge atmaz.
func test_every_home_tier_and_class_statue_is_built() -> void:
	var layout := RegionLayouts.world()
	var region := RegionView.new()
	region._layout = layout
	var room := layout.arena.room_at(layout.rooms[0])
	for tier in HomePlan.TIERS:
		layout.furnish(room, tier)
		var home := HomeView.new(region, layout, room, 1)
		var ground := home.get_child(0).get_child(0) as MeshInstance3D
		check(ground.get_node_or_null(NodePath(MeshKit.SHADE)) == null, "%d: zemin gölge atıyor" % tier)
		var box := ground.mesh.get_aabb()
		check(box.size.x > HomePlan.of(tier).half * 2.0 and box.size.z > HomePlan.of(tier).half * 2.0, "%d: ada yürünen yerden küçük" % tier)
		check(box.end.y < 1.6, "%d: zemin parçası ayağa takılır" % tier)
		if tier == HomePlan.TIERS - 1:
			var beam := home._beams[0]
			var under := (beam.from + beam.to) * 0.5 - Vector3.UP * beam.from.y
			home.show_from(under + Vector3(8, 12, 0), under, 1.0)
			check_eq(beam.node.layers, 1, "kiriş görüşü kesmezken kalktı")
			home.show_from(under + Vector3(0, 12, 0.5), under, 1.0)
			check_eq(beam.node.layers, 0, "kiriş oyuncuyu örtüyor")
		home.free()
	for path in AbilityBook.shared(Balance).paths:
		var statue := HomeView.STATUE % ("_" + path.key if path else "")
		check(ResourceLoader.exists(statue), "heykel yok: " + statue)
	region.free()


## Kesilen dam ve duvar görünmez olur ama gölgesi kalır.
func test_a_cut_away_part_keeps_its_shadow() -> void:
	var layout := AtlasLayout.build()
	var shell: Enclosure = layout.arena.enclosures.filter(func(one: Enclosure) -> bool: return not one.is_cave())[0]
	var view := EnclosureView.new(layout, shell, null)
	tree.root.add_child(view)
	var roof: EnclosureView.Part = view._parts.filter(func(one: EnclosureView.Part) -> bool: return one.is_roof)[0]
	var body := shell.doors[0].position
	for ring in shell.rings:
		for point in ring:
			var probe := Vector2(body.x, body.z).lerp(point, 0.5)
			if shell.covers(probe):
				body = Vector3(probe.x, shell.level, probe.y)
	view.show_from(body + Vector3(0, 14, 8), body, true, 1.0)
	check_eq(roof.node.layers, 0, "dam kalkmadı")
	check((roof.node.get_node(NodePath(MeshKit.SHADE)) as MeshInstance3D).layers == 1, "gölgesi de gitti")
	view.show_from(body + Vector3(0, 14, 8), body, false, 1.0)
	check_eq(roof.node.layers, 1, "dam geri gelmedi")
	view.free()


## Açık ağın yüzü ters çıkarsa duvarın yerinde arkasındaki taş görünür.
func test_wall_panels_face_outwards() -> void:
	for name: String in ["plaster_a", "plaster_b", "plaster_c", "plank", "adobe_a", "adobe_b", "adobe_c", "log_a", "log_b"]:
		for part: MeshKit.Stamp in MeshKit._stamps_of("prop_city_wall_" + name):
			var facing := 0.0
			for i in range(0, part.points.size(), 3):
				# Godot'da ön yüz saat yönünde sıralıdır.
				facing += (part.points[i + 2] - part.points[i]).cross(part.points[i + 1] - part.points[i]).z
			check(facing > 0.3, "%s %s: yüzü ters (%.2f)" % [name, part.material, facing])


func test_a_stamped_part_fills_the_measure_it_is_given() -> void:
	var kit := MeshKit.new()
	kit.stamp("prop_city_footing_a", Transform3D(Basis.from_scale(Vector3(2, 1, 1)), Vector3(10, 0, 0)))
	var node := kit.build()
	var size := node.mesh.get_aabb()
	check_near(size.size.x, 4.0, "en", 0.05)
	check_near(size.get_center().x, 10.0, "yer", 0.05)
	var shade: MeshInstance3D = node.get_node(NodePath(MeshKit.SHADE))
	check_near(shade.mesh.get_aabb().size.x, 4.0, "gölgenin eni", 0.1)
	check(shade.mesh.get_surface_count() == 1 and shade.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "gölge tek yüzeyden atılır")
	check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "ayrıntılı ağ ayrıca gölge atmaz")
	check(ModelIslands.marked(node.mesh) == node.mesh, "rengi yazılmış ağ yeniden boyanmasın")
	node.free()


func test_town_shapes_stay_near_their_rule_boxes() -> void:
	var town := {"rampart": Vector3(7.5, 5, 2.2), "bastion": Vector3(3.4, 7, 3.4), "house": Vector3(7, 4.4, 5.6), "hut": Vector3(2.6, 2.9, 3.2),
		"stall": Vector3(3, 2.4, 1.6), "tent": Vector3(5, 3, 4.6), "lean_to": Vector3(6, 3, 3), "well": Vector3(1.7, 1, 1.7), "grave": Vector3(0.8, 1.2, 0.3),
		"wreck": Vector3(3.6, 1.6, 3.6), "altar": Vector3(2, 2, 2.4), "broken_wall": Vector3(4, 4.4, 1.6),
		"monument": Vector3(2.4, 1.1, 2.4), "planter": Vector3(1.6, 1.3, 1.6), "seat": Vector3(2, 0.9, 0.6), "lamp": Vector3(0.5, 3.4, 0.5),
		"flag": Vector3(0.6, 4.4, 0.6), "trough": Vector3(2.4, 1.2, 1), "cargo": Vector3(2, 1.5, 1.4), "cart": Vector3(2.8, 1.6, 1.5)}
	check_eq(town.size(), TownKit.LOOKS.size(), "denenmeyen görünüş var")
	for style: HouseStyle in HouseStyle._styles.values():
		for look: String in town:
			var box := CombatArena.Box.new()
			box.look = look
			box.size = town[look]
			box.center = Vector3(3, box.size.y * 0.5, 5)
			var kit := MeshKit.new()
			TownKit.new(kit, style).add(box)
			check(not kit.is_empty(), look + ": çizilmedi")
			var node := kit.build()
			var drawn := node.mesh.get_aabb()
			check(drawn.size.x > box.size.x * 0.85 and drawn.size.z > minf(box.size.z, 1.0) * 0.8, "%s: kutudan küçük (%s)" % [look, drawn.size])
			check(drawn.size.x < box.size.x + 3.6 and drawn.size.z < box.size.z + 3.6, "%s: kutudan çok taşıyor (%s)" % [look, drawn.size])
			node.free()


## Yapılar yerleşimin biyomuna uyar (B17, B20): bozkır kerpiç ve düz damlı, dağ kütük, orman çatkılıdır. Biçimin adını verdiği her parça vardır.
func test_houses_follow_the_biome_of_their_town() -> void:
	var layout := AtlasLayout.build()
	for pair: Array in [["Akçapınar", ""], ["Değirmenli", ""], ["Külkapı", ""], ["Tozluhan", "steppe"], ["Dörtyol Hanı", "steppe"], ["Donuk Karakol", "mountain"]]:
		var place := layout.places[layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == pair[0])]
		# Surun dışındaki uç da aynı biçimdedir.
		for way: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]:
			check(HouseStyle.at(layout, place.position + way * place.radius) == HouseStyle.of(pair[1]), "%s: biçimi yanlış" % pair[0])
	for style: HouseStyle in HouseStyle._styles.values():
		var parts: Array[String] = [style.stud, style.beam, style.vigas, style.door, style.corner, style.gable, style.jamb, style.crest, style.fringe]
		for more: Array in [style.solid, style.braces, style.merlons, style.props, style.whole.values(), ["lit", "dark", "plain"].map(func(state: String) -> String: return "%s_%s" % [style.window, state])]:
			parts.append_array(more)
		if not style.is_flat:
			for roof in style.roofs:
				parts.append_array(["prop_city_roof_%s_a" % roof, "prop_city_roof_%s_b" % roof, "prop_city_ridge_" + roof])
				if style.is_snowy:
					parts.append("prop_city_roof_%s_snow" % roof)
		for part in parts:
			check(part.is_empty() or ResourceLoader.exists("res://assets/models/%s.glb" % part), part + ": model yok")
		for name: String in style.paints.values() + [style.skin]:
			check(MeshKit.COLORS.has(name), name + ": rengi yok")


## Yerleşimin ruh taşı çemberi zemine yatar: üstünde yürünür, takılınacak yükseklikte değildir.
func test_the_circle_around_a_town_stone_lies_on_the_ground() -> void:
	var layout := AtlasLayout.build()
	var view := RegionView.new()
	view._layout = layout
	for bind in layout.bind_points:
		var kit := MeshKit.new()
		view._inlay(kit, bind.position)
		var node := kit.build()
		var highest := -INF
		for point in node.mesh.get_faces():
			highest = maxf(highest, point.y - layout.arena.base_height(point.x, point.z))
		check(highest > 0.02 and highest < 0.06, "%s: çemberin üstü %.3f m" % [bind.name, highest])
		node.free()
	view.free()


## Aynı ev her biçimde aynı kutuya sığar; düz damlı ev de beşik damlının boyunu geçmez.
func test_a_house_keeps_its_height_in_every_style() -> void:
	var tallest := {}
	for biome: String in HouseStyle._styles:
		for i in 12:
			var box := CombatArena.Box.new()
			box.look = "house"
			box.size = Vector3(5.0 + i * 0.4, 4.4, 5.0)
			box.center = Vector3(i * 11.0, 1.8, i * 7.0)
			var kit := MeshKit.new()
			TownKit.new(kit, HouseStyle.of(biome)).add(box)
			var node := kit.build()
			tallest[biome] = maxf(tallest.get(biome, 0.0), node.mesh.get_aabb().end.y)
			node.free()
	check(tallest.steppe < tallest[""] + 1.2 and tallest.mountain < tallest[""] + 1.6, "boyları: %s" % tallest)


## Yürürken şehir ve yapılar arka planda dizilir; ışınlanınca karelere bölünür, bitene dek perde iner. Yarıda bırakmak iş sızdırmaz.
func test_the_town_is_stamped_behind_the_scenes_while_walking() -> void:
	var layout := AtlasLayout.build()
	var view := RegionView.new()
	tree.root.add_child(view)
	view.build(layout)
	var town := layout.places[0].position
	view.follow(town + Vector3(400, 0, 0))
	check_eq(view._jobs.size(), 0, "girişte bekleyen iş")
	var lit := [0]
	view.enclosures.lit.connect(func() -> void: lit[0] += 1)
	view.follow(town)
	check(not view.is_settled, "ışınlanınca şehir tek karede kuruldu")
	var frames := 1
	while not view.is_settled and frames < 1000:
		view.follow(town)
		frames += 1
	check(view.is_settled and frames > 5, "%d karede kuruldu" % frames)
	check(lit[0] > 0, "ışıklar ayarlanmadı")
	check(view._jobs.is_empty() and view.enclosures._coming.is_empty() and view._ground._jobs.is_empty(), "varınca bekleyen iş")
	var has_town := func() -> bool: return view._houses.get_children().any(func(one: Node) -> bool:
		return one.get_children().any(func(part: Node) -> bool: return part is MeshInstance3D and (part as MeshInstance3D).mesh is ArrayMesh))
	check(has_town.call(), "şehir yok")
	for i in 40:
		view.follow(town + Vector3(-i * 6.0, 0, 0))
		check(view.is_settled, "yürürken perde indi")
	for i in 400:
		if view._jobs.is_empty() and view.enclosures._coming.is_empty():
			break
		OS.delay_msec(5)
		view.follow(town + Vector3(-240.0, 0, 0))
	check(view._jobs.is_empty() and view.enclosures._coming.is_empty(), "iş bitmedi")
	# Bitmeden bırakılan varış.
	view.follow(town + Vector3(400, 0, 0))
	check(not view.is_settled, "uzağa ışınlanınca tek karede kuruldu")
	view.free()
