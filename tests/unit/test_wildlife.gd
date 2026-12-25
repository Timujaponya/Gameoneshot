extends WorldCase
## Avcılık (B12 Toplama, B17 Kaynaklar): kaçma, karşılık verme, yüzme, yeniden belirme.

const FAR := Vector3(-70, 0, -70)


func furnish(layout: RegionLayout) -> void:
	for i in 20:
		layout.add_site("herb", -60.0 + 12.0 * (i % 10), -60.0 - 15.0 * (i / 10))


func before_each() -> void:
	super()
	place(B, FAR + Vector3(140, 0, 0))


## A'nın önünde, kendi hâlinde bir hayvan.
func _call(kind: String, at: Vector3) -> FighterState:
	var one := world.wildlife.place(world, kind, at)
	one.graze = 100000
	return world.combat.fighters[one.id]


func _kill(s: FighterState) -> void:
	world.combat._lose_health(s, 1000.0, A, log)
	world.announce(log[-1])
	run(1)


func test_they_settle_by_zone_away_from_people() -> void:
	run(2)
	var kinds: Array = world.wildlife.all.values().map(func(one: Wildlife.Animal) -> String: return one.kind)
	check(kinds.has("deer") and not kinds.has("wolf"), "sarı bölgede: %s" % [kinds])
	for one: Wildlife.Animal in world.wildlife.all.values():
		check(one.home.distance_to(a.position) >= balance.num("wildlife.absence"), "dibinde belirdi")


func test_timid_animal_runs_from_a_seen_hunter() -> void:
	var deer := _call("deer", Vector3(0, 0, -10))
	deer.yaw = PI
	run(180)
	check(deer.position.distance_to(a.position) > 18.0, "kaçmadı: %.1f" % deer.position.distance_to(a.position))
	check(deer.health == world.combat.defs[deer.id].health, "yaralandı")


func test_boar_fights_only_when_struck() -> void:
	var boar := _call("boar", Vector3(0, 0, -2.5))
	run(240)
	check_eq(a.health, world.combat.defs[A].health, "durup dururken saldırdı")
	var hit := CombatEvent.create(Type.HIT, A, a.position)
	hit.target = boar.id
	world.announce(hit)
	run(400)
	check(a.health < world.combat.defs[A].health, "vurulunca karşılık vermedi")


func test_wolf_hunts() -> void:
	var wolf := _call("wolf", Vector3(0, 0, -8))
	wolf.yaw = PI
	run(500)
	check(a.health < world.combat.defs[A].health, "kurt saldırmadı")


func test_carcass_is_skinned_piece_by_piece() -> void:
	var deer := _call("deer", Vector3(0, 0, -1.2))
	_kill(deer)
	check_eq(world.objects.all.values().filter(func(o: WorldObject) -> bool: return o.kind == WorldObject.Kind.ITEM).size(), 0, "ganimet yere düştü")
	var parts: int = world.wildlife.all[deer.id].parts.size()
	var skill := world.experience.book.by_key("hunting")
	run(roundi(balance.num("wildlife.skin_s") * 60.0) - 1, command(Press.INTERACT))
	check_eq(bag(A).size(), 0, "erken yüzüldü")
	run(1, command(Press.INTERACT))
	check_eq(world.wildlife.all[deer.id].parts.size(), parts - 1, "bir parça")
	check(not bag(A).is_empty(), "çantada yok")
	check(world.players[A].growth.xp[skill.index] > 0.0, "avcılık gelişmedi")
	give(A, item("hunting_knife"))
	var slow := roundi(balance.num("wildlife.skin_s") * 60.0)
	check(world.wildlife.skin_ticks(world, A) < slow * 0.6, "bıçak hızlandırmadı")
	run(slow * parts, command(Press.INTERACT))
	check(not world.wildlife.all.has(deer.id) and not world.combat.fighters.has(deer.id), "leş kalkmadı")
	check(bag(A).any(func(one: Item) -> bool: return one.def.key == "meat"), "et yok")
	check(bag(A).any(func(one: Item) -> bool: return one.def.key == "hide" and one.quality == 1), "temiz avın postu iyi olmalı")


func test_empty_country_costs_nothing() -> void:
	var deer := _call("deer", Vector3(0, 0, 40))
	deer.health = 41.0
	var id := deer.id
	place(A, Vector3(95, 0, 95))
	place(B, Vector3(95, 0, 80))
	run(40)
	check(world.wildlife.all.has(id) and not world.combat.fighters.has(id), "kimse yokken savaşçı duruyor")
	place(A, Vector3(0, 0, 0))
	run(40)
	check(world.combat.fighters.has(id), "uyanmadı")
	check(world.combat.fighters.has(id) and world.combat.fighters[id].health < 50.0, "yarası silindi")


func test_dead_ones_return_elsewhere_later() -> void:
	run(2)
	# Yer bulamayıp bekleyenler sayıya karışmasın.
	world.wildlife._waiting.clear()
	var one: Wildlife.Animal = world.wildlife.all.values()[0]
	var count: int = world.wildlife.all.size()
	if not one.is_awake:
		world.wildlife._wake(world, one)
	var last := world.combat.fighters[one.id].position
	_kill(world.combat.fighters[one.id])
	one.body_left = 1
	run(2)
	check_eq(world.wildlife.all.size(), count - 1, "leş duruyor")
	var known: Array = world.wildlife.all.keys()
	run(120)
	check_eq(world.wildlife.all.size(), count - 1, "hemen döndü")
	world.combat.tick += 60 * 60 * 30
	run(61)
	check_eq(world.wildlife.all.size(), count, "dönmedi")
	for id: int in world.wildlife.all:
		if not known.has(id):
			check(world.wildlife.all[id].home.distance_to(last) > balance.num("wildlife.absence"), "aynı yerde (B17)")


func test_every_animal_has_a_body_that_walks_and_stands_on_the_ground() -> void:
	for kind in Wildlife.kinds(balance):
		var shape := PreyShape.new(kind)
		tree.root.add_child(shape)
		var bounds := AABB()
		for part: MeshInstance3D in shape.find_children("*", "MeshInstance3D", true, false):
			bounds = bounds.merge(part.global_transform * part.get_aabb())
		check_near(bounds.position.y, 0.0, "%s yere basmıyor" % kind, 0.02)
		check(bounds.position.z < -0.4, "%s -Z'ye bakmıyor" % kind)
		for i in 9:
			shape.stride(4.0, 1.0 / 60.0)
		check(absf(shape._gait._legs[0].rotation.x) > 0.05 and signf(shape._gait._legs[0].rotation.x) == -signf(shape._gait._legs[1].rotation.x), "%s yürümüyor" % kind)
		shape.free()


func test_only_work_beside_a_carcass_sounds_like_skinning() -> void:
	var deer := _call("deer", Vector3(0, 0, -1.2))
	check(not CombatFeedback._is_skinning(a, world.combat.fighters, 2.0), "canlı hayvan yüzülmez")
	_kill(deer)
	check(CombatFeedback._is_skinning(a, world.combat.fighters, 2.0), "leş yanındaki iş yüzmedir")
