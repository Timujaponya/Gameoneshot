extends WorldCase
## Keşif haritası (B16 10.1, 10.11, 10.18, 10.20-10.24).

const RUIN := 0
const TOWER := 1
const SHRINE := 2


func furnish(layout: RegionLayout) -> void:
	layout.add_place("Yıkıntı", Vector3(-60, 0, -60), 10.0)
	layout.hide_secret(Vector3(-60, 0, -53), "Güneyde")
	layout.add_place("Kule", Vector3(-60, 0, 60), 8.0)
	layout.places[-1].is_lookout = true
	layout.add_place("Tapınak", Vector3(80, 0, -80), 6.0)


func chart(id: int = A) -> Chart:
	return world.players[id].chart


func cell(at: Vector3) -> int:
	return chart().cells[int((at.x + 100) / 10) + int((at.z + 100) / 10) * world.maps.side]


func research(at: Vector3, ticks: int = -1) -> void:
	place(A, at)
	run(Cartography.EVERY_TICKS + 1)
	run((seconds("exploration.research_s") if ticks < 0 else ticks) + 1, command(Press.INTERACT))
	run(1)


func test_map_opens_only_where_the_player_walks() -> void:
	run(Cartography.EVERY_TICKS)
	check_eq(cell(Vector3.ZERO), Chart.Cell.WALKED, "bulunduğu yer")
	check_eq(cell(Vector3(-60, 0, -60)), Chart.Cell.UNKNOWN, "gidilmeyen yer")
	check_eq(chart().stages[SHRINE], Chart.Stage.UNKNOWN, "uzak yer bilindi")


func test_places_go_from_seen_to_reached_to_researched_to_secret() -> void:
	place(A, Vector3(-60, 0, -20))
	run(Cartography.EVERY_TICKS)
	check_eq(chart().stages[RUIN], Chart.Stage.SEEN, "uzaktan")
	check_eq(chart().xp, 0, "bakmak XP verdi")
	research(Vector3(-60, 0, -62), 10)
	check_eq(chart().stages[RUIN], Chart.Stage.REACHED, "yarım kalan araştırma")
	research(Vector3(-60, 0, -62))
	check_eq(chart().stages[RUIN], Chart.Stage.RESEARCHED, "araştırınca")
	research(Vector3(-60, 0, -62))
	check_eq(chart().stages[RUIN], Chart.Stage.RESEARCHED, "sır yerinden uzakta bulundu")
	research(Vector3(-60, 0, -53))
	check_eq(chart().stages[RUIN], Chart.Stage.SECRET, "sır")


func test_each_stage_pays_once() -> void:
	research(Vector3(80, 0, -80))
	var xp := chart().xp
	check(xp > 0, "keşif XP vermedi")
	place(A, Vector3.ZERO)
	run(20)
	research(Vector3(80, 0, -80))
	check_eq(chart().xp, xp, "tekrar ziyaret XP verdi (10.24)")


func test_lookout_shows_land_but_does_not_count_as_discovery() -> void:
	research(Vector3(-60, 0, 64))
	check_eq(cell(Vector3(-5, 0, 5)), Chart.Cell.FAR, "kuleden görünen arazi")
	check_eq(chart().stages[RUIN], Chart.Stage.SEEN, "kuleden bakınca")
	check(not world.maps.firsts.has(RUIN), "uzaktan bakış ilk keşif sayıldı (10.23)")
	check(world.maps.firsts.has(TOWER), "araştırılan kule ilk keşif sayılmadı")


func test_only_nearby_party_shares_the_research() -> void:
	world.combat.fighters[A].party = 1
	world.combat.fighters[B].party = 1
	place(B, Vector3(-63, 0, -60))
	research(Vector3(-60, 0, -62))
	check_eq(chart(B).stages[RUIN], Chart.Stage.RESEARCHED, "yanındaki parti üyesi")
	check_eq(world.maps.firsts[RUIN].accounts.size(), 2, "ilk keşif ekibe yazılmadı")
	place(B, Vector3.ZERO)
	research(Vector3(80, 0, -80))
	check(chart(B).stages[SHRINE] < Chart.Stage.REACHED, "uzaktaki üye keşif kazandı (10.21)")


