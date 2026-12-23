extends EconomyCase
## Güven esaslı ve teminatlı sözleşme, dava ve borç (12.5); sözleşmeli askerin statüsü (12.4).

const C := 3
const Kind := Contracts.Kind
const State := Contracts.State
const Motion := Guilds.Motion
const KASABA := "Kasaba"
const POST_AT := TOWN + Vector3(12, 0, 0)

var society: Society
var book: Contracts


func furnish(layout: RegionLayout) -> void:
	super(layout)
	for station in layout.stations:
		station.town = KASABA
	layout.add_station("guard", "guard", TOWN + Vector3(0, 0, 1), KASABA)
	layout.add_station("registry", "registry", TOWN, KASABA)
	layout.add_post(KASABA, POST_AT)


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	society = world.society
	book = society.notary.contracts
	world.add_player(C, "cem")
	place(C, TOWN + Vector3(-2, 0, 0))
	for id: int in [A, B, C]:
		player(id).money = 1000
	under("steppe")
	run(1)


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


func under(key: String) -> void:
	for one: Diplomacy.Authority in society.diplomacy.authorities.values():
		one.towns.assign([KASABA] if one.key == key else [])


## Ada'nın Bora'ya önerdiği sözleşme; imzalanmış olarak döner.
func signed(kind: Kind, is_secured: bool, pay: int = 100, count: int = 1, text: String = "Duvarı ör") -> Contracts.Contract:
	check(ask(A, Op.OFFER_CONTRACT, pay, Notary.pack(B, kind, is_secured, 1, count), text), "önerilemedi")
	var one := book.all[-1]
	check(ask(B, Op.SIGN_CONTRACT, 0, one.id), "imzalanamadı")
	return one


func expire(one: Contracts.Contract) -> void:
	one.ends_tick = world.combat.tick
	run(61)


func money() -> Array:
	return [player(A).money, player(B).money]


func test_secured_contract_holds_pay_and_bond() -> void:
	ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.FREE, true, 1, 1), "Duvarı ör")
	var one := book.all[0]
	check(not ask(C, Op.SIGN_CONTRACT, 0, one.id) and not ask(A, Op.SIGN_CONTRACT, 0, one.id), "yabancı imzaladı")
	check_eq(money(), [900, 1000], "ödül emanette")
	ask(B, Op.SIGN_CONTRACT, 0, one.id)
	check_eq(money(), [900, 975], "teminat emanette")
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	check(ask(A, Op.PAY_CONTRACT, 0, one.id), "ödenemedi")
	check_eq(money(), [900, 1100], "ödül ve teminat yapanda")
	check(not ask(A, Op.PAY_CONTRACT, 0, one.id), "iki kez ödendi")


func test_refused_offer_returns_everything() -> void:
	ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.FREE, true, 1, 1), "Duvarı ör")
	check(ask(B, Op.END_CONTRACT, 0, book.all[0].id), "reddedilemedi")
	check_eq(money(), [1000, 1000], "emanet döndü")


func test_silence_about_a_secured_job_is_consent() -> void:
	var one := signed(Kind.FREE, true)
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	expire(one)
	check_eq([one.state, money()], [State.PAID, [900, 1100]], "itirazsız iş ödenmeli")


func test_quitter_keeps_what_was_earned_and_loses_the_bond() -> void:
	var one := signed(Kind.GUARD, true, 100, 10)
	one.done = 4
	check(not ask(A, Op.END_CONTRACT, 0, one.id), "yaptıran tek başına bozdu")
	check(ask(B, Op.END_CONTRACT, 0, one.id), "bırakılamadı")
	check_eq(money(), [900 + 60 + 25, 975 + 40], "hak edilen ve teminat")
	check_eq(society.reputation.record_of("bora")[Reputation.Tally.FAILED], 1, "sicil")


func test_guarding_counts_minutes_side_by_side_and_pays_by_itself() -> void:
	var one := signed(Kind.GUARD, true, 100, 2)
	run(3600)
	check_eq(one.done, 1, "yanında geçen dakika")
	place(B, Vector3(60, 0, 60))
	run(3600)
	check_eq(one.done, 1, "uzaktaki dakika sayıldı")
	place(B, TOWN + Vector3(0, 0, -1.4))
	run(3660)
	check_eq([one.state, money()], [State.PAID, [900, 1100]], "kendiliğinden ödeme (12.5)")


