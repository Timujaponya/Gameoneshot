extends EconomyCase
## Şehirdeki kiralık lonca binası (B15).

const HALL := Vector3(30, 0, 30)
const Crime := Law.Crime

var leases: Leases
var hall := -1


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = "Kasaba"
	layout.add_station("registry", "registry", TOWN, "Kasaba")
	layout.add_station("lease", "lease", HALL, "Kasaba")
	hall = layout.stations.size() - 1
	layout.stations[hall].name = "Çarşı konağı"
	layout.stations[hall].town = "Kasaba"


## Ada'nın loncası Kül, Bora'nınki Taş.
func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	leases = world.leases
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


func front() -> Vector3:
	return HALL + world.layout.stations[hall].facing * 0.9


func rent() -> int:
	return int(leases.num("rent"))


func take_hall() -> void:
	place(A, front())
	check(ask(A, Op.RENT_HALL), "bina tutulamadı")
	check(ask(A, Op.OPEN, 0, hall), "sandık açılmadı")


func store_ore() -> bool:
	return world.act(A, Op.STORE, give(A, item_of("iron_ore", 5)), GameWorld.ANY_ITEM, 5, 0)


func ore_id() -> int:
	return item_of("iron_ore").def.id


func warden() -> Guards.Guard:
	return world.society.justice.guards.of_house(hall)


func test_rent_leaves_the_purse_and_brings_a_strong_guard() -> void:
	setup("yellow")
	run(2)
	check(not warden().is_alive, "boş binada muhafız var")
	take_hall()
	check(guild(A).purse == 1000 - rent() - int(leases.num("deposit")), "kira kasadan çıkmadı")
	run(Creatures.TEND_EVERY + 1)
	check(warden().is_awake, "muhafız gelmedi")
	var own := FighterDef.load_from(balance, "house_guard")
	check(own.health > FighterDef.load_from(balance, "guard").health, "bina muhafızı daha güçlü değil")
	place(B, front())
	check(not ask(B, Op.RENT_HALL), "dolu bina ikinci kez kiralandı")


func test_only_those_with_the_right_may_rent() -> void:
	setup("yellow")
	place(B, TOWN)
	ask(B, Op.LEAVE_GUILD)
	place(B, front())
	check(not ask(B, Op.RENT_HALL), "loncasız biri kiraladı")
	check(was_told(B, Note.NEEDS_GUILD), "neden söylenmedi")
	guild(A).purse = 10
	place(A, front())
	check(not ask(A, Op.RENT_HALL) and was_told(A, Note.TOO_POOR), "parasız kiralandı")


func test_chest_opens_to_members_only() -> void:
	setup("yellow")
	take_hall()
	check(store_ore(), "ortak sandığa konmadı")
	check(leases.all[hall].chest.bag.size() == 1, "sandık boş")
	place(B, front())
	check(ask(B, Op.OPEN, 0, hall), "iş yeri açılmadı")
	check(not ask(B, Op.FETCH, ore_id(), 0), "yabancı sandıktan aldı")
	check(not ask(A, Op.END_LEASE) and was_told(A, Note.LEASE_NOT_EMPTY), "dolu sandıkla bina bırakıldı")
	check(ask(A, Op.FETCH, ore_id(), 0), "üye alamadı")
	check(ask(A, Op.END_LEASE), "bina bırakılamadı")
	check(guild(A).purse == 1000 - rent(), "depozito dönmedi")
	check(not warden().is_alive and not world.combat.fighters.has(warden().id), "muhafız gitmedi")


