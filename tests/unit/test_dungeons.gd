extends EconomyCase
## Zindanlar ve zindan özü (B7, B18 Zindanlar).

const GATE_AT := Vector3(-60, 0, 0)
const WARREN_AT := Vector3(60, 0, -60)
const WARREN := 0
const VAULT := 1


func furnish(layout: RegionLayout) -> void:
	super(layout)
	RegionLayouts._lay_warren(layout, WARREN_AT, RegionLayouts.Clear.new())
	RegionLayouts._dig_rooms(layout)
	RegionLayouts._dig_hall(layout, "Mahzen", GATE_AT, "ghoul", "crypt_keeper")


func essence(energy: float = 1.0, integrity: float = 1.0) -> int:
	var one := item("dungeon_essence")
	one.durability = energy
	one.ceiling = integrity
	return give(A, one)


func stand_at_gate(id: int, away: float = 0.0) -> void:
	place(id, GATE_AT + Vector3(away, 0, 0.6))


func open(energy: float = 1.0, integrity: float = 1.0) -> bool:
	stand_at_gate(A)
	return act(A, Op.OPEN_DUNGEON, essence(energy, integrity))


func alive_in(lair: int) -> Array:
	return world.creatures.spots.filter(func(spot: Creatures.Spot) -> bool: return spot.lair == lair and spot.is_alive)


func slay(spot: Creatures.Spot) -> void:
	world._queued.append(world.combat.kill(spot.id, A))
	run(1)


func test_an_essence_opens_the_dungeon_for_the_party_nearby() -> void:
	world.parties.join_everyone(world, A)
	world.parties.join_everyone(world, B)
	stand_at_gate(B, 1.5)
	check_eq(alive_in(VAULT).size(), 0, "kapalı zindan açılmadan doldu")
	check(open(), "zindan açılmadı")
	check_eq(world.layout.arena.room_at(a.position), world.layout.lairs[VAULT].room, "açan içeride değil")
	check(world.layout.arena.is_in_room(b.position), "yanındaki grup üyesi girmedi")
	check(not world.layout.arena.is_haven(a.position), "zindan güvenli alan sayıldı")
	check_eq(alive_in(VAULT).size(), 8, "sağlam öz tam doldurmalı")
	check_eq(world.layout.place_name_at(a.position), "Mahzen", "yerin adı")


func test_strangers_cannot_follow() -> void:
	stand_at_gate(B, 1.5)
	check(open(), "zindan açılmadı")
	check(not world.layout.arena.is_in_room(b.position), "yabancı da girdi")
	check(not act(B, Op.ENTER_DUNGEON), "yabancı sonradan girdi")
	check(was_told(B, Note.DUNGEON_BUSY), "nedeni söylenmedi")


func test_a_worn_essence_makes_a_poorer_dungeon() -> void:
	check(open(1.0, 0.25), "zindan açılmadı")
	check(alive_in(VAULT).size() < 8, "bütünlüğü azalan özün yaratığı azalmadı (B18)")
	check(alive_in(VAULT).any(func(spot: Creatures.Spot) -> bool: return spot.creature == "crypt_keeper"), "boss yok")
	check(world.dungeons.share_in(VAULT) < 0.6, "ganimet payı azalmadı")
	check_eq(amount_of(A, "dungeon_essence"), 0, "bütünlüğü biten öz durdu")
	check(was_told(A, Note.DUNGEON_SPENT), "bittiği söylenmedi")


func test_a_tired_essence_must_rest() -> void:
	check(not open(0.3), "yorgun öz zindan açtı")
	check(was_told(A, Note.DUNGEON_WEAK), "nedeni söylenmedi")
	var one := bag(A)[0]
	one.durability = 0.5
	run(Dungeons.REFRESH * 3)
	check(one.durability > 0.5, "enerji yenilenmedi")
	check_near(one.ceiling, 1.0, "bütünlük değişti", 0.001)


func test_opening_spends_energy_and_integrity() -> void:
	open()
	var one := bag(A)[0]
	check_near(one.durability, 1.0 - balance.num("dungeon.opening_cost"), "enerji", 0.001)
	check_near(one.ceiling, 1.0 - balance.num("dungeon.integrity_cost"), "bütünlük", 0.001)
	check(ItemData.read(ItemData.write(one), ItemCatalog.shared(balance)).ceiling < 1.0, "bütünlük kayda girmedi")


func test_the_dead_do_not_return_to_a_closed_dungeon() -> void:
	open()
	slay(alive_in(VAULT)[0])
	run(seconds("creatures.body_s") + 5)
	world.combat.tick += 1000000
	run(5)
	check_eq(alive_in(VAULT).size(), 7, "kapalı zindanda yeniden doğdu")


func test_an_empty_dungeon_falls_apart_and_loses_nothing() -> void:
	open()
	var inside := a.position
	world.objects.drop_item(item("steel_sword"), inside, world.combat.tick).expires_tick = Creatures.NEVER
	a.position = world.layout.stations[world.layout.stations.size() - 1].position + Vector3(0, 0, -1)
	check(act(A, Op.LEAVE), "çıkılamadı")
	check(a.position.distance_to(GATE_AT) < 2.0, "girdiği yere dönmedi")
	run(seconds("dungeon.empty_s") + 2)
	check(not world.dungeons.is_open(VAULT), "boş zindan dağılmadı")
	check_eq(alive_in(VAULT).size(), 0, "yaratıklar kaldı")
	var swords := world.objects.all.values().filter(func(o: WorldObject) -> bool:
		return o.items.size() > 0 and o.items[0].def.key == "steel_sword")
	check_eq(swords.size(), 1, "yerdeki eşya kayboldu")
	check(swords[0].position.distance_to(GATE_AT) < 6.0, "eşya kapıya çıkmadı")


