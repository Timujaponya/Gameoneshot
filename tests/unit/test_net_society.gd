extends NetCase
## Toplum sistemleri iki istemciyle, kötü hatta (Aşama 7 ölçütü).

const Op := GameWorld.Op
const Note := WorldPlayer.Note

var ada: MatchClient
var bora: MatchClient
## İstemci numarası -> duyduğu haberler.
var told: Dictionary[int, Array] = {}


func before_each() -> void:
	super()
	start_server("yellow", false, RegionLayouts.Map.VALE)
	ada = add_client(100.0, 20.0, 2.0)
	bora = add_client(100.0, 20.0, 2.0)
	run(90)
	for client: MatchClient in [ada, bora]:
		told[client.id] = []
		client.told.connect(func(m: WorldPlayer.Message) -> void: told[client.id].append(m.note))
		server.game.players[client.id].money = 1000


func _put(client: MatchClient, at: Vector3) -> void:
	at.y = server.world.arena.ground_height(at + Vector3.UP * 2.0)
	real(client).position = at


func _open(client: MatchClient, kind: String, side: float) -> void:
	for i in server.game.layout.stations.size():
		var station := server.game.layout.stations[i]
		if station.kind == kind and station.room < 0:
			var to_center := (server.game.layout.bind_points[0].position - station.position).normalized()
			_put(client, station.position + to_center * 1.6 + to_center.cross(Vector3.UP) * side)
			run(20)
			client.request(Op.OPEN, -1, 0, i)
			run(30)
			return


func test_board_job_and_bounty() -> void:
	_open(ada, "board", -0.6)
	_open(bora, "board", 0.6)
	check_eq(ada.stall.kind, "board", "pano açılmadı")
	ada.request(Op.POST_JOB, -1, 70, JobBoard.Kind.FREE, "Şu yıkıntıya kadar beni koru")
	run(40)
	check_eq(bora.stall.view.jobs[0].name, "Şu yıkıntıya kadar beni koru", "ilan karşı ekranda")
	bora.request(Op.TAKE_JOB, -1, 0, int(bora.stall.view.jobs[0].id))
	run(30)
	bora.request(Op.HAND_IN, -1, 0, int(bora.stall.view.jobs[0].id))
	run(30)
	check(told[ada.id].has(Note.JOB_CLAIMED), "ilan sahibine haber gitmedi")
	ada.request(Op.APPROVE_JOB, -1, 0, int(ada.stall.view.jobs[0].id))
	run(30)
	check_eq([ada.belongings.money, bora.belongings.money], [1000 - 70 - int(balance.num("board.fee")), 1070], "emanet el değiştirdi")
	check_eq(Array(server.game.society.reputation.record_of(server.game.account_of(bora.id))), [0, 0, 1, 0], "biten iş kayda geçmedi")
	ada.request(Op.BOUNTY, -1, 100, bora.id)
	run(30)
	check(told[bora.id].has(Note.BOUNTY_ON_YOU), "hedefe haber gitmedi")
	check_eq(int(bora.stall.view.bounties[0].by[0]), ada.id, "hedef koyanı görür")
	server.world._lose_health(real(bora), 1000.0, ada.id, server.game._queued)
	server.game._queued.append(server.world.kill(bora.id, ada.id))
	run(30)
	check(told[ada.id].has(Note.BOUNTY_EARNED), "bounty ödenmedi")


func test_complaint_with_proof_reaches_the_other_side() -> void:
	_open(ada, "board", -0.6)
	_open(bora, "board", 0.6)
	ada.request(Op.POST_JOB, -1, 70, JobBoard.Kind.FREE, "Beni koru")
	run(40)
	bora.request(Op.TAKE_JOB, -1, 0, int(bora.stall.view.jobs[0].id))
	run(30)
	var to_ada := real(ada).position - real(bora).position
	var yaw := atan2(-to_ada.x, -to_ada.z)
	run(10, func(_k: int) -> CombatInput: return command(0, Vector2.ZERO, yaw))
	bora.request(Op.EVIDENCE)
	run(30)
	check(told[bora.id].has(Note.EVIDENCE_KEPT), "kanıt saklanmadı")
	_open(bora, "board", 0.6)
	bora.request(Op.COMPLAIN, -1, int(bora.stall.view.evidence[0].id), int(bora.stall.view.jobs[0].id), "Ödemedi")
	run(30)
	check(told[ada.id].has(Note.ACCUSED) and told[bora.id].has(Note.COMPLAINT_WAITING), "şikâyet karşı tarafa ulaşmadı")
	ada.request(Op.EXPLAIN, -1, 0, int(ada.stall.view.complaints[0].id), "İş bitmedi")
	run(30)
	check_eq(bora.stall.view.complaints[0].reply, "İş bitmedi", "açıklama karşı ekranda")


