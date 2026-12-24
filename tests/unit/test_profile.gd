extends WorldCase
## B8 Tek karakter, B13 İtibar, 10.22: global profil yalnızca kozmetik, istatistik ve itibar taşır (V-120).

const DIR := "user://test/profiller"
const Op := GameWorld.Op

var profile := Accounts.digest_of("ada'nın profili".to_utf8_buffer())


func before_each() -> void:
	super()
	_erase()
	var player := world.players[A]
	player.profile = profile
	player.sheet = CharacterSheet.new()
	player.sheet.name = "Ada"
	world.profiles.store = ProfileStore.new(DIR)
	world.profiles.world_name = "bir"


func _erase() -> void:
	var folder := DIR.path_join(profile)
	if DirAccess.dir_exists_absolute(folder):
		for file_name in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file_name))


## Başka bir dünyanın aynı profile yazdığı.
func elsewhere(stats: Dictionary, complaints: Array = []) -> void:
	var full := {}
	for stat in Profiles.STATS:
		full[stat] = stats.get(stat, 0)
	ProfileStore.new(DIR).write(profile, "iki", {"stats": full, "upheld": complaints.size(), "complaints": complaints})
	world.profiles.forget(profile)


func wear(kind: Profiles.Kind, id: String) -> bool:
	return world.act(A, Op.WEAR_COSMETIC, -1, GameWorld.ANY_ITEM, Profiles.number_of(balance, kind, id), kind)


func test_stats_come_from_the_world() -> void:
	var player := world.players[A]
	player.practice = {"demirci": 3, "aşçı": 4}
	world.society.reputation.count(player.account, Reputation.Tally.DONE)
	var stats: Dictionary = world.profiles.entry(world, player).stats
	check_eq(stats.crafted, 7)
	check_eq(stats.done, 1)
	check_eq(stats.firsts, 0)
	for stat in Profiles.STATS:
		check(stats.has(stat), "istatistik: " + stat)
	check_eq(stats.size(), Profiles.STATS.size())


func test_cosmetic_opens_only_when_earned() -> void:
	check(not wear(Profiles.Kind.TITLE, "usta_eller"), "kazanılmadan takılmaz")
	world.players[A].practice = {"demirci": 100}
	check(wear(Profiles.Kind.TITLE, "usta_eller"), "kazanınca takılır")
	check_eq(world.players[A].sheet.worn[Profiles.Kind.TITLE], Profiles.number_of(balance, Profiles.Kind.TITLE, "usta_eller"))
	check(world.players[A].is_sheet_changed, "herkese yeniden tanıtılır")
	check(world.act(A, Op.WEAR_COSMETIC, -1, GameWorld.ANY_ITEM, 0, Profiles.Kind.TITLE), "çıkarılır")
	check_eq(world.players[A].sheet.worn[Profiles.Kind.TITLE], 0)
	check(not world.act(A, Op.WEAR_COSMETIC, -1, GameWorld.ANY_ITEM, 99, Profiles.Kind.TITLE), "olmayan numara")
	check(not world.act(A, Op.WEAR_COSMETIC, -1, GameWorld.ANY_ITEM, 1, 99), "olmayan tür")


func test_other_worlds_add_up_and_level_takes_the_highest() -> void:
	world.players[A].practice = {"demirci": 60}
	elsewhere({"crafted": 40, "level": 25})
	var totals := world.profiles.totals(world, world.players[A])
	check_eq(totals.crafted, 100)
	check_eq(totals.level, 25)
	check(wear(Profiles.Kind.TITLE, "usta_eller"), "iki dünyanın toplamı yeter")


func test_profile_carries_no_power() -> void:
	var player := world.players[A]
	elsewhere({"crafted": 500, "level": 40, "firsts": 9})
	var health := a.health
	var money := player.money
	var worn := a.gear.duplicate()
	check(wear(Profiles.Kind.CLOAK, "kehribar"), "renk takılır")
	world.sync_gear(A)
	check_eq(a.health, health)
	check_eq(a.gear, worn)
	check_eq(player.money, money)
	check_eq(player.growth.general_level(world.experience.book, player.chart.xp),
			world.players[B].growth.general_level(world.experience.book, world.players[B].chart.xp), "seviye taşınmaz")


