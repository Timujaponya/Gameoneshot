extends EconomyCase
## Rün, efsanevi öz ve efsanevi usta (B7, B10, B12).

const Deed := LegendMark.Deed
const Outcome := Legends.Outcome
const WEAPON := GameWorld.WORN_PLACE + ItemDef.Slot.WEAPON
const EMBER := 1
const OATH := 3

var legends: Legends


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	legends = world.legends


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_biome("forest", 0, 0)
	layout.add_station("grandmaster", "Usta", TOWN, "Karakol")
	for town: String in ["Bir", "İki"]:
		var one := RegionLayout.Resident.new()
		one.town = town
		one.trade = "smith"
		one.home = Vector3(-40, 0, -40)
		one.work = one.home
		one.square = one.home
		layout.residents.append(one)


func _master(id: int) -> void:
	for skill in world.experience.book.all:
		if skill.is_trade:
			player(id).growth.xp[skill.index] = world.experience.book.xp_for(int(balance.num("signature.master_level")) + 1)


func _supply(id: int) -> void:
	player(id).money = 5000
	for i in 3:
		give(id, item_of("essence_shard", 10))
		give(id, item_of("iron_ingot", 10))
	give(id, item_of("wood", 10))
	give(id, item_of("hide", 10))


## Özü çıkarıp elindeki seçkin kılıca bağlar.
func _bound_sword(id: int) -> Item:
	var essence := legends.bring_out(EMBER)
	var sword := item_of("steel_sword", 1, 2)
	legends.settle(world, sword, essence.legend, Outcome.BOUND, player(id))
	player(id).inventory.worn[ItemDef.Slot.WEAPON] = sword
	world.sync_gear(id)
	run(60)
	return sword


func _reload() -> GameWorld:
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var fresh := GameWorld.new(balance, world.layout, "yellow", 5)
	WorldSave.apply(fresh, data, balance)
	return fresh


# ---- Rün (B10)

func test_rune_strengthens_one_place_and_costs_more_to_change() -> void:
	setup("yellow")
	_supply(A)
	player(A).inventory.worn[ItemDef.Slot.WEAPON] = item_of("steel_sword", 1, 1)
	world.sync_gear(A)
	var before := world.combat.defs[A].attacks[0].damage
	var cost := Legends.rune_cost(player(A).inventory.worn[0], balance)
	check(act(A, Op.CARVE, -1, 1, WEAPON), "kazınmadı")
	check_near(world.combat.defs[A].attacks[0].damage, before * 1.05, "keskinlik", 0.01)
	check_eq(player(A).money, 5000 - cost.y, "bedel")
	check_eq(amount_of(A, "essence_shard"), 30 - cost.x, "öz kırığı")
	check(not act(A, Op.CARVE, -1, 1, WEAPON), "aynı rün yeniden kazındı")
	var swap := Legends.rune_cost(player(A).inventory.worn[0], balance)
	check(swap.y > cost.y * 2 and swap.x > cost.x * 2, "değiştirmek ucuz")
	check(act(A, Op.CARVE, -1, 2, WEAPON), "değişmedi")
	check_near(world.combat.defs[A].attacks[0].damage, before, "eski rün kaldı", 0.01)
	check_eq(player(A).money, 5000 - cost.y - swap.y, "değiştirme bedeli")


func test_rune_is_refused_where_it_does_not_belong() -> void:
	setup("yellow")
	_supply(A)
	var worn := player(A).inventory.worn
	worn[ItemDef.Slot.WEAPON] = item_of("steel_sword", 1, 0)
	check(not act(A, Op.CARVE, -1, 1, WEAPON), "sıradan kılıç rün tuttu")
	worn[ItemDef.Slot.WEAPON] = item_of("steel_sword", 1, 1)
	check(not act(A, Op.CARVE, -1, 4, WEAPON), "zırh rünü silaha kazındı")
	check(not act(A, Op.CARVE, -1, 99, WEAPON) and not act(A, Op.CARVE, -1, 0, WEAPON), "olmayan rün")
	worn[ItemDef.Slot.WEAPON] = item_of("hunting_bow", 1, 1)
	check(not act(A, Op.CARVE, -1, 3, WEAPON), "savuruş rünü yaya kazındı")
	worn[ItemDef.Slot.WEAPON] = item_of("steel_sword", 1, 1)
	place(A, MINE)
	check(not act(A, Op.CARVE, -1, 1, WEAPON), "ocaksız kazındı")
	check_eq(player(A).money, 5000, "para gitti")


