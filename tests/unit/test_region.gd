extends TestCase
## Kül Vadisi: iki tarafta aynı kurulur, önemli yerler açıktır, keşif-savaş-ganimet-ölüm döngüsü oynanabilir.

var balance: Node
var layout: RegionLayout


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	layout = RegionLayouts.build(RegionLayouts.Map.VALE)


func test_two_builds_are_identical() -> void:
	var other := RegionLayouts.vale()
	check_eq(other.arena.boxes.size(), layout.arena.boxes.size(), "engel sayısı")
	for i in layout.arena.boxes.size():
		check(other.arena.boxes[i].center == layout.arena.boxes[i].center, "engel %d" % i)


func test_spawns_and_nests_are_not_inside_obstacles() -> void:
	var spots: Array[Vector3] = []
	for point in layout.bind_points:
		for spawn in point.spawns:
			spots.append(spawn.origin)
	for camp in layout.camps:
		spots.append_array(camp.spots)
	check(spots.size() >= 21, "yer sayısı %d" % spots.size())
	for spot in spots:
		var pushed := layout.arena.push_out(spot, 0.6, 2.5)
		check(pushed.distance_to(spot) < 0.01, "engelin içinde: %s" % spot)


func test_slopes_are_walkable() -> void:
	var steepest := 0.0
	for x in range(-78, 78, 2):
		for z in range(-78, 78, 2):
			var here := layout.arena.base_height(x, z)
			steepest = maxf(steepest, absf(layout.arena.base_height(x + 1, z) - here))
			steepest = maxf(steepest, absf(layout.arena.base_height(x, z + 1) - here))
	check(steepest < 0.45, "en dik eğim %f" % steepest)


func test_feet_stay_on_ground_downhill() -> void:
	var world := GameWorld.new(balance, layout, "yellow", 1)
	var s := world.add_player(1)
	var walk := CombatInput.new()
	walk.buttons = CombatInput.Press.SPRINT
	walk.move = Vector2(1, -0.4).normalized()
	walk.aim_yaw = atan2(-walk.move.x, -walk.move.y)
	world.combat.reset_fighter(1, Vector3(-36, layout.arena.base_height(-36, 52), 52), walk.aim_yaw)
	var airborne := 0
	for i in 300:
		world.step({1: walk})
		airborne += int(not s.grounded)
	check(airborne < 5, "%d adım havada" % airborne)
	check(s.position.x > -28.0, "ilerlemedi: %s" % s.position)


## Bölgenin tamamı deneme oyuncusuyla: gulyabani yuvaları, ganimet; ölürse cesedine döner.
func test_explorer_completes_the_loop() -> void:
	var world := GameWorld.new(balance, layout, "yellow", 3)
	var s := world.add_player(1)
	var route: Array[Vector3] = []
	for camp in layout.camps:
		if camp.creature == "ghoul":
			route.append(camp.spots[0])
	var bot := ExplorerBot.new(balance, route)
	var seen: Dictionary[int, int] = {}
	for i in 60 * 420:
		for event in world.step({1: bot.think(s, world.combat.fighters, world.combat.defs, world.objects.all, layout.arena)}):
			var is_mine := event.source == 1 or event.target == 1
			if event.type == CombatEvent.Type.DIED and event.target >= Creatures.FIRST_ID:
				seen[-1] = seen.get(-1, 0) + 1
			elif is_mine:
				seen[event.type] = seen.get(event.type, 0) + 1
	print("         7 dk: %d gulyabani, %d eşya alındı, %d kez öldü, %d kez doğdu" % [seen.get(-1, 0),
			seen.get(CombatEvent.Type.PICKED_UP, 0), seen.get(CombatEvent.Type.DIED, 0), seen.get(CombatEvent.Type.RESPAWNED, 0)])
	check(seen.get(-1, 0) >= 3, "yaratık yenemedi")
	check(seen.get(CombatEvent.Type.PICKED_UP, 0) >= 1, "ganimet alamadı")
	check(s.position.is_finite(), "yer")
