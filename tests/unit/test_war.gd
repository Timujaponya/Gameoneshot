extends EconomyCase
## Savaş tanıma, otoriteler ve ittifak (12.1–12.4).

const C := 3
const D := 4
const Crime := Law.Crime
const Motion := Guilds.Motion
const KASABA := "Kasaba"
const POST_AT := TOWN + Vector3(12, 0, 0)

var society: Society
var law: Law
var rules: Diplomacy


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = KASABA
	layout.add_station("guard", "guard", TOWN + Vector3(0, 0, 1), KASABA)
	layout.add_station("registry", "registry", TOWN, KASABA)
	layout.add_post(KASABA, POST_AT)


## Ada'nın loncası Kül, Bora'nınki Taş, Cem'inki Demir; Defne loncasız.
func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	society = world.society
	law = society.justice.law
	rules = society.diplomacy
	world.add_player(C, "cem")
	place(C, TOWN + Vector3(-2, 0, 0))
	world.add_player(D, "defne")
	place(D, TOWN + Vector3(-1, 0, 1))
	for id: int in [A, B, C, D]:
		player(id).money = 5000
	for pair: Array in [[A, "Kül"], [B, "Taş"], [C, "Demir"]]:
		ask(pair[0], Op.FOUND_GUILD, 0, 0, pair[1])
		ask(pair[0], Op.GIVE_TO_GUILD, 1000)
	run(1)


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


## Kasabayı bir otoriteye bağlar.
func under(key: String) -> void:
	for one: Diplomacy.Authority in rules.authorities.values():
		one.towns.assign([KASABA] if one.key == key else [])


func guild(account: String) -> Guilds.Guild:
	return society.hall.guilds.of(account)


func begin_war() -> Diplomacy.War:
	check(ask(A, Op.MOTION, 0, Motion.WAR, "taş"), "savaş istenemedi")
	var war := rules.live()[-1]
	war.starts_tick = world.combat.tick
	return war


func hit(source: int, target: int, type: CombatEvent.Type = Type.HIT) -> void:
	var post: Guards.Guard = society.justice.guards.all[0]
	post.brain.home = POST_AT
	world.combat.fighters[Guards.FIRST_ID].position = POST_AT
	world.combat.fighters[Guards.FIRST_ID].yaw = PI * 0.5
	world._queued.append(CombatEvent.create(type, source, world.combat.fighters[target].position, target))
	run(1)


func wanted(account: String) -> bool:
	return law.is_wanted(KASABA, account)


func test_every_lawful_town_answers_to_one_of_three_authorities() -> void:
	var layout := RegionLayouts.world()
	var fresh := Diplomacy.new(balance)
	check_eq(fresh.authorities.size(), 3, "12.3 üç-dört otorite")
	var towns: Dictionary[String, bool] = {}
	for station in layout.stations:
		if station.town:
			towns[station.town] = true
	for town in towns:
		check_eq(fresh.authorities.values().filter(func(one: Diplomacy.Authority) -> bool: return one.towns.has(town)).size(), 1, town)


func test_recognised_war_excuses_the_parties_only_after_notice() -> void:
	under("steppe")
	check(ask(A, Op.MOTION, 0, Motion.WAR, "taş"), "savaş istenemedi")
	var war := rules.live()[0]
	check_eq([war.state, guild("ada").purse], [Diplomacy.State.ACTIVE, 1000 - rules.authorities.steppe.fee], "tanındı, harç alındı")
	check(was_told(B, Note.WAR_RECOGNISED), "düşmana haber gitmedi")
	hit(A, B)
	check(wanted("ada"), "ihbar süresinde vuran suçludur")
	law.cases.clear()
	society.justice._fights.clear()
	war.starts_tick = world.combat.tick
	hit(A, B)
	hit(A, B, Type.DIED)
	check(not wanted("ada"), "tanınan savaş suç sayıldı")
	check(law.deeds.size() > 0, "dünyada olan silinmez")
	hit(C, B)
	check(wanted("cem"), "savaşa yabancı olan bağışlandı")


func test_unrecognised_war_is_still_possible_but_a_crime() -> void:
	under("steppe")
	hit(A, B)
	check(wanted("ada"), "12.1: ilansız saldırı yerel hukukta suçtur")


