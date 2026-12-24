extends WorldCase
## Dünya olayları (B18): akış, ağırlıklı katkı, sabit kese, kalıcı iz.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const Kind := WorldEvents.Kind
const Phase := WorldEvents.Phase
const Way := WorldEvents.Way
const Tale := WorldEvents.Tale
const TOWN := Vector3(-30, 0, 0)
const OTHER := Vector3(50, 0, 0)

var events: WorldEvents


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	events = world.world_events
	place(A, TOWN)
	place(B, TOWN + Vector3(0, 0, -1.4))


func furnish(layout: RegionLayout) -> void:
	for town: Array in [["Kasaba", TOWN], ["Komşu", OTHER]]:
		layout.add_place(town[0], town[1], 15.0)
		layout.add_station("board", "Pano", town[1], town[0])
		layout.add_station("merchant", "Tüccar", town[1] + Vector3(4, 0, 0), town[0])
		var work := RegionLayout.Work.new()
		work.town = town[0]
		work.position = town[1] + Vector3(0, 0, 20)
		layout.works.append(work)


func _act(id: int, op: Op, index: int = 0, amount: int = 0) -> bool:
	return world.act(id, op, index, GameWorld.ANY_ITEM, amount)


func _was_told(id: int, note: Note) -> bool:
	return world.players[id].messages.any(func(m: WorldPlayer.Message) -> bool: return m.note == note)


func _kill_foes(killer: int) -> void:
	for foe: WorldEvents.Foe in events.foes.values():
		if foe.body_left == 0:
			var hit := CombatEvent.create(Type.HIT, killer, world.combat.fighters[foe.id].position, foe.id)
			hit.damage = 100.0
			world._queued.append(hit)
			world._queued.append(world.combat.kill(foe.id, killer))


func test_one_event_at_a_time_and_only_while_someone_plays() -> void:
	events.next_tick = 0
	run(61)
	check(events.now != null, "olay başlamadı")
	check(not events.start(world, Kind.TOWER), "ikincisi de başladı")
	setup("yellow")
	events.next_tick = 0
	world.remove_player(A)
	world.remove_player(B)
	for i in 121:
		world.step({})
	check(events.now == null, "kimse yokken olay başladı")


func test_shortage_takes_goods_and_pays_from_a_fixed_purse() -> void:
	check(events.start(world, Kind.SHORTAGE, "Kasaba"), "başlamadı")
	check(_was_told(A, Note.EVENT_SHORTAGE), "duyurulmadı")
	events.now.item = "hide"
	check(not _act(A, Op.EVENT_GIVE, give(A, item("steel_sword")), 1), "istenmeyen mal alındı")
	var one := give(A, item_of("hide", 10))
	check(_act(A, Op.EVENT_GIVE, one, 10), "mal alınmadı")
	check_eq(events.now.done, 60, "malın değeri")
	give(A, item_of("hide", 10))
	_act(A, Op.EVENT_GIVE, bag(A).size() - 1, 10)
	var last := give(B, item_of("hide", 10))
	check(_act(B, Op.EVENT_GIVE, last, 10), "ikinci oyuncunun malı alınmadı")
	check_eq(world.players[B].inventory.count_of(ItemCatalog.shared(balance).by_key("hide")), 5, "gerekenden çok alındı")
	run(61)
	check(events.now == null, "tamamlanınca bitmedi")
	check_eq(world.players[A].money, 120, "ek ödül")
	check_eq(world.players[B].money, 40, "temel ödül")
	check_eq(events.history.lines[0].tale, Tale.SHORTAGE_ENDED, "tarihe yazılmadı")


func test_the_purse_does_not_grow_with_the_crowd() -> void:
	events.start(world, Kind.SHORTAGE, "Kasaba")
	var one := events.now
	for i in 30:
		var account := "kalabalık%d" % i
		one.scores[account] = PackedFloat32Array([0, 500, 0, 0, 0])
		var player := WorldPlayer.new()
		player.account = account
		world.away[account] = player
	one.done = one.needed
	run(61)
	var paid := 0
	for player: WorldPlayer in world.away.values():
		paid += player.money
	check(paid > 0 and paid <= int(balance.num("events.shortage.purse")) + 30, "kese %d para dağıttı" % paid)


func test_weights_decide_what_counts() -> void:
	events.start(world, Kind.SHORTAGE, "Kasaba")
	events._credit(world, A, Way.COMBAT, 1000.0)
	check_eq(events.score_of(events.now, "ada"), 0.0, "kıtlıkta savaş sayıldı")
	events._credit(world, A, Way.DIPLOMACY, 40.0)
	check_near(events.score_of(events.now, "ada"), 40.0, "diplomasi")


func test_pleading_works_once_at_another_town() -> void:
	events.start(world, Kind.SHORTAGE, "Kasaba")
	check(not _act(A, Op.EVENT_PLEAD), "aynı yerleşimden yardım istendi")
	place(A, OTHER)
	check(_act(A, Op.EVENT_PLEAD), "yardım istenemedi")
	check(events.now.done > 0, "yardım gelmedi")
	check(not _act(A, Op.EVENT_PLEAD), "ikinci kez istendi")


