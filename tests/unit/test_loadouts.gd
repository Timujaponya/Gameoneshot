extends WorldCase
## Kayıtlı dizilimler (9.13, 9.16) ve zanaat dönüm noktaları (B8).

const Op := GameWorld.Op
const Note := WorldPlayer.Note

var skills: SkillBook
var book: AbilityBook


func before_each() -> void:
	super()
	skills = SkillBook.shared(balance)
	book = world.combat.rules.book


func furnish(layout: RegionLayout) -> void:
	layout.add_station("terminal", "Terminal", Vector3(0, 0, 60), "Yerleşim")


func _growth() -> Growth:
	return world.players[A].growth


func _told(note: Note) -> int:
	return world.players[A].messages.filter(func(m: WorldPlayer.Message) -> bool: return m.note == note).size()


func _wield(weapon: String, spare: String) -> void:
	world.players[A].inventory.worn[ItemDef.Slot.WEAPON] = item_of(weapon) if weapon else null
	world.players[A].inventory.worn[Inventory.SPARE] = item_of(spare) if spare else null
	world.sync_gear(A)


func _worn() -> Array[String]:
	var keys: Array[String] = []
	for slot: int in [ItemDef.Slot.WEAPON, Inventory.SPARE]:
		var one := world.players[A].inventory.worn[slot]
		keys.append(one.def.key if one else "")
	return keys


## Bağ taşının yanı, yerleşim (9.16 şehirde hızlı).
func _go_to_town() -> void:
	place(A, Vector3(0, 0, 58))


## 0: ranger, marksman, yay ve kılıç. 1: warrior, kılıç ve kalkan.
func _save_two() -> void:
	_growth().path = book.paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == "ranger")
	_growth().mastery = book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool: return m != null and m.key == "marksman")
	_growth().xp[skills.by_key("ranger").index] = skills.xp_for(10)
	_wield("hunting_bow", "steel_sword")
	check(world.act(A, Op.SAVE_LOADOUT, 0, 0, 0, 0), "ilk kayıt")
	_growth().path = book.paths.find_custom(func(p: AbilityBook.Path) -> bool: return p != null and p.key == "warrior")
	_growth().mastery = 0
	_wield("guard_sword", "steel_sword")
	give(A, item_of("hunting_bow"))
	check(world.act(A, Op.SAVE_LOADOUT, 0, 0, 0, 1), "ikinci kayıt")


func test_loadout_changes_everything_at_once_in_town() -> void:
	_save_two()
	_go_to_town()
	check(world.act(A, Op.USE_LOADOUT, 0, 0, 0, 0), "uygulanmadı")
	check_eq([book.path_of(a.path).key, book.mastery_of(a.mastery).key], ["ranger", "marksman"], "yol")
	check_eq(_worn(), ["hunting_bow", "steel_sword"], "silahlar")
	check_eq(bag(A).filter(func(one: Item) -> bool: return one.def.key == "guard_sword").size(), 1, "eski silah çantada")
	check(world.act(A, Op.USE_LOADOUT, 0, 0, 0, 1), "geri dönülmedi")
	check_eq(_worn(), ["guard_sword", "steel_sword"], "eski silahlar")


func test_field_change_needs_time_and_fight_forbids_it() -> void:
	_save_two()
	place(A, Vector3(30, 0, 30))
	a.combat_ticks = 100
	check(not world.act(A, Op.USE_LOADOUT, 0, 0, 0, 0), "savaşta değişti")
	check_eq(_worn(), ["guard_sword", "steel_sword"], "savaşta silah değişti")
	a.combat_ticks = 0
	check(world.act(A, Op.USE_LOADOUT, 0, 0, 0, 0), "arazide başlamadı")
	check_eq(book.path_of(a.path).key, "warrior", "hazırlıksız değişti")
	run(seconds("growth.prepare_s") + 2)
	check_eq([book.path_of(a.path).key, book.mastery_of(a.mastery).key], ["ranger", "marksman"], "hazırlık bitmedi")