func test_same_rune_counts_once() -> void:
	setup("yellow")
	var worn := player(A).inventory.worn
	worn[ItemDef.Slot.HEAD] = item_of("iron_helm", 1, 1)
	worn[ItemDef.Slot.TORSO] = item_of("iron_cuirass", 1, 1)
	world.sync_gear(A)
	var before := world.combat.defs[A].poise
	worn[ItemDef.Slot.HEAD].rune = 4
	world.sync_gear(A)
	var one := world.combat.defs[A].poise
	check(one > before, "kök rünü denge vermedi")
	worn[ItemDef.Slot.TORSO].rune = 4
	world.sync_gear(A)
	check_near(world.combat.defs[A].poise, one, "iki aynı rün toplandı", 0.001)
	worn[ItemDef.Slot.TORSO].rune = 6
	check_near(Climate.warmth_of(worn, balance) - worn[1].def.warmth - worn[2].def.warmth - (worn[3].def.warmth if worn[3] else 0.0)
			- (worn[4].def.warmth if worn[4] else 0.0), 4.0, "köz rünü ısıtmadı", 0.001)


# ---- Efsanevi öz (B7, B10)

func test_an_essence_exists_once() -> void:
	setup("yellow")
	var essence := legends.bring_out(EMBER)
	check(essence != null and essence.has_legend(), "öz çıkmadı")
	check(legends.bring_out(EMBER) == null, "aynı öz iki kez çıktı")
	legends.release(world, essence.legend, Deed.IDLE)
	var again := legends.bring_out(EMBER)
	check(again.has_legend() and not essence.has_legend(), "eski iz hâlâ canlı")
	check(legends.owner_of(essence.legend) == null, "eski iz özün sahibi sayıldı")


func test_boss_brings_out_an_essence_whatever_the_crowd() -> void:
	setup("red")
	var found := 0
	for i in 400:
		for one in legends.all:
			one.mark = null
			one.ready_tick = 0
		var boss := 1900
		world.combat.add_fighter(boss, FighterDef.load_from(balance, "warden"), Vector3(0, 0, -20), 0.0)
		world.objects.all.clear()
		legends.step(world, [CombatEvent.create(CombatEvent.Type.DIED, A, Vector3(0, 0, -20), boss)] as Array[CombatEvent])
		world.combat.remove_fighter(boss)
		found += world.objects.all.size()
	check(found > 25 and found < 80, "bulunma sayısı: %d" % found)
	world.combat.add_fighter(1900, FighterDef.load_from(balance, "ghoul"), Vector3(0, 0, -20), 0.0)
	world.objects.all.clear()
	for i in 100:
		legends.step(world, [CombatEvent.create(CombatEvent.Type.DIED, A, Vector3.ZERO, 1900)] as Array[CombatEvent])
	check_eq(world.objects.all.size(), 0, "sıradan yaratıktan çıktı")


func test_binding_tells_its_odds_and_keeps_to_them() -> void:
	setup("yellow")
	var sword := item_of("steel_sword", 1, 2)
	var odds := Legends.odds("player", sword, balance)
	var total := 0.0
	for one in odds:
		total += one
	check_near(total, 1.0, "olasılıklar", 0.001)
	check(Legends.odds("master", sword, balance)[0] > odds[0], "efsanevi usta daha iyi değil")
	sword.quality = 3
	check(Legends.odds("player", sword, balance)[0] > odds[0], "kalite güvenceyi artırmadı")
	var seen: Dictionary[int, int] = {}
	for i in 1000:
		legends.all[0].mark = null
		var essence := legends.bring_out(EMBER)
		var outcome := legends.bind(world, item_of("steel_sword", 1, 2), essence.legend, "player", player(A))
		seen[outcome] = seen.get(outcome, 0) + 1
	for i in 4:
		check_near(seen.get(i, 0) / 1000.0, odds[i], "sonuç %d" % i, 0.05)


func test_each_failure_costs_what_was_said() -> void:
	setup("yellow")
	var sword := item_of("steel_sword", 1, 2)
	var essence := legends.bring_out(EMBER)
	legends.settle(world, sword, essence.legend, Outcome.MATERIAL_LOST, player(A))
	check(essence.has_legend() and not sword.has_legend() and sword.durability == 1.0, "yalnızca malzeme gitmeliydi")
	legends.settle(world, sword, essence.legend, Outcome.HURT, player(A))
	check(essence.has_legend() and sword.durability <= 0.5 and sword.ceiling < 1.0, "eşya hasar görmedi")
	legends.settle(world, sword, essence.legend, Outcome.RETURNED, player(A))
	check(not essence.has_legend() and legends.all[0].mark == null, "öz doğaya dönmedi")


