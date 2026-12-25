extends WorldCase
## NPC toplumu (B18): vardiya, hafıza ve söylenti, ilişki, tanıklık, korku, ölüm ve çırak.

const Op := GameWorld.Op
const Note := WorldPlayer.Note
const State := Townsfolk.State
const About := Townsfolk.About
const TOWN := Vector3(0, 0, 30)

var folk: Townsfolk
var elder: Townsfolk.Person
var smith: Townsfolk.Person
var healer: Townsfolk.Person


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	folk = world.folk
	elder = _of("elder")
	smith = _of("smith")
	healer = _of("healer")
	for one in folk.all:
		one.courage = 1.0
		one.gossip = 0.0
	_set_hour(12.0)
	place(A, TOWN)
	place(B, TOWN + Vector3(0, 0, -1.4))
	run(70)


func furnish(layout: RegionLayout) -> void:
	layout.add_biome("forest", 0, 0)
	layout.add_place("Kasaba", TOWN, 15.0)
	layout.add_station("guard", "Muhafız", TOWN + Vector3(0, 0, 12), "Kasaba")
	layout.add_station("merchant", "Tüccar", TOWN + Vector3(4, 0, 4), "Kasaba")
	layout.add_station("board", "Pano", TOWN + Vector3(-4, 0, 4), "Kasaba")
	for i in Townsfolk.TRADES.size():
		var one := RegionLayout.Resident.new()
		one.town = "Kasaba"
		one.trade = Townsfolk.TRADES[i]
		one.home = TOWN + Vector3(-8 + i * 4, 0, -9)
		one.work = TOWN + Vector3(-8 + i * 4, 0, 5)
		one.square = TOWN + Vector3(-4 + i * 2, 0, -4)
		layout.residents.append(one)


func _of(trade: String) -> Townsfolk.Person:
	return world.folk.all.filter(func(one: Townsfolk.Person) -> bool: return one.trade == trade)[0]


func _set_hour(hour: float) -> void:
	world.climate.day = hour / 24.0


func _body(one: Townsfolk.Person) -> FighterState:
	return world.combat.fighters[one.id]


func _stand_by(id: int, one: Townsfolk.Person) -> void:
	place(id, _body(one).position + Vector3(0, 0, 1.3))


func _act(op: Op, index: int = 0, target: int = 0) -> bool:
	return world.act(A, op, index, GameWorld.ANY_ITEM, 0, target)


func _was_told(id: int, note: Note) -> bool:
	return world.players[id].messages.any(func(m: WorldPlayer.Message) -> bool: return m.note == note)


func test_shift_follows_the_hour_and_the_weather() -> void:
	place(A, TOWN + Vector3(9, 0, 0))
	place(B, TOWN + Vector3(9, 0, 3))
	run(700)
	check_eq(smith.state, State.WORK, "öğlen işinde değil")
	check(_body(smith).position.distance_to(smith.work) < 1.5, "iş yerinde değil")
	_set_hour(18.0)
	run(900)
	check_eq(smith.state, State.SQUARE, "akşam meydanda değil")
	check(_body(smith).position.distance_to(smith.square) < 1.5, "meydana yürümedi")
	_set_hour(23.5)
	run(900)
	check_eq(smith.state, State.HOME, "gece evinde değil")
	check(not world.combat.fighters.has(smith.id), "evdekinin bedeni dışarıda kaldı")
	_set_hour(18.0)
	world.climate.hold(Climate.Kind.STORM)
	run(130)
	check_eq(smith.state, State.HOME, "fırtınada meydana çıktı")


func test_names_are_unique_and_talk_opens_nearby_only() -> void:
	var names := {}
	for one in folk.all:
		names[one.name] = true
	check_eq(names.size(), folk.all.size(), "adlar yineleniyor")
	check(not _act(Op.OPEN, 0, GameWorld.WORKER_PLACE + smith.id), "uzaktan konuşuldu")
	_stand_by(A, smith)
	check(_act(Op.OPEN, 0, GameWorld.WORKER_PLACE + smith.id), "yanında konuşulmadı")
	var view := folk.view(world, A, smith)
	check_eq(view.name, smith.name, "ad")
	place(A, TOWN + Vector3(0, 0, -20))
	run(2)
	check_eq(world.players[A].open_worker, 0, "uzaklaşınca konuşma sürdü")


