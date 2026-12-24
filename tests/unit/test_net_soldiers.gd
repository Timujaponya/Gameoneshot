extends NetCase
## Maaşlı lonca askeri istemciyle, kötü hatta, ekranın kendi düğmeleriyle (B15).

const Op := GameWorld.Op
const Note := WorldPlayer.Note


func _put(client: MatchClient, at: Vector3) -> void:
	at.y = server.world.arena.ground_height(at + Vector3.UP * 2.0)
	real(client).position = at


func _press(rows: Control, text: String) -> void:
	tree.root.add_child(rows)
	var found := rows.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text.begins_with(text))
	check(not found.is_empty(), "düğme yok: " + text)
	if not found.is_empty():
		found[0].pressed.emit()
	rows.free()
	run(40)


func test_soldier_from_hiring_to_guard_duty_and_a_fight() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	var ada := add_client(100.0, 20.0, 2.0)
	var bora := add_client(100.0, 20.0, 2.0)
	run(90)
	var game := server.game
	for client: MatchClient in [ada, bora]:
		game.players[client.id].money = 2000
	var send := func(op: GameWorld.Op, amount: int, target: int, text: String) -> void: ada.request(op, -1, amount, target, text)
	var desk := game.layout.stations.find_custom(func(one: RegionLayout.Station) -> bool: return one.kind == "registry")
	_put(ada, game.layout.stations[desk].position + game.layout.stations[desk].facing * 1.6)
	run(20)
	ada.request(Op.FOUND_GUILD, -1, 0, 0, "Kül")
	ada.request(Op.GIVE_TO_GUILD, -1, 500)
	ada.request(Op.OPEN, -1, 0, desk)
	run(40)
	_press(GuildRows.new(ada.stall.view, {}, send, 500), "Asker tut")
	check_eq(game.soldiers.all.size(), 1, "tutulamadı")
	var one: Soldiers.Soldier = game.soldiers.all.values()[0]
	check_eq(ada.stall.view.soldiers.rows.size(), 1, "ekranda yok")
	# Yerleşimden uzak bir yere birlikte giderler.
	var field := _wilds(game)
	_put(ada, field)
	server.world.fighters[one.id].position = game.layout.arena.push_out(field + Vector3(1.2, 0, 0), BodyZones.RADIUS, BodyZones.HEIGHT)
	run(30)
	check(ada.shown.has(one.id), "asker görünmüyor")
	check_eq(ada.shown[one.id].master, ada.id, "komutan bildirilmedi")
	check_eq(ada.scene(1.8).defs[one.id].kind, FighterDef.KINDS.find("soldier"), "türü")
	var job := Interaction.for_interact(ada.shown[ada.id], ada.scene(1.8))
	check_eq([job.kind, job.target], [Interaction.Kind.SOLDIER, one.id], "E tuşu askeri bulmuyor")
	ada.request(Op.ORDER_SOLDIER, -1, 0, one.id)
	run(40)
	check(not one.is_following, "nöbete geçmedi")
	# Bora askere vurmuş sayılır: karşılığını alır.
	_put(bora, server.world.fighters[one.id].position + Vector3(0, 0, 1.5))
	var health := real(bora).health
	game._queued.append(CombatEvent.create(CombatEvent.Type.HIT, bora.id, real(bora).position, one.id))
	run(400)
	check(real(bora).health < health or real(bora).is_down(), "vurana karşılık vermedi")


## Her yerleşimden nöbet tutulacak kadar uzak düz bir yer.
func _wilds(game: GameWorld) -> Vector3:
	var far := float(balance.num("building.town_distance")) + 5.0
	var half := game.layout.arena.half_extent - 5.0
	for x in range(-int(half), int(half), 9):
		for z in range(-int(half), int(half), 9):
			var at := Vector3(x, 0, z)
			at.y = game.layout.arena.ground_height(at + Vector3.UP * 20.0)
			if not game.soldiers._in_town(game, at) and game.layout.arena.push_out(at, 1.5, BodyZones.HEIGHT).distance_to(at) < 0.1:
				return at
	return Vector3.ZERO