func test_recognition_does_not_spread() -> void:
	under("steppe")
	begin_war()
	under("crown")
	hit(A, B)
	check(wanted("ada"), "başka otoritenin tanıması geçti (12.3)")


func test_local_laws_differ() -> void:
	under("valley")
	check(ask(A, Op.MOTION, 0, Motion.WAR, "Taş"), "istek")
	var war := rules.live()[0]
	check_eq(war.state, Diplomacy.State.ASKED, "vadi iki tarafın da istemesini bekler")
	check(society.view_war(world, player(C)).is_empty(), "masası açık olmayana görünmez")
	act(C, Op.OPEN, 0, 0, _station("registry"))
	check(society.view_war(world, player(C)).wars.is_empty(), "bekleyen istek yabancıya görünmez")
	check(ask(B, Op.MOTION, 0, Motion.WAR, "Kül"), "kabul")
	check_eq([war.state, rules.wars.size(), guild("bora").purse], [Diplomacy.State.ACTIVE, 1, 1000], "tek savaş, harç isteyenden")
	war.starts_tick = world.combat.tick
	hit(A, B)
	check(not wanted("ada"), "saldırı bağışlanır")
	hit(A, B, Type.DIED)
	check(wanted("ada"), "vadide öldürmek savaşta da cinayettir")


func test_town_peace_holds_inside_the_town() -> void:
	under("crown")
	begin_war()
	world.layout.add_place(KASABA, TOWN, 5.0)
	hit(A, B)
	check(wanted("ada"), "yerleşimin içinde savaş tanındı")
	law.cases.clear()
	society.justice._fights.clear()
	place(A, TOWN + Vector3(6, 0, 0))
	hit(A, B)
	check(not wanted("ada"), "yerleşimin dışında tanınmadı")


func test_outsider_cannot_hide_behind_the_war() -> void:
	under("steppe")
	begin_war()
	hit(A, B)
	hit(D, A)
	check(wanted("defne"), "savaşa dışarıdan karışan savunma saydırdı")
	hit(B, A)
	check(not wanted("bora"), "karşılık suç sayıldı (12.2)")


func test_enemy_cannot_report_an_act_of_war() -> void:
	under("steppe")
	begin_war()
	check(not ask(B, Op.REPORT, 0, A | Crime.MURDER << 16), "savaş eylemi suç diye yazıldı")
	check(was_told(B, Note.WAR_ACT), "nedeni söylenmedi")
	check(ask(D, Op.REPORT, 0, A | Crime.MURDER << 16), "tarafsız tanık dinlenmedi")


func test_ally_joins_by_its_own_choice_where_the_law_allows() -> void:
	under("steppe")
	var war := begin_war()
	check(not ask(C, Op.MOTION, war.id, Motion.JOIN_WAR), "ittifaksız katıldı")
	ask(A, Op.MOTION, 0, Motion.ALLY, "Demir")
	check(not rules.are_allied(guild("ada").id, guild("cem").id), "tek taraflı ittifak")
	check(ask(C, Op.MOTION, 0, Motion.ALLY, "Kül"), "imza")
	check(rules.are_allied(guild("ada").id, guild("cem").id), "ittifak kurulmadı")
	hit(C, B)
	check(wanted("cem"), "ittifak tek başına savaşçı yaptı (12.4)")
	law.cases.clear()
	society.justice._fights.clear()
	check(ask(C, Op.MOTION, war.id, Motion.JOIN_WAR), "katılamadı")
	war.allies[Diplomacy.ATTACKER][guild("cem").id] = world.combat.tick
	hit(C, B)
	check(not wanted("cem"), "katılan müttefik savaşçı sayılmadı")
	check(ask(C, Op.MOTION, 0, Motion.UNALLY, "Kül"), "bozulamadı")
	check_eq([rules.broken.get(guild("cem").id), war.has(guild("cem").id), was_told(A, Note.PACT_BROKEN)], [1, false, true], "bozanın sicili ve savaştan çıkışı")
	under("valley")
	war.authority = "valley"
	ask(A, Op.MOTION, 0, Motion.ALLY, "Demir")
	ask(C, Op.MOTION, 0, Motion.ALLY, "Kül")
	check(not rules.join(war, guild("cem").id, 0), "vadi müttefiki savaşçı saydı")


