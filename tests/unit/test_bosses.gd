extends WorldCase
## WORLD.md'nin yedi yeni düşmanı (B18, 9.23, V-140): her birinin okunur numarası ve ondan kurtulma yolu.

const FOE := Creatures.FIRST_ID
const Status := Effects.Status
const NEW: Array[String] = ["root_mother", "stone_bull", "rime_mother", "ash_soldier", "black_regent", "keep_lord", "sleeping_forge"]

var foe: FighterState
var def: FighterDef


## creature kaynakta ve A'ya dönük; A distance uzakta. Beyni çalışır.
func _meet(creature: String, distance: float, count: int = 1, spread: float = 0.0) -> void:
	setup("yellow")
	world.layout.camps.clear()
	world.layout.add_camp(creature, Vector3.ZERO, count, spread)
	world.creatures = Creatures.new(balance, world.layout, world.combat, world.objects, world.random)
	place(A, Vector3(0, 0, distance))
	foe = world.combat.fighters[FOE]
	def = world.combat.defs[FOE]
	for i in count:
		world.combat.fighters[FOE + i].yaw = PI
	place(B, Vector3(90, 0, 90))


## Beyni susturup verilen hareketi başlatır.
func _start(move: String) -> AttackDef:
	var spot := world.creatures.spots[0]
	spot.is_awake = false
	spot.is_alive = false
	spot.born_at = Creatures.NEVER
	var index: int = {"heavy": def.heavy_index, "special": def.special_index}.get(move, def.moves.get(move, -1))
	var attack := def.attacks[index]
	foe.start(Action.ATTACK, attack.total())
	foe.attack_index = index
	return attack


func _refresh_a() -> void:
	a.health = 100.0
	a.stamina = 100.0


func _harm() -> int:
	return count(Type.HIT) + count(Type.BLOCKED)


func test_every_name_in_the_pattern_is_a_move() -> void:
	for creature in Admin.creatures(balance):
		var one := FighterDef.load_from(balance, creature)
		var path := "creatures.%s." % creature
		var pattern: Array = balance.list(path + "pattern").duplicate()
		if balance.has_value(path + "rage_pattern"):
			pattern.append_array(balance.list(path + "rage_pattern"))
		for move: String in pattern:
			check(move in ["light", "heavy", "pause", "block"] or (move == "special" and one.special_index >= 0) or one.moves.has(move),
					"%s: %s diye bir hareketi yok" % [creature, move])
		for move in one.moves:
			check(pattern.has(move), "%s: %s sırada hiç geçmiyor" % [creature, move])
		if balance.has_value(path + "ranges"):
			for move in balance.keys(path + "ranges"):
				check(one.moves.has(move), "%s: %s uzaklığı boşta" % [creature, move])
		for attack in one.attacks:
			for key in attack.casts:
				check(world.combat.rules.book.by_key(key).is_natural, key)


func test_swings_do_not_pass_over_a_standing_player() -> void:
	for creature in NEW:
		for swing in 2:
			_meet(creature, 2.0)
			a.position.z = minf(2.0, balance.num("creatures.%s.strike_range" % creature) - 0.3)
			world.creatures.spots[0].is_alive = false
			world.creatures.spots[0].born_at = Creatures.NEVER
			foe.start(Action.ATTACK, def.attacks[swing].total())
			foe.attack_index = swing
			run(def.attacks[swing].total())
			check(_harm() > 0, "%s: %s boşa geçti" % [creature, def.attacks[swing].name])


func test_no_creature_swings_over_a_standing_player() -> void:
	# Yeni iri tür de kendiliğinden sınanır: değecek kadar yakından, vurmaya durduğu yere kadar (B2 Fiziksel isabet, 9.11).
	var human := FighterDef.load_from(balance, "player")
	for creature in Admin.creatures(balance):
		var one := FighterDef.load_from(balance, creature)
		if one.scale <= 1.0:
			continue
		var near := one.front() + BodyZones.RADIUS + 0.02
		# Yaratık vuruş uzaklığının onda dokuzuna kadar yürür (CreatureBrain).
		var far: float = maxf(near, balance.num("creatures.%s.strike_range" % creature) * 0.9)
		for index in one.attacks.size():
			var attack := one.attacks[index]
			if attack.is_area() or attack.is_gesture() or one.is_brawl(index):
				continue
			for distance: float in [near, (near + far) * 0.5, far]:
				var ring := CombatWorld.new(world.combat.rules, CombatArena.new())
				var beast := ring.add_fighter(A, one, Vector3.ZERO, 0.0)
				ring.add_fighter(B, human, Vector3(0, 0, -distance), PI)
				beast.start(Action.ATTACK, attack.total())
				beast.attack_index = index
				var hits := 0
				for i in attack.windup + attack.active + 1:
					hits += ring.step({}).filter(func(e: CombatEvent) -> bool: return e.type == Type.HIT).size()
				check(hits > 0, "%s: %s %.1f m'de boşa geçti" % [creature, attack.name, distance])


