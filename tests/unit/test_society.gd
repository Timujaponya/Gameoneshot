extends EconomyCase
## Görev panosu (B11), bounty zinciri ve itibar (B13).

const C := 3
const Kind := JobBoard.Kind
const State := JobBoard.State

var society: Society


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.add_station("board", "board", TOWN, "Kasaba")


func setup(zone: String, random_seed: int = 1) -> void:
	super(zone, random_seed)
	society = world.society
	for id: int in [A, B]:
		player(id).money = 1000


func ask(id: int, op: GameWorld.Op, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, 0, GameWorld.ANY_ITEM, amount, target, text)


func code(kind: Kind, what: int = 0, amount: int = 1) -> int:
	return kind | what << 8 | amount << 16


func number(key: String) -> int:
	return ItemCatalog.shared(balance).by_key(key).id


func test_delivery_pays_from_escrow_by_itself() -> void:
	check(ask(A, Op.POST_JOB, 100, code(Kind.DELIVERY, number("wood"), 5)), "ilan verilemedi")
	check_eq(player(A).money, 1000 - 100 - society.board.fee, "emanet ve ilan ücreti")
	var job := society.board.all[0]
	check(not ask(A, Op.TAKE_JOB, 0, job.id), "kendi işini üstlendi")
	check(ask(B, Op.TAKE_JOB, 0, job.id), "üstlenemedi")
	give(B, item_of("wood", 4))
	check(not ask(B, Op.HAND_IN, 0, job.id), "eksik mal kabul edildi")
	give(B, item_of("wood", 3))
	check(ask(B, Op.HAND_IN, 0, job.id), "teslim edilemedi")
	check_eq([player(B).money, amount_of(B, "wood"), job.state], [1100, 2, State.PAID], "ödül ve artan mal")
	check_eq([player(A).parcels.size(), player(A).parcels[0].item.count, player(A).parcels[0].town], [1, 5, "Kasaba"], "mal ilan sahibinde")
	check(not ask(B, Op.HAND_IN, 0, job.id), "iki kez ödendi")


func test_post_needs_money_and_a_board() -> void:
	player(A).money = 100
	check(not ask(A, Op.POST_JOB, 100, code(Kind.FREE), "Beni koru"), "ücreti ödemeden ilan verdi")
	check_eq(player(A).money, 100, "para değişmemeli")
	check(not ask(A, Op.POST_JOB, 10, code(Kind.FREE)), "açıklamasız serbest iş")
	place(A, Vector3(50, 0, 50))
	check(not ask(A, Op.POST_JOB, 10, code(Kind.FREE), "Uzak"), "pano uzakta")


func test_hunt_counts_only_the_takers_own_kills() -> void:
	world.layout.add_camp("ghoul", Vector3(80, 0, -80), 2, 3.0)
	world.creatures = Creatures.new(balance, world.layout, world.combat, world.objects, world.random)
	ask(A, Op.POST_JOB, 60, code(Kind.HUNT, society.board.prey.find("ghoul"), 1))
	var job := society.board.all[0]
	ask(B, Op.TAKE_JOB, 0, job.id)
	place(B, Vector3(60, 0, -60))
	world._queued.append(world.combat.kill(Creatures.FIRST_ID, A))
	run(1)
	check_eq(job.done, 0, "başkasının avı sayıldı")
	world._queued.append(world.combat.kill(Creatures.FIRST_ID + 1, B))
	run(1)
	check_eq([job.state, player(B).money], [State.PAID, 1060], "av ödülü")


func test_free_job_needs_the_issuers_word_and_lapses_back() -> void:
	ask(A, Op.POST_JOB, 50, code(Kind.FREE), "Kervanı\nkoru\u0007")
	var job := society.board.all[0]
	check_eq(job.text, "Kervanıkoru", "denetim karakterleri")
	ask(B, Op.TAKE_JOB, 0, job.id)
	check(ask(B, Op.HAND_IN, 0, job.id), "bitti denemedi")
	check_eq(player(B).money, 1000, "onaysız ödendi")
	check(ask(A, Op.REFUSE_JOB, 0, job.id), "geri çevrilemedi")
	ask(B, Op.HAND_IN, 0, job.id)
	check(ask(A, Op.APPROVE_JOB, 0, job.id), "onaylanamadı")
	check_eq(player(B).money, 1050, "ödül")
	ask(A, Op.POST_JOB, 50, code(Kind.FREE), "Kimse almadı")
	var money := player(A).money
	society.board.all[-1].ends_tick = world.combat.tick + 1
	run(2)
	check_eq(player(A).money, money + 50, "süresi dolan ilanın emaneti dönmeli")


func test_offline_people_are_paid() -> void:
	ask(A, Op.POST_JOB, 40, code(Kind.FREE), "İş")
	ask(B, Op.TAKE_JOB, 0, society.board.all[0].id)
	world.remove_player(B)
	check(ask(A, Op.APPROVE_JOB, 0, society.board.all[0].id), "onay")
	world.add_player(B, "bora")
	check_eq(player(B).money, 1040, "yokken ödenen")
	check(was_told(B, Note.EARNED_AWAY), "haber yok")


func _slay(victim: int, killer: int) -> void:
	knock_down(victim)
	world._queued.append(world.combat.kill(victim, killer))
	run(1)


