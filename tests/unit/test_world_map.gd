extends TestCase
## Dört bölgeli dünya (B17): dilimler, yerleşimler, her bölgede farklı kayıp, dost ateşi, ödül ve yaratık gücü.

const Press := CombatInput.Press
const Type := CombatEvent.Type
const CREATURES: Array[String] = ["starved_ghoul", "ghoul", "frost_ghoul", "ash_ghoul"]

static var _shared: RegionLayout

var balance: Node
var layout: RegionLayout


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	if _shared == null:
		_shared = RegionLayouts.build(RegionLayouts.Map.WORLD)
	layout = _shared


func _zone(at: Vector3) -> String:
	return RiskZones.KEYS[RiskZones.slice_at(layout.slices, at)]


## Bölgenin açık bir yeri.
func _open_spot(zone: int) -> Vector3:
	var random := RandomNumberGenerator.new()
	random.seed = 5 + zone
	while true:
		var at := Vector3(random.randf_range(-200, 200), 0, random.randf_range(-200, 200))
		at.y = layout.arena.base_height(at.x, at.z)
		if RiskZones.slice_at(layout.slices, at) == zone and layout.arena.push_out(at, 3.0, 2.0).distance_to(at) < 0.01 \
				and layout.camps.all(func(camp: RegionLayout.Camp) -> bool: return camp.spots[0].distance_to(at) > 45.0):
			return at
	return Vector3.ZERO


func test_zones_are_slices_and_green_faces_black() -> void:
	for far: float in [5.0, 60.0, 230.0]:
		check_eq([_zone(Vector3(-far, 0, far)), _zone(Vector3(far, 0, far)), _zone(Vector3(-far, 0, -far)), _zone(Vector3(far, 0, -far))],
				["green", "yellow", "red", "black"], "%d m uzakta" % far)


func test_both_sides_build_the_same_world() -> void:
	var other := RegionLayouts.world()
	check_eq([other.arena.boxes.size(), other.sites.size()], [layout.arena.boxes.size(), layout.sites.size()], "sayılar")
	for i in layout.arena.boxes.size():
		check(other.arena.boxes[i].center == layout.arena.boxes[i].center, "engel %d" % i)


func test_places_are_open_and_slopes_walkable() -> void:
	var spots: Array[Vector3] = []
	for point in layout.bind_points:
		for spawn in point.spawns:
			spots.append(spawn.origin)
	for camp in layout.camps:
		spots.append_array(camp.spots)
	for site in layout.sites:
		spots.append(site.position)
	for spot in spots:
		check(layout.arena.push_out(spot, 0.4, 2.5).distance_to(spot) < 0.01, "engelin içinde: %s" % spot)
	var steepest := 0.0
	for x in range(-238, 238, 3):
		for z in range(-238, 238, 3):
			var here := layout.arena.base_height(x, z)
			steepest = maxf(steepest, maxf(absf(layout.arena.base_height(x + 1, z) - here), absf(layout.arena.base_height(x, z + 1) - here)))
	check(steepest < 0.65, "en dik eğim %f" % steepest)


func test_settlements_follow_the_zone() -> void:
	# B17 Harita iskeleti: yeşilde ana şehir, sarıda kasabalar, kırmızıda karakol, siyahta yerleşim yok.
	var terminals: Dictionary[String, int] = {}
	for station in layout.stations:
		if station.kind == "terminal":
			terminals[_zone(station.position)] = terminals.get(_zone(station.position), 0) + 1
	check_eq([terminals.get("green", 0), terminals.get("yellow", 0), terminals.get("red", 0), terminals.get("black", 0)], [1, 2, 0, 0], "terminal")
	check_eq(_zone(layout.bind_points[0].position), "green", "yeni oyuncunun yeri")
	check(not layout.bind_points.any(func(p: RegionLayout.BindPoint) -> bool: return _zone(p.position) == "black"), "siyahta ruh bağı var")
	var biomes: Dictionary[String, bool] = {}
	for biome in layout.biomes:
		biomes[biome.kind] = true
	check_eq(biomes.size(), 5, "biyom sayısı (B17)")


