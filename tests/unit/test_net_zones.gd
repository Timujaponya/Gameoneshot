extends NetCase
## Aşama 5'in ölçütü: aynı partideki iki istemci dört risk bölgesinde vuruşur ve ölür; kayıp ve dost ateşi bölgeye göre
## değişir (B17 Risk bölgeleri, B4 Dost ateşi, B9 Ekipman kaybı). Hat gecikmeli ve kayıplıdır.

## RiskZones.KEYS sırasıyla açık ve yuvalardan uzak yerler.
const FIELDS: Array[Vector3] = [Vector3(-96, 0, 180), Vector3(170, 0, 90), Vector3(-110, 0, -110), Vector3(110, 0, -110)]


func test_loss_and_friendly_fire_differ_by_zone_for_two_clients() -> void:
	var damage: Array[float] = []
	var lost: Array[int] = []
	for zone in 4:
		start_server("red", true, RegionLayouts.Map.WORLD)
		server.game.creatures.spots.clear()
		server.game.creatures._spread.clear()
		for id: int in server.world.fighters.keys():
			server.world.remove_fighter(id)
		var one := add_client(100.0, 20.0, 2.0)
		var two := add_client(100.0, 20.0, 2.0)
		run(60)
		var at := FIELDS[zone]
		at.y = server.world.arena.base_height(at.x, at.z)
		server.world.reset_fighter(one.id, server.world.arena.push_out(at, 0.4, 1.8), 0.0)
		server.world.reset_fighter(two.id, server.world.arena.push_out(at + Vector3(0, 0, -1.4), 0.4, 1.8), PI)
		run(40)
		check_eq(one.risk.at(one.shown[one.id].position), zone, "istemcinin gördüğü bölge")
		var lowest := two.shown[two.id].health
		for i in 60:
			lowest = minf(lowest, two.shown[two.id].health)
			run(1, func(k: int) -> CombatInput: return command(Press.LIGHT if k == 0 and i < 4 else 0, Vector2.ZERO, 0.0 if k == 0 else PI))
		damage.append(two.world.defs[two.id].health - lowest)
		var worn := two.belongings.worn.filter(func(item: Item) -> bool: return item != null).size()
		server.game._queued.append(server.world.kill(two.id, one.id))
		run(40)
		lost.append(worn - two.belongings.worn.filter(func(item: Item) -> bool: return item != null).size())
	print("  dost ateşi hasarı: ", damage, "   düşen parça (4 parçadan): ", lost)
	check_eq(damage[0], 0.0, "yeşilde dost ateşi")
	check(damage[1] > 0.0 and damage[1] < damage[2] * 0.4, "sarı ile kırmızının dost ateşi ayrışmadı")
	check_near(damage[2], damage[3], "kırmızı ve siyah", 1.0)
	check(lost[0] < lost[2] and lost[2] < lost[3], "kayıp riskle artmadı")
	check_eq(lost[3], 4, "siyahta her şey düşer")
