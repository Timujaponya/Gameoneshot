class_name TrainingGround
extends CombatStage
## Antrenman alanı: savaş dünyasını sabit adımla ilerletir, oyuncuyu ve kuklayı bağlar. Sınıflar burada serbestçe denenir.

const PLAYER := 1
const DUMMY := 2
const PLAYER_START := Vector3(0, 0, 7)
const DUMMY_START := Vector3(0, 0, -1)
const PLAYER_RESET_TICKS := 180
const DUMMY_RESET_TICKS := 240
const MODES: Dictionary[StringName, DummyBrain.Mode] = {
	&"dummy_fight": DummyBrain.Mode.FIGHT, &"dummy_still": DummyBrain.Mode.STILL,
	&"dummy_guard": DummyBrain.Mode.GUARD, &"dummy_swing": DummyBrain.Mode.SWING,
}
const MODE_NAMES: Array[String] = ["[dummy_fight] Dövüş", "[dummy_still] Durur", "[dummy_guard] Bloklar", "[dummy_swing] Düzenli saldırır"]
## Denenebilen silahlar: [elde, yedekte].
const WEAPONS: Array[Array] = [["steel_sword", "hunting_bow"], ["warden_blade", "guard_sword"], ["throwing_axe", "branch"], ["light_crossbow", "heavy_crossbow"], ["rock", ""], ["", "steel_sword"]]

var rules: CombatRules
var world: CombatWorld
var brain: DummyBrain
var servants: Servants

var _down_ticks: Dictionary[int, int] = {}
var _telegraphs := Telegraphs.new()
var _weapons := 0
## Elden çıkan silah, bu kadar adım sonra geri gelir; antrenmanda yerden alınmaz.
var _rearm_ticks := 0


func _ready() -> void:
	super()
	player_id = PLAYER
	rules = CombatRules.load_from(Balance)
	var layout := RegionLayouts.training()
	world = CombatWorld.new(rules, layout.arena)
	world.arrows = ArrowTip.shared(Balance)
	servants = Servants.new(Balance, world)
	brain = DummyBrain.new(Balance, DUMMY_START)
	add_child(_telegraphs)
	_set_up_stage(layout)
	_add_fighter(PLAYER, "player", PLAYER_START, 0.0, FighterView.new())
	var dummy_view := FighterView.new()
	dummy_view.is_wooden = true
	dummy_view.outfit = FighterView.OUTFITS["dummy"]
	_add_fighter(DUMMY, "dummy", DUMMY_START, PI, dummy_view)
	choose(1, 0)
	_take_weapons(0)
	_camera.snap_to(PLAYER_START, 0.0)
	_show_mode()
	_hud.show_help(true)
	_grab_mouse()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if _hud.menu.visible:
		return
	if event.is_action_pressed(&"reset_training"):
		_reset(PLAYER)
		_reset(DUMMY)
	for action in MODES:
		if event.is_action_pressed(action):
			brain.set_mode(MODES[action])
			_show_mode()
	var me := world.fighters[PLAYER]
	var book := rules.book
	if event.is_action_pressed(&"next_class"):
		choose(me.path % (book.paths.size() - 1) + 1, 0)
	elif event.is_action_pressed(&"next_mastery"):
		choose(me.path, 0 if me.mastery != 0 else book.masteries.find_custom(func(m: AbilityBook.Mastery) -> bool:
			return m != null and m.path == me.path and m.ability != null))
	elif event.is_action_pressed(&"next_weapon"):
		_take_weapons((_weapons + 1) % WEAPONS.size())


func _physics_process(_delta: float) -> void:
	if _hud.menu.visible:
		# Yalnız başına çalışılan alan, menü açıkken durur.
		return
	var player := world.fighters[PLAYER]
	var dummy := world.fighters[DUMMY]
	var inputs: Dictionary[int, CombatInput] = {
		PLAYER: _controls.read(_camera.screen_yaw(), _camera.aim_yaw),
		DUMMY: brain.think(dummy, player),
	}
	servants.think(inputs)
	advance(inputs)
	for id: int in [PLAYER, DUMMY]:
		_down_ticks[id] = _down_ticks.get(id, 0) + 1 if world.fighters[id].is_down() else 0
		if _down_ticks[id] >= (PLAYER_RESET_TICKS if id == PLAYER else DUMMY_RESET_TICKS):
			_reset(id)


