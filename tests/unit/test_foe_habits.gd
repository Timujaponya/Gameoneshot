extends WorldCase
## Türlerin huyu (B18, V-134): korku, açlık, sürü, bölgesellik, öfke; her türün kendi vuruşu ve okçu yağmacı.

const FOE := Creatures.FIRST_ID
const Status := Effects.Status

var foe: FighterState


## creature türünden count yaratık kaynakta, A distance uzakta.
func _meet(creature: String, distance: float, count: int = 1, spread: float = 0.0) -> void:
	setup("yellow")
	world.layout.camps.clear()
	world.layout.add_camp(creature, Vector3.ZERO, count, spread)
	world.creatures = Creatures.new(balance, world.layout, world.combat, world.objects, world.random)
	place(A, Vector3(0, 0, distance))
	foe = world.combat.fighters[FOE]
	for i in count:
		world.combat.fighters[FOE + i].yaw = PI
	place(B, Vector3(90, 0, 90))


func _hurt(id: int, left: float) -> void:
	world.combat.fighters[id].health = world.combat.defs[id].health * left


func _brain(i: int = 0) -> CreatureBrain:
	return world.creatures.spots[i].brain


func _gap(s: FighterState = foe) -> float:
	return s.position.distance_to(a.position)


## Yaratığı attack_index saldırısının ortasına koyar ve vuruşu bitirir. Yuva artık onu yönetmez.
func _strike(attack_index: int, input: Callable = Callable()) -> void:
	var attack := world.combat.defs[FOE].attacks[attack_index]
	world.creatures.spots[0].is_awake = false
	world.creatures.spots[0].is_alive = false
	world.creatures.spots[0].born_at = Creatures.NEVER
	foe.start(Action.ATTACK, attack.total())
	foe.attack_index = attack_index
	for i in attack.windup + attack.active + 1:
		run(1, input.call(attack.windup - foe.action_tick) if input.is_valid() else command())


func test_a_lone_starved_ghoul_loses_heart_once() -> void:
	_meet("starved_ghoul", 2.0)
	run(10)
	_hurt(FOE, 0.4)
	run(150)
	check(_gap() > 5.0, "ağır yaralı yalnız yaratık kaçmadı: %.1f" % _gap())
	place(A, foe.position + Vector3(0, 0, 2.0))
	run(60)
	_hurt(FOE, 0.3)
	run(90)
	check(_gap() < 3.5, "ikinci kez kaçtı: %.1f" % _gap())


func test_a_starved_ghoul_stands_with_its_friend() -> void:
	_meet("starved_ghoul", 2.5, 2, 1.5)
	run(10)
	_hurt(FOE, 0.4)
	run(120)
	check(_gap() < 5.0, "arkadaşı yanındayken kaçtı: %.1f" % _gap())


func test_open_wounds_drive_the_starved() -> void:
	var swings: Array[int] = []
	for wound: float in [0.0, 0.6]:
		_meet("starved_ghoul", 1.6)
		for i in 900:
			a.health = 100.0
			a.wounds[BodyZones.Zone.TORSO] = wound
			run(1)
		swings.append(count(Type.SWING))
	check(swings[1] > swings[0], "kan kokusu hızlandırmadı: %s" % [swings])


func test_one_ghoul_wakes_the_pack() -> void:
	_meet("ghoul", 9.0, 3, 4.0)
	for i in 3:
		# Yalnızca ilki oyuncuyu görür.
		world.combat.fighters[FOE + i].yaw = PI if i == 0 else 0.0
	world.combat.fighters[FOE].position = Vector3(0, 0, 1)
	run(3)
	for i in 3:
		check_eq(_brain(i).target_id, A, "%d. gulyabani uyanmadı" % i)
	_meet("starved_ghoul", 7.0, 2, 3.0)
	foe.position = Vector3(0, 0, 1)
	world.combat.fighters[FOE + 1].yaw = 0.0
	world.combat.fighters[FOE + 1].position = Vector3(0, 0, -3)
	run(3)
	check_eq([_brain(0).target_id, _brain(1).target_id], [A, -1], "aç gulyabani haber verdi")