func test_a_raid_gathers_marches_and_is_beaten() -> void:
	events.start(world, Kind.RAID, "Kasaba")
	check_eq(events.now.phase, Phase.RUMOR, "haber vermeden geldi")
	check_eq(events.now.foes_left, int(balance.num("events.raid.count")), "çete")
	place(A, events.now.at + Vector3(0, 0, 25))
	run(61)
	check(events.now.finders.has("ada") and events.score_of(events.now, "ada") > 0.0, "keşif sayılmadı")
	place(A, TOWN)
	events.now.ends_tick = world.combat.tick
	run(61)
	check_eq(events.now.phase, Phase.ACTIVE, "yola çıkmadı")
	check(world.world_events.is_town_in_danger("Kasaba"), "tehlike")
	var far := world.combat.fighters[WorldEvents.FIRST_ID].position.distance_to(TOWN)
	run(400)
	check(world.combat.fighters[WorldEvents.FIRST_ID].position.distance_to(TOWN) < far - 8.0, "yerleşime yürümüyorlar")
	_kill_foes(A)
	run(62)
	check(events.now == null, "bitmedi")
	check_eq(events.history.lines[0].tale, Tale.RAID_BROKEN, "tarih")
	check_eq(events.history.lines.size(), 1, "tek satır")
	run(CombatRules.to_ticks(balance.num("creatures.body_s")) + 5)
	check(events.foes.is_empty(), "bedenler kalkmadı")


func test_a_lost_raid_empties_the_stalls() -> void:
	var goods := world.economy.merchants[1].goods
	var before: int = goods["iron_ingot"].stock
	events.start(world, Kind.RAID, "Kasaba")
	events.now.phase = Phase.ACTIVE
	events.now.ends_tick = world.combat.tick + 9999
	events.now.loss = 1.0
	run(61)
	check(events.now == null, "bitmedi")
	check(goods["iron_ingot"].stock <= ceili(before * 0.25) + 1, "tezgâh yağmalanmadı")
	check(events.foes.is_empty(), "yağmacılar kaldı")
	check_eq(world.players[A].money, 0, "kaybedilen olay ödül verdi")


func test_an_unbeaten_drake_brings_a_raid_and_a_slain_one_brings_calm() -> void:
	events.start(world, Kind.DRAKE)
	check(_was_told(B, Note.EVENT_DRAKE), "herkese duyurulmadı")
	events.now.ends_tick = world.combat.tick
	run(61)
	check(events.threatened != "" and events.foes.is_empty(), "ejder gitmedi")
	events.next_tick = world.combat.tick
	run(61)
	check(events.now != null and events.now.kind == Kind.RAID, "ardından akın gelmedi")
	setup("yellow", 3)
	events.start(world, Kind.DRAKE)
	_kill_foes(A)
	run(62)
	check_eq(events.history.lines[0].tale, Tale.DRAKE_SLAIN, "tarih")
	check(events.calm_until > world.combat.tick, "yollar rahatlamadı")
	check(world.objects.all.size() > 0, "ganimet saçılmadı")


func test_the_tower_stays_and_warns_earlier() -> void:
	events.start(world, Kind.TOWER, "Kasaba")
	var boxes := world.layout.arena.boxes.size()
	events.now.done = events.now.needed
	run(61)
	check_eq(world.layout.arena.boxes.size(), boxes + 1, "kule yükselmedi")
	check(events.has_tower("Kasaba") and not events.has_tower("Komşu"), "yalnızca o yerleşimde")
	check(not events.start(world, Kind.TOWER, "Kasaba"), "ikinci kez yapıldı")
	events.start(world, Kind.RAID, "Kasaba")
	check_eq(events.now.ends_tick - world.combat.tick, seconds("events.raid.warn_s") * 2, "erken haber vermedi")


func test_event_survives_the_save() -> void:
	events.start(world, Kind.TOWER, "Komşu")
	events.now.done = events.now.needed
	run(61)
	events.start(world, Kind.RAID, "Kasaba")
	events._credit(world, A, Way.COMBAT, 50.0)
	events.now.foes_left = 4
	events.now.done = 30
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var score := events.score_of(events.now, "ada")
	setup("yellow", 7)
	var fresh := GameWorld.new(balance, world.layout, "yellow", 5)
	WorldSave.apply(fresh, data, balance)
	var now := fresh.world_events.now
	check(now != null and now.kind == Kind.RAID and now.town == "Kasaba" and now.done == 30, "süren olay")
	if now:
		check_eq(now.foes_left, 4, "kalan yağmacı")
		check_near(fresh.world_events.score_of(now, "ada"), score, "katkı", 0.01)
	check(fresh.world_events.has_tower("Komşu"), "kule kayboldu")
	check_eq(fresh.world_events.history.lines.size(), 1, "tarih")
