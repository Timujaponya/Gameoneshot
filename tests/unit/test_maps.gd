extends EconomyCase
## Harita çizme, kopyalama, satma, defter ve rota (B16 10.2-10.6).

const TOWER := 0
const NEST := 1


func furnish(layout: RegionLayout) -> void:
	super(layout)
	layout.key = "deneme"
	layout.add_place("Kule", Vector3(-60, 0, 30), 8.0)
	layout.add_place("Yuva", Vector3(60, 0, 30), 11.0)
	layout.add_camp("ghoul", Vector3(60, 0, 30), 2, 1.0)


func ask(id: int, op: GameWorld.Op, index: int = 0, amount: int = 0, target: int = 0, text: String = "") -> bool:
	return world.act(id, op, index, GameWorld.ANY_ITEM, amount, target, text)


## Oyuncuyu bu yerden geçirir; yalnızca haritası açılır.
func walk_past(id: int, at: Vector3) -> void:
	world.maps.walk(player(id), at)


func draw(id: int, parts: int = 0, slice: int = 0, title: String = "Kuzey yolu") -> MapSheet:
	var index := give(id, item("parchment"))
	if not ask(id, Op.DRAW_MAP, index, parts, slice, title):
		return null
	return bag(id).filter(func(one: Item) -> bool: return one.sheet != null)[-1].sheet


func known(cells: PackedByteArray) -> int:
	return cells.size() - cells.count(0)


func test_a_map_shows_what_its_author_knew_and_opens_nothing_for_the_reader() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	var sheet := draw(A)
	check_eq([sheet.title, sheet.author, sheet.places.get("Kule", 0)], ["Kuzey yolu", A, int(Chart.Stage.REACHED)], "içerik")
	check_eq([amount_of(A, "parchment"), amount_of(A, "map")], [0, 1], "parşömen harcanmadı")
	check_eq(known(sheet.cells), known(player(A).chart.cells), "çizilen kareler")
	var cells := player(B).chart.cells.duplicate()
	var stages := player(B).chart.stages.duplicate()
	var map: Item = bag(A)[0]
	bag(A).clear()
	give(B, map)
	check(ask(B, Op.READ_MAP, 0), "okunamadı")
	check(player(B).reading == sheet, "okunan")
	check_eq([player(B).chart.cells, player(B).chart.stages, player(B).chart.xp], [cells, stages, 0], "harita keşif kaydını açtı (10.2)")


func test_a_drawn_map_does_not_change_with_the_world_or_the_author() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	var sheet := draw(A)
	var before := sheet.write()
	walk_past(A, Vector3(60, 0, 30))
	ask(A, Op.MARK, 0, MapInk.pack(Vector2(3, 4)), 0x100, "yeni")
	world.climate.days += 3
	check_eq(sheet.write(), before, "çizilmiş harita kendiliğinden değişti (10.6)")
	check(known(player(A).chart.cells) > known(sheet.cells), "yazar yeni yer görmedi")


func test_copies_and_slices() -> void:
	setup("yellow")
	world.risk.slices = PackedInt32Array([1, 0, 2, 3])
	walk_past(A, Vector3(-60, 0, 30))
	walk_past(A, Vector3(60, 0, 30))
	var green := draw(A, 0, 1)
	check_eq([green.places.has("Kule"), green.places.has("Yuva")], [true, false], "yalnız yeşil bölge")
	check(draw(A, 0, 4) == null, "bilinmeyen bölge çizildi")
	check(was_told(A, Note.NOTHING_TO_DRAW), "neden söylenmedi")
	check_eq(amount_of(A, "parchment"), 1, "parşömen boşa gitti")
	var original := player(A).inventory.find_in_bag(func(one: Item) -> bool: return one.sheet == green)
	check(ask(A, Op.COPY_MAP, original), "kopyalanamadı")
	check_eq([amount_of(A, "map"), amount_of(A, "parchment")], [2, 0], "kopya")
	check(not ask(A, Op.COPY_MAP, original), "parşömensiz kopya")
	check(was_told(A, Note.NO_PARCHMENT), "parşömen uyarısı")
	a.combat_ticks = 60
	give(A, item("parchment"))
	check(not ask(A, Op.DRAW_MAP, player(A).inventory.bag.size() - 1), "dövüşürken çizildi")