func test_forcing_raises_the_alarm_and_opens_the_chest_for_a_while() -> void:
	setup("yellow")
	take_hall()
	store_ore()
	run(Creatures.TEND_EVERY + 1)
	place(B, front())
	ask(B, Op.OPEN, 0, hall)
	check(ask(B, Op.FORCE_HALL), "kilit zorlanamadı")
	check(was_told(A, Note.LEASE_ALARM), "loncaya alarm gitmedi")
	check(world.society.justice.law.is_wanted("Kasaba", player(B).account), "gören muhafız işaretlemedi")
	# Muhafız aşılmış olsun.
	world.society.justice.guards.dismiss(world, hall)
	run(CombatRules.to_ticks(leases.num("force_s")) - 10)
	check(leases.all[hall].open_left == 0, "kilit erken açıldı")
	run(12)
	check(leases.all[hall].open_left > 0 and was_told(A, Note.LEASE_BROKEN), "kilit kırılmadı")
	check(ask(B, Op.FETCH, ore_id(), 0), "açık sandıktan alınamadı")
	run(CombatRules.to_ticks(leases.num("open_s")) + CombatRules.TICK_RATE)
	check(not leases.is_open_to(world, leases.all[hall], player(B)), "kilit yeniden kapanmadı")


func test_a_blow_or_leaving_stops_the_forcing() -> void:
	setup("yellow")
	take_hall()
	world.society.justice.guards.dismiss(world, hall)
	place(B, front())
	ask(B, Op.FORCE_HALL)
	var blow := CombatEvent.new()
	blow.type = CombatEvent.Type.HIT
	blow.target = B
	leases.step(world, [blow] as Array[CombatEvent])
	check(not leases.forcing.has(B), "vurulan bırakmadı")
	ask(B, Op.FORCE_HALL)
	check(leases.forcing.has(B), "yeniden başlanamadı")
	place(B, TOWN)
	run(1)
	check(not leases.forcing.has(B), "uzaklaşan bırakmadı")


func test_the_house_guard_fights_the_intruder() -> void:
	setup("yellow")
	take_hall()
	run(Creatures.TEND_EVERY + 1)
	place(B, front())
	ask(B, Op.FORCE_HALL)
	run(2)
	check(world.combat.sworn[warden().id].has(B), "muhafız zorlayana karşı çıkmadı")
	check(not world.combat.sworn[warden().id].has(A), "muhafız kiracıya saldırıyor")


func test_unpaid_rent_ends_the_lease_and_returns_the_goods() -> void:
	setup("yellow")
	take_hall()
	store_ore()
	var lease := leases.all[hall]
	lease.paid = CombatRules.TICK_RATE
	run(CombatRules.TICK_RATE)
	check(guild(A).purse == 1000 - 2 * rent() - int(leases.num("deposit")), "ikinci gün ödenmedi")
	guild(A).purse = 0
	lease.paid = CombatRules.TICK_RATE
	run(CombatRules.TICK_RATE)
	check(was_told(A, Note.LEASE_UNPAID) and lease.guild != 0, "borç süresi tanınmadı")
	lease.paid = -CombatRules.to_ticks(leases.num("grace_s"))
	run(CombatRules.TICK_RATE)
	check(lease.guild == 0 and was_told(A, Note.LEASE_EVICTED), "bina boşaltılmadı")
	check(player(A).parcels.size() == 1 and player(A).parcels[0].item.count == 5, "eşya lidere dönmedi")


func test_last_member_takes_what_the_guild_leaves() -> void:
	setup("yellow")
	take_hall()
	store_ore()
	place(A, TOWN)
	var before := player(A).money + guild(A).purse
	check(ask(A, Op.LEAVE_GUILD), "loncadan çıkılamadı")
	check(player(A).money == before + int(leases.num("deposit")), "depozito dönmedi")
	check(player(A).parcels.size() == 1 and leases.all[hall].guild == 0, "eşya ya da bina asılı kaldı")


func test_lease_survives_a_restart() -> void:
	setup("yellow")
	take_hall()
	store_ore()
	var name := guild(A).name
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	super.setup("yellow")
	for id: int in [A, B]:
		world.remove_player(id)
	world.away.clear()
	WorldSave.apply(world, data, balance)
	leases = world.leases
	var lease := leases.all[hall]
	check(lease.guild != 0 and world.society.hall.guilds.all[lease.guild].name == name, "kira kayıtta kayboldu")
	check(lease.chest.bag.size() == 1 and lease.chest.bag[0].count == 5, "sandık kayıtta kayboldu")
	check(warden().is_hired, "muhafız geri gelmedi")
