extends EconomyCase
## Gizli kaynaklar ve toplama becerisinin payı (B12 Toplama ve üretim).


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for i in 24:
		layout.add_site("herb", -60.0 + 5.0 * i, -60.0)


func _hidden() -> int:
	for site in world.nodes.active:
		if world.nodes.active[site].level > 0:
			return site
	return -1


func _set_level(level: int) -> void:
	var book := world.experience.book
	player(A).growth.xp[book.by_key("gathering").index] = book.xp_for(level)


func test_only_a_skilled_eye_finds_it() -> void:
	var site := _hidden()
	check(site >= 0, "gizli damar açılmadı")
	var vein := world.nodes.active[site]
	place(A, world.layout.sites[site].position)
	world.sync_gear(A)
	_set_level(vein.level - 1)
	run(61)
	check(not vein.is_open_to(A), "acemi gördü")
	run(400, command(Press.INTERACT))
	check(not vein.is_open_to(A) and vein.left > 0, "acemi topladı")
	_set_level(vein.level)
	run(61)
	check(vein.is_open_to(A) and was_told(A, Note.HIDDEN_FOUND), "usta göremedi")
	check(not vein.is_open_to(B), "B de gördü")
	var left := vein.left
	run(500, command(Press.INTERACT))
	check(not world.nodes.active.has(site) or vein.left < left, "usta toplayamadı")
	check(bag(A).any(func(one: Item) -> bool: return one.quality == int(balance.num("nodes.hidden.quality"))), "seçkin çıkmadı")


func test_it_hides_again_elsewhere() -> void:
	var site := _hidden()
	place(A, Vector3(90, 0, 90))
	var hidden := func() -> int: return world.nodes.active.values().filter(func(one: ResourceNodes.Vein) -> bool: return one.level > 0).size()
	var before: int = hidden.call()
	world.nodes.active[site].left = 1
	world.nodes.take(site, world.combat.tick)
	check_eq(hidden.call(), before - 1, "tükenmedi")
	world.combat.tick += 60 * 60 * 60
	run(1)
	check_eq(hidden.call(), before, "yeniden saklanmadı")
	check(not world.nodes.active.has(site) or world.nodes.active[site].level == 0, "aynı yerde saklandı (B17)")


func test_it_survives_the_save() -> void:
	var site := _hidden()
	var level := world.nodes.active[site].level
	var rows: Dictionary = JSON.parse_string(JSON.stringify(world.nodes.to_data(world.combat.tick)))
	world.nodes.apply_data(rows, world.combat.tick)
	check_eq(world.nodes.active[site].level, level, "gizliliği kayboldu")


func test_expertise_adds_units_and_quality() -> void:
	var gains := func(level: int) -> int:
		var total := 0
		for i in 400:
			var one := item_of("herb", 1)
			world.nodes.improve(one, level)
			total += one.count - 1 + one.quality
		return total
	check_eq(gains.call(0), 0, "acemiye fazlası")
	check(gains.call(40) > 100, "ustanın payı yok")
