extends CombatCase
## Hareket, engeller, iç içe geçmeme (B3 Stamina, 9.12, B2 Fiziksel isabet).


func test_facing_follows_aim_not_movement() -> void:
	run(30, command(0, Vector2(1, 0), 0.5))
	check_near(a.yaw, 0.5, "yön", 0.001)
	check(a.position.x > 1.0, "yana yürümedi")


func test_oversized_move_input_gives_no_speed() -> void:
	run(60, command(0, Vector2(50, 0)))
	check_near(a.velocity.x, rules.walk_speed, "hız", 0.01)


func test_fighters_do_not_overlap() -> void:
	run(120, command(Press.SPRINT, Vector2(0, -1)))
	var gap := a.position.distance_to(b.position)
	check(gap >= BodyZones.RADIUS * 2.0 - 0.01, "iç içe geçti: %f" % gap)


func test_standing_fighter_is_pushed_only_a_little() -> void:
	var start := b.position
	run(60, command(0, Vector2(0, -1)))
	check(b.position.distance_to(start) < rules.walk_speed * 0.4, "duran savaşçı fazla itildi")


func test_walls_block_movement() -> void:
	world.arena.add_box(Vector3(2, 1, 0), Vector3(1, 2, 4))
	run(120, command(0, Vector2(1, 0)))
	check_near(a.position.x, 1.5 - BodyZones.RADIUS, "duvar önü", 0.01)


func test_rotated_wall_pushes_along_its_face() -> void:
	world.arena.add_box(Vector3(2, 1, 0), Vector3(1, 2, 8), PI / 4)
	run(120, command(0, Vector2(1, 0)))
	check(absf(a.position.z) > 0.5, "eğik duvar boyunca kaymadı")


func test_low_step_is_climbed_and_high_box_needs_jump() -> void:
	world.arena.add_box(Vector3(3, 0.1, 0), Vector3(2, 0.2, 4))
	run(50, command(0, Vector2(1, 0)))
	check_near(a.position.y, 0.2, "basamak", 0.001)


func test_arena_edge_holds() -> void:
	world.arena.half_extent = 3.0
	run(120, command(0, Vector2(1, 0)))
	check_near(a.position.x, 3.0 - BodyZones.RADIUS, "sınır", 0.001)
