extends TestCase
## Müzik (B20 Atmosfer, B17 Gizlilik, V-133): parçalar, hâle göre seçim, geçişler ve ses ayarı.

const ME := 1
const FOE := 2

var _box: MusicBox


func before_each() -> void:
	_box = MusicBox.new()
	tree.root.add_child(_box)
	_box.set_process(false)


func after_each() -> void:
	_box.queue_free()
	Settings.current = Settings.new()
	Settings.current.apply(tree.root)
	await tree.process_frame


func _run(seconds: float) -> void:
	for i in ceili(seconds * 10.0):
		_box._process(0.1)


func _hit(from: int, to: int) -> CombatEvent:
	return CombatEvent.create(CombatEvent.Type.HIT, from, Vector3.ZERO, to)


func _def(kind: String) -> FighterDef:
	var def := FighterDef.new()
	def.kind = FighterDef.KINDS.find(kind)
	return def


func _fighting(is_in_combat: bool = true) -> FighterState:
	var s := FighterState.new()
	s.combat_ticks = 100 if is_in_combat else 0
	return s


func test_every_piece_is_there_and_ready_to_play() -> void:
	for piece in MusicBox.PIECES:
		var stream := MusicBox._stream(piece)
		check(stream != null and stream.get_length() > 10.0, "%s yok" % piece)
		check_eq(stream.loop, piece in MusicBox.LOOPS, "%s döngüsü" % piece)
	for door in MusicBox.FIGHT_DOORS:
		check(door < MusicBox._stream(MusicMood.FIGHT).get_length() - 10.0, "dövüşün girişi parçanın dışında")
	for biome: String in Balance.keys("music.biomes"):
		check(StringName(Balance.text("music.biomes." + biome)) in MusicBox.PIECES, "%s biyomunun parçası yok" % biome)
	for list in ["music.bosses", "music.harmless"]:
		for kind: String in Balance.list(list):
			check(FighterDef.KINDS.has(kind), "%s diye bir tür yok" % kind)


func test_the_place_picks_the_piece() -> void:
	var layout := RegionLayouts.build(RegionLayouts.Map.ATLAS)
	var mood := MusicMood.new(Balance, layout)
	var noon := Climate.new(Balance)
	noon.day = 0.5
	var midnight := Climate.new(Balance)
	midnight.day = 0.0
	var town := layout.places[layout.places.find_custom(func(place: RegionLayout.Place) -> bool: return place.name == "Akçapınar")].position
	check_eq([mood.place_piece(town, noon), mood.place_piece(town, midnight)], [MusicMood.TOWN, MusicMood.TOWN], "kasaba")
	var open: RegionLayout.Lair = layout.lairs[layout.lairs.find_custom(func(lair: RegionLayout.Lair) -> bool: return not lair.is_closed())]
	check_eq(mood.place_piece(open.position, noon), MusicMood.DEEP, "açık zindan")
	var closed: RegionLayout.Lair = layout.lairs[layout.lairs.find_custom(func(lair: RegionLayout.Lair) -> bool: return lair.is_closed())]
	check_eq(mood.place_piece(closed.center, noon), MusicMood.DEEP, "kapalı zindan")
	check_eq(mood.place_piece(layout.rooms[0], noon), MusicMood.HOME, "Inner Domain")
	var seen: Dictionary[StringName, bool] = {}
	for x in range(-600, 601, 100):
		for z in range(-600, 601, 100):
			var at := Vector3(x, 0, z)
			var piece := mood.place_piece(at, noon)
			seen[piece] = true
			if piece not in [MusicMood.TOWN, MusicMood.DEEP]:
				check_eq(piece, StringName(Balance.text("music.biomes." + layout.biome_at(at))), "biyom")
				check_eq(mood.place_piece(at, midnight), MusicMood.NIGHT, "gece")
	check(seen.has(&"wild_green") and seen.size() >= 3, "yaban hep aynı: %s" % [seen.keys()])


func test_the_training_ground_needs_no_clock() -> void:
	var mood := MusicMood.new(Balance, RegionLayouts.training())
	check_eq(mood.piece_for(_fighting(false), null), MusicMood.NIGHT, "antrenman")


func test_only_blows_that_touch_the_player_start_the_fight() -> void:
	var mood := MusicMood.new(Balance, RegionLayouts.training())
	var defs: Dictionary[int, FighterDef] = {ME: _def("player"), FOE: _def("ghoul"), 3: _def("player"), 4: _def("deer"), 5: _def("warden")}
	mood.hear(_hit(FOE, 3), ME, defs)
	mood.hear(CombatEvent.create(CombatEvent.Type.SWING, FOE, Vector3.ZERO), ME, defs)
	mood.hear(_hit(ME, 4), ME, defs)
	check_eq(mood.piece_for(_fighting(), null), MusicMood.NIGHT, "başkasının dövüşü ya da av")
	# Görülmeyen saldırgan da dövüştür; vurulan bunu zaten bilir.
	mood.hear(_hit(99, ME), ME, defs)
	check_eq(mood.piece_for(_fighting(), null), MusicMood.FIGHT, "vuruldu")
	mood.hear(_hit(ME, 5), ME, defs)
	mood.hear(_hit(FOE, ME), ME, defs)
	check_eq(mood.piece_for(_fighting(), null), MusicMood.BOSS, "boss ağır basar")


