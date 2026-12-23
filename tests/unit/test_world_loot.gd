extends WorldCase
## Fiziksel ganimet, nesne bütçesi, sabit havuz, envanter (B10, 4.1-2, 9.13).


func _press_interact() -> void:
	run(1, command(Press.INTERACT))
	run(1)


func test_first_to_reach_takes_it() -> void:
	# Öncelik penceresi yok: savaşa katılmamış B de alabilir (B10).
	world.objects.drop_item(item("steel_sword"), Vector3(0, 0, -1), world.combat.tick)
	run(1, command(), command(Press.INTERACT, Vector2.ZERO, PI))
	check_eq(bag(B).size(), 1, "alan")
	_press_interact()
	check_eq(bag(A).size(), 0, "aynı eşya iki kez alındı")


func test_simultaneous_pickup_gives_one_item() -> void:
	world.objects.drop_item(item("steel_sword"), Vector3(0, 0, -0.7), world.combat.tick)
	run(2, command(Press.INTERACT), command(Press.INTERACT, Vector2.ZERO, PI))
	check_eq(bag(A).size() + bag(B).size(), 1, "eşya sayısı")


func test_items_vanish_after_their_life() -> void:
	var life: Vector2 = balance.num_range("loot.despawn_s")
	for i in 10:
		world.objects.drop_item(item("bandage"), Vector3(20, 0, 0), world.combat.tick)
	run(int(life.x * 60.0) - 1)
	check_eq(world.objects.all.size(), 10, "45 sn'den önce")
	run(int((life.y - life.x) * 60.0) + 2)
	check_eq(world.objects.all.size(), 0, "60 sn'den sonra")


func test_limit_removes_unseen_and_oldest_first() -> void:
	var limit := int(balance.num("world_objects.item_limit"))
	var near := world.objects.drop_item(item("bandage"), Vector3(1, 0, 3), 0)
	var far: Array[WorldObject] = []
	for i in limit + 2:
		far.append(world.objects.drop_item(item("bandage"), Vector3(80, 0, i % 7), i + 1))
	run(1)
	check_eq(world.objects.all.size(), limit, "bölge sınırı")
	check(world.objects.all.has(near.id), "görülen nesne temizlendi")
	check(not world.objects.all.has(far[0].id) and world.objects.all.has(far[-1].id), "en eski önce gitmeli")


func test_wearing_changes_combat_values_out_of_combat_only() -> void:
	give(A, item("warden_blade"))
	var blade := bag(A)[0].def.id
	a.combat_ticks = 100
	check(not world.act(A, GameWorld.Op.WEAR, 0, blade), "savaşta kuşanıldı (9.13)")
	a.combat_ticks = 0
	check(not world.act(A, GameWorld.Op.WEAR, 0, blade + 1), "eskimiş istek kabul edildi")
	check(world.act(A, GameWorld.Op.WEAR, 0, blade), "kuşanılamadı")
	check_eq(world.combat.defs[A].weapon, "greatsword", "silah")
	check_eq(bag(A)[0].def.key, "worn_sword", "eski silah çantaya geçmeli")
	give(A, item("leather_hood"))
	world.act(A, GameWorld.Op.WEAR, 1, bag(A)[1].def.id)
	check_near(world.combat.defs[A].armor[BodyZones.Zone.HEAD], 8.0, "başlık zırhı")
	check_eq(a.gear, world.combat.defs[A].gear, "görünen takım")


func test_heavy_armour_slows_dodge() -> void:
	var light := world.combat.defs[A].armor_weight
	var cost := FighterStep.dodge_cost(a, world.combat.defs[A], world.combat.rules)
	for key: String in ["warden_helm", "warden_cuirass", "warden_gauntlets", "warden_greaves"]:
		check(world.act(A, GameWorld.Op.WEAR, give(A, item(key))), "kuşanılamadı: %s" % key)
	check(world.combat.defs[A].armor_weight > light * 2.0, "ağırlık %f" % world.combat.defs[A].armor_weight)
	check(FighterStep.dodge_cost(a, world.combat.defs[A], world.combat.rules) > cost, "kaçış pahalanmadı")
	check(world.combat.defs[A].poise > balance.num("fighters.player.poise"), "zırhın poise katkısı yok (9.17)")


func test_full_bag_leaves_item_on_ground() -> void:
	while world.players[A].inventory.free_cell(item("iron_pickaxe").def).x >= 0:
		give(A, item("iron_pickaxe"))
	while world.players[A].inventory.free_cell(item("bandage").def).x >= 0:
		give(A, item("steel_sword") if bag(A).is_empty() else item_of("small_potion", 5))
	world.objects.drop_item(item("bandage"), Vector3(0, 0, 0.5), world.combat.tick)
	_press_interact()
	check_eq(count(Type.BAG_FULL), 1, "çanta dolu uyarısı")
	check_eq(world.objects.all.size(), 1, "eşya kayboldu")
	check(world.act(A, GameWorld.Op.DROP, 0, bag(A)[0].def.id), "bırakılamadı")
	check_eq(world.objects.all.size(), 2, "bırakılan eşya yerde yok")


func test_bandage_treats_worst_wound() -> void:
	give(A, item("bandage"))
	check(not world.act(A, GameWorld.Op.USE, 0, bag(A)[0].def.id), "yarasızken harcandı")
	a.wounds = [0.1, 0.8, 0.0, 0.2]
	check(world.act(A, GameWorld.Op.USE, 0, bag(A)[0].def.id), "kullanılamadı")
	check_near(a.wounds[1], 0.2, "yara", 0.001)
	check_eq(bag(A).size(), 0, "sargı kaldı")


func test_part_durability_follows_zone_damage() -> void:
	var helm := item("warden_helm").def
	check_near(LootRules.part_durability(helm, [0.0, 90.0, 90.0, 90.0], 100.0), 1.0, "hasarsız parça %100")
	check_near(LootRules.part_durability(helm, [25.0, 0.0, 0.0, 0.0], 100.0), 0.75, "hasarlı parça")
	check_near(LootRules.part_durability(helm, [130.0, 0.0, 0.0, 0.0], 100.0), 0.0, "parçalanmış")
	check_near(LootRules.part_durability(item("warden_blade").def, [99.0, 99.0, 99.0, 99.0], 1.0), 1.0, "silah")
