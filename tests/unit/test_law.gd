extends EconomyCase
## Muhafız, tanıklık ve ceza (B14, 12.2, 12.7–12.9), gizlilik (B17).

const C := 3
const Crime := Law.Crime
const Mark := FighterState.Mark
const KASABA := "Kasaba"
const POST_AT := TOWN + Vector3(12, 0, 0)

var justice: Justice
var law: Law


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = KASABA
	layout.add_station("guard", "guard", TOWN + Vector3(0, 0, 1), KASABA)
	layout.add_post(KASABA, POST_AT)


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	justice = world.society.justice
	law = justice.law
	world.add_player(C, "cem")
	place(C, TOWN + Vector3(-2, 0, 0))
	for id: int in [A, B, C]:
		player(id).money = 1000
	run(1)


func guard() -> FighterState:
	return world.combat.fighters[Guards.FIRST_ID]


func number(crime: Crime, id: int) -> int:
	return id | crime << 16


## Vuruşu kılıçsız, olay olarak verir; suçun kuralları dövüşün kendisine bağlı değildir.
func hit(source: int, target: int, type: CombatEvent.Type = Type.HIT) -> void:
	world._queued.append(CombatEvent.create(type, source, world.combat.fighters[target].position, target))
	run(1)


## Muhafızı kıpırdamadan bir yere bakar hâlde tutar.
func turn_guard(yaw: float) -> void:
	justice.guards.all[0].brain.home = POST_AT
	guard().position = POST_AT
	guard().yaw = yaw


func test_guard_sees_the_first_striker_only() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	hit(B, A)
	check(law.is_wanted(KASABA, "ada"), "saldırgan işaretlenmedi")
	check(not law.is_wanted(KASABA, "bora"), "savunma suç sayıldı (12.2)")
	hit(C, A)
	check(not law.is_wanted(KASABA, "cem"), "işaretliye vurmak suç sayıldı")
	run(10)
	check(a.mark & Mark.WANTED != 0, "işaret görünmüyor")


func test_crime_without_a_witness_stays_unknown() -> void:
	place(A, TOWN + Vector3(-60, 0, 0))
	place(B, TOWN + Vector3(-61, 0, 0))
	hit(A, B)
	check_eq(law.deeds.size(), 1, "dünyada olan")
	check_eq(law.cases.size(), 0, "muhafız görmediğini bildi")


func test_late_revenge_is_a_new_crime() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	law.cases.clear()
	run(CombatRules.to_ticks(balance.num("law.defence_s")) + 2)
	place(A, TOWN)
	place(B, TOWN + Vector3(0, 0, -1.4))
	turn_guard(PI * 0.5)
	hit(B, A)
	check(law.is_wanted(KASABA, "bora"), "misilleme savunma sayıldı (12.2)")


func test_witnesses_add_up_and_murder_needs_more() -> void:
	check(world.act(B, Op.REPORT, 0, 0, 0, number(Crime.MURDER, A)), "bildirim alınmadı")
	check(not world.act(B, Op.REPORT, 0, 0, 0, number(Crime.MURDER, A)), "aynı kişi iki kez anlattı")
	check(not law.is_wanted(KASABA, "ada"), "tek anlatı yetti")
	world.act(C, Op.REPORT, 0, 0, 0, number(Crime.MURDER, A))
	check(law.is_wanted(KASABA, "ada"), "iki tanık yetmedi")
	check(law.judge(KASABA, "ada", world.combat.tick) == null, "ağır suç zayıf delille cezalandı (12.7)")
	check(not law.is_wanted(KASABA, "ada"), "düşen dosya sürüyor")


func test_picture_of_the_fight_supports_a_single_witness() -> void:
	a.combat_ticks = 300
	b.yaw = PI
	place(C, TOWN + Vector3(0, 0, 2))
	world.combat.fighters[C].yaw = 0.0
	world.act(C, Op.EVIDENCE)
	var proof := world.society.reputation.evidence_of("cem")[0]
	check_eq(proof.fighting, ["ada"] as Array[String], "görüntüde dövüşen")
	check(world.act(C, Op.REPORT, 0, 0, proof.id, number(Crime.ASSAULT, A)), "bildirim")
	check(law.is_wanted(KASABA, "ada"), "görüntü destek olmadı")
	check(not law.is_wanted(KASABA, "bora"), "karedeki herkes suçlandı")


func test_holy_guard_knows_a_lie() -> void:
	justice.guards.all[0].kind = "holy_guard"
	check(not world.act(B, Op.REPORT, 0, 0, 0, number(Crime.THEFT, A)), "yalan kabul edildi")
	check_eq([law.is_wanted(KASABA, "ada"), law.is_wanted(KASABA, "bora")], [false, true], "yalancı işaretlenir")
	law.remember(Crime.THEFT, "ada", "", world.combat.tick)
	check(world.act(C, Op.REPORT, 0, 0, 0, number(Crime.THEFT, A)), "doğru anlatı reddedildi")
	check(law.is_wanted(KASABA, "ada"), "doğrulanan tek anlatı yeter")