func test_creatures_grow_stronger_with_risk() -> void:
	for camp in layout.camps:
		if camp.creature.ends_with("ghoul"):
			check_eq(camp.creature, CREATURES[RiskZones.KEYS.find(_zone(camp.spots[0]))], "yuvanın yaratığı")
	var health := 0.0
	var damage := 0.0
	for creature in CREATURES:
		var def := FighterDef.load_from(balance, creature)
		check(def.health > health and def.attacks[0].damage > damage, "%s öncekinden güçsüz" % creature)
		health = def.health
		damage = def.attacks[0].damage


func test_loot_grows_with_risk() -> void:
	var previous := 0.0
	for creature in CREATURES:
		var random := RandomNumberGenerator.new()
		random.seed = 9
		var def := FighterDef.load_from(balance, creature)
		var total := 0.0
		for i in 400:
			for item in LootRules.roll(balance, balance.text("creatures.%s.pool" % creature), def, [0.0, 0.0, 0.0, 0.0], random):
				total += Worth.of(item, balance)
		check(total > previous * 1.2, "%s ödülü artmadı: %.0f, %.0f" % [creature, total, previous])
		previous = total


## Aşama ölçütü: aynı dünyada, aynı iki oyuncuyla her bölgenin dost ateşi ve kaybı farklıdır.
func test_each_zone_has_its_own_friendly_fire_and_loss() -> void:
	var shares: Array[float] = []
	var lost: Array[Vector2i] = []
	var full := 0.0
	for zone in RiskZones.KEYS.size():
		var at := _open_spot(zone)
		var most := Vector2i(99, 0)
		var damage := 0.0
		for number in 10:
			var game := GameWorld.new(balance, layout, "green", number)
			var a := game.add_player(1, "ada")
			var b := game.add_player(2, "bora")
			a.party = 1
			b.party = 1 if number > 0 else 2
			for id: int in [1, 2]:
				var place := at + Vector3(0, 0, 0.0 if id == 1 else -1.4)
				place.y = layout.arena.base_height(place.x, place.z)
				game.combat.reset_fighter(id, place, 0.0 if id == 1 else PI)
			var swing := CombatInput.new()
			swing.buttons = Press.LIGHT
			var guard := CombatInput.new()
			guard.aim_yaw = PI
			if number < 2:
				for i in 40:
					for event in game.step({1: swing, 2: guard}):
						if event.type == Type.HIT:
							if number == 0:
								full = event.damage
							else:
								damage = event.damage
			game.combat._lose_health(b, 1000.0, -1, [])
			b.blood_ticks = 1
			game.step({1: CombatInput.new()})
			var corpse: WorldObject = game.objects.all.values().filter(
					func(one: WorldObject) -> bool: return one.kind == WorldObject.Kind.CORPSE)[0]
			most = Vector2i(mini(most.x, corpse.items.size()), maxi(most.y, corpse.items.size()))
			check(a.health > 0.0, "vuran öldü")
		shares.append(damage / full)
		lost.append(most)
	print("         dost ateşi %s, dört parçadan kayıp %s" % [shares, lost])
	for zone in RiskZones.KEYS.size():
		check_near(shares[zone], balance.num("friendly_fire." + RiskZones.KEYS[zone]), RiskZones.KEYS[zone] + " dost ateşi", 0.01)
	check_eq(lost[0], Vector2i(1, 1), "yeşil kayıp")
	check(lost[1].x >= 1 and lost[1].y == 2, "sarı kayıp %s" % lost[1])
	check(lost[2].x >= 2 and lost[2].y == 3, "kırmızı kayıp %s" % lost[2])
	check_eq(lost[3], Vector2i(4, 4), "siyah kayıp")


func test_veins_reopen_in_their_own_zone() -> void:
	var game := GameWorld.new(balance, layout, "green", 4)
	var count := func(zone: int) -> int:
		return game.nodes.active.keys().filter(func(site: int) -> bool: return game.risk.at(layout.sites[site].position) == zone).size()
	var before: Array = range(4).map(count)
	for site: int in game.nodes.active.keys():
		if game.risk.at(layout.sites[site].position) == 3:
			game.nodes.active[site].left = 1
			game.nodes.take(site, 0)
	check_eq(count.call(3), 0, "siyah tükenmedi")
	game.nodes.step(60 * 1000, [])
	check_eq(range(4).map(count), before, "bölge başına açık damar")
	check(layout.sites.any(func(s: RegionLayout.Site) -> bool: return s.kind == "essence"), "öz yatağı yok")


