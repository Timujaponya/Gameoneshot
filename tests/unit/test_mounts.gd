extends EconomyCase
## Binekler (B17) ve ölümdeki hâlleri (B9 Binekler ölümde).

const STABLE := TOWN + Vector3(0, 0, 0.5)
const WILD := Vector3(-60, 0, -40)
const Kind := {horse = 0, mule = 1, goat = 2, strider = 3}

var mounts: Mounts


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("stable", "Ahır", STABLE, "Kasaba")


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	mounts = world.mounts


func told_kinds(id: int) -> Array:
	return player(id).messages.map(func(m: WorldPlayer.Message) -> int: return m.note)


## A'nın ahırdan çıkardığı binek; ikisi de verilen yerde.
func ready(kind: int, at: Vector3 = WILD) -> Mounts.Beast:
	player(A).money = 1000
	check(act(A, Op.STABLE_BUY, 0, 0, kind), "alınamadı")
	var beast: Mounts.Beast = mounts.all.values()[-1]
	check(act(A, Op.STABLE_TAKE, 0, 0, beast.id), "ahırdan çıkmadı")
	place(A, at)
	place(B, at + Vector3(0, 0, 50))
	world.combat.reset_fighter(beast.body, at + Vector3(1.2, 0, 0), 0.0)
	return beast


func ride(kind: int, at: Vector3 = WILD) -> Mounts.Beast:
	var beast := ready(kind, at)
	check(act(A, Op.RIDE) and a.mount == kind + 1, "binilemedi")
	return beast


## A'nın dümdüz koştuğu yol, m.
func distance_in(ticks: int, buttons: int = 0) -> float:
	var from := a.position
	run(ticks, command(buttons, Vector2(0, -1)))
	return Vector2(a.position.x - from.x, a.position.z - from.z).length()


func test_mounts_cost_money_or_goods() -> void:
	var price := int(balance.num("mounts.kinds.horse.price"))
	player(A).money = price - 1
	check(not act(A, Op.STABLE_BUY, 0, 0, Kind.horse) and was_told(A, Note.TOO_POOR), "eksik parayla")
	player(A).money = price
	check(act(A, Op.STABLE_BUY, 0, 0, Kind.horse), "parayla")
	check_eq(player(A).money, 0, "bedel")
	check(not act(A, Op.STABLE_BUY, 0, 1, Kind.mule), "malzemesiz")
	for key: String in balance.keys("mounts.kinds.mule.goods"):
		for i in int(balance.num("mounts.kinds.mule.goods." + key)):
			player(A).inventory.take(item_of(key), false)
	check(act(A, Op.STABLE_BUY, 0, 1, Kind.mule), "kaynakla")
	check_eq([amount_of(A, "herb"), amount_of(A, "hide")], [0, 0], "kaynak harcanmadı")
	check_eq(mounts.of("ada").size(), 2, "sayı")
	player(A).money = 2000
	act(A, Op.STABLE_BUY, 0, 0, Kind.goat)
	check(not act(A, Op.STABLE_BUY, 0, 0, Kind.strider) and was_told(A, Note.MOUNT_LIMIT), "sınır yok")


func test_horse_is_faster_than_feet() -> void:
	var beast := ready(Kind.horse)
	run(30)
	var walked := distance_in(120)
	a.position = world.combat.fighters[beast.body].position + Vector3(1, 0, 0)
	check(act(A, Op.RIDE), "binilemedi")
	run(30, command(0, Vector2(0, -1)))
	var rode := distance_in(120)
	check(rode > walked * 1.4, "at hızlı değil: %.1f, %.1f" % [rode, walked])
	check_eq(beast.body, 0, "binilen at yerde de duruyor")


func test_no_fighting_from_the_saddle() -> void:
	var beast := ride(Kind.horse)
	run(5)
	run(1, command(Press.LIGHT))
	check_eq([a.mount, a.action], [0, Action.FREE], "sırtında vurdu ya da inmedi")
	run(1)
	check(beast.state == Mounts.State.STANDING and beast.body != 0, "at yanında durmuyor")
	check(world.combat.fighters[beast.body].position.distance_to(a.position) < 2.5, "at uzakta")


func test_a_blow_throws_the_rider_down() -> void:
	ride(Kind.horse)
	place(B, WILD + Vector3(0, 0, -1.6))
	run(2)
	for i in 60:
		run(1, command(), command(Press.LIGHT if i % 20 == 0 else 0, Vector2.ZERO, PI))
	check(a.health < world.combat.defs[A].health, "vurulamadı")
	check_eq(a.mount, 0, "vurulan inmedi")
	check(not act(A, Op.RIDE) and was_told(A, Note.MOUNT_NOT_NOW), "dövüşte binildi")


func test_whistle_brings_the_mount() -> void:
	var beast := ready(Kind.mule)
	place(A, WILD + Vector3(25, 0, 0))
	check(act(A, Op.RIDE) and a.mount == 0 and was_told(A, Note.MOUNT_COMES), "çağrılmadı")
	run(600)
	check(world.combat.fighters[beast.body].position.distance_to(a.position) < mounts.num("reach"), "gelmedi")
	check(act(A, Op.RIDE) and a.mount == Kind.mule + 1, "gelene binilmedi")
	check(not act(B, Op.RIDE), "bineksiz bindi")