func test_the_pack_surrounds() -> void:
	_meet("ghoul", 7.0, 3, 1.5)
	var widest := 0.0
	for i in 420:
		a.health = 100.0
		run(1)
		for k in [1, 2]:
			var one := world.combat.fighters[FOE + k]
			var front := foe.position - a.position
			var side := one.position - a.position
			if side.length() < 3.5 and front.length() < 3.5:
				widest = maxf(widest, absf(Vector2(front.x, front.z).angle_to(Vector2(side.x, side.z))))
	check(widest > 1.3, "sürü hep önden geldi: %.2f" % widest)


func test_a_frost_ghoul_warns_before_it_attacks() -> void:
	_meet("frost_ghoul", 9.0)
	run(120)
	check(foe.position.length() < 0.5, "uyarmadan yürüdü: %s" % foe.position)
	check(foe.angle_to_point(a.position) < 0.3, "yabancıya dönmedi")
	# Uzaklaşan bırakılır.
	place(A, Vector3(0, 0, 40))
	run(30)
	check_eq(_brain().target_id, -1, "gideni unutmadı")
	place(A, Vector3(0, 0, 5.0))
	foe.yaw = PI
	run(60)
	check(_gap() < 4.5, "yaklaşana saldırmadı: %.1f" % _gap())


func test_a_frost_ghoul_loses_patience_or_answers_a_blow() -> void:
	_meet("frost_ghoul", 9.0)
	run(seconds("creatures.frost_ghoul.warn_s") + 90)
	check(_gap() < 8.0, "oyalanana saldırmadı")
	_meet("frost_ghoul", 9.0)
	run(5)
	foe.health -= 10.0
	run(60)
	check(_gap() < 8.0, "vurana saldırmadı")


func test_frost_breath_chills_and_is_marked() -> void:
	_meet("frost_ghoul", 2.0)
	var def := world.combat.defs[FOE]
	check(def.attacks[def.special_index].is_area(), "yer işareti yok (9.23)")
	_strike(def.special_index)
	check(count(Type.HIT) == 1 and a.effects[Status.FROST] > 0, "üşütmedi")
	_meet("frost_ghoul", 2.0)
	_strike(def.special_index, func(_left: int) -> CombatInput: return command(Press.BLOCK))
	check_eq([count(Type.BLOCKED), a.effects[Status.FROST]], [1, 0], "block üşümeyi kesmedi")


func test_an_ash_ghoul_leaps_and_burns() -> void:
	_meet("ash_ghoul", 4.0)
	var def := world.combat.defs[FOE]
	check(def.attacks[def.heavy_index].name == "heavy", "kendi ağır vuruşu yok")
	_strike(def.heavy_index)
	check(count(Type.HIT) == 1 and a.effects[Status.BURN] > 0, "atılıp yakmadı")
	_meet("ash_ghoul", 4.0)
	_strike(def.heavy_index, func(left: int) -> CombatInput: return command(0, Vector2(1, 0)))
	check_eq(count(Type.HIT), 0, "yana yürüyeni vurdu")
	_meet("ash_ghoul", 3.0)
	_strike(def.heavy_index, func(left: int) -> CombatInput: return command(Press.PARRY if left == 0 else 0))
	check_eq(count(Type.PARRIED), 1, "atılış savuşturulamadı")


func test_rage_changes_the_pattern() -> void:
	for creature: String in ["ash_ghoul", "ember_warden"]:
		_meet(creature, 1.8)
		var def := world.combat.defs[FOE]
		_hurt(FOE, balance.num("creatures.%s.rage_below" % creature) - 0.05)
		for i in 240:
			a.health = 100.0
			run(1)
			if foe.action == Action.ATTACK:
				break
		check_eq(foe.attack_index, def.special_index, creature + " öfkelenince patlamadı")