func test_one_who_is_spoken_to_stands_still_and_turns() -> void:
	_set_hour(18.0)
	run(70)
	var me := _body(smith)
	_stand_by(A, smith)
	check(folk.open(world, A, smith.id), "yürürken de konuşulur")
	var before := me.position
	run(120)
	check(me.position.distance_to(before) < 0.3, "konuşurken yürüyüp gitmez")
	check(folk.opened_by(world, A) == smith, "konuşma açık kalır")
	var way := world.combat.fighters[A].position - me.position
	check(absf(angle_difference(me.yaw, atan2(-way.x, -way.z))) < 0.2, "yüzünü konuşana döner")
	world.players[A].open_worker = 0
	run(120)
	check(me.position.distance_to(before) > 1.0, "konuşma bitince yoluna gider")


func test_gifts_warm_slowly_and_need_pays() -> void:
	_stand_by(A, smith)
	_act(Op.OPEN, 0, GameWorld.WORKER_PLACE + smith.id)
	smith.warm_at.clear()
	var before := folk.bond(smith, "ada")
	check(_act(Op.FOLK_GIFT, give(A, item_of("hide", 3))), "hediye alınmadı")
	var after := folk.bond(smith, "ada")
	check(after > before, "hediye ilişkiyi artırmadı")
	check(not _act(Op.FOLK_GIFT, 0), "art arda hediye sayıldı")
	check_eq(folk.bond(smith, "ada"), after, "ikinci hediye ilişkiyi artırdı")
	smith.need = Townsfolk.Need.new()
	smith.need.item = ItemCatalog.shared(balance).by_key("iron_ore")
	smith.need.count = 4
	smith.need.reward = 18
	smith.need.ends_tick = world.combat.tick + 9999
	check(not _act(Op.FOLK_NEED), "malsız ödendi")
	give(A, item_of("iron_ore", 5))
	var money := world.players[A].money
	check(_act(Op.FOLK_NEED), "istek kabul edilmedi")
	check_eq(world.players[A].money, money + 18, "ödeme")
	check_eq(world.players[A].inventory.count_of(ItemCatalog.shared(balance).by_key("iron_ore")), 1, "mal alınmadı")
	check(smith.need == null, "istek kapanmadı")


func test_need_fades_when_nobody_helps() -> void:
	smith.next_need = world.combat.tick
	run(61)
	check(smith.need != null, "ihtiyaç doğmadı")
	smith.need.ends_tick = world.combat.tick
	run(61)
	check(smith.need == null, "süresi dolan istek kaldı")


func test_a_friend_at_the_stall_lowers_the_price_for_that_town_only() -> void:
	var trader := _of("trader")
	place(A, TOWN + Vector3(4, 0, 2.5))
	world.players[A].open_station = 1
	check_eq(world.economy.discount_at(world, world.players[A]), 0.0, "tanımadığına indirim yaptı")
	trader.bonds["ada"] = 80.0
	check_near(world.economy.discount_at(world, world.players[A]), 0.08, "dostun indirimi")
	check_eq(folk.discount("Başka", "ada"), 0.0, "indirim başka yerleşimde de işledi")
	var merchant := world.economy.merchants[1]
	var key := "iron_ingot"
	var plain := merchant.price_of(key, 3)
	var cheap := merchant.price_of(key, 3, 0.08)
	check(cheap < plain, "indirim fiyatı düşürmedi")
	check(cheap > merchant.offer_for(item_of(key, 3), 3), "indirimle al-sat kazandırıyor")
	world.players[A].money = plain
	check(_act(Op.BUY, 0, ItemCatalog.shared(balance).by_key(key).id) == false, "adetsiz alındı")
	check(world.act(A, Op.BUY, 0, GameWorld.ANY_ITEM, 3, ItemCatalog.shared(balance).by_key(key).id), "alınamadı")
	check_eq(world.players[A].money, plain - cheap, "sunucu indirimi uygulamadı")