func test_foe_abilities_are_out_of_players_reach() -> void:
	var book := world.combat.rules.book
	var naturals := book.all.filter(func(one: AbilityDef) -> bool: return one != null and one.is_natural)
	check(naturals.size() >= 10, "yaratık yetenekleri okunamadı")
	for path in book.paths.slice(1):
		check(path.abilities.all(func(one: AbilityDef) -> bool: return not one.is_natural), path.key)
	for mastery in book.masteries.slice(1):
		check(mastery.ability == null or not mastery.ability.is_natural, mastery.key)
	for one: AbilityDef in naturals:
		if one.erupts:
			check_near(one.radius, one.burst, one.key + ": işaret ile patlama ayrı", 0.001)
			check(one.arm >= CombatRules.to_ticks(0.5), one.key + ": okunacak süre yok (9.23)")


func test_new_foes_fight_look_and_fall() -> void:
	for creature in NEW:
		_meet(creature, 4.0)
		var view := FighterView.for_kind(def.kind, Color.WHITE)
		check(view.outfit != null or view.is_beast or view.prey != "", creature + " görünüşsüz")
		view.free()
		var harmed := false
		for i in 1500:
			_refresh_a()
			run(1)
			if _harm() > 0:
				harmed = true
				break
		check(harmed, creature + " duran hedefe hiç vuramadı")
		world.combat._lose_health(foe, 100000.0, A, log)
		log.append(world.combat.kill(FOE, A))
		world._queued.append(log[-1])
		run(1)
		check(not world.creatures.spots[0].is_alive, creature + " ölmedi")
		check(not world.objects.all.is_empty(), creature + " ganimet bırakmadı")


func test_every_move_comes_up_in_a_fight() -> void:
	# Oyuncu uzaklaşıp yaklaşır; öfkeli yarısı da görülür.
	for creature in NEW:
		var seen: Dictionary[int, bool] = {}
		_meet(creature, 4.0)
		for i in 4200:
			_refresh_a()
			a.effects = Effects.none()
			foe.health = def.health * (1.0 if i < 2100 else 0.3)
			if i % 420 == 0:
				a.position = foe.position + Vector3(0, 0, 8.0 if i % 840 == 0 else 3.0)
			run(1)
			if foe.action == Action.ATTACK:
				seen[foe.attack_index] = true
		for move in def.moves:
			check(seen.has(def.moves[move]), "%s: %s hiç kullanılmadı" % [creature, move])


# ---- Kök Ana

func test_roots_rise_one_after_another() -> void:
	_meet("root_mother", 40.0)
	var attack := _start("root_line")
	run(attack.windup + 1)
	var line := world.combat.rules.book.by_key("root_line")
	check_eq(world.combat.fields.size(), line.count, "kökler baştan işaretli değil")
	run(line.eruption_delay(line.count - 1) + 2)
	check_eq(world.combat.fields.size(), 0, "kök yerde kaldı")
	var bursts := log.filter(func(e: CombatEvent) -> bool: return e.type == Type.BURST)
	check_eq(bursts.size(), line.count, "kabaran kök")
	for i in bursts.size():
		check_near((bursts[i] as CombatEvent).position.z, line.offset + line.march * i, "%d. kökün yeri" % i, 0.05)


func test_a_root_hits_where_it_is_marked_and_nowhere_else() -> void:
	for case: Array in [[0.0, 1], [2.2, 0]]:
		_meet("root_mother", 4.2)
		a.position.x = case[0]
		var attack := _start("root_line")
		run(attack.windup + 150)
		check_eq(mini(_harm(), 1), case[1], "%.1f m yanda" % case[0])


func test_roots_do_not_pass_a_wall() -> void:
	_meet("root_mother", 7.0)
	world.combat.arena.add_box(Vector3(0, 1.5, 5.2), Vector3(6, 3, 0.4))
	var attack := _start("root_line")
	run(attack.windup + 1)
	check(world.combat.fields.size() < world.combat.rules.book.by_key("root_line").count, "duvarın arkasına geçti")
	run(150)
	check_eq(_harm(), 0, "duvarın arkasındakini vurdu")