func test_the_ember_ring_leaves_room_outside() -> void:
	for case: Array in [[4.2, 1], [4.8, 0]]:
		_meet("ember_warden", case[0])
		_strike(world.combat.defs[FOE].special_index)
		check_eq(count(Type.HIT), case[1], "%.1f m" % case[0])


func test_the_wardens_blade_does_not_burn_in_other_hands() -> void:
	# Kor vuruşu bekçinindir; düşen kılıç sıradan büyük kılıçtır.
	var gear: PackedInt32Array = [ItemCatalog.shared(balance).by_key("warden_blade").id, 0, 0, 0, 0, 0]
	var def := FighterDef.for_gear(balance, 0, gear)
	check(def.attacks[def.heavy_index].effects.is_empty() and def.attacks[def.heavy_index].name == "crush", "oyuncunun kılıcı yakıyor")


func test_raiders_guard_and_can_be_flanked() -> void:
	_meet("raider", 1.8)
	var guarded := 0
	var longest := 0
	var held := 0
	for i in 900:
		a.health = 100.0
		run(1)
		held = held + 1 if foe.action == Action.BLOCK else 0
		guarded += int(held > 0)
		longest = maxi(longest, held)
	check(guarded > 60, "yağmacı hiç block tutmadı: %d" % guarded)
	check(longest <= seconds("creatures.raider.guard_s") + 5, "block hiç inmiyor: %d" % longest)


func test_a_raider_nest_has_archers() -> void:
	_meet("raider", 60.0, 5, 3.0)
	var kinds: Array = world.creatures.spots.filter(func(spot: Creatures.Spot) -> bool: return not spot.is_guest) \
			.map(func(spot: Creatures.Spot) -> String: return spot.creature)
	check_eq(kinds, ["raider", "raider_archer", "raider", "raider", "raider_archer"], "çete")


func test_archer_shoots_from_afar_and_misses_a_walker() -> void:
	_meet("raider_archer", 9.0)
	for i in 480:
		a.health = 100.0
		run(1)
	check(count(Type.SHOT) >= 2, "ok atmadı: %d" % count(Type.SHOT))
	check(count(Type.HIT) >= 1, "duran hedefi vuramadı")
	check(_gap() > 5.0, "dibe girdi: %.1f" % _gap())
	_meet("raider_archer", 9.0)
	for i in 480:
		a.health = 100.0
		var side := (a.position - foe.position).cross(Vector3.UP).normalized()
		run(1, command(0, Vector2(side.x, side.z)))
	check(count(Type.SHOT) >= 2 and count(Type.HIT) == 0, "yana yürüyeni vurdu: %d ok, %d isabet" % [count(Type.SHOT), count(Type.HIT)])


func test_archer_backs_away_and_needs_a_clear_line() -> void:
	_meet("raider_archer", 3.5)
	run(90)
	check(_gap() > 4.0, "yaklaşandan çekilmedi: %.1f" % _gap())
	_meet("raider_archer", 9.0)
	run(3)
	foe.start(Action.FREE, 0)
	world.combat.arena.add_box(Vector3(0, 1.5, 4.5), Vector3(5, 3, 0.5))
	run(45)
	check(foe.action != Action.DRAW and count(Type.SHOT) == 0, "duvara atıyor")


func test_brains_do_not_hold_each_other() -> void:
	# Birbirini tutan nesneler bellekte kalırdı; sunucu günlerce açıktır.
	var brains: Array[CreatureBrain] = []
	for i in 3:
		brains.append(CreatureBrain.new(balance, "ghoul", Vector3.ZERO, RandomNumberGenerator.new()))
	CreatureBrain.band(brains)
	var one: WeakRef = weakref(brains[0])
	brains.clear()
	check(one.get_ref() == null, "beyin bellekte kaldı")