func test_memory_is_what_they_saw_and_gossip_fades_with_each_telling() -> void:
	folk.remember(smith, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	check(folk.bond(smith, "bora") < 0.0, "suç ilişkiyi bozmadı")
	check(healer.memory.is_empty(), "görmediğini bildi")
	smith.gossip = 100.0
	_body(healer).position = _body(smith).position + Vector3(1.5, 0, 0)
	for one: Townsfolk.Person in [elder, _of("trader"), _of("hunter")]:
		_body(one).position = one.home + Vector3(0, 0, -30)
		one.memory.clear()
	folk._chat(world, smith)
	check_eq(healer.memory.size(), 1, "söylenti yayılmadı")
	if healer.memory.size() == 1:
		check_near(healer.memory[0].trust, 0.7, "aktarınca güven düşmedi", 0.02)
		check_eq(healer.memory[0].from, smith.name, "kaynağı bilinmiyor")
	smith.memory[0].trust = 0.2
	folk._forget(world, smith)
	check(smith.memory.is_empty(), "solan anı unutulmadı")


func test_two_witnesses_make_a_wanted_man_but_a_friend_keeps_silent() -> void:
	var law := world.society.justice.law
	elder.bonds["bora"] = 90.0
	folk.remember(elder, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	run(61)
	check(law.cases.is_empty(), "dostunu ele verdi")
	folk.remember(smith, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	run(61)
	check(law.find_open("Kasaba", Law.Crime.THEFT, "bora") != null, "tanık anlatmadı")
	check(not law.is_wanted("Kasaba", "bora"), "tek söz arananlar listesine yetti")
	folk.remember(healer, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	run(61)
	check(law.is_wanted("Kasaba", "bora"), "iki tanık yetmedi")
	folk.remember(_of("hunter"), About.CRIME, "ada", "Kasaba", Law.Crime.THEFT, 0, 0.7, "Birisi")
	run(61)
	check(law.find_open("Kasaba", Law.Crime.THEFT, "ada") == null, "duyduğunu görmüş gibi anlattı")


func test_assault_in_town_is_seen_by_the_townsfolk() -> void:
	place(A, TOWN + Vector3(0, 0, 1))
	place(B, TOWN + Vector3(0, 0, -0.4))
	run(60, command(Press.LIGHT))
	check(folk.all.any(func(one: Townsfolk.Person) -> bool:
		return one.memory.any(func(m: Townsfolk.Memory) -> bool: return m.about == About.CRIME and m.who == "ada")), "kimse görmedi")


func test_the_timid_run_and_the_cornered_beg() -> void:
	smith.courage = 0.2
	var event := CombatEvent.create(Type.HIT, B, _body(smith).position + Vector3(0, 0, 3), A)
	folk.after_step(world, [event])
	check_eq(smith.state, State.FLEEING, "korkak kaçmadı")
	smith.state = State.WORK
	_body(smith).health = 20.0
	event = CombatEvent.create(Type.HIT, A, _body(smith).position, smith.id)
	folk._be_hurt(world, smith, event)
	check_eq(smith.state, State.BEGGING, "köşeye sıkışan teslim olmadı")
	check(_was_told(A, Note.FOLK_BEGS), "yalvarışı duyulmadı")
	check(folk.bond(smith, "ada") < 0.0, "vurana kırılmadı")
	run(CombatRules.to_ticks(balance.num("townsfolk.beg_s")) + 1200)
	check_eq(smith.state, State.HOME, "rahat bırakılınca eve kaçmadı")


func test_killing_one_is_murder_and_the_apprentice_inherits() -> void:
	smith.bonds["bora"] = 60.0
	var old := smith.name
	world._queued.append(world.combat.kill(smith.id, A))
	run(2)
	check_eq(smith.state, State.DEAD, "ölmedi")
	check(world.society.justice.law.is_true(Law.Crime.MURDER, "ada"), "cinayet sayılmadı")
	check_eq(world.world_events.history.lines[0].who, old, "tarihe yazılmadı")
	run(CombatRules.to_ticks(balance.num("townsfolk.body_s")) + 130)
	check(not world.combat.fighters.has(smith.id), "beden kaldı")
	smith.back_at = world.combat.tick
	run(130)
	check(smith.is_novice and smith.name != old, "çırağı geçmedi")
	check_near(folk.bond(smith, "bora"), 60.0 * balance.num("townsfolk.inherited_bond"), "miras ilişki", 0.1)


func test_the_healer_tends_a_friend_once_in_a_while() -> void:
	_stand_by(A, healer)
	_act(Op.OPEN, 0, GameWorld.WORKER_PLACE + healer.id)
	healer.warm_at.clear()
	a.wounds[BodyZones.Zone.TORSO] = 0.8
	check(not _act(Op.FOLK_AID), "tanımadığına baktı")
	healer.bonds["ada"] = 60.0
	check(_act(Op.FOLK_AID), "dostuna bakmadı")
	check_near(a.wounds[BodyZones.Zone.TORSO], 0.3, "yara", 0.02)
	check(not _act(Op.FOLK_AID), "art arda baktı")


func test_an_enemy_gets_no_talk_and_secrets_are_kept_from_strangers() -> void:
	folk.remember(smith, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	var view := folk.view(world, A, smith)
	check(view.holds_back and view.news.is_empty(), "sırrını yabancıya anlattı")
	smith.bonds["ada"] = 30.0
	view = folk.view(world, A, smith)
	check_eq(view.news.size(), 1, "güvendiğine anlatmadı")
	smith.bonds["ada"] = -50.0
	check(folk.view(world, A, smith).hostile, "düşman")
	_stand_by(A, smith)
	_act(Op.OPEN, 0, GameWorld.WORKER_PLACE + smith.id)
	check(not _act(Op.FOLK_GIFT, give(A, item("hide"))), "düşmanından hediye aldı")


func test_people_survive_the_save() -> void:
	smith.bonds["ada"] = 42.0
	folk.remember(smith, About.CRIME, "bora", "Kasaba", Law.Crime.THEFT, 0)
	smith.next_need = 0
	run(61)
	elder.state = State.DEAD
	elder.back_at = world.combat.tick + 500
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var old_smith := smith
	setup("yellow", 9)
	var fresh := GameWorld.new(balance, world.layout, "yellow", 5)
	WorldSave.apply(fresh, data, balance)
	var one: Townsfolk.Person = fresh.folk.all.filter(func(other: Townsfolk.Person) -> bool: return other.trade == "smith")[0]
	check_eq(one.name, old_smith.name, "ad")
	check_near(fresh.folk.bond(one, "ada"), 42.0, "ilişki", 0.01)
	check_eq(one.memory.size(), old_smith.memory.size(), "hafıza")
	check(one.need != null and one.need.count == old_smith.need.count, "ihtiyaç")
	check_eq(fresh.folk.all[0].state, State.DEAD, "ölen dirildi")


func test_the_smith_teaches_only_a_friend() -> void:
	var me := world.players[A]
	var book := RecipeBook.shared(balance)
	var taught := book.taught_by("smith")[0]
	me.money = taught.price
	_stand_by(A, smith)
	check(_act(Op.OPEN, 0, GameWorld.WORKER_PLACE + smith.id), "konuşulmadı")
	check(not _act(Op.LEARN, 0, taught.id), "yabancıya öğretti")
	check(not folk.view(world, A, smith).lessons.open, "ders açık görünüyor")
	smith.bonds["ada"] = 100.0
	check(folk.view(world, A, smith).lessons.recipes.has(taught.id), "ders listesi")
	check(_act(Op.LEARN, 0, taught.id), "dostuna öğretmedi")
	check_eq([me.lore.known.has(taught.output.key), me.money], [true, 0], "öğrenme ve ücret")
	check(not _act(Op.LEARN, 0, taught.id), "ikinci kez")
