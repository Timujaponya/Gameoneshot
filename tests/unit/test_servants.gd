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
	call.spots = [at]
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
	var found := world.objects.all.values().filter(func(o: WorldObject) -> bool: return o.items[0].def.is_ammo())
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


func test_hound_is_single_lasting_and_grows() -> void:
	place(B, Vector3(40, 0, 40))
	_become("beastmaster")
	var ghoul := _add_ghoul(Vector3(0, 0, -5))
	var hound := _call(A, "call_hound", Vector3(0, 0, -1.4))
	run(400)
	check(ghoul.health < world.combat.defs[900].health, "yoldaş vurmadı")
	check(world.players[A].growth.companion > 0.0, "yoldaş gelişmedi")
	world.players[A].growth.companion = 5000.0
	run(1)
	check(hound.edges[Edges.Kind.WEAPON] > 0.05, "gelişim işlemiyor")
	_call(A, "call_hound", Vector3(1, 0, 0))
	check_eq(world.servants.all.size(), 1, "ikinci yoldaş geldi")
	run(3000)
	check_eq(world.servants.all.size(), 1, "yoldaş dağıldı")
	_become("trapper")
	run(1)
	check_eq(world.servants.all.size(), 0, "dal değişince gitmedi")


func test_fallen_hound_must_rest() -> void:
	place(B, Vector3(40, 0, 40))
	_become("beastmaster")
	var hound := _call(A, "call_hound", Vector3(0, 0, -1.4))
	world.combat._lose_health(hound, 1000.0, -1, [])
	run(200)
	check(world.servants.all.is_empty(), "beden kaldı")
	check(a.cooldowns[AbilityBook.Slot.MASTERY] > 1800, "dinlenme yok")


func test_hound_obeys_the_faced_order() -> void:
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -9))
	_become("beastmaster")
	_call(A, "call_hound", Vector3(1, 0, 0))
	run(120)
	check_eq(b.health, 100.0, "emirsiz saldırdı")
	_call(A, "call_hound", Vector3.ZERO)
	run(300)
	check(b.health < 100.0, "emri dinlemedi")


func test_herald_heals_and_never_strikes() -> void:
	place(B, Vector3(40, 0, 40))
	a.health = 50.0
	a.combat_ticks = 6000
	var ghoul := _add_ghoul(Vector3(0, 0, -30))
	_call(A, "call_herald", Vector3(0, 0, -1.4))
	run(200)
	check(a.health >= 58.0, "iyileşmedi: %.1f" % a.health)
	check_eq(ghoul.health, world.combat.defs[900].health, "vurdu")


func test_barricade_stops_arrows_and_bodies() -> void:
	place(A, Vector3.ZERO)
	place(B, Vector3(0, 0, -8))
	var call := CombatWorld.Summons.new()
	call.source = A
	call.ability = book.by_key("barricade")
	call.spots = [Vector3(-0.85, 0, -1.5), Vector3(0, 0, -1.5), Vector3(0.85, 0, -1.5)]
	world.combat.summons.append(call)
	run(1)
	check_eq(world.servants.all.size(), 3, "siper sayısı")
	run(150, command(), command(Press.SPRINT, Vector2(0, 1), PI))
	check(b.position.z < -1.8, "siperden geçti: %.2f" % b.position.z)


func _become(mastery: String) -> void:
	var branch := book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool: return m != null and m.key == mastery)
	world.players[A].growth.path = book.masteries[branch].path
	world.players[A].growth.mastery = branch
	world.sync_growth(A)