func test_only_the_owner_loads_the_bags_within_the_limit() -> void:
	var beast := ready(Kind.mule)
	var limit := mounts.trait_of(Kind.mule, "carry_kg")
	check(act(A, Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + beast.body), "heybe açılmadı")
	var moved := 0
	for i in 200:
		player(A).inventory.bag.clear()
		give(A, item_of("iron_ore"))
		if not act(A, Op.STORE, 0, 1):
			break
		moved += 1
	check(was_told(A, Note.CARGO_HEAVY) or was_told(A, Note.CHEST_FULL), "sınır yok")
	check(beast.bags.kg() <= limit and moved > 5, "yük %.1f" % beast.bags.kg())
	var ore := beast.bags.bag[0].def.id
	player(A).inventory.bag.clear()
	check(act(A, Op.FETCH, 0, ore, 0), "geri alınmadı")
	place(B, WILD + Vector3(2, 0, 0))
	check(not act(B, Op.OPEN, -1, 0, GameWorld.WORKER_PLACE + beast.body), "başkası heybeyi açtı")


func test_a_felled_mount_spills_and_heals_for_a_fee() -> void:
	var beast := ready(Kind.mule)
	beast.bags.take(item_of("wood", 5), false)
	var lying := world.objects.all.size()
	world.combat.kill(beast.body, B)
	world._queued.append(CombatEvent.create(CombatEvent.Type.DIED, beast.body, WILD))
	world._queued[-1].target = beast.body
	run(2)
	check_eq([beast.state, beast.is_hurt, beast.body], [Mounts.State.STABLED, true, 0], "kayboldu ya da sağlam")
	check(world.objects.all.size() > lying and beast.bags.bag.is_empty(), "yük saçılmadı")
	check(was_told(A, Note.MOUNT_HURT), "haber yok")
	place(A, TOWN)
	check(not act(A, Op.STABLE_TAKE, 0, 0, beast.id), "yaralı çıktı")
	run(120)
	check(beast.is_hurt, "ücretsiz iyileşti")
	var money := player(A).money
	check(act(A, Op.STABLE_CARE, 0, 0, beast.id), "bakım")
	check_eq(money - player(A).money, int(mounts.num("care")), "bakım ücreti")
	check(not act(A, Op.STABLE_TAKE, 0, 0, beast.id), "hemen iyileşti")
	beast.healing = 2
	run(3)
	check(act(A, Op.STABLE_TAKE, 0, 0, beast.id), "iyileşen çıkmadı")


func test_owners_death_wounds_the_mount_beside() -> void:
	var beast := ready(Kind.horse)
	knock_down(A)
	run(CombatRules.to_ticks(balance.num("downed.bleed_s")) + 5)
	check(a.is_dead(), "ölmedi")
	check(beast.is_hurt and beast.state == Mounts.State.STABLED, "binek etkilenmedi")
	check(mounts.all.has(beast.id), "binek kayboldu")


func test_goat_and_strider_have_their_own_ground() -> void:
	var hill := Mounts.Beast.new()
	hill.bags = mounts.new_bags(Kind.goat)
	var slope := Vector3.ZERO
	setup_hill()
	slope = Vector3(-60, 0, 0)
	var paces := {}
	for kind in 4:
		var beast := Mounts.Beast.new()
		beast.kind = kind
		beast.bags = mounts.new_bags(kind)
		paces[kind] = [mounts.pace_at(world, WILD, beast), mounts.pace_at(world, slope, beast)]
	check(paces[Kind.goat][1] == paces[Kind.goat][0], "keçi yamaçta yavaşladı")
	check(paces[Kind.horse][1] < paces[Kind.goat][1] and paces[Kind.horse][0] > paces[Kind.goat][0], "at: %s" % [paces])
	world.layout.add_biome("swamp", 0, 0)
	var strider := Mounts.Beast.new()
	strider.kind = Kind.strider
	strider.bags = mounts.new_bags(Kind.strider)
	check(mounts.pace_at(world, WILD, strider) > paces[Kind.strider][0], "yürüyen bataklıkta hızlanmadı")


func setup_hill() -> void:
	world.layout.arena.terrain = Terrain.new()
	world.layout.arena.terrain.flatten(Vector3(-60, 0, -40), 20.0, 0.0)
	world.layout.arena.terrain.raise(Vector3(-60, 0, 12), 24.0, 22.0)


func test_mounts_leave_and_return_with_the_owner() -> void:
	var beast := ride(Kind.horse)
	beast.bags.take(item_of("wood", 3), false)
	world.remove_player(A)
	run_empty(5)
	check_eq([beast.state, beast.body], [Mounts.State.AWAY, 0], "sahipsiz kaldı")
	world.add_player(A, "ada")
	check(beast.state == Mounts.State.STANDING and world.combat.fighters[beast.body].position.distance_to(world.combat.fighters[A].position) < 3.0, "geri gelmedi")


func run_empty(ticks: int) -> void:
	for i in ticks:
		world.step({})


func test_save_keeps_mounts_and_their_load() -> void:
	var beast := ready(Kind.mule)
	beast.bags.take(item_of("iron_ore", 4), false)
	place(A, WILD + Vector3(60, 0, 0))
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var spot := world.combat.fighters[beast.body].position
	setup("yellow")
	WorldSave.apply(world, data, balance)
	var again: Mounts.Beast = world.mounts.all[beast.id]
	check_eq([again.kind, again.state, again.account], [Kind.mule, Mounts.State.STANDING, "ada"], "kayıt")
	check_eq(again.bags.kg(), beast.bags.kg(), "heybe")
	check_near(world.combat.fighters[again.body].position.distance_to(spot), 0.0, "yeri", 0.5)
