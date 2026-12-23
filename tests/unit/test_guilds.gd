extends EconomyCase
## Loncalar (B15 Yönetim, 12.6): tüzük, oylama, kasa, halefiyet ve gizlilik.

const C := 3
const Motion := Guilds.Motion
const Rank := Guilds.Rank
const Style := Guilds.Style

var hall: GuildHall


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("registry", "registry", TOWN, "Kasaba")


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	hall = world.society.hall
	world.add_player(C, "can")
	world.combat.reset_fighter(C, TOWN + Vector3(1, 0, 0), 0.0)
	for id: int in [A, B, C]:
		player(id).money = 1000


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


## Ada'nın kurduğu, üçünün de üye olduğu lonca.
func found(style: Style = Style.LEADER) -> Guilds.Guild:
	ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri")
	var guild := hall.guilds.of("ada")
	for id: int in [B, C]:
		ask(A, Op.CALL_TO_GUILD, 0, id)
		ask(id, Op.JOIN_GUILD, 0, guild.id)
	guild.charter.style = style
	return guild


func move(id: int, motion: Motion, who: int, value: int = 0) -> bool:
	return ask(id, Op.MOTION, value, motion | who << 4)


func test_founding_costs_money_and_needs_the_desk_and_a_free_name() -> void:
	player(A).money = 10
	check(not ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri"), "parasız kuruldu")
	player(A).money = 1000
	check(ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri"), "kurulamadı")
	check_eq(player(A).money, 1000 - int(balance.num("guild.fee")), "ücret")
	check(not ask(B, Op.FOUND_GUILD, 0, 0, "kül bekçileri"), "aynı ad iki kez alındı")
	check(was_told(B, Note.NAME_TAKEN), "nedeni söylenmedi")
	check(not ask(A, Op.FOUND_GUILD, 0, 0, "İkinci"), "ikinci loncaya girdi")
	place(B, Vector3(50, 0, 50))
	check(not ask(B, Op.FOUND_GUILD, 0, 0, "Uzaktakiler"), "kâtip uzakta")


func test_joining_needs_an_invitation_from_someone_allowed() -> void:
	ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri")
	var guild := hall.guilds.of("ada")
	check(not ask(B, Op.JOIN_GUILD, 0, guild.id), "çağrılmadan girdi")
	ask(A, Op.CALL_TO_GUILD, 0, B)
	check(was_told(B, Note.GUILD_INVITED), "davet haberi yok")
	check(ask(B, Op.JOIN_GUILD, 0, guild.id), "davetli giremedi")
	check(not ask(B, Op.CALL_TO_GUILD, 0, C), "üye, konsey yetkisi olmadan çağırdı")
	guild.charter.invite = Rank.MEMBER
	check(ask(B, Op.CALL_TO_GUILD, 0, C), "tüzük izin verince çağıramadı")


func test_membership_shows_only_to_members() -> void:
	ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri")
	check(hall.view(world, player(A)).has("members"), "üye göremiyor")
	check(not str(hall.view(world, player(B))).contains("Kül"), "yabancı loncayı gördü (12.6)")


func test_leader_style_decides_alone() -> void:
	var guild := found()
	ask(B, Op.GIVE_TO_GUILD, 200)
	check_eq([guild.purse, player(B).money], [200, 800], "kasaya para")
	check(not move(B, Motion.SPEND, B, 50), "üye önerge verdi")
	check(move(A, Motion.SPEND, B, 50), "lider harcayamadı")
	check_eq([guild.purse, player(B).money], [150, 850], "ödeme")
	move(A, Motion.SPEND, B, 500)
	check_eq([guild.purse, player(B).money], [150, 850], "kasada olmayan ödenmez")
	move(A, Motion.EXPEL, C)
	check(hall.guilds.of("can") == null, "çıkarılamadı")


func test_vote_style_needs_a_majority_of_members() -> void:
	var guild := found(Style.VOTE)
	guild.purse = 100
	check(move(A, Motion.SPEND, A, 100), "önerge verilemedi")
	check_eq(guild.purse, 100, "lider tek başına aldı")
	ask(B, Op.VOTE, 1, guild.proposals[0].id)
	check_eq([guild.purse, guild.proposals.size()], [0, 0], "çoğunluk yetmedi")
	guild.purse = 100
	move(A, Motion.SPEND, A, 100)
	var id := guild.proposals[0].id
	ask(B, Op.VOTE, 0, id)
	ask(C, Op.VOTE, 0, id)
	check_eq([guild.purse, guild.proposals.size()], [100, 0], "reddedilen önerge kalktı")


func test_council_style_counts_only_the_council() -> void:
	var guild := found(Style.COUNCIL)
	guild.members["bora"] = Rank.COUNCIL
	guild.purse = 100
	move(A, Motion.SPEND, A, 100)
	ask(C, Op.VOTE, 1, guild.proposals[0].id)
	check_eq(guild.purse, 100, "üyenin oyu sayıldı")
	ask(B, Op.VOTE, 1, guild.proposals[0].id)
	check_eq(guild.purse, 0, "konsey çoğunluğu yetmedi")


func test_hybrid_style_splits_money_from_rules() -> void:
	var guild := found(Style.HYBRID)
	guild.purse = 100
	move(A, Motion.SPEND, B, 40)
	check_eq(guild.purse, 60, "karma düzende parayı lider yönetir")
	move(A, Motion.CHARTER, 0, guild.charter.to_code() | 1)
	check_eq(guild.proposals.size(), 1, "tüzük oylanmadan değişti")


func test_successor_acts_while_the_leader_is_away() -> void:
	var guild := found()
	move(A, Motion.HEIR, C)
	world.remove_player(A)
	run(CombatRules.TICK_RATE * 2)
	check(not move(C, Motion.EXPEL, B), "halef erkenden yetki aldı")
	guild.leader_seen -= guild.charter.absence * Law.HOUR + 1
	check(move(C, Motion.RANK, B, Rank.COUNCIL), "lider yokken halef karar veremedi")
	world.add_player(A, "ada")
	run(CombatRules.TICK_RATE * 2)
	check_eq(hall.guilds.acting_leader(guild, world.combat.tick), "ada", "dönen lider yetkisini almadı")


func test_last_member_takes_the_purse_and_the_guild_ends() -> void:
	ask(A, Op.FOUND_GUILD, 0, 0, "Kül Bekçileri")
	ask(A, Op.GIVE_TO_GUILD, 300)
	var before := all_money()
	ask(A, Op.LEAVE_GUILD)
	check_eq(hall.guilds.all.size(), 0, "boş lonca durdu")
	check_eq(all_money(), before + 300, "kasa yok oldu")


func test_guild_survives_a_restart() -> void:
	var guild := found(Style.VOTE)
	guild.purse = 70
	move(A, Motion.HEIR, C)
	var data: Dictionary = JSON.parse_string(JSON.stringify(hall.guilds.to_data(world.combat.tick)))
	var other := Guilds.new(balance)
	other.apply_data(data, 0)
	var same := other.of("bora")
	check_eq([same.name, same.purse, same.members, same.charter.to_code()], [guild.name, 70, guild.members, guild.charter.to_code()], "kayıt")
	check_eq([same.proposals.size(), same.proposals[0].votes.size()], [1, 1], "açık oylama")