func test_there_is_a_way_out_of_every_ring() -> void:
	# Kök çemberinin arasından, çatlağın ve ateşin kolları arasından geçilir.
	for case: Array in [["root_mother", "root_ring", TAU / 12.0, 3.5], ["keep_lord", "cracks", deg_to_rad(17.0), 8.6], ["sleeping_forge", "vents", TAU / 10.0, 5.4]]:
		_meet(case[0], 40.0)
		a.position = Vector3(0, 0, case[3]).rotated(Vector3.UP, case[2])
		var attack := _start(case[1])
		run(attack.windup + 180)
		check_eq(_harm(), 0, "%s: arası dolu" % case[1])


# ---- Taş Boğa

func test_the_bull_runs_into_a_pillar_and_reels() -> void:
	_meet("stone_bull", 40.0)
	world.combat.arena.add_box(Vector3(0, 1.5, 8.0), Vector3(1.6, 3, 1.6))
	var attack := _start("charge")
	run(attack.windup + attack.active)
	check_eq(foe.action, Action.STAGGER, "sütuna çarpan sersemlemedi")
	check_eq(foe.action_length, attack.crash, "sersemleme süresi")
	check(foe.position.z < 8.0, "sütunun içinden geçti")


func test_the_charge_is_marked_and_can_be_sidestepped() -> void:
	for case: Array in [[0.0, true], [2.6, false]]:
		_meet("stone_bull", 8.0)
		a.position.x = case[0]
		var attack := _start("charge")
		check(attack.crash > 0 and absf(case[0]) > attack.lane(def).x != case[1], "yol işareti isabeti anlatmıyor")
		run(attack.windup + attack.active + 1)
		check_eq(_harm() > 0, case[1], "%.1f m yanda" % case[0])
	check(foe.position.z > 10.0, "boşa giden hücum kısa kaldı: %.1f" % foe.position.z)


func test_the_bull_pushes_its_victim_ahead_of_its_nose() -> void:
	_meet("stone_bull", 8.0)
	var attack := _start("charge")
	var gap := def.front() + BodyZones.RADIUS
	for i in attack.windup + attack.active:
		_refresh_a()
		run(1)
		var ahead := a.position - BodyShape.nearest(foe, a.position)
		check(Vector2(ahead.x, ahead.z).length() > def.radius() + BodyZones.RADIUS - 0.03, "%d. adımda bedenin içinde" % i)
	check(_harm() > 0, "hücum değmedi")
	check(def.front() > def.radius() * 2.0 and gap > 2.0, "bedenin önü kısa")


func test_a_long_body_keeps_everyone_out_and_can_be_struck_along_it() -> void:
	# Burnuna, böğrüne ve arkasına yürüyen içine giremez; değdiği yerden vurabilir (9.12, B2 Fiziksel isabet).
	for case: Array in [[Vector3(0, 0, 6), "ön"], [Vector3(5, 0, 0), "yan"], [Vector3(0, 0, -5), "arka"], [Vector3(4, 0, 4), "çapraz"]]:
		_meet("stone_bull", 40.0)
		_start("charge")
		foe.start(Action.FREE, 0)
		foe.yaw = PI
		a.position = case[0]
		var way := -(case[0] as Vector3).normalized()
		var aim := atan2(-way.x, -way.z)
		a.yaw = aim
		run(120, command(0, Vector2(way.x, way.z), aim))
		var gap := a.position - BodyShape.nearest(foe, a.position)
		check(Vector2(gap.x, gap.z).length() > def.radius() + BodyZones.RADIUS - 0.03, case[1] + ": bedenin içinde")
		run(1, command(Press.LIGHT, Vector2.ZERO, aim))
		run(60, command(0, Vector2.ZERO, aim))
		check(_harm() > 0, case[1] + ": vuruş değmedi")


func test_the_bulls_model_ends_where_the_rule_says() -> void:
	# Burnu uzun ya da kısa bir model de aynı yere oturur; yeni model ayar istemez.
	var shape := PreyShape.new("stone_bull")
	tree.root.add_child(shape)
	var bull := FighterDef.load_from(balance, "stone_bull")
	for front: float in [bull.front() / bull.scale, 0.9, 1.6]:
		shape.fit(front)
		check_near(_nose(shape), -front, "burun", 0.01)
	shape.fit(bull.front() / bull.scale)
	for name: String in ["swipe_right", "pounce"]:
		_check_thrust(shape, bull, bull.attacks.filter(func(one: AttackDef) -> bool: return one.name == name)[0])
	_check_thrust(shape, bull, bull.attacks[bull.moves["charge"]])
	shape.queue_free()


func _check_thrust(shape: PreyShape, bull: FighterDef, attack: AttackDef) -> void:
	for i in attack.windup + attack.active + 1:
		shape.stride(0.0, 1.0 / 60.0, true, true)
		shape.lunge(attack, i)
		check(_nose(shape) > -bull.front() / bull.scale - 0.12, "%s: burun %.2f ileri" % [attack.name, -_nose(shape)])


