extends EconomyCase
## İnşa, malzemeye göre hasar, çöküş, onarım, bakım ve sancak (B15, 9.51–9.58, 9.65).

const Kind := Piece.Kind
const Stuff := Piece.Stuff
const Side := Piece.Side
const SITE := Vector3(-50, 0, -50)

var buildings: Buildings
var events: Array[CombatEvent] = []


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	buildings = world.buildings
	events.clear()
	world.society.hall.guilds.found("Kül", "ada", 0)
	world.society.hall.guilds.found("Taş", "bora", 0)
	place(A, SITE)
	place(B, SITE + Vector3(0, 0, 30))
	for id: int in [A, B]:
		player(id).money = 1000
	stock(A)


func stock(id: int) -> void:
	player(id).inventory.bag.clear()
	for key: String in ["wood", "wood", "wood", "stone", "stone", "iron_ingot"]:
		give(id, item_of(key, ItemCatalog.shared(balance).by_key(key).stack))


func build(kind: Kind, stuff: Stuff = Stuff.WOOD, id: int = A) -> Buildings.Refusal:
	return buildings.build(world, id, kind, stuff)


## Kuralların denendiği hazır yapı: 2x1 temel, kuzeyde iki duvar.
func raise_house(stuff: Stuff = Stuff.WOOD) -> Building:
	build(Kind.FOUNDATION)
	var one: Building = buildings.all.values()[0]
	set_piece(one, Kind.FOUNDATION, Vector4i(1, 0, 0, Side.BASE))
	for x in 2:
		set_piece(one, Kind.WALL, Vector4i(x, 0, 0, Side.NORTH), stuff)
	return one


func set_piece(one: Building, kind: Kind, slot: Vector4i, stuff: Stuff = Stuff.WOOD) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.stuff = stuff
	piece.slot = slot
	if kind == Kind.CHEST:
		piece.chest = world.new_chest("building.chest")
	one.add(piece, world.layout.arena)
	return piece


func wall(one: Building) -> Piece:
	return one.pieces[Vector4i(0, 0, 0, Side.NORTH)]


## Parçanın güneyinde, ona bakarak durur.
func face(id: int, one: Building, piece: Piece, gap: float = 1.2) -> void:
	var at := one.center_of(piece) + Vector3(0, 0, gap).rotated(Vector3.UP, one.yaw)
	at.y = world.layout.arena.ground_height(at + Vector3.UP)
	world.combat.reset_fighter(id, at, one.yaw)


func hit(one: Building, piece: Piece, damage: float, type: String, id: int = B) -> void:
	buildings.strike(world, one.center_of(piece) + Vector3(0, 0.3, 0.16).rotated(Vector3.UP, one.yaw), damage, type, id, events)


func test_building_starts_with_a_foundation_and_spends_material() -> void:
	check_eq(build(Kind.WALL), Buildings.Refusal.NO_SUPPORT, "temelsiz duvar")
	var before := amount_of(A, "wood")
	check_eq(build(Kind.FOUNDATION), Buildings.Refusal.NONE, "temel atılamadı")
	check_eq(before - amount_of(A, "wood"), buildings.cost_of(Kind.FOUNDATION), "malzeme harcandı")
	check_eq(build(Kind.WALL), Buildings.Refusal.NONE, "duvar konamadı")
	check_eq(buildings.all.values()[0].pieces.size(), 2, "parça sayısı")
	player(A).inventory.bag.clear()
	check_eq(build(Kind.PILLAR), Buildings.Refusal.NO_MATERIAL, "malzemesiz yapıldı")


func test_only_guilds_build_and_only_on_free_ground() -> void:
	place(A, TOWN)
	check_eq(build(Kind.FOUNDATION), Buildings.Refusal.BAD_GROUND, "yerleşimin içine kuruldu")
	place(A, SITE)
	build(Kind.FOUNDATION)
	place(B, SITE + Vector3(0, 0, 1))
	stock(B)
	check_eq(build(Kind.WALL, Stuff.WOOD, B), Buildings.Refusal.NO_RIGHT, "başkasının yapısına ekledi")
	world.society.hall.guilds.all.clear()
	check_eq(build(Kind.WALL), Buildings.Refusal.NO_GUILD, "loncasız inşa")


func test_charter_limits_who_builds() -> void:
	var guild := world.society.hall.guilds.of("ada")
	guild.members["bora"] = Guilds.Rank.MEMBER
	world.society.hall.guilds.of("bora").members["ada"] = Guilds.Rank.MEMBER
	world.society.hall.guilds.all.erase(2)
	guild.charter.build = Guilds.Rank.COUNCIL
	place(B, SITE)
	stock(B)
	check_eq(build(Kind.FOUNDATION, Stuff.WOOD, B), Buildings.Refusal.NO_RIGHT, "yetkisiz üye kurdu")