func test_only_a_master_binds_and_pays_first() -> void:
	setup("yellow")
	_supply(A)
	var essence := give(A, legends.bring_out(EMBER))
	player(A).inventory.worn[ItemDef.Slot.WEAPON] = item_of("steel_sword", 1, 2)
	check(not act(A, Op.BIND_LEGEND, essence, 0, WEAPON) and was_told(A, Note.IMBUE_REFUSED), "acemi bağladı")
	_master(A)
	player(A).money = 10
	check(not act(A, Op.BIND_LEGEND, essence, 0, WEAPON), "parasız bağladı")
	check_eq(amount_of(A, "essence_shard"), 30, "malzeme gitti")
	player(A).money = 5000
	check(act(A, Op.BIND_LEGEND, essence, 0, WEAPON), "üstat bağlayamadı")
	check_eq(amount_of(A, "essence_shard"), 30 - int(legends.num("shards")), "malzeme")
	check_eq(player(A).money, 5000 - int(legends.num("price")), "ücret")


func test_power_grows_with_use_and_the_new_owner_starts_over() -> void:
	setup("yellow")
	var sword := _bound_sword(A)
	var weak := world.combat.defs[A].attacks[0].damage
	legends.all[0].growth = 1.0
	legends.all[0].attune = 1.0
	run(60)
	check_eq(sword.legend.stage, 3, "basamak")
	check(world.combat.defs[A].attacks[0].damage > weak * 1.03, "güç artmadı")
	player(A).inventory.worn[ItemDef.Slot.WEAPON] = null
	player(B).inventory.worn[ItemDef.Slot.WEAPON] = sword
	run(60)
	check_eq(sword.legend.stage, 1, "yeni sahip alışmadan tam güç buldu")
	check_near(legends.all[0].growth, 1.0, "gelişim silindi", 0.001)
	check_eq(sword.legend.lines[0][1], Deed.TAKEN, "tarihe geçmedi")
	check_eq(world.world_events.history.lines[0].tale, WorldEvents.Tale.LEGEND_TAKEN, "dünya tarihine geçmedi (B18)")


func test_use_keeps_the_bond_and_idleness_ends_it() -> void:
	setup("yellow")
	var sword := _bound_sword(A)
	legends.all[0].bond = 0.5
	var hit := CombatEvent.create(CombatEvent.Type.HIT, A, Vector3.ZERO, B)
	legends.step(world, [hit] as Array[CombatEvent])
	check(legends.all[0].bond > 0.51 and legends.all[0].growth > 0.0 and legends.all[0].attune > 0.0, "kullanım sayılmadı")
	legends.all[0].bond = 0.00001
	run(60)
	check(not sword.has_legend() and sword.legend != null, "kalıntı olmadı")
	check_eq(sword.legend.lines[0][1], Deed.IDLE, "tarihi")
	check(was_told(A, Note.LEGEND_GONE), "sahibi duymadı")
	check_eq(Item.stage_in(world.combat.defs[A].gear[0]), 0, "gücü kaldı")
	check(legends.all[0].ready_tick > world.combat.tick, "hemen yeniden bulunur")


func test_a_broken_piece_frees_its_essence_but_keeps_its_story() -> void:
	setup("yellow")
	var sword := _bound_sword(A)
	sword.durability = 0.0
	run(60)
	check(not sword.has_legend(), "kırık eşyada öz kaldı")
	check_eq(sword.legend.lines[0][1], Deed.BROKEN, "tarihi")
	var essence := legends.bring_out(EMBER)
	check(not legends.can_bind(item_of("steel_sword", 1, 2), essence), "aynı eser yeniden yapıldı")
	check(legends.can_bind(item_of("warden_blade", 1, 2), essence), "yeni esere bağlanamıyor")


func test_essence_fits_only_worthy_gear() -> void:
	setup("yellow")
	var essence := legends.bring_out(OATH)
	check(not legends.can_bind(item_of("steel_sword", 1, 3), essence), "zırh özü silaha")
	check(not legends.can_bind(item_of("iron_cuirass", 1, 1), essence), "sıradan zırha")
	check(legends.can_bind(item_of("iron_cuirass", 1, 2), essence), "seçkin zırha bağlanmadı")
	player(A).inventory.worn[ItemDef.Slot.TORSO] = item_of("iron_cuirass", 1, 2)
	world.sync_gear(A)
	var before := world.combat.defs[A]
	legends.settle(world, player(A).inventory.worn[2], essence.legend, Outcome.BOUND, player(A))
	world.sync_gear(A)
	check(world.combat.defs[A].armor[1] > before.armor[1] and world.combat.defs[A].poise > before.poise, "zırha güç vermedi")


func test_merchant_does_not_take_a_legend() -> void:
	setup("yellow")
	var index := give(A, legends.bring_out(EMBER))
	check(not act(A, Op.SELL, index, 1) and was_told(A, Note.LEGEND_NOT_SOLD), "tüccar aldı")


