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
	ada.request(Op.BOUNTY, -1, 100, bora.id)
	run(30)
	check(told[bora.id].has(Note.BOUNTY_ON_YOU), "hedefe haber gitmedi")
	check_eq(int(bora.stall.view.bounties[0].by[0]), ada.id, "hedef koyanı görür")
	server.world._lose_health(real(bora), 1000.0, ada.id, server.game._queued)
	server.game._queued.append(server.world.kill(bora.id, ada.id))
	run(30)
	check(told[ada.id].has(Note.BOUNTY_EARNED), "bounty ödenmedi")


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
