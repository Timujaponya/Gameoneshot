extends EconomyCase
## Maaşlı lonca askerleri (B15).

const C := 3
const Kind := Piece.Kind
const Side := Piece.Side
## Yerleşimden uzak boş arazi.
const FIELD := Vector3(60, 0, 60)

var soldiers: Soldiers


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = "Kasaba"
	layout.add_station("registry", "registry", TOWN, "Kasaba")


## Ada'nın loncası Kül, Bora'nınki Taş.
func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	soldiers = world.soldiers
	for pair: Array in [[A, "Kül"], [B, "Taş"]]:
		place(pair[0], TOWN)
		player(pair[0]).money = 5000
		ask(pair[0], Op.FOUND_GUILD, 0, 0, pair[1])
		ask(pair[0], Op.GIVE_TO_GUILD, 1000)
	run(1)


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


func guild(id: int) -> Guilds.Guild:
	return world.society.hall.guilds.of(world.players[id].account)


func mine(id: int = A) -> Soldiers.Soldier:
	return soldiers.of(guild(id).id)[0]


func body(one: Soldiers.Soldier) -> FighterState:
	return world.combat.fighters[one.id]


func price() -> int:
	return int(balance.num("soldiers.price") + balance.num("soldiers.wage"))


## Askeri tutup ıssız araziye götürür ve orada nöbete bırakır.
func post_guard(id: int, at: Vector3) -> Soldiers.Soldier:
	place(id, TOWN)
	check(ask(id, Op.HIRE_SOLDIER), "asker tutulamadı")
	var one: Soldiers.Soldier = soldiers.of(guild(id).id)[-1]
	place(id, at)
	body(one).position = at + Vector3(1, 0, 0)
	run(1)
	check(ask(id, Op.ORDER_SOLDIER, 0, one.id), "nöbete bırakılamadı")
	return one


func test_hiring_is_paid_from_the_guild_purse() -> void:
	var money := player(A).money
	check(ask(A, Op.HIRE_SOLDIER), "tutulamadı")
	check_eq([guild(A).purse, player(A).money], [1000 - price(), money], "kasadan ödenir (B15)")
	check_eq(soldiers.of(guild(A).id).size(), 1, "asker yok")
	check(mine().is_following, "peşinden gelmiyor")


func test_no_soldier_without_money_right_or_guild() -> void:
	guild(A).purse = price() - 1
	check(not ask(A, Op.HIRE_SOLDIER), "boş kasayla tutuldu")
	world.add_player(C, "cem")
	place(C, TOWN)
	check(not ask(C, Op.HIRE_SOLDIER), "loncasız tuttu")
	guild(A).purse = 1000
	guild(A).charter.build = Guilds.Rank.LEADER
	check(world.society.hall.guilds.join(guild(A), "cem"), "katılamadı")
	check(not ask(C, Op.HIRE_SOLDIER), "yetkisiz tuttu")


func test_guild_has_a_soldier_limit() -> void:
	guild(A).purse = 100000
	for i in int(balance.num("soldiers.per_guild")):
		check(ask(A, Op.HIRE_SOLDIER), "%d. tutulamadı" % i)
	check(not ask(A, Op.HIRE_SOLDIER), "sınır aşıldı")


func test_wage_is_taken_daily_and_unpaid_soldier_leaves() -> void:
	ask(A, Op.HIRE_SOLDIER)
	var wage := int(balance.num("soldiers.wage"))
	var one := mine()
	one.paid = Soldiers.SECOND
	var purse := guild(A).purse
	run(Soldiers.SECOND + 1)
	check_eq(guild(A).purse, purse - wage, "maaş alınmadı")
	guild(A).purse = wage - 1
	one.paid = Soldiers.SECOND
	run(Soldiers.SECOND + 1)
	check_eq([soldiers.all.size(), guild(A).purse], [0, wage - 1], "parasız kaldı")
	check(was_told(A, WorldPlayer.Note.SOLDIER_UNPAID), "haber yok")


func test_soldier_is_posted_only_outside_towns() -> void:
	ask(A, Op.HIRE_SOLDIER)
	body(mine()).position = TOWN + Vector3(1, 0, 0)
	check(not ask(A, Op.ORDER_SOLDIER, 0, mine().id), "yerleşimde nöbet")
	check(mine().is_following, "durdu")
	var one := post_guard(A, FIELD)
	check(not one.is_following, "nöbette değil")
	check(not ask(B, Op.ORDER_SOLDIER, 0, one.id), "başkasının askerine emir verdi")
	check(ask(A, Op.ORDER_SOLDIER, 0, one.id) and one.is_following, "geri alınamadı")


func test_guard_leaves_strangers_alone_but_answers_a_blow() -> void:
	var one := post_guard(A, FIELD)
	place(B, FIELD + Vector3(1, 0, 3))
	run(120)
	check(not world.combat.sworn[one.id].has(B), "yabancıya düşman")
	world._queued.append(CombatEvent.create(CombatEvent.Type.HIT, B, body(one).position, one.id))
	run(30)
	check(world.combat.sworn[one.id].has(B), "vurana karşı çıkmadı")


