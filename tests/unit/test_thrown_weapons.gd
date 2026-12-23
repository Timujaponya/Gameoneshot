extends WorldCase
## Silah düşürme, saklama, fırlatma ve doğaçlama (9.45-9.50), eşyasıyla birlikte.


func _wield(id: int, key: String) -> Item:
	var one := item_of(key)
	world.players[id].inventory.worn[ItemDef.Slot.WEAPON] = one
	world.sync_gear(id)
	return one


func _meet(apart: float) -> void:
	setup("red")
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -apart))
	run(5)


func _lying(key: String) -> Array:
	return world.objects.all.values().filter(func(o: WorldObject) -> bool:
		return o.kind == WorldObject.Kind.ITEM and o.items[0].def.key == key)


func _weapon_of(id: int) -> Item:
	return world.players[id].inventory.worn[ItemDef.Slot.WEAPON]


func test_thrown_weapon_hits_and_lands_where_anyone_can_take_it() -> void:
	_meet(5.0)
	var sword := _wield(A, "steel_sword")
	run(2, command(Press.THROW))
	run(80)
	check(b.health < 100.0, "isabet")
	check_eq(world.combat.defs[A].weapon, "fists", "eli boşalmadı")
	var lying := _lying("steel_sword")
	check_eq(lying.size(), 1, "yere düşen")
	check(lying[0].items[0] == sword, "aynı eşya değil")
	check(sword.durability < 1.0, "aşınmadı")
	check(lying[0].position.distance_to(b.position) < 2.5, "isabet yerinden uzak: %s" % lying[0].position)


func test_missed_throw_is_not_lost() -> void:
	_meet(5.0)
	_wield(A, "steel_sword")
	run(2, command(Press.THROW, Vector2.ZERO, PI / 2))
	run(200, command(0, Vector2.ZERO, PI / 2))
	check_eq(b.health, 100.0, "ıskalamalıydı")
	check_eq(_lying("steel_sword").size(), 1, "kayboldu")


func test_blocked_and_parried_throws_still_land() -> void:
	for button: int in [Press.BLOCK, Press.PARRY]:
		_meet(4.0)
		_wield(A, "steel_sword")
		run(2, command(Press.THROW), command(0, Vector2.ZERO, PI))
		for i in 60:
			var is_near := world.combat.projectiles.values().any(func(shot: Projectile) -> bool: return shot.position.z < -1.0)
			run(1, command(), command(button if is_near or button == Press.BLOCK else 0, Vector2.ZERO, PI))
		check(count(Type.BLOCKED if button == Press.BLOCK else Type.PARRIED) == 1, "savunma %d" % button)
		check_eq(_lying("steel_sword").size(), 1, "kayboldu %d" % button)


func test_leaving_thrower_does_not_take_the_weapon() -> void:
	_meet(9.0)
	_wield(A, "steel_sword")
	run(2, command(Press.THROW))
	run(26)
	check_eq(world.flying.flights.size(), 1, "havada değil")
	world.remove_player(A)
	world.step({B: command()})
	check_eq(_lying("steel_sword").size(), 1, "kayboldu")


func test_throwing_axes_follow_one_another() -> void:
	_meet(5.0)
	_wield(A, "throwing_axe")
	give(A, item_of("throwing_axe"))
	run(2, command(Press.THROW))
	run(60)
	check_eq(world.combat.defs[A].weapon, "hatchet", "sıradaki balta ele gelmedi")
	run(2, command(Press.THROW))
	run(60)
	check_eq(world.combat.defs[A].weapon, "fists", "baltalar bitmedi")
	check_eq(_lying("throwing_axe").size(), 2, "yerdeki baltalar")


func test_axe_throws_better_than_a_greatsword() -> void:
	var axe := FighterDef.for_gear(balance, 0, [item_of("throwing_axe").def.id, 0, 0, 0, 0, 0])
	var great := FighterDef.for_gear(balance, 0, [item_of("warden_blade").def.id, 0, 0, 0, 0, 0])
	check(axe.throw.damage > great.throw.damage and axe.throw.stamina_cost < great.throw.stamina_cost and axe.throw_speed > great.throw_speed, "verim")