func test_time_runs_out_with_people_inside() -> void:
	open()
	world.dungeons.halls[VAULT].left = 2
	run(3)
	check_eq(player(A).room, -1, "içeride kaldı")
	check(was_told(A, Note.DUNGEON_CLOSED), "haber verilmedi")


func test_no_escape_from_a_fight() -> void:
	open()
	a.position = world.layout.stations[world.layout.stations.size() - 1].position + Vector3(0, 0, -1)
	a.combat_ticks = 100
	check(not act(A, Op.LEAVE), "dövüşürken çıktı")


func test_death_inside_follows_the_zone_of_the_gate() -> void:
	open()
	check_eq(world.risk.at(a.position), world.risk.at(GATE_AT), "bölge kapınınki değil")
	world._queued.append(world.combat.kill(A, B))
	run(seconds("downed.respawn_s") + 5)
	check_eq(player(A).room, -1, "ölen odada sayıldı")
	check(not world.layout.arena.is_in_room(a.position), "ölen dışarıda doğmadı")


func test_blows_land_inside() -> void:
	world.parties.join_everyone(world, A)
	world.parties.join_everyone(world, B)
	stand_at_gate(B, 1.5)
	open()
	check(world.combat.damage_share(alive_in(VAULT)[0].id, A) > 0.0, "zindanda yaratık vuramıyor")


func test_the_open_dungeon_tires_and_recovers() -> void:
	place(A, WARREN_AT + Vector3(0, 0, 22))
	run(31)
	check(was_told(A, Note.LAIR_STATE), "özün durumu girişte anlaşılmadı")
	check_eq(alive_in(WARREN).size(), 8, "açık zindan boş")
	place(A, TOWN)
	world.dungeons.energy[WARREN] = 0.0
	var spot: Creatures.Spot = alive_in(WARREN)[0]
	world.creatures.keep_dead(world.creatures.spots.find(spot), world.combat.tick)
	run(5)
	check(not spot.is_alive, "tükenen öz yaratık doğurdu")
	check_near(world.dungeons.share_in(WARREN), balance.num("dungeon.least_share"), "ganimet payı", 0.01)
	run(ceili(balance.num("dungeon.birth_cost") * seconds("dungeon.refill_s")) + 5)
	check(spot.is_alive, "yenilenen öz doğurmadı")
	check(world.dungeons.energy[WARREN] < 0.01, "doğum özden gitmedi")


func test_share_thins_the_loot() -> void:
	var def := FighterDef.load_from(balance, "ash_ghoul")
	var full := 0
	var thin := 0
	for i in 200:
		full += LootRules.roll(balance, "ash_ghoul", def, [0, 0, 0, 0], world.random).size()
		thin += LootRules.roll(balance, "ash_ghoul", def, [0, 0, 0, 0], world.random, 0.35).size()
	check(thin < full * 0.5, "pay ganimeti azaltmadı: %d / %d" % [thin, full])


func test_save_keeps_the_energy_and_closes_the_hall() -> void:
	open()
	world.dungeons.energy[WARREN] = 0.4
	world.objects.drop_item(item("steel_sword"), a.position, world.combat.tick)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	setup("yellow")
	world.remove_player(A)
	world.remove_player(B)
	WorldSave.apply(world, data, balance)
	check_near(world.dungeons.energy[WARREN], 0.4, "enerji", 0.01)
	check(not world.dungeons.is_open(VAULT) and alive_in(VAULT).is_empty(), "kapalı zindan açık döndü")
	a = world.add_player(A, "ada")
	check(a.position.distance_to(GATE_AT) < 3.0, "içerideki kapıya dönmedi")
	check(world.objects.all.values().any(func(o: WorldObject) -> bool: return o.position.distance_to(GATE_AT) < 6.0), "içerideki eşya kayboldu")


func test_the_world_has_an_open_dungeon_and_gates_in_three_zones() -> void:
	var layout := RegionLayouts.world()
	var risk := RiskZones.new(balance, layout.slices, layout)
	var zones := {}
	for lair in layout.lairs:
		check(layout.arena.push_out(lair.door if lair.is_closed() else lair.position, 0.4, 1.8).distance_to(
				lair.door if lair.is_closed() else lair.position) < 0.01, "%s girişi kapalı" % lair.name)
		if lair.is_closed():
			zones[risk.at(lair.center)] = true
			check(layout.arena.push_out(lair.position + lair.facing * 1.2, 0.4, 1.8).distance_to(lair.position + lair.facing * 1.2) < 0.01, "kapının önü dolu")
		for camp in lair.camps + layout.camps.filter(func(one: RegionLayout.Camp) -> bool: return one.lair >= 0):
			for spot in camp.spots:
				check(layout.arena.push_out(spot, 0.6, 2.0).distance_to(spot) < 0.01, "yaratık duvarın içinde: %s" % spot)
	check_eq(zones.size(), 3, "sarı, kırmızı ve siyahta birer kapı olmalı")