func test_the_wards_death_ends_the_work_with_the_earned_part() -> void:
	var one := signed(Kind.GUARD, true, 100, 10)
	one.done = 3
	world._queued.append(world.combat.kill(A, C))
	run(1)
	check_eq([one.state, money()], [State.PAID, [970, 1030]], "yapılan kadarı")


func test_trust_contract_moves_no_money_and_a_proven_debt_is_enforced() -> void:
	var one := signed(Kind.GUARD, false, 100, 2)
	check_eq(money(), [1000, 1000], "güven esaslıda para alınmaz")
	one.done = 2
	run(61)
	check_eq([one.state, money()], [State.CLAIMED, [1000, 1000]], "ödeme sözde")
	check(not ask(A, Op.REFUSE_CONTRACT, 0, one.id), "kanıtlı iş geri çevrildi")
	expire(one)
	check_eq([one.state, society.reputation.record_of("ada")[Reputation.Tally.REFUSED]], [State.REFUSED, 1], "sözünü tutmayanın sicili")
	check(ask(B, Op.SUE, 0, one.id), "dava")
	check_eq([one.state, one.share], [State.JUDGED, 1.0], "kayıtlı iş tartışılmaz")
	check(not world.act(A, Op.OPEN, 0, 0, 0, 3), "borçluya hizmet verildi (12.8)")
	under("crown")
	check(not society.notary.is_barred(world, KASABA, "ada"), "borç başka otoriteye yayıldı")
	under("steppe")
	check(ask(A, Op.PAY_DEBT), "borç ödenemedi")
	check_eq(money(), [900, 1100], "borç alacaklıda")
	check(world.act(A, Op.OPEN, 0, 0, 0, 3), "ödeyene hizmet yok")


func test_judge_weighs_evidence_then_record() -> void:
	var one := signed(Kind.FREE, true)
	b.yaw = PI
	ask(B, Op.EVIDENCE)
	var proof := society.reputation.evidence_of("bora")[0]
	check(Array(proof.people).has("ada"), "görüntüde karşı taraf")
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	check(ask(A, Op.REFUSE_CONTRACT, 0, one.id), "geri çevrilemedi")
	check(ask(B, Op.SUE, proof.id, one.id), "dava")
	check_eq(one.state, State.HEARING, "karşı taraf dinlenmeli")
	check(not ask(B, Op.SUE, proof.id, one.id), "iki kez konuştu")
	ask(A, Op.SUE, 0, one.id)
	check_eq([one.state, one.share, money()], [State.JUDGED, 1.0, [900, 1100]], "delil kazandırır")


func test_equal_words_split_and_a_bad_record_loses() -> void:
	var one := Contracts.Contract.new()
	one.worker = "bora"
	one.issuer = "ada"
	check_eq(book.judge(one, 0.5, 0.5), 0.5, "eşit söz ortadan bölünür")
	check_eq(book.judge(one, 0.1, 0.9), 0.0, "kötü sicil")
	check_eq(book.judge(one, 0.9, 0.1), 1.0, "iyi sicil")
	one.proofs = {"ada": true}
	check_eq(book.judge(one, 0.9, 0.1), 0.0, "delil sicilden ağırdır")


func test_split_verdict_shares_the_escrow() -> void:
	var one := signed(Kind.FREE, true)
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	ask(A, Op.REFUSE_CONTRACT, 0, one.id)
	ask(B, Op.SUE, 0, one.id)
	expire(one)
	check_eq([one.share, money()], [0.5, [950, 1050]], "yarı yarıya, teminat döner")


func test_unsued_refusal_returns_to_each_their_own() -> void:
	var one := signed(Kind.FREE, true)
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	ask(A, Op.REFUSE_CONTRACT, 0, one.id)
	expire(one)
	check_eq(money(), [1000, 1000], "herkes kendininkini alır")


