extends EconomyCase
## Garantili üretim, kalite, kritik geliştirme (B12 Üretim, B10 Onarım ve geliştirme).


func test_ore_to_sword_is_guaranteed() -> void:
	give(A, item_of("iron_ore", 8))
	give(A, item_of("wood", 5))
	give(A, item_of("hide", 1))
	for i in 4:
		check(act(A, Op.CRAFT, 0, 0, recipe("iron_ingot")), "külçe %d" % i)
	check(act(A, Op.CRAFT, 0, 0, recipe("steel_sword")), "kılıç")
	check_eq(bag(A).map(func(one: Item) -> String: return one.def.key), ["steel_sword"], "çantada kalan")
	check(not bag(A)[0].is_starter, "üretilen satılamaz sayıldı")


func test_missing_material_station_or_room_spends_nothing() -> void:
	give(A, item_of("iron_ingot", 3))
	check(not act(A, Op.CRAFT, 0, 0, recipe("steel_sword")), "eksik malzeme")
	check_eq(amount_of(A, "iron_ingot"), 3, "malzeme harcandı")
	give(A, item_of("herb", 6))
	place(A, Vector3(-50, 0, 0))
	check(act(A, Op.CRAFT, 0, 0, recipe("bandage")), "sargı her yerde yapılmalı")
	check(not act(A, Op.CRAFT, 0, 0, recipe("small_potion")), "kazansız iksir")
	check(not act(A, Op.CRAFT, 0, 0, 999), "olmayan tarif")
	check_eq(amount_of(A, "herb"), 4, "kanotu")
	place(A, TOWN)
	setup("yellow")
	give(A, item_of("hide", 10))
	while player(A).inventory.free_cell(item("leather_vest").def).x >= 0:
		give(A, item("leather_vest"))
	var before := all_items()
	check(not act(A, Op.CRAFT, 0, 0, recipe("leather_vest")), "yersiz üretim")
	check_eq(all_items(), before, "eşya değişti")


func test_material_and_skill_set_minimum_quality() -> void:
	for rich: int in [0, 1]:
		for practice: int in [0, 25]:
			var lowest := 9
			var highest := 0
			for i in 60:
				setup("yellow", i)
				player(A).practice["leatherwork"] = practice
				give(A, item_of("hide", 2, rich))
				act(A, Op.CRAFT, 0, 0, recipe("leather_hood"))
				lowest = mini(lowest, bag(A)[0].quality)
				highest = maxi(highest, bag(A)[0].quality)
			var floor_quality: int = rich + (1 if practice > 0 else 0)
			check_eq(lowest, floor_quality, "en düşük kalite (iyi malzeme %d, ustalık %d)" % [rich, practice])
			check(highest <= mini(floor_quality + 1, 2), "rastlantı sınırı aştı: %d" % highest)


func test_upgrade_is_guaranteed_until_the_critical_step() -> void:
	var lost := 0
	for i in 60:
		setup("yellow", i)
		var sword := item("steel_sword")
		give(A, sword)
		give(A, item_of("iron_ingot", 10))
		give(A, item_of("iron_ingot", 10))
		check(act(A, Op.UPGRADE, 0) and act(A, Op.UPGRADE, 0), "garantili artırım")
		check_eq(bag(A)[0].quality, 2, "kalite")
		check(Crafting.is_critical(bag(A)[0], balance), "son basamak kritik olmalı")
		act(A, Op.UPGRADE, 0)
		check_eq(amount_of(A, "iron_ingot"), 8, "malzeme")
		if amount_of(A, "steel_sword") == 0:
			lost += 1
		else:
			check_eq(bag(A)[bag(A).find_custom(func(one: Item) -> bool: return one.def.key == "steel_sword")].quality, 3, "üstat işi")
	check(lost > 10 and lost < 40, "yok olan: %d/60" % lost)
