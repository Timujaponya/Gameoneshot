extends NetCase
## Yedi sınıf iki istemciyle, kötü hatta: ikisi de iki yeteneğini kullanır, sonuç sunucuda ve karşı ekranda görülür.

const LAG := 100.0
const JITTER := 20.0
const LOSS := 2.0


## İki istemciyi verilen sınıflarla karşı karşıya getirir.
func _meet(first: String, second: String, apart: float = 1.8) -> void:
	start_server("red")
	for i in 2:
		add_client(LAG, JITTER, LOSS)
	run(60)
	var paths := server.world.rules.book.paths
	for i in 2:
		var wanted := first if i == 0 else second
		clients[i].request(GameWorld.Op.PATH, -1, 0,
				paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == wanted))
	run(40)
	real(clients[0]).position = Vector3(0, 0, apart)
	real(clients[1]).position = Vector3.ZERO
	run(30, func(i: int) -> CombatInput: return command(0, Vector2.ZERO, 0.0 if i == 0 else PI))


func test_every_class_uses_two_abilities_between_two_clients() -> void:
	for key: String in balance.keys("classes"):
		_try_class(key)


func _try_class(key: String) -> void:
	_meet(key, "warrior")
	check_eq(clients[0].shown[clients[0].id].path, real(clients[0]).path, "%s: sınıf kendi ekranında" % key)
	var path := server.world.rules.book.path_of(real(clients[0]).path)
	for slot in 2:
		var ability := path.abilities[slot]
		server_events.clear()
		seen_events[1].clear()
		var caster := real(clients[0])
		var foe := real(clients[1])
		caster.position = Vector3(0, 0, 1.8)
		caster.velocity = Vector3.ZERO
		foe.position = Vector3.ZERO
		foe.health = 80.0
		caster.health = 60.0
		run(20, func(i: int) -> CombatInput: return command(0, Vector2.ZERO, 0.0 if i == 0 else PI))
		# Karşıdaki çağrıyı ve tareti düşman bilsin diye önce bir kez vurur.
		if ability.shape == AbilityDef.Shape.SUMMON:
			run(60, func(i: int) -> CombatInput: return command(Press.LIGHT if i == 1 and real(clients[1]).held_buttons == 0 else 0, Vector2.ZERO, 0.0 if i == 0 else PI))
		var ticks := [0]
		run(ability.total() + 200, func(i: int) -> CombatInput:
			if i == 1:
				return command(0, Vector2.ZERO, PI)
			ticks[0] += 1
			return command(CombatInput.SKILLS[slot] if ticks[0] < 6 else 0))
		var by_ability := func(e: CombatEvent) -> bool: return e.ability == ability.id
		var casts := server_events.filter(by_ability).filter(func(e: CombatEvent) -> bool: return e.type == Type.CAST)
		check_eq(casts.size(), 1, "%s, %s: sunucu bir kez kullandırmalı" % [key, ability.name])
		check(seen_events[1].filter(by_ability).any(func(e: CombatEvent) -> bool: return e.type == Type.CAST),
				"%s, %s: karşı ekranda görünmeli" % [key, ability.name])
		if ability.hit:
			check(foe.health < 80.0, "%s, %s: hasar vermeli" % [key, ability.name])
			check(clients[1].shown[clients[1].id].health < 80.0, "%s, %s: hasar karşı ekranda" % [key, ability.name])
		elif ability.shape == AbilityDef.Shape.SUMMON:
			check(server.game.servants.all.size() == 1, "%s, %s: çağrı gelmeli" % [key, ability.name])
			check(clients[1].shown.size() == 3, "%s, %s: çağrı karşı ekranda" % [key, ability.name])
			check(foe.health < 80.0, "%s, %s: çağrı vurmalı" % [key, ability.name])
		else:
			check(caster.position.distance_to(Vector3(0, 0, 1.8)) > 3.0, "%s, %s: yer değiştirmeli" % [key, ability.name])
			check(clients[1].shown[caster.id].position.distance_to(caster.position) < 0.3, "%s, %s: yeri karşı ekranda" % [key, ability.name])


func test_growth_reaches_owner_only() -> void:
	_meet("mage", "rogue")
	var skill := SkillBook.shared(balance).by_key("mage")
	server.game.players[clients[0].id].growth.xp[skill.index] = 500.0
	server.game.players[clients[0].id].is_growth_changed = true
	run(30)
	check_eq(clients[0].growth.xp[skill.index], 500.0, "gelişim sahibine gitmeli")
	check_eq(clients[1].growth.xp[skill.index], 0.0, "başkasınınki gelmemeli")
