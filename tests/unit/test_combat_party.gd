extends CombatCase
## Dost ateşi (B4, B17): parti içi hasar bölgenin çarpanıyla işler.


func _swing() -> void:
	setup(1.4)
	run(60, command(Press.LIGHT))


func test_strangers_take_full_damage_everywhere() -> void:
	_swing()
	var full := first(Type.HIT).damage
	setup(1.4)
	world.friendly_fire = balance.num("friendly_fire.green")
	world.parties = {A: 1, B: 2}
	run(60, command(Press.LIGHT))
	check_near(first(Type.HIT).damage, full, "ayrı partiler")


func test_party_damage_follows_zone() -> void:
	_swing()
	var full := first(Type.HIT).damage
	for zone: String in ["yellow", "red", "black"]:
		setup(1.4)
		world.friendly_fire = balance.num("friendly_fire." + zone)
		world.parties = {A: 1, B: 1}
		run(60, command(Press.LIGHT))
		check_near(first(Type.HIT).damage, full * balance.num("friendly_fire." + zone), zone)
		check_near(b.health, player_def.health - first(Type.HIT).damage, zone + " can", 0.001)


func test_green_zone_blade_passes_through_party() -> void:
	setup(1.4)
	world.friendly_fire = balance.num("friendly_fire.green")
	world.parties = {A: 1, B: 1}
	run(60, command(Press.HEAVY))
	check_eq(count(Type.HIT) + count(Type.STAGGERED), 0, "etki")
	check(not b.in_combat() and b.poise_taken == 0.0, "dost vuruşu savaşa soktu")


func test_ally_can_still_be_parried() -> void:
	# 9.29: dost ateşi parry'de de geçerli.
	setup(1.4)
	world.friendly_fire = 0.25
	world.parties = {A: 1, B: 1}
	put_in_attack(a, "slash_right", attack_def("slash_right").windup - 6)
	run(30, command(), command(Press.PARRY, Vector2.ZERO, PI))
	check_eq(count(Type.PARRIED), 1, "parry")
