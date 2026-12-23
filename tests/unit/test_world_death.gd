extends WorldCase
## Ekipman kaybı, ceset, yeniden doğuş, öz yorgunluğu (B9, 11.1, 11.2, 4.1-2).


func _die(id: int) -> void:
	knock_down(id)
	world.combat.fighters[id].blood_ticks = 1
	run(1)


func test_loss_share_follows_zone() -> void:
	# Başlangıç takımı dört parçadır: yeşil 1, sarı 1-2, kırmızı 2-3, siyah hepsi (B9 Ekipman kaybı).
	var expected: Dictionary[String, Vector2i] = {
		"green": Vector2i(1, 1), "yellow": Vector2i(1, 2), "red": Vector2i(2, 3), "black": Vector2i(4, 4),
	}
	for zone in expected:
		for number in 20:
			setup(zone, number)
			_die(B)
			var lost: int = corpses()[0].items.size()
			check(lost >= expected[zone].x and lost <= expected[zone].y, "%s: %d parça" % [zone, lost])
			check_eq(worn_count(B) + lost, 4, "%s: parça toplamı" % zone)


func test_bag_stays_on_the_corpse() -> void:
	give(B, item("bandage"))
	give(B, item("essence_shard"))
	_die(B)
	check_eq(bag(B).size(), 0, "çanta oyuncuyla ışınlandı (11.1)")
	var keys: Array = corpses()[0].items.map(func(one: Item) -> String: return one.def.key)
	check(keys.has("bandage") and keys.has("essence_shard"), "çanta cesette yok")


func test_respawn_at_settlement_with_free_gear_and_fatigue() -> void:
	_die(B)
	run(seconds("downed.respawn_s"))
	check_eq(count(Type.RESPAWNED), 1, "yeniden doğuş")
	check(not b.is_down(), "ayakta değil")
	check(b.position.distance_to(world.layout.bind_points[0].position) < 5.0, "yerleşimde doğmadı")
	check_eq(worn_count(B), 4, "ücretsiz takım")
	check(b.fatigue_ticks > 0, "öz yorgunluğu yok (11.2)")
	check_near(b.health, 80.0, "yorgunken can", 0.5)
	var left := b.fatigue_ticks
	run(60)
	check(left - b.fatigue_ticks > 120, "yerleşimde dinlenmek yorgunluğu hızlı geçirmedi")
	b.fatigue_ticks = 1
	run(2)
	check_eq(b.fatigue_ticks, 0, "yorgunluk")


func test_bound_stone_is_the_respawn_point() -> void:
	place(B, Vector3(61, 0, 0))
	run(1, command(), command(Press.INTERACT))
	check_eq(count(Type.BOUND), 1, "bağlanma")
	place(B, Vector3(-50, 0, 0))
	_die(B)
	run(seconds("downed.respawn_s"))
	check(b.position.distance_to(world.layout.bind_points[1].position) < 5.0, "taşta doğmadı")


func test_corpse_can_be_looted_by_anyone_once() -> void:
	setup("black")
	_die(B)
	var total: int = corpses()[0].items.size()
	place(A, Vector3(0, 0, -1))
	for i in total + 3:
		run(1, command(Press.INTERACT))
		run(1)
	check_eq(count(Type.PICKED_UP), total, "alınan")
	check_eq(bag(A).size() + worn_count(A), total + 4, "eşya çoğaldı veya kayboldu")
	check_eq(corpses().size(), 1, "boş ceset ömrü dolana dek kalmalı")


func test_corpse_expires() -> void:
	_die(B)
	corpses()[0].expires_tick = world.combat.tick + 5
	run(6)
	check_eq(corpses().size(), 0, "ömrü dolan ceset")


func test_leaving_while_down_is_death() -> void:
	knock_down(B)
	world.remove_player(B)
	check_eq(corpses().size(), 1, "yerdeyken çıkan ceset bırakmalı (B9)")
	run(2)
	check(not world.combat.fighters.has(B), "karakter kaldı")


func test_unarmed_dead_body_does_not_break_rules() -> void:
	setup("black")
	_die(B)
	check_eq(world.combat.defs[B].weapon, "fists", "silah kaldı")
	run(30, command(), command(Press.LIGHT | Press.HEAVY))
	run(2)
	b.start(Action.FREE, 0)
	run(10, command(), command(Press.HEAVY))
	check_eq(b.action, Action.ATTACK, "yumruk (9.40)")