func test_fists_cannot_be_thrown() -> void:
	_meet(5.0)
	world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = null
	world.sync_gear(A)
	run(2, command(Press.THROW))
	check_eq(a.action, Action.FREE, "boş el")


func _grip() -> void:
	_meet(1.1)
	_wield(B, "steel_sword")
	run(2, command(Press.GRAPPLE))
	run(20)
	check_eq(b.action, Action.HELD, "tutmadı")


func test_disarm_needs_a_tired_foe() -> void:
	_grip()
	run(2, command(Press.PARRY))
	run(2)
	check_eq(count(Type.DISARMED), 0, "dinç elden aldı")
	_grip()
	b.stamina = 10.0
	run(2, command(Press.PARRY))
	run(2)
	check_eq(count(Type.DISARMED), 1, "yorgun elden alamadı")
	check_eq(_weapon_of(B), null, "silah elde kaldı")
	check_eq(_lying("steel_sword").size(), 1, "yere düşmedi")


func test_expert_disarms_earlier() -> void:
	_grip()
	b.stamina = 55.0
	a.brawl = 50
	run(2, command(Press.PARRY))
	run(2)
	check_eq(count(Type.DISARMED), 1, "uzman alamadı")


func test_kick_on_a_staggered_foe_disarms() -> void:
	_meet(1.3)
	_wield(B, "steel_sword")
	b.stamina = 10.0
	run(2, command(Press.KICK))
	run(8)
	b.start(Action.STAGGER, 40)
	run(20)
	check_eq(count(Type.DISARMED), 1, "tekme düşürmedi")


func test_seized_weapon_works_in_the_middle_of_a_fight() -> void:
	_meet(6.0)
	world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = null
	world.sync_gear(A)
	world.objects.drop_item(item_of("warden_blade"), a.position + Vector3(0.5, 0, 0), world.combat.tick)
	a.combat_ticks = 600
	run(2, command(Press.INTERACT))
	check_eq(world.combat.defs[A].weapon, "greatsword", "kapılan silah ele gelmedi")


func test_stowing_empties_the_hand_and_small_is_faster() -> void:
	var times: Array[int] = []
	for key: String in ["throwing_axe", "steel_sword"]:
		_meet(6.0)
		world.players[A].inventory.worn[Inventory.SPARE] = null
		_wield(A, key)
		run(1, command(Press.SWAP))
		var ticks := 1
		while a.action == Action.SWAP and ticks < 200:
			run(1)
			ticks += 1
		times.append(ticks)
		check_eq(world.combat.defs[A].weapon, "fists", "el boşalmadı")
		check_eq(world.players[A].inventory.worn[Inventory.SPARE].def.key, key, "saklanmadı")
	check(times[0] * 2 < times[1], "süreler: %s" % [times])


func test_nature_offers_weapons_and_grows_them_back() -> void:
	setup("red")
	var spot := Scatter.Spot.new()
	spot.def = item_of("rock").def
	spot.position = a.position + Vector3(0.6, 0, 0)
	world.scatter.spots.append(spot)
	run(61)
	var rock: WorldObject = world.objects.all.get(spot.object_id)
	check(rock != null and rock.kind == WorldObject.Kind.PROP, "kaya yok")
	world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = null
	world.sync_gear(A)
	run(2, command(Press.INTERACT))
	check_eq(world.combat.defs[A].weapon, "rock", "kaya ele gelmedi")
	run(120)
	check_eq(spot.object_id, 0, "hemen yenilendi")
	spot.regrow_at = world.combat.tick
	run(61)
	check(spot.object_id != 0, "yenilenmedi")


func test_world_map_has_scattered_weapons() -> void:
	var big := GameWorld.new(balance, RegionLayouts.build(RegionLayouts.Map.WORLD), "red", 1)
	var keys := big.scatter.spots.map(func(spot: Scatter.Spot) -> String: return spot.def.key)
	check(keys.has("branch") and keys.has("rock"), "çeşit")
	check(keys.size() <= int(balance.num("world_objects.prop_limit")), "bütçeyi aşıyor: %d" % keys.size())
	var data := WorldSave.write(big)
	big.step({})
	check_eq(WorldSave.write(big).objects.size(), data.objects.size(), "çevre kayda girdi")
