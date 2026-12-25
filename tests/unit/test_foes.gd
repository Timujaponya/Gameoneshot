extends TestCase
## Yaratıkların kendi modelleri (B18, B20 Siluet): her biri hareketin ve isabet bölgelerinin beklediği parçaları taşır.

const LIMIT := 8000


func _parts(root: Node) -> Array[Node]:
	return root.find_children("*", "MeshInstance3D", true, false)


func _triangles(root: Node) -> int:
	var count := 0
	for part: MeshInstance3D in _parts(root):
		for i in part.mesh.get_surface_count():
			count += part.mesh.surface_get_array_index_len(i) / 3
	return count


func test_foes_carry_the_nodes_the_motion_needs() -> void:
	for key in FighterView.FOES:
		var model: Node3D = FighterView.FOES[key].instantiate()
		for path: String in ["Body/Head", "Body/Torso", "Body/Leg_L", "Body/Leg_R", "UpperArm_L", "UpperArm_R", "Forearm_L", "Forearm_R"]:
			check(model.has_node(path), "%s: %s yok" % [key, path])
		check((model.get_node("Body/Leg_L") as Node3D).position.distance_to(Vector3(-0.135, 0.8, 0)) < 0.001, key + ": kalça yeri")
		check(_triangles(model) <= LIMIT, "%s: %d üçgen" % [key, _triangles(model)])
		model.free()


func test_outfits_hang_on_the_body() -> void:
	# Adı bedende olmayan ağın üst düğümü bedende bulunmalı, yoksa giydirme hata verir.
	for key: String in ["ember_warden", "ash_soldier", "keep_lord", "black_regent", "house_guard", "soldier", "escort", "raider", "raider_archer", "raid_chief",
			"folk_elder", "folk_trader", "folk_smith", "folk_healer", "folk_hunter", "folk_innkeeper"]:
		var model: Node3D = FighterView.BODY_MODEL.instantiate()
		var clothes: Node3D = FighterView.OUTFITS[key].instantiate()
		for part in _parts(clothes):
			check(model.has_node(clothes.get_path_to(part.get_parent())), "%s: %s boşta" % [key, part.name])
		check(_triangles(clothes) <= LIMIT, "%s: %d üçgen" % [key, _triangles(clothes)])
		clothes.free()
		model.free()


func test_foes_of_each_land_have_their_own_body() -> void:
	# Boyanmış aynı beden değil (B20 Siluet).
	var seen: Array[PackedScene] = []
	for name: String in ["ghoul", "starved_ghoul", "frost_ghoul", "ash_ghoul"]:
		var view := FighterView.for_kind(FighterDef.KINDS.find(name), Color.WHITE)
		check(view.is_beast and view.beast_model not in seen, name + " başkasının bedeninde")
		seen.append(view.beast_model)
		view.free()


func test_every_kind_of_guard_is_told_from_the_others() -> void:
	# Yerleşimin, tapınağın, kiralık binanın muhafızı, lonca askeri ve yol muhafızı aynı takımı giymez (B14, B15, B17, B20 Siluet).
	var seen: Array[PackedScene] = []
	for key: String in ["guard", "holy_guard", "house_guard", Soldiers.KIND, Escorts.KIND]:
		var view := FighterView.for_kind(FighterDef.KINDS.find(key), Color.WHITE)
		check(view.outfit != null and view.outfit not in seen, key + " başkasının takımında")
		seen.append(view.outfit)
		view.free()


func test_guards_for_hire_wear_armour_on_every_zone() -> void:
	# Çıkarılabilir zırhı dört bölgede de vardır, kırılınca o bölge açılır (B2 Fiziksel isabet).
	var balance := tree.root.get_node("Balance")
	for key: String in ["house_guard", Soldiers.KIND, Escorts.KIND]:
		var clothes: Node3D = FighterView.OUTFITS[key].instantiate()
		var def := FighterDef.load_from(balance, key)
		for zone in FighterView.GEAR_PARTS:
			check(def.armor[zone] > 0, "%s: %d. bölge zırhsız, takımı görünmez" % [key, zone])
			for path: String in FighterView.GEAR_PARTS[zone]:
				check(clothes.get_node("Body").has_node(path), "%s: %s takımda yok" % [key, path])
		clothes.free()