func test_a_full_bag_loses_nothing() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	give(A, item_of("parchment", 2))
	while player(A).inventory.free_cell(item("map").def).x >= 0:
		player(A).inventory.take(item("map"), false)
	var maps := amount_of(A, "map")
	check(not ask(A, Op.DRAW_MAP, 0), "yersiz çizildi")
	check_eq([amount_of(A, "parchment"), amount_of(A, "map")], [2, maps], "eşya")


func test_only_open_marks_leave_the_journal() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	check(ask(A, Op.MARK, 0, MapInk.pack(Vector2(-60, 31)), MapInk.Icon.LOOT, "gizli yer"), "gizli işaret")
	check(ask(A, Op.MARK, 0, MapInk.pack(Vector2(-58, 28)), MapInk.Icon.DANGER | 0x100, "dikkat\nburası"), "açık işaret")
	ask(A, Op.DRAW_LINE, 0, 0, 0, "-60,30;-50,30;-40,28")
	ask(A, Op.SET_ROUTE, 0, 0, 0, "-60,30;0,30")
	var plain := draw(A)
	check_eq([plain.ink.marks.size(), plain.ink.lines.size(), plain.ink.route.size()], [0, 0, 0], "istenmeyen geçti")
	var full := draw(A, MapDesk.Part.MARKS | MapDesk.Part.LINES | MapDesk.Part.ROUTE)
	check_eq([full.ink.marks.size(), full.ink.lines.size(), full.ink.route.size()], [1, 1, 2], "paylaşılan")
	check_eq([full.ink.marks[0].text, full.ink.marks[0].at], ["dikkatburası", Vector2(-58, 28)], "açık işaret")
	check(ask(A, Op.SHARE_MARK, 0, 0, 1), "gizliyi açma")
	check_eq(draw(A, MapDesk.Part.MARKS).ink.marks.size(), 2, "açılan işaret")
	check(ask(A, Op.UNMARK, 0, 0, 1) and not ask(A, Op.UNMARK, 0, 0, 1), "silme")
	check(ask(A, Op.RUB_LINE) and not ask(A, Op.RUB_LINE), "çizgi silme")


func test_journal_refuses_nonsense() -> void:
	check(not ask(A, Op.MARK, 0, MapInk.pack(Vector2(500, 0)), 0, ""), "dünyanın dışı")
	check(not ask(A, Op.MARK, 0, MapInk.pack(Vector2.ZERO), 99, ""), "olmayan simge")
	for text: String in ["", "5,5", "1,2;x,3", "1,2;3", "1,2;900,3"]:
		check(not ask(A, Op.DRAW_LINE, 0, 0, 0, text), "bozuk çizgi: %s" % text)
	check(not ask(A, Op.SET_ROUTE, 0, 0, 0, ";".join(range(17).map(func(i: int) -> String: return "%d,0" % i))), "uzun rota")
	for i in MapInk.MAX_MARKS:
		ask(A, Op.MARK, 0, 0x80008000, 0, "")
	check(not ask(A, Op.MARK, 0, 0x80008000, 0, ""), "sınırsız işaret")
	check(was_told(A, Note.JOURNAL_FULL), "dolu defter söylenmedi")
	check(ask(A, Op.SET_ROUTE, 0, 0, 0, "4,4") and ask(A, Op.SET_ROUTE), "rota silme")


## 10.6: defter, görülmeyen değişikliği bilmez; ziyaret edince tarihiyle işler.
func test_sights_are_dated_and_change_only_when_visited() -> void:
	give(A, item("camp_kit"))
	place(A, Vector3(-40, 0, -40))
	check(ask(A, Op.USE, 0), "kamp kurulamadı")
	place(B, Vector3(-40, 0, -20))
	run(MapDesk.EVERY_TICKS)
	var ink := player(B).ink
	var camp: MapInk.Sight = ink.sights.values()[0]
	check_eq([camp.sort, camp.day, camp.is_quiet], [MapInk.Sort.CAMP, 0, false], "görülen kamp")
	place(B, Vector3(40, 0, -40))
	world.camps.all.clear()
	world.climate.days = 2
	run(MapDesk.EVERY_TICKS)
	check_eq([ink.sights.size(), camp.day], [1, 0], "uzaktaki değişiklik bilindi")
	place(B, Vector3(-40, 0, -30))
	run(MapDesk.EVERY_TICKS)
	check_eq(ink.sights.size(), 0, "ziyaret eden, kampın kalktığını görmedi")
	place(B, Vector3(30, 0, 30))
	b.party = -1
	run(MapDesk.EVERY_TICKS)
	check(ink.sights.values().any(func(s: MapInk.Sight) -> bool: return s.sort == MapInk.Sort.NEST and s.day == 2 and not s.is_quiet), "yuva")