func test_the_fight_ends_with_combat_or_a_fall() -> void:
	var mood := MusicMood.new(Balance, RegionLayouts.training())
	var defs: Dictionary[int, FighterDef] = {FOE: _def("ghoul")}
	mood.hear(_hit(FOE, ME), ME, defs)
	check_eq(mood.piece_for(_fighting(false), null), MusicMood.FIGHT, "olay durumdan önce geldi")
	for i in MusicMood.GRACE:
		mood.piece_for(_fighting(false), null)
	check_eq(mood.piece_for(_fighting(false), null), MusicMood.NIGHT, "dövüş bitti")
	mood.hear(_hit(FOE, ME), ME, defs)
	var down := _fighting()
	down.action = FighterState.Action.DOWN
	check_eq(mood.piece_for(down, null), MusicMood.NONE, "yerde")
	check_eq(mood.battle, MusicMood.NONE, "kalkınca eski dövüş sürüyor")


func test_a_fight_cuts_in_and_the_road_goes_on_where_it_stopped() -> void:
	_box.ask(&"night")
	_run(10.0)
	_box.ask(&"town")
	_run(Balance.num("music.settle") - 0.5)
	check_eq(_box.piece, &"night", "yer oturmadan değişti")
	_run(1.0 + Balance.num("music.first_rest"))
	check(_box.piece == &"town" and _box.is_playing(), "kasaba başlamadı")
	_run(4.0)
	check_near(_box._deck.loudness, 1.0, "tam ses", 0.001)
	_box.ask(&"fight")
	_box._process(0.1)
	check(_box.piece == &"fight" and _box.is_playing() and _box._fading.size() == 1, "dövüş hemen girmedi")
	check(_box._left_at.has(&"town"), "kaldığı yer unutuldu")
	_run(2.0)
	check(_box._fading.is_empty() and _box._deck.loudness == 1.0, "geçiş bitmedi")
	# Kısa ara dövüş müziğini kesmez.
	_box.ask(&"town")
	_run(Balance.num("music.linger.fight") - 0.5)
	_box.ask(&"fight")
	_run(5.0)
	check_eq(_box.piece, &"fight", "ara verince kesildi")
	_box.ask(&"town")
	_run(Balance.num("music.linger.fight") + Balance.num("music.first_rest") + 0.5)
	check(_box.piece == &"town" and _box.is_playing(), "yola dönülmedi")


func test_a_border_walked_back_and_forth_changes_nothing() -> void:
	_box.ask(&"town")
	_run(20.0)
	for i in 10:
		_box.ask(&"night")
		_run(1.0)
		_box.ask(&"town")
		_run(1.0)
	check(_box.piece == &"town" and _box._fading.is_empty(), "sınırda parça değişti")


func test_a_piece_about_to_change_does_not_start() -> void:
	_box.ask(&"town")
	_run(Balance.num("music.first_rest") - 0.5)
	_box.ask(&"night")
	_run(2.0)
	check(not _box.is_playing(), "bırakılan yerin parçası başladı")
	_run(Balance.num("music.settle") + Balance.num("music.first_rest"))
	check(_box.piece == &"night" and _box.is_playing(), "yeni yerin parçası başlamadı")


func test_a_finished_piece_leaves_a_long_silence() -> void:
	_box.ask(&"town")
	_run(20.0)
	_box._deck.player.finished.emit()
	check(not _box.is_playing() and _box._rest >= Balance.num_range("music.rest").x, "arada sessizlik yok")
	_run(Balance.num_range("music.rest").y + 1.0)
	check(_box.is_playing(), "yeniden başlamadı")


func test_a_fall_silences_the_music_and_mourns_once() -> void:
	_box.ask(&"fight")
	_run(2.0)
	_box.mourn()
	_run(2.0)
	check(not _box.is_playing() and _box._fading.is_empty() and _box._sting.playing, "ağıt yalnız değil")


func test_the_music_has_its_own_volume() -> void:
	Settings.current.change(&"music", 0.0, tree.root)
	var bus := AudioServer.get_bus_index(MusicBox.BUS)
	check(bus > 0 and AudioServer.is_bus_mute(bus), "müzik susmadı")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), "efektler de sustu")
	_box.ask(&"fight")
	_box._process(0.1)
	check_eq(_box._deck.player.bus, MusicBox.BUS, "ses yolu")
