extends EconomyCase
## Toplama, tükenme, başka yerde yeniden oluşma (B12 Toplama, B17 Kaynaklar).


func _stand_at_vein() -> int:
	var site: int = world.nodes.active.keys()[0]
	place(A, world.layout.sites[site].position)
	place(B, Vector3(-80, 0, -80))
	world.sync_gear(A)
	return site


func test_holding_gathers_one_unit_at_a_time() -> void:
	var site := _stand_at_vein()
	world.nodes.active[site].left = 3
	world.nodes.active[site].is_rich = false
	run(seconds("nodes.iron.gather_s") - 1, command(Press.INTERACT))
	check_eq(amount_of(A, "iron_ore"), 0, "erken verdi")
	run(1, command(Press.INTERACT))
	check_eq([amount_of(A, "iron_ore"), world.nodes.active[site].left], [1, 2], "ilk birim")
	run(100, command(0))
	check_eq(amount_of(A, "iron_ore"), 1, "tuş bırakılınca sürdü")


func test_tool_speeds_up_and_wears_out() -> void:
	var site := _stand_at_vein()
	world.nodes.active[site].left = 50
	var pickaxe := item("iron_pickaxe")
	pickaxe.durability = 1.5 / pickaxe.def.toughness
	give(A, pickaxe)
	run(roundi(seconds("nodes.iron.gather_s") * balance.num("nodes.tool_speed")) * 2, command(Press.INTERACT))
	check_eq(amount_of(A, "iron_ore"), 2, "aletle toplanan")
	check_eq(amount_of(A, "iron_pickaxe"), 0, "biten alet kırılmalı")


func test_empty_vein_reopens_elsewhere() -> void:
	var site := _stand_at_vein()
	var open := world.nodes.active.size()
	world.nodes.active[site].left = 1
	run(seconds("nodes.iron.gather_s"), command(Press.INTERACT))
	check(not world.nodes.active.has(site), "tükenmedi")
	check_eq(world.nodes.active.size(), open - 1, "açık damar")
	place(A, Vector3(-80, 0, 0))
	run(int(balance.num_range("nodes.iron.regrow_s").x * 60.0) - 2)
	check_eq(world.nodes.active.size(), open - 1, "erken açıldı")
	world.combat.tick += int(balance.num_range("nodes.iron.regrow_s").y * 60.0)
	run(1)
	check_eq(world.nodes.active.size(), open, "yeniden açılmadı")
	check(not world.nodes.active.has(site), "aynı yerde açıldı (B17)")


func test_full_bag_and_hits_do_not_waste_the_vein() -> void:
	var site := _stand_at_vein()
	world.nodes.active[site].left = 5
	while world.give(A, item_of("iron_ore", 1)):
		pass
	run(200, command(Press.INTERACT))
	check_eq(world.nodes.active[site].left, 5, "yer yokken damar eksildi")
	setup("yellow")
	site = _stand_at_vein()
	run(60, command(Press.INTERACT))
	world._queued.append(CombatEvent.create(Type.HIT, 9, Vector3.ZERO, A))
	run(1, command(Press.INTERACT))
	check(a.channel_tick <= 1, "vurulunca kesilmedi")


func test_rich_vein_gives_better_material() -> void:
	var site := _stand_at_vein()
	world.nodes.active[site].is_rich = true
	run(seconds("nodes.iron.gather_s"), command(Press.INTERACT))
	check_eq(bag(A)[0].quality, 1, "kalite")


func test_vale_has_open_sites_for_every_kind() -> void:
	var layout := RegionLayouts.vale()
	var kinds: Dictionary[String, int] = {}
	for site in layout.sites:
		kinds[site.kind] = kinds.get(site.kind, 0) + 1
		check(layout.arena.push_out(site.position, 0.4, 1.8).distance_to(site.position) < 0.01, "engel içinde: %s" % site.position)
	for kind: String in ["iron", "timber", "herb"]:
		check(kinds.get(kind, 0) > ResourceNodes.active_count(balance, kind, 1) + 3, "%s yeri az: %d" % [kind, kinds.get(kind, 0)])
	check_eq(layout.stations.filter(func(s: RegionLayout.Station) -> bool: return s.room < 0).size(), 11, "iş yeri")
	for station in layout.stations:
		var found := false
		for i in 16:
			var at := station.position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * 1.6
			found = found or (layout.arena.push_out(at, 0.35, 1.8).distance_to(at) < 0.01 and layout.station_near(at, 2.5) >= 0)
		check(found, "%s yanına gidilemiyor" % station.name)
