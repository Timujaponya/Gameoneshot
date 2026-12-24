extends NetCase
## Sunucu, kapalı yerin içini dışarıdakine göndermez (docs/WORLD.md D.3, V-123).


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	start_server("yellow", false, RegionLayouts.Map.ATLAS)
	server.game.climate.hold(Climate.Kind.CLEAR)


func test_outsiders_learn_nothing_about_the_inside() -> void:
	var one := add_client()
	var two := add_client()
	run(60)
	var arena := server.world.arena
	var house := arena.enclosures.filter(func(shell: Enclosure) -> bool: return shell.kind == "house")[0] as Enclosure
	var door := house.doors[0]
	var way := door.side().cross(Vector3.UP)
	var step := door.position + way * 1.5
	if not house.covers(Vector2(step.x, step.z)):
		way = -way
	var inside := door.position + way * 2.2
	var middle := house.bounds.get_center()
	var behind := Vector3(middle.x, house.level, middle.y) + way * 9.0
	server.world.reset_fighter(one.id, behind, 0.0)
	server.world.reset_fighter(two.id, inside, 0.0)
	run(60)
	check(not one.shown.has(two.id), "duvarın ardındaki istemciye gitti")
	check(not two.shown.has(one.id), "içerideki dışarıdakini duvardan gördü")
	seen_events[0].clear()
	run(40, func(k: int) -> CombatInput: return command(Press.LIGHT if k == 1 else 0))
	check(seen_events[0].filter(func(e: CombatEvent) -> bool: return e.source == two.id).is_empty(), "içerideki vuruş dışarıdan duyuldu")
	# Kapının önüne gelince birbirlerini görürler.
	server.world.reset_fighter(one.id, door.position - way * 4.0, 0.0)
	run(30)
	check(one.shown.has(two.id) and two.shown.has(one.id), "açık kapıdan görünmüyor")
	# Yanındaki de görür.
	server.world.reset_fighter(one.id, inside + door.side() * 0.9, 0.0)
	run(30)
	check(one.shown.has(two.id), "aynı odadaki görünmüyor")
