extends NetCase
## Pişmiş zemin (docs/WORLD.md D.1): iki taraf aynı yüksekliği bulur, çizilen ağ kurallarla aynıdır, bölge ve biyom
## ızgaradan okunur, büyük harita süresinde açılır.


func _spot(i: int) -> Vector2:
	return Vector2((i * 7919 % 20001) / 8.0, (i * 104729 % 20001) / 8.0) - Vector2.ONE * 1250.0


func test_every_side_finds_the_height_the_baker_found() -> void:
	# Mührü tools/atlas/ground.py yazar; her işletim sisteminde aynı çıkmalıdır. Adım 1/256 m, ara değer 1/16 kare.
	var ground := GroundGrid.read()
	var sum := 0
	for i in 10000:
		var at := _spot(i)
		sum += roundi(ground.height(at.x, at.y) * 4096.0) * (i % 97 + 1)
	check_eq(sum, ground.seal, "yükseklik mührü")


func test_server_and_client_stand_on_the_same_ground() -> void:
	start_server("yellow", false, RegionLayouts.Map.ATLAS)
	var client := add_client()
	run(60)
	check_eq(client.phase, MatchClient.Phase.PLAYING, "giremedi")
	var here := server.game.layout
	var there := client.layout
	check(here != there and here.arena.half_extent == 600.0, "aynı bölge nesnesi")
	var wrong := 0
	for i in 10000:
		var at := Vector3(_spot(i).x, 0, _spot(i).y)
		wrong += int(here.arena.base_height(at.x, at.z) != there.arena.base_height(at.x, at.z) or here.biome_at(at) != there.biome_at(at)
				or server.game.risk.at(at) != client.risk.at(at))
	check_eq(wrong, 0, "iki taraf ayrı zemin görüyor")
	check_eq(here.arena.boxes.size(), there.arena.boxes.size(), "engel sayısı")
	for i in range(0, here.arena.boxes.size(), 97):
		check(here.arena.boxes[i].center == there.arena.boxes[i].center, "engel %d" % i)
	var me := server.game.combat.fighters[client.id]
	check_near(me.position.y, here.arena.ground_height(me.position), "ayağı yerde", 0.01)


func test_the_atlas_agrees_with_the_ground() -> void:
	var ground := GroundGrid.shared()
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AtlasLayout.PATH))
	for site: Dictionary in atlas.sites:
		check_eq(RiskZones.KEYS[ground.zone_at(Vector3(site.x, 0, site.z))], site.zone, "%s bölgesi" % site.name)
	for road: Dictionary in atlas.roads:
		for point: Array in road.points:
			if absf(ground.height(point[0], point[1]) - float(point[2])) > 0.06 or ground.worn_at(point[0], point[1]) < 0.0:
				check(false, "yol zeminde değil: %s-%s %s" % [road.from, road.to, point])
				break
	for i in ground.biomes.size():
		check_eq(ground.biomes[i], LookBook.section("surfaces", "grounds").keys()[i], "biyom sırası")


func test_zones_and_biomes_may_have_any_shape() -> void:
	# İki parçalı kırmızı ve karışık bir köşe: dilim ya da dikdörtgen varsayılmaz.
	var ground := GroundGrid.new()
	ground.edge = 4.0
	ground.side = 5
	ground.biomes = ["forest", "swamp", "steppe", "mountain", "volcanic"]
	ground.heights.resize(25)
	ground.shares.resize(100)
	ground.zones.resize(25)
	ground.zones[0] = 2
	ground.zones[24] = 2
	ground.shares[12 * 4] = 100
	ground.shares[12 * 4 + 3] = 90
	ground.shares[13 * 4 + 1] = 120
	var layout := RegionLayout.new()
	layout.ground = ground
	layout.arena = CombatArena.new()
	var risk := RiskZones.new(balance, layout.slices_or("yellow"), layout)
	check_eq([risk.at(Vector3(-4, 0, -4)), risk.at(Vector3.ZERO), risk.at(Vector3(3.4, 0, 3.4))], [2, 0, 2], "ayrı parçalar")
	check_eq([layout.biome_at(Vector3.ZERO), layout.biome_at(Vector3(2, 0, 0)), layout.biome_at(Vector3(-2, 0, 0))],
			["swamp", "forest", "forest"], "en büyük pay")
	check_near(risk.loss_at(Vector3(-4, 0, -4)).x, balance.num_range("equipment_loss.red").x, "kayıp payı")