func test_hearsay_never_hides_what_was_seen() -> void:
	var ink := MapInk.new()
	check(ink.note(MapInk.Sort.CAMP, Vector3.ZERO, 3, false), "ilk görüş")
	check(not ink.note(MapInk.Sort.CAMP, Vector3.ZERO, 2, true, true), "eski haber yeni görüşü ezdi")
	check(not ink.note(MapInk.Sort.CAMP, Vector3.ZERO, 3, true, true), "aynı günün haberi görüşü ezdi")
	check(ink.note(MapInk.Sort.CAMP, Vector3.ZERO, 5, true, true), "yeni haber")
	for i in MapInk.MAX_SIGHTS + 5:
		ink.note(MapInk.Sort.NEST, Vector3(i * 3, 0, 9), 6 + i, false)
	check_eq(ink.sights.size(), MapInk.MAX_SIGHTS, "sınır")
	check(not ink.sights.has(MapInk.key_of(MapInk.Sort.CAMP, Vector3.ZERO)), "en eski silinmedi")


func test_maps_are_sold_dropped_and_survive_a_restart() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	ask(A, Op.MARK, 0, MapInk.pack(Vector2(-60, 31)), 0x102, "ganimet")
	var sheet := draw(A, MapDesk.Part.MARKS)
	player(A).money = 50
	player(B).money = 500
	check(ask(A, Op.LIST, 0, 120, 1), "ilan")
	check(ask(B, Op.PURCHASE, 0, 120, world.economy.market.listings[0].id), "satın alma")
	run(seconds("market_rules.delivery_s") + 1)
	check(ask(B, Op.COLLECT), "teslim")
	check_eq(bag(B)[0].sheet.id, sheet.id, "satılan harita")
	world.risk.slices = PackedInt32Array([3])
	knock_down(B)
	run(1, command(), command(Press.FINISH))
	run(seconds("downed.give_up_s") + 2, command(), command(Press.FINISH))
	check(corpses().size() == 1 and corpses()[0].items.any(func(one: Item) -> bool: return one.sheet == sheet), "harita cesette değil (10.18)")
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world), "", false, true))
	var layout := world.layout
	world = GameWorld.new(balance, layout, "yellow", 5)
	WorldSave.apply(world, data, balance)
	world.add_player(A, "ada")
	var again: MapSheet = corpses()[0].items.filter(func(one: Item) -> bool: return one.sheet != null)[0].sheet
	check_eq([again.id, again.write()], [sheet.id, sheet.write()], "kayıttan dönen harita")
	check_eq([player(A).ink.marks.size(), player(A).ink.marks[0].text, player(A).ink.marks[0].is_open], [1, "ganimet", true], "kayıttan dönen defter")


func test_a_map_of_another_land_is_unreadable() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	draw(A).map = "başka"
	check(not ask(A, Op.READ_MAP, 0), "okundu")
	check(was_told(A, Note.FOREIGN_MAP), "neden söylenmedi")


func test_map_packets_round_trip() -> void:
	walk_past(A, Vector3(-60, 0, 30))
	ask(A, Op.MARK, 0, MapInk.pack(Vector2(-60, 31)), 0x102, "ağaç üstü")
	ask(A, Op.DRAW_LINE, 0, 0, 0, "-60,30;-50,30;-40,28")
	ask(A, Op.SET_ROUTE, 0, 0, 0, "-60,30;0,30")
	player(A).ink.note(MapInk.Sort.CAMP, Vector3(9, 0, 8), 4, true, true)
	var ink := NetCodec.read_ink(NetCodec.ink(player(A).ink))
	check_eq(ink.to_data(), player(A).ink.to_data(), "defter")
	var sheet := draw(A, 15)
	var cells := player(A).chart.cells.size()
	var packet := NetCodec.sheet(sheet, world.layout)
	var got := NetCodec.read_sheet(packet, world.layout, cells)
	check_eq([got.id, got.cells, got.places, got.ink.to_data()], [sheet.id, sheet.cells, sheet.places, sheet.ink.to_data()], "harita")
	for cut: int in [3, packet.size() / 2, packet.size() - 2]:
		check(NetCodec.read_sheet(packet.slice(0, cut), world.layout, cells) == null, "kesik harita okundu")
	check(NetCodec.read_ink(NetCodec.ink(player(A).ink).slice(0, 12)) == null, "kesik defter okundu")
	var held := NetCodec.read_belongings(NetCodec.belongings(player(A)), ItemCatalog.shared(balance)).bag[0]
	check_eq([held.sheet.id, held.sheet.title, held.sheet.author, held.sheet.share, held.sheet.cells.size()], [sheet.id, sheet.title, A, sheet.share, 0], "kapak")