func test_walls_block_and_foundations_carry() -> void:
	var one := raise_house()
	var arena := world.layout.arena
	check(arena.push_out(one.center_of(wall(one)), 0.35, 1.8).distance_to(one.center_of(wall(one))) > 0.2, "duvardan geçildi")
	check(arena.ground_height(one.origin + Vector3.UP * 0.2) > 0.1, "temele basılmıyor")


func test_material_and_damage_type_matter() -> void:
	var one := raise_house(Stuff.STONE)
	var soft := set_piece(one, Kind.WALL, Vector4i(0, 1, 0, Side.NORTH))
	hit(one, wall(one), 100, "slash")
	hit(one, soft, 100, "slash")
	check(1.0 - soft.durability > (1.0 - wall(one).durability) * 8.0, "kılıç taşı da ahşap kadar kesti")
	var before := wall(one).durability
	hit(one, wall(one), 100, "siege")
	check(before - wall(one).durability > 0.1, "kuşatma mermisi taşa işlemedi")


func test_sword_swing_hurts_the_wall_in_front() -> void:
	var one := raise_house()
	face(A, one, wall(one))
	for i in 12:
		run(50, command(Press.LIGHT, Vector2.ZERO, one.yaw))
		if wall(one).durability < 1.0:
			break
	check(wall(one).durability < 1.0, "oyundaki vuruş duvara işlemedi")


func test_losing_support_brings_down_what_it_carried() -> void:
	var one := raise_house()
	var floor_slot := Vector4i(0, 0, 1, Side.BASE)
	set_piece(one, Kind.FLOOR, floor_slot)
	var top := set_piece(one, Kind.WALL, Vector4i(0, 0, 1, Side.NORTH))
	hit(one, wall(one), 5000, "siege")
	check(not one.pieces.has(floor_slot) and not one.pieces.has(top.slot), "havada kaldı (9.54)")
	check(one.pieces.has(Vector4i(1, 0, 0, Side.NORTH)), "dayanağı olan da yıkıldı")
	check(events.filter(func(e: CombatEvent) -> bool: return e.type == Type.CRUMBLED).size() >= 3, "yıkılma duyurulmadı")
	check(one.rubble.size() >= 2, "enkaz kalmadı (9.53)")


func test_a_pillar_keeps_the_floor_up() -> void:
	var one := raise_house()
	set_piece(one, Kind.PILLAR, Vector4i(1, 1, 0, Side.CORNER))
	set_piece(one, Kind.FLOOR, Vector4i(0, 0, 1, Side.BASE))
	hit(one, wall(one), 5000, "siege")
	check(one.pieces.has(Vector4i(0, 0, 1, Side.BASE)), "payanda tutmadı")


func test_a_plate_takes_the_blows_and_ties_the_wall() -> void:
	var one := raise_house()
	var upper := set_piece(one, Kind.WALL, Vector4i(0, 0, 1, Side.NORTH))
	set_piece(one, Kind.WALL, Vector4i(1, 0, 1, Side.NORTH))
	var plate := set_piece(one, Kind.PLATE, Vector4i(0, 0, 1, Side.PLATE_NORTH), Stuff.METAL)
	hit(one, upper, 60, "siege")
	check(plate.durability < 1.0 and upper.durability == 1.0, "levha korumadı")
	hit(one, wall(one), 5000, "siege")
	check(one.pieces.has(upper.slot), "levha komşusuna bağlamadı (9.58)")


func test_falling_floor_hurts_who_stands_below() -> void:
	var one := raise_house()
	set_piece(one, Kind.FLOOR, Vector4i(0, 0, 1, Side.BASE))
	world.combat.reset_fighter(B, one.origin, 0.0)
	var before := b.health
	hit(one, wall(one), 5000, "siege")
	check(b.health < before, "altındaki yaralanmadı")


func test_rubble_is_cover_and_gives_some_material_back() -> void:
	var one := raise_house()
	hit(one, wall(one), 5000, "siege")
	var rubble := one.rubble[0]
	check(world.layout.arena.push_out(rubble.position, 0.35, 1.8).distance_to(rubble.position) > 0.1, "enkaz siper değil")
	world.combat.reset_fighter(A, rubble.position + Vector3(0, 0, 1.2), 0.0)
	player(A).inventory.bag.clear()
	var before := amount_of(A, "wood")
	run(seconds("building.clear_s") + 5, command(Press.INTERACT))
	check_eq([one.rubble.size(), amount_of(A, "wood") - before], [0, 1], "temizlenmedi")