func test_loadout_cannot_open_a_closed_mastery_or_make_items() -> void:
	_save_two()
	_growth().xp[skills.by_key("ranger").index] = 0.0
	world.players[A].inventory.bag.clear()
	_go_to_town()
	var before := world.players[A].inventory.kg()
	check(not world.act(A, Op.USE_LOADOUT, 0, 0, 0, 0), "kapalı dal açıldı")
	check_eq(_told(Note.LOADOUT_MISSING), 1, "eksik silah söylenmedi")
	check_near(world.players[A].inventory.kg(), before, "eşya türedi", 0.001)


func test_same_two_weapons_only_trade_places() -> void:
	_save_two()
	_wield("steel_sword", "guard_sword")
	_go_to_town()
	check(world.act(A, Op.USE_LOADOUT, 0, 0, 0, 1), "uygulanmadı")
	check_eq(_worn(), ["guard_sword", "steel_sword"], "yer değişmedi")


func test_bad_slots_are_refused() -> void:
	_save_two()
	for index: int in [2, 3, -1, 4000000]:
		check(not world.act(A, Op.USE_LOADOUT, 0, 0, 0, index), "boş ya da olmayan yer %d" % index)
	check(not world.act(A, Op.SAVE_LOADOUT, 0, 0, 0, 3), "fazladan yer")


func test_milestones_reward_once() -> void:
	var smithing := skills.by_key("smithing")
	_growth().xp[smithing.index] = skills.xp_for(4)
	world.experience.crafted(world, A, "smithing")
	check_eq(_told(Note.MILESTONE), 0, "erken ödül")
	_growth().xp[smithing.index] = skills.xp_for(16)
	world.experience.crafted(world, A, "smithing")
	check_eq([_told(Note.MILESTONE), _growth().milestones[smithing.index]], [2, 2], "geçilen iki nokta")
	world.experience.crafted(world, A, "smithing")
	check_eq(_told(Note.MILESTONE), 2, "ödül yinelendi")
	check_eq(world.players[A].inventory.count_of(item_of("essence_shard").def), 2, "malzeme")


func test_reward_waits_at_the_terminal_when_the_bag_is_full() -> void:
	while world.players[A].inventory.take(item_of("bandage", 5), false):
		pass
	_growth().xp[skills.by_key("smithing").index] = skills.xp_for(6)
	world.experience.crafted(world, A, "smithing")
	check_eq(world.players[A].parcels.size(), 1, "teslimat")
	check_eq(world.players[A].parcels[0].town, "Yerleşim", "yer")


func test_loadouts_and_milestones_survive_save_and_wire() -> void:
	_save_two()
	_growth().milestones[skills.by_key("medicine").index] = 1
	_growth().xp[skills.by_key("medicine").index] = 900.0
	var sent: Growth = NetCodec.read_growth(NetCodec.growth(world.players[A], RecipeBook.shared(balance)), skills, RecipeBook.shared(balance))[0]
	var layout := world.layout
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var other := GameWorld.new(balance, layout, "red", 2)
	WorldSave.apply(other, data, balance)
	for growth: Growth in [sent, other.away["ada"].growth]:
		check_eq(growth.milestones[skills.by_key("medicine").index], 1, "dönüm noktası")
		var one := growth.loadouts[0]
		check_eq([one.path, one.mastery, one.weapon, one.spare], [_growth().loadouts[0].path, _growth().loadouts[0].mastery,
				item_of("hunting_bow").def.id, item_of("steel_sword").def.id], "dizilim")


func test_older_saves_still_open() -> void:
	_growth().xp[skills.by_key("medicine").index] = 900.0
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldSave.write(world)))
	var grown: Dictionary = data.players["ada"].growth
	grown.erase("loadouts")
	grown.skills["medicine"].resize(3)
	var other := GameWorld.new(balance, world.layout, "red", 2)
	WorldSave.apply(other, data, balance)
	check_eq(other.away["ada"].growth.xp[skills.by_key("medicine").index], 900.0, "eski kayıt")