func _war() -> Diplomacy.War:
	ask(A, Op.FOUND_GUILD, 0, 0, "Kül")
	ask(C, Op.FOUND_GUILD, 0, 0, "Taş")
	ask(A, Op.GIVE_TO_GUILD, 300)
	ask(A, Op.MOTION, 0, Motion.WAR, "Taş")
	var war := society.diplomacy.live()[0]
	war.starts_tick = world.combat.tick
	player(A).money = 1000
	return war


func _slay(victim: int, killer: int) -> void:
	knock_down(victim)
	world._queued.append(world.combat.kill(victim, killer))
	run(1)


func test_hired_soldier_is_a_combatant_only_where_the_law_says() -> void:
	var war := _war()
	check(not society.is_war_act(world, KASABA, Law.Crime.MURDER, "bora", "cem"), "sözleşmesiz savaşçı")
	signed(Kind.SERVE, true, 100, 2, str(war.id))
	check(society.is_war_act(world, KASABA, Law.Crime.MURDER, "bora", "cem"), "bozkır askeri tanımadı (12.4)")
	check(society.is_war_act(world, KASABA, Law.Crime.MURDER, "cem", "bora"), "asker hedef de olur")
	war.authority = "crown"
	under("crown")
	check(not society.is_war_act(world, KASABA, Law.Crime.MURDER, "bora", "cem"), "taht askeri tanıdı")


func test_service_is_paid_per_enemy_and_not_twice_for_one() -> void:
	var war := _war()
	var one := signed(Kind.SERVE, true, 100, 2, str(war.id))
	_slay(C, B)
	check_eq(one.done, 1, "devrilen düşman")
	run(CombatRules.to_ticks(balance.num("downed.respawn_s")) + 5)
	_slay(C, B)
	check_eq(one.done, 1, "aynı kişi hemen yeniden sayıldı")
	ask(A, Op.MOTION, war.id, Motion.PEACE)
	society.hall._end_war(world, war)
	check_eq([one.state, money()], [State.PAID, [950, 1050]], "savaş bitince hesap kesilir")


func test_no_one_serves_both_sides() -> void:
	var war := _war()
	signed(Kind.SERVE, true, 100, 2, str(war.id))
	check(ask(C, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.SERVE, false, 1, 2), str(war.id)), "teklif")
	check(not ask(B, Op.SIGN_CONTRACT, 0, book.all[-1].id), "iki tarafa asker oldu")
	check(not ask(B, Op.OFFER_CONTRACT, 100, Notary.pack(A, Kind.SERVE, false, 1, 2), str(war.id)), "savaşta olmayan asker tuttu")


func test_bad_offers_are_refused() -> void:
	check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(A, Kind.FREE, true, 1, 1), "Kendim"), "kendine")
	check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(99, Kind.FREE, true, 1, 1), "Kime"), "olmayana")
	check(not ask(A, Op.OFFER_CONTRACT, 5000, Notary.pack(B, Kind.FREE, true, 1, 1), "Çok"), "parasız emanet")
	check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.GUARD, true, 0, 61)), "süreye sığmayan koruma")
	check(not ask(A, Op.OFFER_CONTRACT, 100, Notary.pack(B, Kind.SERVE, true, 0, 1), "7"), "olmayan savaş")
	check_eq(player(A).money, 1000, "para değişmedi")
	for i in int(balance.num("contracts.max_offered")) + 1:
		ask(A, Op.OFFER_CONTRACT, 10, Notary.pack(B, Kind.FREE, false, 1, 1), "İş")
	check_eq(book.all.size(), int(balance.num("contracts.max_offered")), "teklif sınırı")


func test_contracts_survive_saving_and_absence() -> void:
	var one := signed(Kind.FREE, true)
	ask(B, Op.CLAIM_CONTRACT, 0, one.id)
	book.owe("steppe", "ada", "bora", 7, world.combat.tick)
	one.felled["cem"] = world.combat.tick + 10
	var before := JSON.stringify(book.to_data(world.combat.tick))
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	setup("yellow")
	for id: int in [A, B, C]:
		world.remove_player(id)
	world.away.clear()
	WorldSave.apply(world, data, balance)
	check_eq(JSON.stringify(book.to_data(world.combat.tick)), before, "kayıttan dönen")
	book.all[0].ends_tick = world.combat.tick
	for i in 61:
		world.step({})
	check_eq(world.away["bora"].money, 1100, "yokken ödenmedi")