func test_towns_have_their_own_merchant_and_terminal() -> void:
	var game := GameWorld.new(balance, layout, "green", 4)
	game.add_player(1, "ada")
	check_eq(game.economy.merchants.size(), 3, "tüccar sayısı")
	var terminals: Array = range(layout.stations.size()).filter(func(i: int) -> bool: return layout.stations[i].kind == "terminal")
	var visit := func(station: int) -> void:
		game.combat.fighters[1].position = layout.stations[station].position
	game.players[1].money = 100
	game.players[1].inventory.take(Item.create(ItemCatalog.shared(balance).by_key("wood"), 1.0, 5), false)
	visit.call(terminals[0])
	check(game.act(1, GameWorld.Op.LIST, 0, 0, 20, 5), "ilan")
	visit.call(terminals[1])
	check(game.act(1, GameWorld.Op.WITHDRAW, 0, 0, 0, game.economy.market.listings[0].id), "geri çekme")
	check(not game.act(1, GameWorld.Op.COLLECT), "eşya başka şehre ışınlandı")
	visit.call(terminals[0])
	check(game.act(1, GameWorld.Op.COLLECT), "konduğu şehirde alınamadı")
	var merchants := game.economy.merchants.values()
	merchants[0].buy(Item.create(ItemCatalog.shared(balance).by_key("wood")), 30, 0)
	check(merchants[0].price_of("wood", 1) < merchants[1].price_of("wood", 1), "fiyat şehre göre değişmedi (4.1-1)")


## Eski kayıt yalnız vadiyi bilir: oyuncu eşyasıyla gelir, yere bağlı olanlar yeniden kurulur.
func test_vale_save_opens_in_the_world() -> void:
	var old := GameWorld.new(balance, RegionLayouts.vale(), "yellow", 1)
	old.add_player(1, "ada")
	old.players[1].money = 77
	old.players[1].bound = 1
	old.players[1].inventory.take(Item.create(ItemCatalog.shared(balance).by_key("wood"), 1.0, 5), false)
	old.economy.merchants.values()[0].budget = 111
	var data := WorldSave.write(old)
	data.erase("map")
	data["merchant"] = data.merchants["Külkapı"]
	data.erase("merchants")
	data = JSON.parse_string(JSON.stringify(data))
	var game := GameWorld.new(balance, layout, "green", 2)
	WorldSave.apply(game, data, balance)
	var s := game.add_player(3, "ada")
	check_eq([game.players[3].money, game.players[3].bound, game.players[3].inventory.bag.size()], [77, 0, 1], "oyuncu")
	check(s.position.distance_to(layout.bind_points[0].position) < 5.0, "ana şehirde başlamadı")


## Yeşilden siyaha yükleme olmadan yürünür (B17 Kesintisiz dünya) ve adım, 60 Hz bütçesine sığar.
func test_walk_across_the_world_within_budget() -> void:
	var game := GameWorld.new(balance, layout, "green", 2)
	var s := game.add_player(1)
	s.position = Vector3(-30, layout.arena.base_height(-30, 14), 14)
	var steering := Steering.new()
	var zones: Dictionary[int, bool] = {}
	var started := Time.get_ticks_usec()
	var ticks := 0
	while ticks < 60 * 40 and s.position.x < 34.0:
		var input := CombatInput.new()
		steering.walk(input, s, Vector3(36, 0, -20), 0.5, 1.0, layout.arena)
		s.health = 100.0
		game.step({1: input})
		zones[game.risk.at(s.position)] = true
		ticks += 1
	var cost := (Time.get_ticks_usec() - started) / 1000.0 / ticks
	print("         %d adım, adım başına %.2f ms" % [ticks, cost])
	check(zones.has(0) and zones.has(3), "geçilen bölgeler %s, son yer %s" % [zones.keys(), s.position])
	check(cost < 12.0, "adım %.1f ms" % cost)