func test_drawn_ground_is_the_ground_you_walk_on() -> void:
	var layout := AtlasLayout.build(1)
	check_eq(layout.arena.half_extent, 600.0, "ilk açılış")
	var view := GroundView.new()
	tree.root.add_child(view)
	view.start(layout)
	view.finish()
	var at := layout.bind_points[0].position
	view.follow(at, true)
	var chunks := view._near.size()
	check(chunks >= 9 and chunks <= 25, "sık parça %d" % chunks)
	for chunk in view._far:
		check(view._near.has(chunk) != view._far[chunk].visible, "parça iki kez çiziliyor ya da hiç")
		check(view._away(chunk, at) >= GroundView.NEAR or view._near.has(chunk), "yakın parça seyrek")
	var worst := 0.0
	for part: MeshInstance3D in view._near.values():
		var points: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 7):
			var spot := points[i] + part.position
			worst = maxf(worst, absf(spot.y - RegionView.shown_height(layout.arena, spot.x, spot.z)))
	check(worst < 0.001, "çizilen zemin %f m ayrı" % worst)
	# Uzaklaşınca bırakılır, ışınlanınca ayağın altı aynı karede hazırdır.
	view.follow(Vector3(500, 0, -500))
	check(view._near.keys().any(func(chunk: Vector2i) -> bool: return view._away(chunk, Vector3(500, 0, -500)) == 0.0), "ayağın altı seyrek")
	check(view._near.size() < chunks, "eski parçalar duruyor")
	view.queue_free()
	await tree.process_frame


func test_patches_follow_the_player() -> void:
	var made: Array[Vector2i] = []
	var patches := Patches.new(10.0, 25.0, func(cell: Vector2i) -> Node3D:
		made.append(cell)
		return Node3D.new() if cell.x >= 0 else null)
	tree.root.add_child(patches)
	patches.follow(Vector3(5, 0, 5))
	var first := made.size()
	check(first >= 25 and made.has(Vector2i(2, 0)) and made.has(Vector2i(-2, 0)), "çevre kurulmadı")
	patches.follow(Vector3(6, 0, 5))
	check_eq(made.size(), first, "boşuna iş")
	patches.follow(Vector3(15, 0, 5))
	check_eq(made.size(), first + Patches.PER_FRAME, "bir karede kurulan")
	patches.follow(Vector3(500, 0, 500))
	check(not patches._made.has(Vector2i(0, 0)) and patches._made.has(Vector2i(50, 50)), "ışınlanınca")
	patches.queue_free()
	await tree.process_frame