## 10.3: bilinen yerde net; pusula, beceri ve odaklanma yanılmayı azaltır; karanlıkta pusulasız olan kaybolur.
func test_position_is_exact_only_near_known_places() -> void:
	var nav := Navigation.new(balance)
	var stages := PackedByteArray([Chart.Stage.REACHED, Chart.Stage.SEEN])
	var error := func(at: Vector3, level: int = 0, compass: bool = false, focus: bool = false, dark: float = 0.0) -> float:
		return nav.error_at(at, stages, world.layout, level, compass, focus, dark)
	check_eq(error.call(Vector3(-50, 0, 40)), 0.0, "ulaşılmış yerin yanı")
	var wild: float = error.call(Vector3(60, 0, 30))
	check(wild > 0.0, "yalnızca görülmüş yer net sayıldı")
	for better: float in [error.call(Vector3(60, 0, 30), 0, true), error.call(Vector3(60, 0, 30), 30), error.call(Vector3(60, 0, 30), 0, false, true)]:
		check(better < wild and better > 0.0, "yardımcı işe yaramadı: %s" % better)
	check_eq(error.call(Vector3(60, 0, 30), 0, false, false, 1.0), Navigation.LOST, "gece pusulasız")
	check(error.call(Vector3(60, 0, 30), 0, true, false, 1.0) > 0.0, "gece pusulayla")
	for x in range(-90, 90, 7):
		check(Navigation.rough(Vector3(x, 0, 13), 20.0).distance_to(Vector2(x, 13)) <= 20.01, "yanılma payı aşıldı")
	check_eq([Navigation.heading(Vector2.ZERO, Vector2(0, -5)), Navigation.heading(Vector2.ZERO, Vector2(5, 5))], ["kuzey", "güneydoğu"], "yön")


## 10.4: öneri yalnızca yürünmüş, yasalı ve yuvasız yerden geçer.
func test_suggested_route_uses_known_safe_ground() -> void:
	var nav := Navigation.new(balance)
	var chart := player(A).chart
	var from := Vector3(-80, 0, 30)
	var to := Vector3(85, 0, 30)
	var ask_route := func() -> PackedVector2Array: return nav.suggest(from, to, chart, world.maps.side, world.layout, world.risk)
	check_eq(ask_route.call().size(), 0, "bilinmeyen arazide rota")
	for x in range(-80, 86, 5):
		walk_past(A, Vector3(x, 0, 30))
	check_eq(ask_route.call().size(), 0, "yol yuvanın içinden geçti")
	for x in range(30, 86, 5):
		for z in range(30, 90, 10):
			walk_past(A, Vector3(x, 0, z))
	var route: PackedVector2Array = ask_route.call()
	check(route.size() >= 3 and route.size() <= MapInk.MAX_ROUTE, "rota %s" % route)
	check_eq(route[-1], Vector2(85, 30) if route.size() else Vector2.ZERO, "varış")
	for i in route.size() - 1:
		var close := Geometry2D.get_closest_point_to_segment(Vector2(60, 30), route[i], route[i + 1])
		check(close.distance_to(Vector2(60, 30)) > 14.0, "yuvaya sokuldu: %s" % close)
	world.risk.slices = PackedInt32Array([2])
	check_eq(ask_route.call().size(), 0, "yasasız bölgede güvenli yol")


func test_exploring_teaches_map_making() -> void:
	run(1)
	var general := player(A).growth.general
	place(A, Vector3(-60, 0, 30))
	run(Cartography.EVERY_TICKS + 2)
	var skill := world.experience.book.by_key("cartography")
	check(player(A).growth.xp[skill.index] > 0.0, "beceri gelişmedi (10.24)")
	check_eq(player(A).growth.general, general, "keşif genel XP'si iki kez sayıldı")