func test_bounty_goes_whole_to_the_hunter_and_can_be_answered() -> void:
	world.add_player(C, "can")
	place(C, TOWN + Vector3(1.0, 0, 0))
	player(C).money = 500
	check(not ask(A, Op.BOUNTY, 100, A), "kendine bounty")
	check(ask(A, Op.BOUNTY, 100, B) and ask(C, Op.BOUNTY, 50, B), "bounty konamadı")
	check_eq([player(A).money, society.bounties.total_on("bora")], [900, 150], "maliyet ödüle eşit")
	check_eq(society.view(world, player(B)).bounties[0].by, [A, C], "hedef koyanları görür")
	check(not society.view(world, player(C)).bounties[0].has("by"), "koyanlar başkasına gizli")
	check(ask(B, Op.BOUNTY, 80, A), "karşı bounty")
	_slay(B, C)
	check_eq([player(C).money, society.bounties.total_on("bora"), society.bounties.total_on("ada")], [600, 0, 80], "toplam ödül avcıya")


func test_bleeding_out_pays_the_one_who_felled() -> void:
	ask(A, Op.BOUNTY, 100, B)
	world.combat._lose_health(b, 1000.0, A, log)
	world._queued.append_array(log.filter(func(e: CombatEvent) -> bool: return e.type == Type.DOWNED))
	run(1)
	b.blood_ticks = 1
	run(2)
	check_eq(player(A).money, 1000, "kan kaybında ödül düşürene")


func test_protection_must_outbid_and_pays_for_defence() -> void:
	world.add_player(C, "can")
	place(C, TOWN + Vector3(1.0, 0, 0))
	ask(A, Op.BOUNTY, 100, B)
	check(not ask(B, Op.PROTECT, 100), "koruma bounty'den yüksek olmalı")
	check(ask(B, Op.PROTECT, 200), "koruma kurulamadı")
	check(ask(C, Op.HIRE, 0, B), "paralı asker imzalayamadı")
	var hit := CombatEvent.create(Type.HIT, A, b.position, B)
	world._queued.append(hit)
	run(1)
	_slay(A, C)
	check_eq([player(C).money, society.bounties.protections["bora"].pot], [50, 150], "savunma payı")
	_slay(B, C)
	check_eq(player(C).money, 50, "paralı asker koruduğunun bounty'sini alamaz")


func test_verifiable_complaint_is_judged_at_once() -> void:
	ask(A, Op.POST_JOB, 100, code(Kind.DELIVERY, number("wood"), 5))
	var job := society.board.all[0]
	ask(B, Op.TAKE_JOB, 0, job.id)
	ask(A, Op.EVIDENCE)
	var proof := society.reputation.evidence_of("ada")[0]
	check(not ask(A, Op.COMPLAIN, 99, job.id, "Getirmedi"), "kanıtsız şikâyet")
	job.ends_tick = world.combat.tick + 1
	run(2)
	check(ask(A, Op.COMPLAIN, proof.id, job.id, "Getirmedi"), "şikâyet açılamadı")
	check_eq(society.reputation.upheld_against("bora"), 1, "bitirilmeyen iş profile işlenmeli")
	check(not ask(A, Op.COMPLAIN, proof.id, job.id, "Bir daha"), "aynı işten iki şikâyet")


func test_free_complaint_waits_for_a_moderator() -> void:
	world.add_player(C, "can")
	place(C, TOWN + Vector3(1.0, 0, 0))
	society.moderators = [C, B]
	ask(A, Op.POST_JOB, 100, code(Kind.FREE), "Beni koru")
	var job := society.board.all[0]
	ask(B, Op.TAKE_JOB, 0, job.id)
	b.yaw = PI
	ask(B, Op.EVIDENCE)
	var proof := society.reputation.evidence_of("bora")[0]
	check_eq(Array(proof.people).has("ada"), true, "karedeki oyuncu: %s" % [proof.people])
	check(ask(B, Op.COMPLAIN, proof.id, job.id, "Ödemedi"), "şikâyet açılamadı")
	var complaint := society.reputation.complaints[0]
	check_eq(complaint.state, Reputation.State.WAITING, "moderatör beklenmeli")
	check(ask(A, Op.EXPLAIN, 0, complaint.id, "Gelmedi ki"), "açıklama")
	check(not ask(B, Op.JUDGE, 1, complaint.id), "taraf olan moderatör karar veremez")
	check(ask(C, Op.JUDGE, 1, complaint.id), "karar")
	check_eq([society.reputation.upheld_against("ada"), complaint.reply, complaint.world], [1, "Gelmedi ki", world.layout.name], "kalıcı kayıt")


func test_evidence_must_show_the_accused() -> void:
	ask(A, Op.POST_JOB, 100, code(Kind.FREE), "Beni koru")
	ask(B, Op.TAKE_JOB, 0, society.board.all[0].id)
	b.yaw = 0.0
	ask(B, Op.EVIDENCE)
	ask(B, Op.COMPLAIN, society.reputation.evidence_of("bora")[0].id, society.board.all[0].id, "Ödemedi")
	check_eq(society.reputation.complaints[0].state, Reputation.State.REJECTED, "ön inceleme elemeli")


func test_society_survives_a_restart() -> void:
	ask(A, Op.POST_JOB, 100, code(Kind.FREE), "Beni koru")
	ask(B, Op.TAKE_JOB, 0, society.board.all[0].id)
	ask(B, Op.EVIDENCE)
	ask(B, Op.COMPLAIN, society.reputation.evidence_of("bora")[0].id, society.board.all[0].id, "Ödemedi")
	ask(A, Op.BOUNTY, 100, B)
	ask(B, Op.PROTECT, 200)
	var before := JSON.stringify(society.to_data(world.combat.tick))
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	setup("yellow")
	world.remove_player(A)
	world.remove_player(B)
	world.away.clear()
	WorldSave.apply(world, data, balance)
	check_eq(JSON.stringify(world.society.to_data(world.combat.tick)), before, "toplum kaydı")
	check_eq([world.number_of("ada"), world.number_of("bora")], [A, B], "kalıcı numaralar")