func _nose(shape: PreyShape) -> float:
	var nose := INF
	for part: MeshInstance3D in shape.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			for point: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				nose = minf(nose, (part.global_transform * point).z)
	return nose


# ---- Kırağı Anası

func test_ice_fan_chills_and_can_be_walked_out_of() -> void:
	_meet("rime_mother", 7.0)
	var attack := _start("shards")
	run(attack.windup + 60)
	check(_harm() > 0 and a.effects[Status.FROST] > 0, "buz üşütmedi")
	check_eq(world.combat.projectiles.size(), 0, "buz havada kaldı")
	_meet("rime_mother", 7.0)
	a.position.x = 0.87
	_start("shards")
	run(attack.windup + 60)
	check_eq(_harm(), 0, "iki kıymığın arası dolu")


func test_the_ice_crown_spares_inside_and_outside() -> void:
	for case: Array in [[2.4, false], [4.4, true], [6.4, false]]:
		_meet("rime_mother", case[0])
		var attack := _start("ice_crown")
		run(attack.windup + 90)
		check_eq(_harm() > 0, case[1], "%.1f m" % case[0])


# ---- Kül Neferi

func test_ash_soldiers_avenge_the_fallen() -> void:
	for fall: bool in [false, true]:
		_meet("ash_soldier", 4.0, 2, 1.5)
		run(30)
		if fall:
			var other := world.combat.fighters[FOE + 1]
			world.combat._lose_health(other, 1000.0, A, log)
			world._queued.append(world.combat.kill(FOE + 1, A))
		var guarded := 0
		run(20)
		for i in 600:
			_refresh_a()
			run(1)
			guarded += int(foe.action == Action.BLOCK)
		check_eq(guarded == 0, fall, "arkadaşı %s iken block: %d" % ["düşmüş" if fall else "ayakta", guarded])


# ---- Karataş Naibi

func test_the_regents_stance_turns_a_blow_back() -> void:
	_meet("black_regent", 1.9)
	a.yaw = 0.0
	var attack := _start("stance")
	run(attack.windup + 2)
	check(foe.effects[Status.COUNTER] > 0, "duruşa geçmedi")
	run(1, command(Press.LIGHT))
	run(30)
	check(count(Type.PARRIED) == 1 and a.action == Action.STAGGER, "duruşa vuran geri çevrilmedi")
	check_eq(count(Type.HIT), 0, "duruşun kendisi vurdu")


func test_the_regents_verdict_silences() -> void:
	_meet("black_regent", 3.2)
	var attack := _start("special")
	run(attack.windup + 2)
	check(a.effects[Status.SILENCE] > 0, "susturmadı")


# ---- Kale Beyi ve Uyuyan Ocak

func test_the_gate_shields_the_lord_for_a_while() -> void:
	_meet("keep_lord", 40.0)
	var attack := _start("gate")
	run(attack.windup + 2)
	check(foe.effects[Status.WARD] > 0, "kapı inmedi")
	run(CombatRules.to_ticks(4.0))
	check_eq(foe.effects[Status.WARD], 0, "kapı kalkmadı")


func test_the_forge_cracks_after_its_blast() -> void:
	_meet("sleeping_forge", 40.0)
	var attack := _start("special")
	run(attack.windup + 2)
	check(foe.effects[Status.SUNDER] > 0, "patlamadan sonra kabuğu çatlamadı")


func test_slag_lands_at_its_own_distance() -> void:
	# Kural nişanı düzeltmez: yaklaşan ya da uzaklaşan kurtulur.
	for case: Array in [[8.5, true], [4.5, false], [13.0, false]]:
		_meet("sleeping_forge", case[0])
		var attack := _start("bombs")
		run(attack.windup + 150)
		check_eq(_harm() > 0, case[1], "%.1f m: %s" % [case[0], log.filter(func(e: CombatEvent) -> bool: return e.type == Type.BURST).map(func(e: CombatEvent) -> Vector3: return e.position)])


func test_the_forge_lets_a_stranger_leave() -> void:
	_meet("sleeping_forge", 13.0)
	run(120)
	check(foe.position.length() < 0.5, "uyandırılmadan yürüdü")
	place(A, Vector3(0, 0, 60))
	run(30)
	check_eq(world.creatures.spots[0].brain.target_id, -1, "gideni unutmadı")


func test_a_client_cannot_pick_a_foes_move() -> void:
	# choice ağdan gelmez; oyuncunun yaratık saldırısı zaten yoktur.
	check(NetCodec.ALL_BUTTONS & Press.SPECIAL == 0, "SPECIAL ağdan geçiyor")
	check(world.combat.defs[A].moves.is_empty() and world.combat.defs[A].special_index < 0, "oyuncunun yaratık hareketi var")