func test_surrender_arrest_and_fine() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	run(10)
	check(world.act(A, Op.SURRENDER), "teslim olamadı")
	run(600)
	check(law.sentences.has("ada"), "muhafız teslim olanı yakalamadı")
	check_near(a.health, 100.0, "teslim olana vuruldu", 0.01)
	var sentence := law.sentences["ada"]
	check_eq(sentence.total(), 45, "ceza ve tazminat")
	check(world.combat.held.has(A) and world.combat.damage_share(B, A) == 0.0, "tutukluya vurulabiliyor")
	run(60, command(0, Vector2(1, 0)))
	check(a.position.distance_to(justice._cell(world, KASABA)) < Justice.CELL_ROOM + 0.2, "nezaretten yürüyüp çıktı")
	check(world.act(A, Op.PAY_FINE), "ödeyemedi")
	check_eq([player(A).money, player(B).money, law.coffers[KASABA]], [955, 1015, 30], "ceza kasaya, tazminat mağdura")
	run(10)
	check_eq(a.mark, 0, "ödeyen hâlâ işaretli")


func test_guard_beats_down_the_defiant_and_never_kills() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	place(B, TOWN + Vector3(-40, 0, 0))
	for i in 60:
		run(60)
		if law.sentences.has("ada"):
			break
	check(law.sentences.has("ada"), "direnen yakalanmadı")
	check(not log.any(func(event: CombatEvent) -> bool: return event.type == Type.DIED), "muhafız öldürdü")
	check(not a.is_down(), "yakalanan ayağa kalkmadı")


func test_custody_runs_while_away_and_takes_damages() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	law.judge(KASABA, "ada", world.combat.tick)
	run(1)
	world.remove_player(A)
	check_near(law.sentences["ada"].ends_tick - world.combat.tick, Law.HOUR, "nezaret 1 saat (12.8)", 5.0)
	law.sentences["ada"].ends_tick = world.combat.tick + 5
	for i in 6:
		world.step({})
	check(law.sentences.is_empty(), "nezaret bitmedi")
	check_eq([world.away["ada"].money, player(B).money], [985, 1015], "ceza silinir, tazminat ödenir")


func test_exile_closes_the_towns_services() -> void:
	law.witness(KASABA, Crime.THEFT, "ada", "bora", "", 0, world.combat.tick)
	check(not world.act(A, Op.OPEN, 0, 0, 0, 3), "aranana hizmet verildi")
	law.judge(KASABA, "ada", world.combat.tick)
	run(1)
	check(world.act(A, Op.EXILE), "sürgünü seçemedi")
	check(not world.combat.held.has(A), "sürgün hâlâ tutuklu")
	give(A, item_of("wood", 3))
	check(not act(A, Op.SELL, 0, 1), "sürgüne hizmet verildi")
	check(not law.is_exiled("Başka", "ada"), "sürgün yereldir")


func test_attack_on_the_surrendered_warns_then_marks() -> void:
	turn_guard(PI * 0.5)
	hit(A, B)
	run(10)
	place(A, TOWN)
	world.act(A, Op.SURRENDER)
	hit(C, A)
	check(was_told(C, Note.WARNED) and not law.is_wanted(KASABA, "cem"), "önce uyarı")
	place(A, TOWN)
	justice._surrendered[A] = a.position
	hit(C, A)
	check(law.is_wanted(KASABA, "cem"), "ikincide yaptırım")


func test_town_reward_comes_from_the_coffer() -> void:
	turn_guard(PI * 0.5)
	law.coffers[KASABA] = 100
	hit(A, B)
	hit(A, B, Type.DIED)
	check_eq(world.society.bounties.total_on("ada"), 60, "katilin başına ödül")
	check_eq(law.coffers[KASABA], 40, "ödül kasadan çıkar")


func test_no_law_in_the_red_zone() -> void:
	setup("red")
	turn_guard(PI * 0.5)
	hit(A, B)
	check_eq(law.deeds.size(), 0, "kırmızıda yasa")


func test_law_survives_saving() -> void:
	law.witness(KASABA, Crime.MURDER, "ada", "bora", "Yer", 3, world.combat.tick)
	law.report(KASABA, Crime.THEFT, "bora", "cem", "", 0.2, "Yer", 3, world.combat.tick)
	law.exile(KASABA, "cem", world.combat.tick)
	for account: String in ["ada", "bora", "cem"]:
		check_eq(law.wanted_in(KASABA).has(account), law.is_wanted(KASABA, account), "arananlar listesi: " + account)
	check(law.wanted_in("Başka").is_empty(), "başka yerleşim arıyor")
	var data: Dictionary = JSON.parse_string(JSON.stringify(law.to_data(world.combat.tick), "", false, true))
	var other := Law.new(balance)
	other.apply_data(data, world.combat.tick)
	check_eq([other.is_wanted(KASABA, "ada"), other.is_wanted(KASABA, "bora"), other.is_exiled(KASABA, "cem")], [true, true, true], "kayıttan dönen")


func test_light_motion_and_armour_change_what_is_seen() -> void:
	var senses := world.senses
	var s := FighterState.new()
	var bare := FighterDef.new()
	var plated := FighterDef.new()
	plated.armor_weight = 1.0
	s.velocity = Vector3(3, 0, 0)
	var walking := senses.measure(s, bare, 0.0)
	check_near(walking, 1.0, "yürüyen", 0.001)
	check(senses.measure(s, bare, 1.0) < walking, "karanlık gizlemiyor")
	check(senses.measure(s, plated, 0.0) > walking, "ağır zırh sessiz")
	s.sprinting = true
	check(senses.measure(s, bare, 0.0) > walking, "koşan daha görünür değil")
	s.sprinting = false
	s.velocity = Vector3.ZERO
	check(senses.measure(s, plated, 0.0) < walking, "duran daha gizli değil")