func test_guard_answers_whoever_hits_a_guild_member() -> void:
	var one := post_guard(A, FIELD)
	place(B, FIELD + Vector3(1, 0, 3))
	world._queued.append(CombatEvent.create(CombatEvent.Type.HIT, B, world.combat.fighters[A].position, A))
	run(30)
	check(world.combat.sworn[one.id].has(B), "üyesine vurana karşı çıkmadı")


func test_guard_attacks_the_enemy_at_war() -> void:
	var one := post_guard(A, FIELD)
	place(B, FIELD + Vector3(1, 0, 3))
	var authority: Diplomacy.Authority = world.society.diplomacy.authorities.values()[0]
	var war := world.society.diplomacy.ask(authority, guild(A), guild(B), world.combat.tick)
	war = world.society.diplomacy.ask(authority, guild(B), guild(A), world.combat.tick)
	war.starts_tick = world.combat.tick
	run(30)
	check(world.society.diplomacy.are_at_war(guild(A).id, guild(B).id), "savaş kurulmadı")
	check(world.combat.sworn[one.id].has(B), "savaş düşmanına çıkmadı")


func house(id: int) -> Building:
	var building := Building.new()
	building.origin = FIELD
	building.id = 1
	building.guild = guild(id).id
	var banner := Piece.new()
	banner.kind = Kind.BANNER
	banner.slot = Vector4i(0, 0, 0, Side.INSIDE)
	building.pieces[banner.slot] = banner
	world.buildings.all[building.id] = building
	building.funds = 100000.0
	return building


func test_soldiers_hold_and_defend_a_banner() -> void:
	var one := house(A)
	var at := one.center_of(one.find(Kind.BANNER))
	place(B, at)
	place(A, TOWN)
	check(world.buildings.claim(world, B) or one.claimant == 0, "")
	one.claimant = guild(B).id
	var guard := post_guard(A, at + Vector3(0, 0, 1))
	place(A, TOWN)
	place(B, at)
	one.claim_ticks = 600
	run(Soldiers.SECOND * 3)
	check(one.claim_ticks <= 600, "asker varken hâkimiyet ilerledi")
	soldiers.all.erase(guard.id)
	world.combat.remove_fighter(guard.id)
	run(Soldiers.SECOND * 3)
	check(one.claim_ticks > 600, "savunmasız sancakta ilerlemedi")


func test_posted_soldiers_advance_a_claim_without_players() -> void:
	var one := house(A)
	var at := one.center_of(one.find(Kind.BANNER))
	post_guard(B, at + Vector3(0, 0, 1))
	place(A, TOWN)
	place(B, TOWN)
	one.claimant = guild(B).id
	run(Soldiers.SECOND * 4)
	check(one.claim_ticks >= Soldiers.SECOND * 2, "asker hâkimiyeti sürdürmedi")


func test_far_guard_sleeps_and_wakes_with_its_wounds() -> void:
	var one := post_guard(A, FIELD)
	body(one).health = 50.0
	place(A, TOWN - Vector3(60, 0, 60))
	place(B, TOWN - Vector3(60, 0, 58))
	run(Creatures.TEND_EVERY * 2)
	check(not one.is_awake and not world.combat.fighters.has(one.id), "uyumadı")
	place(A, FIELD)
	run(Creatures.TEND_EVERY * 2)
	check(one.is_awake and body(one).health < 90.0, "uyanmadı ya da yarası silindi")


func test_fallen_soldier_is_gone_and_guild_is_told() -> void:
	ask(A, Op.HIRE_SOLDIER)
	var one := mine()
	world._queued.append(CombatEvent.create(CombatEvent.Type.DIED, B, body(one).position, one.id))
	run(1)
	check(was_told(A, WorldPlayer.Note.SOLDIER_DIED), "haber yok")
	run(CombatRules.to_ticks(balance.num("soldiers.body_s")) + 1)
	check(soldiers.all.is_empty() and not world.combat.fighters.has(one.id), "ceset kaldı")


func test_disbanded_guild_loses_its_soldiers() -> void:
	ask(A, Op.HIRE_SOLDIER)
	ask(A, Op.LEAVE_GUILD)
	run(Soldiers.SECOND + 1)
	check(soldiers.all.is_empty(), "sahipsiz asker kaldı")


func test_soldiers_survive_a_restart() -> void:
	post_guard(A, FIELD)
	var one := mine()
	one.paid = 1234
	var saved := soldiers.to_data(world)
	soldiers.all.clear()
	world.combat.remove_fighter(one.id)
	soldiers.apply_data(JSON.parse_string(JSON.stringify(saved)), world)
	check_eq(soldiers.all.size(), 1, "gelmedi")
	var back := mine()
	check(not back.is_following and back.paid == 1234 and back.post.distance_to(FIELD + Vector3(1, 0, 0)) < 1.0, "nöbeti unuttu")