func test_strangers_do_not_share_and_first_stays_first() -> void:
	place(B, Vector3(-63, 0, -60))
	research(Vector3(-60, 0, -62))
	check_eq(chart(B).stages[RUIN], Chart.Stage.REACHED, "yabancı araştırmadan yararlandı")
	run(seconds("exploration.research_s") + 1, command(), command(Press.INTERACT, Vector2.ZERO, PI))
	check_eq(chart(B).stages[RUIN], Chart.Stage.RESEARCHED, "ikinci araştıran")
	check_eq(world.maps.firsts[RUIN].accounts, ["ada"] as Array[String], "ilk keşif değişti")


func test_death_and_restart_keep_the_memory() -> void:
	research(Vector3(-60, 0, -62))
	var xp := chart().xp
	knock_down(A)
	run(1, command(Press.FINISH))
	run(seconds("downed.give_up_s") + seconds("downed.respawn_s") + 5, command(Press.FINISH))
	check_eq([chart().stages[RUIN], chart().xp], [Chart.Stage.RESEARCHED, xp], "ölüm keşfi sildi (10.18)")
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var before := chart().cells.duplicate()
	setup("yellow")
	for id: int in world.players.keys():
		world.players.erase(id)
		world.combat.remove_fighter(id)
	WorldSave.apply(world, data, balance)
	world.add_player(A, "ada")
	check_eq([chart().stages[RUIN], chart().xp, chart().cells], [int(Chart.Stage.RESEARCHED), xp, before], "kayıttan dönen keşif")
	check_eq(world.maps.firsts[RUIN].accounts, ["ada"] as Array[String], "ilk keşif kaydı")


func test_chart_crosses_the_network() -> void:
	research(Vector3(-60, 0, -62))
	var player := world.players[A]
	var size := player.chart.cells.size()
	var cells: PackedByteArray = []
	cells.resize(size)
	for part in NetCodec.chart_parts(player.chart.cells):
		var got := NetCodec.read_chart_part(NetCodec.chart_part(player.chart.cells, part), size)
		for i in got[1].size():
			cells[got[0] + i] = got[1][i]
	check(cells == player.chart.cells, "parça parça gelen harita")
	player.chart.news.clear()
	var whole := NetCodec.read_chart(NetCodec.chart(player, world.maps), size, 3)
	check_eq([whole.stages[RUIN], whole.firsts[RUIN], whole.xp], [int(Chart.Stage.RESEARCHED), 2, player.chart.xp], "yer bilgisi")
	player.chart.news = [7]
	var change := NetCodec.read_chart(NetCodec.chart(player, world.maps), size, 3)
	check_eq(Array(change.changes), [7, player.chart.cells[7]], "değişen kare")
	check(player.chart.news.is_empty(), "gönderilen kare sırada kaldı")
	player.chart.news = range(NetCodec.MAX_CELLS + 5)
	NetCodec.chart(player, world.maps)
	check_eq(player.chart.news.size(), 5, "çok kare tek pakete dolduruldu")
	check(NetCodec.read_chart(NetCodec.chart(player, world.maps).slice(0, 9), size, 3) == null, "kesik paket okundu")
	var part := NetCodec.chart_part(player.chart.cells, 0)
	check(NetCodec.read_chart_part(part.slice(0, 3), size).is_empty(), "boş parça okundu")
	check(NetCodec.read_chart_part(PackedByteArray([part[0], 255, 255]) + part.slice(3), size).is_empty(), "haritanın dışındaki parça okundu")


## 2,5 km'lik haritanın tamamı açılmış olsa da hiçbir ileti tek pakete sığmayacak kadar büyümez (docs/WORLD.md D.2).
func test_the_big_chart_goes_in_small_packets() -> void:
	world = GameWorld.new(balance, AtlasLayout.build(), "yellow", 1)
	var chart := world.maps.new_chart()
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in chart.cells.size():
		chart.cells[i] = random.randi_range(1, 2)
	var largest := 0
	for part in NetCodec.chart_parts(chart.cells):
		largest = maxi(largest, NetCodec.chart_part(chart.cells, part).size())
	check(largest > 0 and largest < 9000, "en büyük parça %d bayt" % largest)


func test_every_world_place_can_be_researched() -> void:
	var layout := RegionLayouts.world()
	for place in layout.places:
		if place.has_secret:
			check(layout.arena.push_out(place.secret, 0.45, 1.8).distance_to(place.secret) < 0.01, "%s sırrı engelin içinde" % place.name)
			check(layout.station_near(place.secret, 4.0) < 0, "%s sırrı iş yerinin dibinde" % place.name)
	check(layout.places.any(func(p: RegionLayout.Place) -> bool: return p.is_lookout), "gözlem yeri yok")