func test_safe_mending_restores_and_patches_in_combat_fade() -> void:
	var one := raise_house()
	var target := wall(one)
	target.durability = 0.4
	face(A, one, target)
	run(seconds("building.mend_s") + 5, command(Press.FINISH))
	check_near(target.durability, 1.0 - balance.num("condition.ceiling_loss"), "güvendeki onarım tavana çıkar", 0.001)
	var gains: Array[float] = []
	for i in 3:
		target.durability = 0.2
		a.combat_ticks = 600
		buildings.mend(world, A)
		gains.append(target.durability - 0.2)
	check(gains[0] > gains[1] and gains[1] > gains[2], "yamalar azalan verimli değil (9.57): %s" % [gains])


func test_being_hit_interrupts_mending() -> void:
	var one := raise_house()
	wall(one).durability = 0.4
	face(A, one, wall(one))
	run(seconds("building.mend_s") / 2, command(Press.FINISH))
	world.combat.fighters[A].action = Action.STAGGER
	run(2, command(Press.FINISH))
	check_eq(wall(one).durability, 0.4, "yarıda kalan onarım işledi")
	check_eq(amount_of(A, "wood") > 0, true, "malzeme")


func test_guild_chest_is_shared_and_can_be_forced() -> void:
	var one := raise_house()
	var chest := set_piece(one, Kind.CHEST, Vector4i(0, 0, 0, Side.INSIDE))
	face(A, one, chest)
	check(act(A, Op.OPEN, 0, 0, GameWorld.STRUCTURE_PLACE), "sahibi açamadı")
	var count := bag(A).size()
	check(act(A, Op.STORE, 0, bag(A)[0].count), "eşya konamadı")
	check_eq([chest.chest.bag.size(), bag(A).size()], [1, count - 1], "ortak depo")
	face(B, one, chest)
	check(not act(B, Op.OPEN, 0, 0, GameWorld.STRUCTURE_PLACE), "yabancı kilidi açtı")
	run(seconds("building.break_s") + 5, command(), command(Press.INTERACT, Vector2.ZERO, one.yaw))
	check(chest.is_forced, "kilit kırılamadı")
	check(act(B, Op.OPEN, 0, 0, GameWorld.STRUCTURE_PLACE), "kırık sandık açılmadı")


func test_gate_opens_only_for_its_owners() -> void:
	var one := raise_house()
	one.remove(wall(one), world.layout.arena)
	var gate := set_piece(one, Kind.GATE, Vector4i(0, 0, 0, Side.NORTH))
	face(B, one, gate)
	check(not buildings.swing_gate(world, B), "yabancı kapıyı açtı")
	face(A, one, gate)
	check(buildings.swing_gate(world, A) and gate.boxes.is_empty(), "kapı açılmadı")
	check(buildings.swing_gate(world, A) and not gate.boxes.is_empty(), "kapı kapanmadı")


func test_upkeep_grows_faster_than_size() -> void:
	var one := raise_house()
	var small := buildings.upkeep(one)
	for x in range(2, 10):
		set_piece(one, Kind.FOUNDATION, Vector4i(x, 0, 0, Side.BASE))
	check(buildings.upkeep(one) * 4 > small * one.pieces.size(), "büyüyünce orantılı kaldı")


func test_unpaid_building_decays_opens_and_vanishes() -> void:
	var one := raise_house()
	var day := seconds("climate.day_s")
	one.funds = buildings.upkeep(one) * 2.0
	one.unpaid_ticks = 0
	buildings._age(world, one)
	check(not one.is_abandoned and one.unpaid_ticks == 0, "ödenmişken yıprandı")
	one.funds = 0.0
	one.unpaid_ticks = int(day * balance.num("building.abandon_days")) + 60
	buildings._age(world, one)
	check(one.is_abandoned, "terk edilmiş sayılmadı")
	check(wall(one).durability < 1.0, "yıpranmıyor")
	for piece: Piece in one.pieces.values():
		piece.durability = 0.00001
	buildings._age(world, one)
	check(one.pieces.is_empty(), "çürüyüp yıkılmadı")
	for rubble in one.rubble:
		rubble.left = 1
	buildings._age(world, one)
	check(buildings.all.is_empty(), "enkaz temizlenmedi")
	check_eq(world.layout.arena.boxes.filter(func(box: CombatArena.Box) -> bool: return box.look == "piece").size(), 0, "görünmez kutu kaldı")