func test_legend_survives_a_restart_as_one() -> void:
	setup("yellow")
	_bound_sword(A)
	legends.all[0].growth = 0.6
	world.remove_player(A)
	var fresh := _reload()
	var sword := fresh.away["ada"].inventory.worn[ItemDef.Slot.WEAPON]
	check(sword.has_legend(), "öz kayboldu")
	check(fresh.legends.all[0].mark == sword.legend, "iz kayıttan iki ayrı nesne çıktı")
	check_near(fresh.legends.all[0].growth, 0.6, "gelişim", 0.001)
	check_eq(sword.legend.lines.size(), 2, "tarih")
	fresh.legends.release(fresh, fresh.legends.all[0].mark, Deed.IDLE)
	check(not sword.has_legend(), "uzaktaki eşyada öz kaldı")


# ---- Efsanevi usta (B12)

func _vouch(id: int, towns: int = 2) -> void:
	for one in world.folk.all.slice(0, towns):
		one.bonds[player(id).account] = 60.0


func test_grandmaster_works_only_for_the_trusted() -> void:
	setup("yellow")
	_supply(A)
	var sword := recipe("steel_sword")
	check(not act(A, Op.MASTER_GEAR, -1, 0, sword) and was_told(A, Note.MASTER_REFUSES), "tanımadığına çalıştı")
	_vouch(A, 1)
	check(not act(A, Op.MASTER_GEAR, -1, 0, sword), "tek kefil yetti")
	_vouch(A)
	var before := all_items().get("iron_ingot", 0) as int
	check(act(A, Op.MASTER_GEAR, -1, 0, sword), "sipariş alınmadı")
	check(all_items().get("iron_ingot", 0) < before and player(A).money < 5000, "bedelsiz")
	check(not act(A, Op.MASTER_GEAR, -1, 0, sword) and was_told(A, Note.MASTER_BUSY), "ikinci sipariş alındı")
	check(not act(A, Op.MASTER_FETCH), "bitmeden verdi")
	world.grandmaster.orders[0].ready_tick = world.combat.tick
	run(60)
	check(was_told(A, Note.MASTER_READY), "haber gelmedi")
	var have := amount_of(A, "steel_sword")
	check(act(A, Op.MASTER_FETCH), "verilmedi")
	check_eq(amount_of(A, "steel_sword"), have + 1, "kılıç")
	check(bag(A).any(func(one: Item) -> bool: return one.def.key == "steel_sword" and one.quality == 3), "üstat işi değil")
	check(world.grandmaster.orders.is_empty(), "sipariş kaldı")


func test_grandmaster_bench_is_shared_and_small() -> void:
	setup("yellow")
	_supply(A)
	_vouch(A)
	for i in int(balance.num("grandmaster.capacity")):
		var order := Grandmaster.Order.new()
		order.account = "başkası %d" % i
		order.item = item_of("steel_sword")
		order.ready_tick = world.combat.tick + 100000
		world.grandmaster.orders.append(order)
	check(not act(A, Op.MASTER_GEAR, -1, 0, recipe("steel_sword")) and was_told(A, Note.MASTER_BUSY), "sınır yok")
	check_eq(player(A).money, 5000, "para alındı")


func test_grandmaster_binds_an_essence_once() -> void:
	setup("yellow")
	_supply(A)
	_vouch(A)
	var blade := give(A, item_of("warden_blade", 1, 3))
	var essence := give(A, legends.bring_out(EMBER))
	check(act(A, Op.MASTER_BIND, essence, 0, blade), "sipariş alınmadı")
	check_eq(amount_of(A, "warden_blade") + amount_of(A, "legend_essence"), 0, "eşya hâlâ çantada")
	legends.all[0].bond = 0.5
	run(120)
	check(legends.all[0].bond > 0.99, "ustanın elindeki öz atıl sayıldı")
	var fresh := _reload()
	check_eq(fresh.grandmaster.orders.size(), 1, "sipariş kayboldu")
	check(fresh.legends.owner_of(fresh.grandmaster.orders[0].essence.legend) != null, "öz kayıttan dönmedi")
	world.grandmaster.orders[0].ready_tick = world.combat.tick
	run(60)
	bag(A).clear()
	check(act(A, Op.MASTER_FETCH), "verilmedi")
	check_eq(amount_of(A, "warden_blade"), 1, "kılıç gelmedi")
	var alive := bag(A).filter(func(one: Item) -> bool: return one.has_legend())
	check(alive.size() == (1 if legends.all[0].mark else 0), "öz %d eşyada" % alive.size())
