extends WorldCase
## Çağrılar ve taret (B8 Summoner, Artificer; B3 Kurulumlu).

var book: AbilityBook


func before_each() -> void:
	super()
	book = world.combat.rules.book


func _call(id: int, key: String, at: Vector3) -> FighterState:
	var call := CombatWorld.Summons.new()
	call.source = id
	call.ability = book.by_key(key)
	call.position = at
	world.combat.summons.append(call)
	run(1)
	return world.combat.fighters[world.servants.all.keys()[-1]]


func _add_ghoul(at: Vector3) -> FighterState:
	var ghoul := world.combat.add_fighter(900, FighterDef.load_from(balance, "ghoul"), at)
	ghoul.party = Creatures.PARTY
	return ghoul


func test_wraith_fights_for_its_master() -> void:
	place(B, Vector3(40, 0, 40))
	var ghoul := _add_ghoul(Vector3(0, 0, -5))
	var wraith := _call(A, "call_wraith", Vector3(0, 0, -1.6))
	run(300)
	check(ghoul.health < world.combat.defs[900].health, "hayalet vurmadı")
	check_eq(a.health, world.combat.defs[A].health, "efendisine zarar")
	check_eq(world.combat.lord_of(wraith.id), A, "efendi")
	check(world.players[A].growth.general > 0.0, "çağrının işi efendiye yazılmadı")


func test_turret_stays_and_shoots() -> void:
	place(B, Vector3(40, 0, 40))
	var ghoul := _add_ghoul(Vector3(0, 0, -8))
	var turret := _call(A, "turret", Vector3(0, 0, -1.3))
	run(240)
	check(ghoul.health < world.combat.defs[900].health, "taret vurmadı")
	check_near(turret.position.distance_to(Vector3(0, 0, -1.3)), 0.0, "taret yürüdü", 0.2)


func test_servants_leave_bystanders_alone_until_provoked() -> void:
	place(B, Vector3(0, 0, -4))
	_call(A, "call_wraith", Vector3(0, 0, -1.6))
	run(200)
	check_eq(b.health, world.combat.defs[B].health, "kışkırtılmadan saldırdı")
	world.servants._remember(A, B)
	run(200)
	check(b.health < world.combat.defs[B].health, "efendinin düşmanına vurmadı")


func test_servants_expire_and_respect_the_limit() -> void:
	place(B, Vector3(40, 0, 40))
	for i in 3:
		_call(A, "call_wraith", Vector3(i, 0, -2))
	check_eq(world.servants.all.size(), 2, "sınır")
	for id in world.servants.all:
		world.servants.all[id].left = 2
	run(3)
	check_eq(world.servants.all.size(), 0, "süre dolunca dağılmadı")
	check_eq(world.combat.fighters.size(), 2, "savaşçı kaldı")


func test_servants_leave_with_their_master() -> void:
	_call(B, "turret", Vector3(3, 0, 0))
	world.remove_player(B)
	for i in 2:
		world.step({})
	check(world.servants.all.is_empty(), "sahipsiz taret")


func test_friends_can_hurt_a_turret_only_by_friendly_fire() -> void:
	a.party = 1
	b.party = 1
	var turret := _call(A, "turret", Vector3(3, 0, 0))
	check_eq(turret.party, 1, "parti")
	check(world.combat.damage_share(B, turret.id) < 1.0, "dost ateşi")
	check_eq(world.combat.damage_share(A, turret.id), 0.0, "kendi tareti")


func test_landed_arrows_can_be_taken_back() -> void:
	place(B, Vector3(40, 0, 40))
	world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = item("hunting_bow")
	give(A, item_of("wood_arrow", 3))
	check_eq(a.ammo_left, 3, "ok sayısı")
	run(60, command(Press.LIGHT))
	run(150)
	check_eq(a.ammo_left, 2, "ok harcanmadı")
	var found := world.objects.all.values().filter(func(o: WorldObject) -> bool: return o.items[0].def.is_arrow)
	check_eq(found.size(), 1, "ok yerde yok")
	place(A, found[0].position)
	run(2, command(Press.INTERACT))
	check_eq(a.ammo_left, 3, "geri alınmadı")


func test_spells_do_not_wear_the_weapon() -> void:
	world.act(A, GameWorld.Op.PATH, 0, 0, 0, 1)
	place(B, Vector3(0, 0, -2))
	run(2, command(Press.SKILL_1))
	run(80)
	check(count(Type.HIT) == 1, "vurmadı")
	check_eq(world.players[A].inventory.worn[ItemDef.Slot.WEAPON].durability, 1.0, "yetenek silahı aşındırdı")
