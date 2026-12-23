extends EconomyCase
## Dayanıklılık, üç durum, onarım tavanı, acil onarım (4.1-3, 9.37-9.39, 9.57).


func test_hits_wear_weapon_and_struck_armor() -> void:
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -1.4))
	run(60, command(Press.LIGHT))
	check(count(Type.HIT) > 0, "isabet yok")
	check(player(A).inventory.worn[0].durability < 1.0, "silah aşınmadı")
	var worn := player(B).inventory.worn.filter(func(one: Item) -> bool: return one != null and one.durability < 1.0)
	check(worn.size() >= 1, "zırh aşınmadı")
	check_eq(player(B).inventory.worn[0].durability, 1.0, "vurmayan silah aşındı")


func test_three_states_change_performance() -> void:
	var damage: Array[float] = []
	var armor: Array[float] = []
	for left: float in [1.0, 0.3, 0.0]:
		player(A).inventory.worn[ItemDef.Slot.WEAPON].durability = left
		player(A).inventory.worn[ItemDef.Slot.TORSO].durability = left
		world.sync_gear(A)
		damage.append(world.combat.defs[A].attacks[0].damage)
		armor.append(world.combat.defs[A].armor[BodyZones.Zone.TORSO])
	check(damage[0] > damage[1] and damage[1] > damage[2] and damage[2] > 0.0, "silah durumları: %s" % [damage])
	check(armor[0] > armor[1] and armor[1] > armor[2] and armor[2] > 0.0, "zırh durumları: %s" % [armor])


func test_quality_strengthens() -> void:
	var plain := FighterDef.for_gear(balance, 0, [item_of("steel_sword").code(0.4), 0, 0, 0, 0, 0])
	var fine := FighterDef.for_gear(balance, 0, [item_of("steel_sword", 1, 2).code(0.4), 0, 0, 0, 0, 0])
	check_near(fine.attacks[0].damage / plain.attacks[0].damage, 1.0 + 2.0 * balance.num("quality.power"), "kalite payı")


func test_full_repair_lowers_ceiling_and_gets_dearer() -> void:
	var sword := item("steel_sword")
	give(A, sword)
	player(A).money = 100000
	var prices: Array[int] = []
	var ceiling := 1.0
	for i in 20:
		sword.durability = 0.0
		var money := player(A).money
		if not act(A, Op.REPAIR, 0, 0, bag(A).find(sword)):
			break
		prices.append(money - player(A).money)
		check(sword.ceiling < ceiling and sword.durability == sword.ceiling, "tavan düşmedi")
		ceiling = sword.ceiling
	check(prices.size() > 3 and prices.size() < 20, "onarım bitmeliydi: %d" % prices.size())
	for i in range(1, prices.size()):
		check(prices[i] > prices[i - 1], "ucuzladı: %s" % [prices])
	check(was_told(A, Note.CANNOT_REPAIR), "tavan bitince haber yok")


func test_patch_gives_less_each_time_and_costs_more_ceiling() -> void:
	var sword := item("steel_sword")
	give(A, sword)
	give(A, item_of("repair_kit", 5))
	var gains: Array[float] = []
	var losses: Array[float] = []
	for i in 3:
		sword.durability = 0.1
		var ceiling := sword.ceiling
		check(act(A, Op.PATCH, 1, 0, 0), "acil onarım %d" % i)
		gains.append(sword.durability - 0.1)
		losses.append(ceiling - sword.ceiling)
	check(gains[0] > gains[1] and gains[1] > gains[2], "verim: %s" % [gains])
	check(losses[0] < losses[1] and losses[1] < losses[2], "tavan kaybı: %s" % [losses])
	check_eq(amount_of(A, "repair_kit"), 2, "takım")
	a.combat_ticks = 10
	check(not act(A, Op.PATCH, 1, 0, 0), "savaşta onarıldı")


func test_free_starter_is_repaired_free_and_replaced_when_broken() -> void:
	var worn := player(A).inventory.worn
	worn[0].durability = 0.5
	check(act(A, Op.REPAIR, 0, 0, GameWorld.WORN_PLACE), "parasız onarılamadı")
	worn[0].durability = 0.0
	worn[ItemDef.Slot.LEGS] = null
	check(act(A, Op.STARTER), "verilmedi")
	check_eq([worn[0].durability, worn[ItemDef.Slot.LEGS].is_starter], [1.0, true], "yeni takım")
	check(not act(A, Op.STARTER), "tamken yine verdi")