func test_peace_needs_both_and_a_truce_follows() -> void:
	under("steppe")
	var war := begin_war()
	ask(A, Op.MOTION, war.id, Motion.PEACE)
	check(war.is_on(world.combat.tick) and was_told(B, Note.PEACE_OFFERED), "tek taraflı barış")
	ask(B, Op.MOTION, war.id, Motion.PEACE)
	check_eq(war.state, Diplomacy.State.OVER, "barış olmadı")
	check(not ask(A, Op.MOTION, 0, Motion.WAR, "Taş"), "ateşkes hemen bozuldu")
	hit(A, B)
	check(wanted("ada"), "biten savaş hâlâ tanınıyor")


func test_refused_or_forgotten_request_returns_the_fee() -> void:
	under("valley")
	ask(A, Op.MOTION, 0, Motion.WAR, "Taş")
	check_eq(guild("ada").purse, 950, "harç")
	ask(B, Op.MOTION, rules.live()[0].id, Motion.PEACE)
	check_eq([guild("ada").purse, rules.wars.size()], [1000, 0], "reddedilen istek")
	ask(A, Op.MOTION, 0, Motion.WAR, "Taş")
	rules.live()[0].ends_tick = world.combat.tick
	run(61)
	check_eq([guild("ada").purse, rules.wars.size()], [1000, 0], "yanıtsız istek")


func test_war_motions_follow_the_charter_and_the_purse() -> void:
	under("steppe")
	check(not ask(A, Op.MOTION, 0, Motion.WAR, "Olmayan"), "olmayan lonca")
	check(was_told(A, Note.NO_SUCH_GUILD), "nedeni söylenmedi")
	check(not ask(D, Op.MOTION, 0, Motion.WAR, "Taş"), "loncasız savaş istedi")
	guild("ada").purse = 10
	ask(A, Op.MOTION, 0, Motion.WAR, "Taş")
	check_eq(rules.wars.size(), 0, "harç ödenmeden tanındı")
	guild("ada").purse = 1000
	ask(A, Op.CALL_TO_GUILD, 0, D)
	ask(D, Op.JOIN_GUILD, 0, guild("ada").id)
	guild("ada").charter.style = Guilds.Style.VOTE
	ask(A, Op.MOTION, 0, Motion.WAR, "Taş")
	check_eq(rules.wars.size(), 0, "oylama bitmeden tanındı")
	ask(D, Op.VOTE, 1, guild("ada").proposals[0].id)
	check_eq(rules.wars.size(), 1, "oylanan savaş tanınmadı")


func test_a_guild_that_breaks_up_ends_its_wars() -> void:
	under("steppe")
	begin_war()
	ask(B, Op.LEAVE_GUILD)
	check(rules.live().is_empty(), "dağılan loncanın savaşı sürüyor")


func test_wars_and_pacts_survive_saving() -> void:
	under("steppe")
	var war := begin_war()
	ask(A, Op.MOTION, 0, Motion.ALLY, "Demir")
	ask(C, Op.MOTION, 0, Motion.ALLY, "Kül")
	ask(C, Op.MOTION, war.id, Motion.JOIN_WAR)
	ask(B, Op.MOTION, war.id, Motion.PEACE)
	rules.broken[2] = 3
	var tick := world.combat.tick
	var before := JSON.stringify(rules.to_data(tick))
	var other := Diplomacy.new(balance)
	other.apply_data(JSON.parse_string(JSON.stringify(rules.to_data(tick), "", false, true)), tick + 50)
	check_eq(JSON.stringify(other.to_data(tick + 50)), before, "kayıttan dönen")
	check_eq(other.find(war.id).side_of(guild("cem").id), Diplomacy.ATTACKER, "müttefik")


func _station(kind: String) -> int:
	return world.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == kind)


func test_save_from_before_the_war_rules_opens() -> void:
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	data.society.erase("diplomacy")
	data.society.erase("contracts")
	setup("yellow")
	world.away.clear()
	WorldSave.apply(world, data, balance)
	check_eq([rules.wars.size(), guild("ada").name], [0, "Kül"], "sürüm 15 kaydı")