func test_the_wide_world_opens_in_time() -> void:
	Settings.current.quality = 2
	var options := LaunchOptions.parse(["--host", "--world=", "--port=24878", "--name=Deneme", "--profile="], 24878)
	check_eq([options.map, LaunchOptions.parse(["--host"], 1).world], [RegionLayouts.Map.ATLAS, LaunchOptions.DEFAULT_WORLD], "oyunun haritası")
	check_eq(LaunchOptions.parse(["--host", "--map=world"], 1).world, "", "eski harita oyuncunun kaydına yazılıyor")
	LaunchOptions.current = options
	var saved := Settings.current
	var from := Time.get_ticks_msec()
	var game: OnlineGame = (load(LaunchOptions.ONLINE_SCENE) as PackedScene).instantiate()
	tree.root.add_child(game)
	Settings.current = saved
	var longest := 0
	var last := from
	while Time.get_ticks_msec() - from < 60000 and not game._views.has(game.player_id):
		await tree.physics_frame
		longest = maxi(longest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	var spent := Time.get_ticks_msec() - from
	print("         ilk açılış: %d ms'de açıldı, en uzun kare %d ms" % [spent, longest])
	check(game._views.has(game.player_id), "dünya açılmadı")
	# Hedef 5 saniyedir (docs/WORLD.md); paylaşılan deneme makinesine pay bırakılır.
	check(spent < 15000, "%d ms sürdü" % spent)
	check_eq(game._retries, 0, "bağlantı koptu")
	check(game._region.map_image.get_width() > 600 and game._hud.has_map(), "harita yok")
	await _check_arrival(game)
	game.queue_free()
	await tree.process_frame
	LaunchOptions.current = LaunchOptions.new()
	Settings.current = Settings.new()
	LookPaint.set_rich(tree, false)


## Işınlanınca (ölüm, Inner Domain, panel) şehir perde arkasında kurulur: oyun donmaz, oyuncu görmediği yerde yürümez.
func _check_arrival(game: OnlineGame) -> void:
	var server: MatchServer = game.find_children("*", "ServerHost", true, false)[0].server
	var way := 1.0 if game.client.shown[game.player_id].position.x < 0.0 else -1.0
	for spot: Vector3 in [Vector3(560 * way, 0, -560), game.client.layout.places[0].position]:
		spot.y = game.client.layout.arena.base_height(spot.x, spot.z) + 0.1
		server.world.fighters[game.player_id].position = spot
		var is_veiled := false
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 20000:
			await tree.process_frame
			if game._is_arriving:
				is_veiled = true
				check(game._hud._veil.visible and game._hud._veil.modulate.a == 1.0, "perde inmedi")
				Input.action_press(&"move_forward")
				check(game._read_input().move == Vector2.ZERO, "perde arkasında yürüdü")
				Input.action_release(&"move_forward")
			elif is_veiled:
				break
		check(is_veiled and not game._is_arriving, "%s: perde %s, oyuncu %s" % [spot, "kalkmadı" if is_veiled else "inmedi", game.client.shown[game.player_id].position])
	for i in 200:
		if not game._hud._veil.visible:
			break
		await tree.process_frame
	check(not game._hud._veil.visible and game._hud._notice == "", "perde kalkmadı")
	check_eq(game._retries, 0, "ışınlanınca bağlantı koptu")


func test_running_downhill_on_a_road_keeps_the_feet_down() -> void:
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AtlasLayout.PATH))
	var layout := AtlasLayout.build(AtlasLayout.LAST_STAGE)
	var world := GameWorld.new(balance, layout, "yellow", 1)
	var s := world.add_player(1)
	# Yolların en dik on yeri, aşağı doğru.
	var steep: Array[Array] = []
	for road: Dictionary in atlas.roads:
		for i in road.points.size() - 1:
			var a := Vector3(road.points[i][0], road.points[i][2], road.points[i][1])
			var b := Vector3(road.points[i + 1][0], road.points[i + 1][2], road.points[i + 1][1])
			var slope := (b.y - a.y) / maxf(1.0, Vector2(b.x - a.x, b.z - a.z).length())
			steep.append([absf(slope), a if slope < 0.0 else b, b if slope < 0.0 else a])
	steep.sort_custom(func(one: Array, other: Array) -> bool: return one[0] > other[0])
	for k in 10:
		var way: Vector3 = steep[k][2] - steep[k][1]
		var walk := command(Press.SPRINT, Vector2(way.x, way.z).normalized())
		walk.aim_yaw = atan2(-way.x, -way.z)
		world.combat.reset_fighter(1, steep[k][1], walk.aim_yaw)
		var airborne := 0
		for i in 90:
			world.step({1: walk})
			airborne += int(not s.grounded)
		check(airborne < 5, "%.2f eğimde %d adım havada" % [steep[k][0], airborne])


func test_water_is_seen_from_above() -> void:
	# Godot'da ön yüz saat yönündedir; ters sarılan şerit yalnızca alttan görünür.
	var layout := AtlasLayout.build(3)
	check(not layout.streams.is_empty(), "atlasta akarsu yok")
	check(not layout.ponds.is_empty(), "atlasta gölet yok")
	var view := WaterViews.new()
	view.build(layout.ponds, layout.streams)
	for part: MeshInstance3D in view.get_children():
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var hidden := 0
		for i in range(0, order.size(), 3):
			var a := points[order[i]]
			if (points[order[i + 2]] - a).cross(points[order[i + 1]] - a).y <= 0.0:
				hidden += 1
		check_eq(hidden, 0, "alta bakan üçgen")
	view.free()


## Girişte çevre karelere bölünür: süre dolunca durur, bitince ardından gelen follow'a iş kalmaz.
func test_gathering_spreads_the_first_view_over_frames() -> void:
	var made: Array[Vector2i] = []
	var patches := Patches.new(10.0, 25.0, func(cell: Vector2i) -> Node3D:
		made.append(cell)
		OS.delay_msec(3)
		return Node3D.new())
	var at := Vector3(5, 0, 5)
	check(not patches.gather(at, Time.get_ticks_msec() + 5), "hepsi tek karede kuruldu")
	check(made.size() >= 1 and made.size() < 6, "ilk karede %d parça" % made.size())
	while not patches.gather(at, Time.get_ticks_msec() + 5):
		pass
	var count := made.size()
	check(not patches.follow(at, true), "follow yeniden kurdu")
	check_eq(made.size(), count, "parça sayısı")
	patches.free()