func test_banner_changes_hands_only_by_holding_the_ground() -> void:
	var one := raise_house()
	var banner := set_piece(one, Kind.BANNER, Vector4i(1, 0, 0, Side.INSIDE))
	face(B, one, banner)
	place(A, TOWN)
	check(buildings.claim(world, B), "el konamadı")
	check_eq(player(B).money, 1000 - int(balance.num("building.claim_cost")), "bedel")
	var claim_ticks := seconds("building.claim_s")
	one.claim_ticks = claim_ticks - 120
	face(A, one, banner, 2.0)
	run(180)
	check_eq(one.guild, 1, "savunan varken alındı")
	place(A, TOWN)
	run(180)
	check_eq([one.guild, one.claimant], [2, 0], "hâkimiyet yetmedi")
	check_eq(one.history.map(func(o: Building.Owner) -> int: return o.guild), [1, 2], "sahiplik kaydı (9.65)")
	face(A, one, banner)
	check(buildings.claim(world, A), "geri alınamıyor")


func test_leaving_the_banner_loses_the_claim() -> void:
	var one := raise_house()
	face(B, one, set_piece(one, Kind.BANNER, Vector4i(1, 0, 0, Side.INSIDE)))
	place(A, TOWN)
	buildings.claim(world, B)
	run(300)
	check(one.claim_ticks > 0, "ilerlemedi")
	place(B, TOWN)
	run(400)
	check_eq([one.claimant, one.guild], [0, 1], "uzaktan sürdü")


func test_raider_is_the_aggressor() -> void:
	var one := raise_house()
	hit(one, wall(one), 10, "blunt")
	check(world.society.justice.is_aggressor(B), "yağmacı saldırgan sayılmadı")
	check(was_told(A, Note.UNDER_ATTACK), "sahibine haber gitmedi")
	hit(one, wall(one), 10, "blunt", A)
	check(not world.society.justice.is_aggressor(A), "kendi duvarına vuran suçlu sayıldı")


func test_workshop_crafts_without_a_town() -> void:
	var one := raise_house()
	face(A, one, set_piece(one, Kind.WORKSHOP, Vector4i(1, 0, 0, Side.INSIDE)))
	check(world.economy.is_near(world, A, ["forge"]), "atölye iş yeri sayılmadı")


func test_building_survives_a_restart() -> void:
	var one := raise_house(Stuff.STONE)
	var chest := set_piece(one, Kind.CHEST, Vector4i(0, 0, 0, Side.INSIDE))
	chest.chest.take(item_of("wood", 3), false)
	wall(one).durability = 0.5
	hit(one, one.pieces[Vector4i(1, 0, 0, Side.NORTH)], 5000, "siege")
	one.funds = 12.5
	var data: Array = JSON.parse_string(JSON.stringify(buildings.to_data()))
	var other := Buildings.new(balance, CombatArena.new())
	other.apply_data(data, world)
	var same: Building = other.all.values()[0]
	check_eq([same.pieces.size(), same.rubble.size(), same.funds, same.guild], [one.pieces.size(), one.rubble.size(), 12.5, 1], "yapı")
	check_near(same.pieces[wall(one).slot].durability, 0.5, "hasar", 0.001)
	check_eq(same.pieces[chest.slot].chest.bag[0].count, 3, "sandık")


func test_packet_carries_the_look_but_not_the_owner() -> void:
	var one := raise_house()
	wall(one).durability = 0.2
	hit(one, one.pieces[Vector4i(1, 0, 0, Side.NORTH)], 5000, "siege")
	var seen := NetCodec.read_building(NetCodec.building(one, false))
	check_eq([seen.id, seen.pieces.size(), seen.rubble.size(), seen.guild], [one.id, one.pieces.size(), one.rubble.size(), 0], "paket")
	check_eq(seen.pieces[wall(one).slot].band(), 2, "çökme belirtisi (9.55)")
	check(NetCodec.read_building(NetCodec.building(one, false).slice(0, 30)) == null, "yarım paket kabul edildi")


func test_stairs_are_climbed_on_foot() -> void:
	var one := Building.new()
	one.id = 1
	one.origin = Vector3(-50, 0.12, -50)
	world.buildings.all[1] = one
	for made: Array in [[Piece.Kind.FOUNDATION, 0, Piece.Side.BASE], [Piece.Kind.FOUNDATION, 1, Piece.Side.BASE], [Piece.Kind.STAIR, 0, Piece.Side.INSIDE]]:
		var piece := Piece.new()
		piece.kind = made[0]
		piece.slot = Vector4i(0, made[1], 0, made[2])
		one.add(piece, world.layout.arena)
	place(A, Vector3(-50, 0, -44))
	var top := 0.0
	for i in 200:
		run(1, command(0, Vector2(0, -1)))
		top = maxf(top, a.position.y)
	check_near(top, 0.12 + Piece.LEVEL, "zıplamadan merdiven çıkılamadı", 0.02)