func test_guard_catches_an_attacker_who_gives_up() -> void:
	var post := server.game.layout.posts[0]
	_put(ada, post.position + Vector3(-3, 0, -3))
	_put(bora, post.position + Vector3(-3, 0, -4.4))
	server.world.fighters[Guards.FIRST_ID].yaw = atan2(3, 3)
	run(20)
	real(ada).yaw = 0.0
	var swing := func(k: int) -> CombatInput:
		return command(Press.LIGHT if clients[k] == ada and server.world.tick % 40 < 5 else 0, Vector2.ZERO, 0.0)
	for i in 30:
		run(10, swing)
		if told[ada.id].has(Note.WANTED):
			break
	check(told[ada.id].has(Note.WANTED), "muhafızın önünde vuran işaretlenmedi")
	check(not told[bora.id].has(Note.WANTED), "vurulan işaretlendi")
	run(20)
	check(bora.shown[ada.id].mark & FighterState.Mark.WANTED != 0, "işaret karşı ekranda yok")
	ada.request(Op.SURRENDER)
	run(400)
	check(told[ada.id].has(Note.ARRESTED), "teslim olan yakalanmadı")
	_open(ada, "guard", 0.0)
	check(ada.stall.view.has("held") and not ada.stall.view.held.is_empty(), "nezaret ekranda yok")
	ada.request(Op.PAY_FINE)
	run(30)
	check(told[ada.id].has(Note.RELEASED) and told[bora.id].has(Note.COMPENSATED), "ödeyince çıkamadı")


func test_told_crime_needs_two_witnesses() -> void:
	_open(ada, "guard", -0.6)
	_open(bora, "guard", 0.6)
	var third := server.game.add_player(77, "suçlu")
	_put(ada, real(ada).position)
	third.position = Vector3(60, 0, 60)
	ada.request(Op.REPORT, -1, 0, 77 | Law.Crime.THEFT << 16)
	run(30)
	check(not server.game.society.justice.law.is_wanted("Külkapı", "suçlu"), "tek tanık yetti")
	bora.request(Op.REPORT, -1, 0, 77 | Law.Crime.THEFT << 16)
	run(30)
	check(server.game.society.justice.law.is_wanted("Külkapı", "suçlu"), "iki tanık yetmedi")


func test_guild_builds_and_a_rival_breaks_in_and_takes_over() -> void:
	_open(ada, "registry", -0.6)
	_open(bora, "registry", 0.6)
	check_eq(ada.stall.kind, "registry", "kâtip açılmadı")
	ada.request(Op.FOUND_GUILD, -1, 0, 0, "Kül Bekçileri")
	bora.request(Op.FOUND_GUILD, -1, 0, 0, "Taş Kırıcılar")
	run(40)
	check_eq(ada.stall.view.get("name"), "Kül Bekçileri", "lonca ekranda yok")
	check(not str(bora.stall.view).contains("Kül"), "üyelik sızdı (12.6)")

	var site := _free_ground()
	_put(ada, site)
	for i in 4:
		server.game.give(ada.id, server_item("wood", 10))
	run(30)
	ada.request(Op.BUILD, -1, 0, Piece.Kind.FOUNDATION)
	run(20)
	ada.request(Op.BUILD, -1, 0, Piece.Kind.BANNER)
	run(30)
	check_eq(ada.buildings.all.size(), 1, "yapı kurana görünmüyor")
	var one: Building = server.game.buildings.all.values()[0]
	check(ada.buildings.all[one.id].is_mine, "sahibi kendi yapısını tanımıyor")

	# Doğduğu yön boş doğuş yerine göre değişir; sancağı kendi baktığı yöne alır.
	_put(bora, one.center_of(one.find(Piece.Kind.BANNER)) - real(bora).forward() * 1.2)
	_put(ada, site + Vector3(60, 0, 0))
	run(60)
	check_eq(bora.buildings.all[one.id].pieces.size(), 2, "yapı rakibe görünmüyor")
	check(not bora.buildings.all[one.id].is_mine, "rakip sahip sanıldı")
	server.game.buildings.strike(server.game, one.center_of(one.find(Piece.Kind.BANNER)), 60.0, "slash", bora.id, server.game._queued)
	run(30)
	check(told[ada.id].has(Note.UNDER_ATTACK), "saldırı haberi gitmedi")
	bora.request(Op.OPEN, -1, 0, GameWorld.STRUCTURE_PLACE)
	run(30)
	check_eq(bora.stall.kind, "banner", "sancak açılmadı")
	bora.request(Op.CLAIM)
	run(30)
	check(told[ada.id].has(Note.BANNER_CONTESTED), "el koyma haberi gitmedi")
	one.claim_ticks = CombatRules.to_ticks(balance.num("building.claim_s")) - 60
	run(120)
	check_eq(one.guild, server.game.society.hall.guilds.of(server.game.players[bora.id].account).id, "yapı el değiştirmedi")
	check(bora.buildings.all[one.id].is_mine and told[ada.id].has(Note.BANNER_LOST), "sonuç istemcilere ulaşmadı")


