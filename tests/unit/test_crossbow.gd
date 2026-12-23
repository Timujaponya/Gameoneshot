extends AbilityCase
## Arbalet: önceden kurma, hareketli ve hareketsiz yükleme, aşamalar (9.35, 9.36).

const FORWARD := Vector2(0, 1)


func _take(weapon: String, distance: float = 8.0, spare: String = "") -> void:
	setup(distance)
	arm(A, weapon, spare)
	world.arrows = ArrowTip.shared(balance)


func _stages() -> int:
	return world.defs[A].load_ticks.size()


## Kurmayı başlatır ve bitirir.
func _load() -> void:
	run(2, command(Press.LIGHT))
	run(200)


func _fire() -> void:
	run(20, command(Press.LIGHT))
	run(40)


func test_empty_crossbow_loads_before_it_shoots() -> void:
	_take("light_crossbow")
	run(2, command(Press.LIGHT))
	check_eq(a.action, Action.RELOAD, "kurmaya başlamadı")
	run(200)
	check_eq([a.loaded, count(Type.LOADED), count(Type.SHOT)], [2, 2, 0], "kurma")
	_fire()
	check_eq([count(Type.SHOT), a.loaded], [1, 0], "atış")
	check(dealt() > 0.0, "isabet")
	run(20, command(Press.LIGHT))
	check_eq(count(Type.SHOT), 1, "kurmadan attı")


func test_loaded_crossbow_waits_ready_without_tiring() -> void:
	_take("light_crossbow")
	_load()
	run(300, command(0, FORWARD * 0.0))
	check_eq(a.loaded, 2, "kurulu kalmadı")
	run(400, command(Press.LIGHT))
	check_eq([a.action, a.stamina], [Action.DRAW, world.defs[A].stamina], "nişanda yoruldu")


func test_light_loads_on_the_move_heavy_does_not() -> void:
	_take("light_crossbow", 60.0)
	var from := a.position
	run(2, command(Press.LIGHT, FORWARD))
	run(120, command(0, FORWARD))
	check_eq(a.loaded, _stages(), "hafif arbalet yürürken kurulmadı")
	check(a.position.distance_to(from) > 1.0, "kurarken yürümedi")
	_take("heavy_crossbow", 60.0)
	run(2, command(Press.LIGHT, FORWARD))
	run(120, command(0, FORWARD))
	check_eq(a.loaded, 0, "ağır arbalet yürürken kuruldu")
	run(30)
	_load()
	check_eq(a.loaded, _stages(), "dururken kurulmadı")


func test_interruption_keeps_the_finished_stages() -> void:
	_take("heavy_crossbow")
	run(2, command(Press.LIGHT))
	run(world.defs[A].load_ticks[0] + world.defs[A].load_ticks[1] / 2)
	check_eq(a.loaded, 1, "ilk aşama")
	run(2, command(Press.DODGE, Vector2(1, 0)))
	check_eq(a.action, Action.DODGE, "kaçış kurmayı kesmedi")
	run(60)
	check_eq(a.loaded, 1, "aşama kayboldu")
	log.clear()
	_load()
	check_eq(count(Type.LOADED), 2, "baştan kurdu")


func test_stagger_interrupts_the_loading() -> void:
	_take("light_crossbow")
	run(2, command(Press.LIGHT))
	run(world.defs[A].load_ticks[0] + 4)
	world._stagger(a, 30, B, log)
	run(100)
	check_eq(a.loaded, 1, "sersemlik")


func test_two_crossbows_keep_their_own_load() -> void:
	_take("light_crossbow", 8.0, "heavy_crossbow")
	_load()
	run(2, command(Press.SWAP))
	run(60)
	check_eq([a.loaded, a.spare_loaded], [0, 2], "yedek kurulu kalmalı")
	# Savaş dünyası silahı değiştirmez; envanterin yaptığı değişim kurulu hâli bozmamalı.
	arm(A, "heavy_crossbow", "light_crossbow")
	check_eq([a.loaded, a.spare_loaded], [0, 2], "değişim kurulu hâli sildi")
	arm(A, "steel_sword", "light_crossbow")
	check_eq([a.loaded, a.spare_loaded], [0, 2], "yedeğin hâli silindi")
	arm(A, "steel_sword", "hunting_bow")
	check_eq(a.spare_loaded, 0, "çıkan silahın hâli kaldı")


func test_heavy_hits_harder_and_loads_longer() -> void:
	var totals: Array[float] = []
	var harms: Array[float] = []
	for weapon: String in ["light_crossbow", "heavy_crossbow"]:
		_take(weapon, 6.0)
		var ticks := 0.0
		for one in world.defs[A].load_ticks:
			ticks += one
		totals.append(ticks)
		_load()
		_fire()
		harms.append(dealt())
	check(totals[1] > totals[0] * 1.5 and harms[1] > harms[0] * 1.4, "süre %s, hasar %s" % [totals, harms])


func test_venom_bolt_poisons() -> void:
	_take("light_crossbow", 6.0)
	a.ammo = ItemCatalog.shared(balance).by_key("venom_bolt").id
	a.ammo_left = 3
	_load()
	_fire()
	check(b.effects[Status.POISON] > 0, "zehir")
	check_eq(a.ammo_left, 2, "cıvata eksilmedi")


func test_pinning_bolt_roots() -> void:
	_take("light_crossbow", 6.0)
	use(Slot.WEAPON, 60)
	check(log.any(func(e: CombatEvent) -> bool: return e.type == Type.AFFLICTED and e.zone == Status.ROOT), "çivilemedi")