func test_raiders_are_told_from_each_other_and_from_guards() -> void:
	# Üç yağmacının her biri kendi takımındadır; dost ve düşman ilk bakışta ayrılır (B18, B20 Siluet).
	var seen: Array[PackedScene] = []
	for key: String in ["raider", "raider_archer", "raid_chief", "guard", "holy_guard", "house_guard", Soldiers.KIND, Escorts.KIND]:
		var view := FighterView.for_kind(FighterDef.KINDS.find(key), Color.WHITE)
		check(view.outfit != null and view.outfit not in seen, key + " başkasının takımında")
		seen.append(view.outfit)
		view.free()


func test_raider_kits_match_the_armour_of_the_rules() -> void:
	# Zırhlı bölgede takımın kendi ağı olmalı, yoksa altındaki sıradan deri görünür. Zırhsız bölgeye konan zırh ağı ise hiç takılmaz (B2 Fiziksel isabet).
	var balance := tree.root.get_node("Balance")
	for key: String in ["raider", "raider_archer", "raid_chief"]:
		var clothes: Node3D = FighterView.OUTFITS[key].instantiate()
		var def := FighterDef.load_from(balance, key)
		for zone in FighterView.GEAR_PARTS:
			for path: String in FighterView.GEAR_PARTS[zone]:
				check_eq(clothes.get_node("Body").has_node(path), def.armor[zone] > 0, "%s: %s" % [key, path])
		clothes.free()


func test_the_banner_cloth_can_be_painted_alone() -> void:
	# Flamanın kumaşı ayrı malzemedir: lonca rengi gelince model değişmeden boyanır (ART_GUIDE "Muhafız takımı").
	var clothes: Node3D = FighterView.OUTFITS[Soldiers.KIND].instantiate()
	var painted: Array[String] = []
	for part: MeshInstance3D in _parts(clothes):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "mat_guild":
				painted.append(part.name)
	check_eq(painted, ["Banner"] as Array[String], "mat_guild yalnızca flamada olmalı")
	clothes.free()


func test_dark_foes_keep_their_shape_against_the_light() -> void:
	# Arkadan ışıkta yalnızca ortam ışığı kalır; ana rengi bundan koyu ya da metal olan siyah leke olur (B20 Siluet).
	for case: Array in [[FighterView.FOES["ash_ghoul"], "Body/Torso", "mat_crust"], [FighterView.OUTFITS["ember_warden"], "Body/Torso/Armor_Torso", "mat_plate"]]:
		var model: Node3D = case[0].instantiate()
		var mesh := (model.get_node(case[1] as String) as MeshInstance3D).mesh
		var found := false
		for i in mesh.get_surface_count():
			var material: StandardMaterial3D = mesh.surface_get_material(i)
			if material.resource_name == case[2]:
				found = true
				check(material.albedo_color.get_luminance() >= 0.26 and material.metallic <= 0.1, "%s koyu: %.2f" % [case[2], material.albedo_color.get_luminance()])
		check(found, case[2] + " yok")
		model.free()


func test_foes_without_a_kind_yet_can_be_drawn() -> void:
	var balance := tree.root.get_node("Balance")
	var rules := CombatRules.load_from(balance)
	for case: Array in [["root_mother", "ghoul"], ["rime_mother", "ghoul"], ["sleeping_forge", "ghoul"], ["ash_soldier", "raider"], ["keep_lord", "warden"],
			["black_regent", "raid_chief"], ["stone_bull", "boar"]]:
		var def := FighterDef.load_from(balance, case[1])
		var view := FighterView.for_name(case[0], Color.WHITE)
		tree.root.add_child(view)
		view.setup(def)
		var s := FighterState.new()
		s.kind = def.kind
		s.gear = def.gear.duplicate()
		s.health = def.health
		for action: FighterState.Action in [FighterState.Action.FREE, FighterState.Action.ATTACK, FighterState.Action.DOWN]:
			s.action = action
			s.attack_index = 0 if action == FighterState.Action.ATTACK else -1
			for i in 20:
				s.action_tick = i
				view.show_state(s.to_array(), s, def, rules, 1.0, 1.0 / 60.0)
		check(view.find_children("*", "MeshInstance3D", true, false).size() > 4, case[0] + " çizilmedi")
		view.queue_free()