func server_item(key: String, count: int) -> Item:
	return Item.create(ItemCatalog.shared(balance).by_key(key), 1.0, count)


## Kuralların yapıya izin verdiği düz bir yer.
func _free_ground() -> Vector3:
	var probe := FighterState.new()
	probe.yaw = real(ada).yaw
	for x in range(-90, 91, 6):
		for z in range(-90, 91, 6):
			probe.position = Vector3(x, server.world.arena.ground_height(Vector3(x, 50, z)), z)
			if server.world.arena.push_out(probe.position, 2.0, 1.8).distance_to(probe.position) > 0.01:
				continue
			var plan := server.game.buildings.plan(probe)
			if server.game.buildings._may_settle(server.game, plan.origin) and server.game.buildings._is_level(plan, Vector4i.ZERO):
				return probe.position
	check(false, "yapı yeri yok")
	return Vector3.ZERO


func test_siege_engine_over_the_wire() -> void:
	var site := _free_ground()
	_put(ada, site)
	server.game.give(ada.id, server_item("ballista_kit", 1))
	server.game.give(ada.id, server_item("siege_bolt", 5))
	run(40)
	ada.request(Op.USE, ada.belongings.bag.find_custom(func(one: Item) -> bool: return one.def.key == "ballista_kit"))
	_put(bora, site + Vector3(8, 0, 8))
	run(40)
	check_eq([ada.engines.all.size(), bora.engines.all.size()], [1, 1], "araç iki ekranda da yok")
	var engine: SiegeEngine = server.game.engines.all.values()[0]
	check(ada.engines.all[engine.id].is_mine and not bora.engines.all[engine.id].is_mine, "sahiplik yanlış")
	_put(ada, engine.post())
	run(20)
	run(4, func(k: int) -> CombatInput: return command(Press.INTERACT if clients[k] == ada else 0, Vector2.ZERO, engine.base_yaw))
	run(20)
	check_eq(real(ada).crew, engine.id, "başına geçilmedi")
	check_eq(bora.shown[ada.id].crew, engine.id, "mürettebat karşı ekranda yok")
	engine.reload_ticks = 0
	run(6, func(k: int) -> CombatInput: return command(Press.LIGHT if clients[k] == ada else 0, Vector2.ZERO, engine.base_yaw))
	var was_seen := false
	for i in 40:
		run(1)
		was_seen = was_seen or bora.shots.values().any(func(shot: Projectile) -> bool: return shot.engine == 1)
	check(was_seen, "mermi karşı ekranda uçmadı")
	server.game.engines.leave(server.game, engine)
	_put(ada, site + Vector3(40, 0, 0))
	_put(bora, engine.position + Vector3(1.6, 0, 0))
	run(20)
	run(CombatRules.to_ticks(balance.num("engines.sabotage_s")) + 40, func(k: int) -> CombatInput:
		return command(Press.FINISH if clients[k] == bora else 0))
	check(engine.is_sabotaged and ada.engines.all[engine.id].is_sabotaged, "sabotaj sahibine görünmedi (9.64)")
	run(CombatRules.to_ticks(balance.num("engines.seize_s")) + 40, func(k: int) -> CombatInput:
		return command(Press.INTERACT if clients[k] == bora else 0))
	check(bora.engines.all[engine.id].is_mine and told[ada.id].has(Note.ENGINE_TAMPERED), "ele geçirme ulaşmadı")
