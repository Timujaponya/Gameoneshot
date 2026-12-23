extends EconomyCase
## Izgara çanta, yığın, ağırlık ve fazla yük (9.17, B19).


func test_items_never_overlap_and_fill_the_grid() -> void:
	var inventory := world.new_inventory()
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var keys := ["steel_sword", "warden_blade", "leather_hood", "iron_ore", "warden_cuirass", "bandage", "large_potion"]
	for i in 300:
		if random.randf() < 0.6:
			inventory.take(item_of(keys[random.randi() % keys.size()]), false)
		elif not inventory.bag.is_empty():
			var index := random.randi() % inventory.bag.size()
			if random.randf() < 0.5:
				inventory.remove_from_bag(index)
			else:
				inventory.move(index, Vector2i(random.randi_range(-1, 9), random.randi_range(-1, 7)))
		var used: Dictionary[Vector2i, bool] = {}
		for one in inventory.bag:
			for x in one.def.grid.x:
				for y in one.def.grid.y:
					var cell := one.cell + Vector2i(x, y)
					check(not used.has(cell) and Rect2i(Vector2i.ZERO, inventory.grid).has_point(cell), "çakışma: %s" % cell)
					used[cell] = true


func test_stacks_merge_split_and_keep_quality_apart() -> void:
	var inventory := player(A).inventory
	give(A, item_of("iron_ore", 7))
	give(A, item_of("iron_ore", 7))
	check_eq(bag(A).map(func(one: Item) -> int: return one.count), [10, 4], "yığınlar")
	give(A, item_of("iron_ore", 2, 1))
	check_eq(bag(A).size(), 3, "farklı kalite karıştı")
	var part := inventory.remove_from_bag(0, 3)
	check_eq([part.count, bag(A)[0].count], [3, 7], "bölme")
	check(inventory.remove_from_bag(0, 8) == null, "olandan fazlası alındı")
	check(act(A, Op.MOVE, 1, 0, 0), "birleştirme")
	check_eq([bag(A)[0].count, bag(A)[1].count], [10, 1], "birleşen yığın")


func test_failed_wear_changes_nothing() -> void:
	# Bütün çanta dolu: büyük kılıcın yerine küçüğü sığar, küçüğün yerine büyüğü sığmaz.
	var inventory := player(A).inventory
	inventory.worn[0] = item("warden_blade")
	give(A, item("steel_sword"))
	while inventory.free_cell(item("bandage").def).x >= 0:
		give(A, item_of("small_potion", 5))
	check(not act(A, Op.WEAR, 0), "yer yokken kuşanıldı")
	check(was_told(A, Note.NO_ROOM), "haber verilmedi")
	check_eq([inventory.worn[0].def.key, bag(A)[0].def.key], ["warden_blade", "steel_sword"], "envanter bozuldu")


func test_overload_slows_and_blocks_sprint() -> void:
	place(A, Vector3(-20, 0, 0))
	world.sync_gear(A)
	run(30, command(Press.SPRINT, Vector2(1, 0), -PI / 2))
	var fast := a.velocity.length()
	while a.load <= 1.3:
		give(A, item_of("iron_ore", 5))
	run(30, command(Press.SPRINT, Vector2(1, 0), -PI / 2))
	check(not a.sprinting, "fazla yükle koştu")
	var walk: float = balance.num("movement.walk_speed")
	check_near(a.velocity.length(), walk * (1.0 - balance.num("bag.over_speed") * (a.load - 1.0)), "yüklü hız", 0.05)
	check(fast > walk, "yüksüz koşu")
	while world.give(A, item_of("iron_ore", 1)):
		pass
	check(a.load <= world.max_load and was_told(A, Note.TOO_HEAVY), "taşıma sınırı: %f" % a.load)


func test_take_off_and_drop_part_of_a_stack() -> void:
	check(act(A, Op.TAKE_OFF, 0, 0, 0), "çıkarılamadı")
	check_eq(world.combat.defs[A].attacks.size(), 0, "silahsız kalmalı")
	var index := give(A, item_of("wood", 6))
	check(act(A, Op.DROP, index, 2), "bırakılamadı")
	check_eq([amount_of(A, "wood"), all_items()["wood"]], [4, 6], "kereste")