func test_cosmetics_stay_readable_and_are_known() -> void:
	var darkest := 1.0
	for option: Array in balance.list("traits.cloak"):
		darkest = minf(darkest, Color(option[1]).get_luminance())
	var ids := {}
	var font: Font = load("res://assets/fonts/font_text.ttf")
	for one: Dictionary in balance.list("cosmetics.list"):
		check(one.kind in Profiles.KINDS, "tür: " + one.id)
		check(one.has("color") == (one.kind in ["cloak", "tent", "saddle"]), "renk: " + one.id)
		if one.kind == "emblem":
			check(font.has_char(one.glyph.unicode_at(0)), "yazı tipinde olmayan nişan: " + one.id)
		check(one.stat in Profiles.STATS, "istatistik: " + one.id)
		check(int(one.need) > 0, "bedava kozmetik yok: " + one.id)
		check(not ids.has(one.id), "yinelenen: " + one.id)
		ids[one.id] = true
		if one.kind == "cloak":
			check(Color(one.color).get_luminance() >= darkest, "karanlıkta saklanan renk olmaz: " + one.id)


func test_appearance_does_not_change_while_fighting() -> void:
	world.players[A].practice = {"demirci": 100}
	a.combat_ticks = 60
	check(not wear(Profiles.Kind.TITLE, "usta_eller"), "dövüşte olmaz")


func test_upheld_complaints_follow_the_profile_by_world() -> void:
	var reputation := world.society.reputation
	var one := Reputation.Complaint.new()
	one.accuser = "bora"
	one.accused = "ada"
	one.about = "Demir teslimi"
	one.day = 3
	one.state = Reputation.State.UPHELD
	reputation.add(one)
	world.profiles.publish(world)
	var rows := ProfileStore.new(DIR).read(profile)
	check_eq(int(rows.bir.upheld), 1)
	check_eq(rows.bir.complaints[0][1], "Demir teslimi")
	# Başka bir dünya bunu görür.
	var other := Profiles.new(balance)
	other.store = ProfileStore.new(DIR)
	other.world_name = "iki"
	check_eq(other.upheld_elsewhere(world.players[A]), 1)
	check_eq(world.profiles.upheld_elsewhere(world.players[A]), 0, "kendi dünyası iki kez sayılmaz")


func test_job_record_shows_complaints_from_other_worlds() -> void:
	elsewhere({}, [[1, "x"], [2, "y"]])
	var record: Array = world.society._profile(world, "ada")
	check_eq(record[4], 0)
	check_eq(record[5], 2)


func test_view_lists_worlds_and_open_cosmetics() -> void:
	elsewhere({"crafted": 100})
	var view := world.profiles.view(world, world.players[A])
	check_eq(view.worlds.size(), 2)
	check(view.open.has("usta_eller"), "açık olanlar")
	check(not view.open.has("yol_bilen"), "kazanılmayan kapalı")


func test_store_refuses_paths_and_broken_files() -> void:
	var store := ProfileStore.new(DIR)
	check(not store.write("../kacis", "bir", {}), "profil adı özet olmalı")
	check(not store.write(profile, "../kacis", {}), "dünya adı dosya adı olmalı")
	DirAccess.make_dir_recursive_absolute(DIR.path_join(profile))
	var file := FileAccess.open(DIR.path_join(profile).path_join("bozuk.json"), FileAccess.WRITE)
	file.store_string("{\"stats\": 3}")
	file.close()
	check_eq(store.read(profile), {})


func test_worn_cosmetics_and_profile_are_saved() -> void:
	var player := world.players[A]
	player.practice = {"demirci": 100}
	check(wear(Profiles.Kind.TITLE, "usta_eller"), "takılır")
	check(wear(Profiles.Kind.CLOAK, "kehribar"), "takılır")
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var loaded := GameWorld.new(balance, world.layout, "yellow", 1)
	WorldSave.apply(loaded, data, balance)
	var back := loaded.find_account("ada")
	check_eq(back.profile, profile)
	check_eq(back.sheet.worn, player.sheet.worn)
