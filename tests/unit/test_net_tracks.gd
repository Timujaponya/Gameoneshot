extends NetCase
## İzler, tırmanma, halat ve köprü ağ üzerinden (B16 10.7, 10.10).

const Op := GameWorld.Op


func before_each() -> void:
	super()
	start_server("yellow", false, RegionLayouts.Map.WORLD)


func _give(client: MatchClient, key: String) -> int:
	server.game.give(client.id, Item.create(ItemCatalog.shared(balance).by_key(key), 1.0, 1))
	run(8)
	return client.belongings.bag.find_custom(func(item: Item) -> bool: return item.def.key == key)


func _cliffs() -> Vector3:
	for place in server.game.layout.places:
		if place.name == "İkiz Kayalar":
			return Vector3(place.position.x, server.world.arena.base_height(place.position.x, place.position.z), place.position.z)
	return Vector3.ZERO


func test_only_what_the_tracker_can_see_is_sent() -> void:
	var ada := add_client()
	var can := add_client()
	run(20)
	var at := _cliffs() + Vector3(0, 0, 25)
	at.y = server.world.arena.base_height(at.x, at.z)
	real(can).position = at
	real(ada).position = at + Vector3(2, 0, 2)
	run(150, func(k: int) -> CombatInput: return still(ada) if k == 0 else command(0, Vector2(0, -1), 0.0))
	check(ada.prints.size() >= 2, "iz gelmedi: %d" % ada.prints.size())
	check(ada.prints.all(func(one: Tracks.Print) -> bool: return one.owner == 0), "izi bırakan belli oldu")
	real(ada).position = ada.world.arena.push_out(Vector3(-120, 0.5, 110), 0.4, 1.8)
	run(70)
	check(ada.prints.is_empty(), "uzaktaki iz ekranda kaldı")


## Halat istemcide de aynı kuralla işler: tahmin sunucuyla ayrışmaz.
func test_climbing_a_rope_is_predicted_over_a_bad_line() -> void:
	var ada := add_client(100.0, 20.0, 2.0)
	run(90)
	var at := _cliffs() + Vector3(-7, 0, 5.2)
	real(ada).position = at
	real(ada).yaw = 0.0
	run(60, func(_k: int) -> CombatInput: return command())
	ada.request(Op.USE, _give(ada, "rope"))
	run(60, func(_k: int) -> CombatInput: return command())
	check_eq([server.game.rigs.all.size(), ada.rigs.all.size()], [1, 1], "halat")
	var worst := 0.0
	for i in 400:
		run(1, func(_k: int) -> CombatInput: return command(Press.JUMP, Vector2(0, -1)))
		worst = maxf(worst, ada.correction.length())
		if real(ada).action != Action.CLIMB and real(ada).position.y > at.y + 6.0:
			break
	check_near(real(ada).position.y, at.y + 7.6, "tepe", 0.05)
	check(worst < 0.6, "tahmin saptı: %.2f" % worst)