## Antrenmanda sınıf değiştirmek beklemeleri de sıfırlar.
func choose(path: int, mastery: int) -> void:
	var me := world.fighters[PLAYER]
	me.path = path
	me.mastery = mastery
	me.cooldowns.fill(0)
	me.essence = world.defs[PLAYER].essence
	_show_mode()


func _take_weapons(index: int) -> void:
	_weapons = index
	var gear := world.defs[PLAYER].gear.duplicate()
	var catalog := ItemCatalog.shared(Balance)
	gear[ItemDef.Slot.WEAPON] = catalog.by_key(WEAPONS[index][0]).id if WEAPONS[index][0] else 0
	gear[Inventory.SPARE] = catalog.by_key(WEAPONS[index][1]).id if WEAPONS[index][1] else 0
	world.change_def(PLAYER, FighterDef.for_gear(Balance, 0, gear))
	_match_views()


## Dünyayı bir adım ilerletir ve olayları görünüme dağıtır.
func advance(inputs: Dictionary[int, CombatInput]) -> void:
	_remember(world.fighters)
	var events := world.step(inputs)
	servants.after_step(events)
	for event in events:
		if event.type == CombatEvent.Type.SWAPPED:
			var gear := world.defs[event.source].gear.duplicate()
			var held := gear[ItemDef.Slot.WEAPON]
			gear[ItemDef.Slot.WEAPON] = gear[Inventory.SPARE]
			gear[Inventory.SPARE] = held
			world.change_def(event.source, FighterDef.for_gear(Balance, 0, gear))
		elif event.type == CombatEvent.Type.THROWN:
			var gear := world.defs[event.source].gear.duplicate()
			gear[ItemDef.Slot.WEAPON] = 0
			world.change_def(event.source, FighterDef.for_gear(Balance, 0, gear))
			_rearm_ticks = 90
	_rearm_ticks -= 1
	if _rearm_ticks == 0:
		_take_weapons(_weapons)
	world.spent_arrows.clear()
	world.landed_arrows.clear()
	_match_views()
	_play_events(events, world.fighters, world.defs)
	_play_footsteps(world.fighters[PLAYER])
	_play_music(world.fighters[PLAYER])


func _process(delta: float) -> void:
	_draw_fighters(world.fighters, world.defs, rules, delta)
	var is_friend := func(id: int) -> bool: return world.is_ally(PLAYER, id)
	_telegraphs.show_attacks(world.fighters, world.defs, rules, is_friend)
	_telegraphs.show_eruptions(world.fields, is_friend)
	_magic.show_magic(world.fighters, _views, rules, world.projectiles, world.fields, is_friend, delta)


## Çağrılar gelip gider, oyuncunun silahı değişir.
func _match_views() -> void:
	for id: int in _views.keys():
		if not world.fighters.has(id) or id == PLAYER and _views[id].def != world.defs[id]:
			_remove_view(id)
	for id in world.fighters:
		if not _views.has(id):
			_add_view(world.fighters[id], world.defs[id], FighterView.for_kind(world.defs[id].kind, Color(0.42, 0.2, 0.13)))


func _add_fighter(id: int, def_name: String, at: Vector3, yaw: float, view: FighterView) -> void:
	var def := FighterDef.load_from(Balance, def_name)
	_add_view(world.add_fighter(id, def, at, yaw), def, view)


func _reset(id: int) -> void:
	if id == PLAYER:
		world.reset_fighter(PLAYER, PLAYER_START, 0.0)
		_camera.snap_to(PLAYER_START, 0.0)
	else:
		world.reset_fighter(DUMMY, DUMMY_START, PI)
		brain.set_mode(brain.mode)
	_previous[id] = world.fighters[id].to_array()


func _show_mode() -> void:
	var me := world.fighters[PLAYER]
	var mastery := rules.book.mastery_of(me.mastery)
	_hud.show_mode("Kukla kipi: %s\n%s%s" % [MODE_NAMES[brain.mode], rules.book.path_of(me.path).name if me.path else "Sınıfsız",
			" / " + mastery.name if mastery else ""])
