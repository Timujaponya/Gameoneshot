extends Node3D
## Savaşçı görünümlerinin yükünü ölçer: bir karede görünüm başına betik süresi ve çizim çağrısı.
##   godot --headless --path . res://tests/view_bench.tscn -- --count=64 --frames=300
## Çizim çağrısı için ekran gerekir: xvfb-run -a godot --path . --resolution 320x180 res://tests/view_bench.tscn

const KINDS: Array[String] = ["player", "ghoul", "player", "wraith", "player", "starved_ghoul", "raider", "hound"]
const Action := FighterState.Action

var _views: Array[FighterView] = []
var _states: Array[FighterState] = []
var _defs: Array[FighterDef] = []
var _rules: CombatRules


func _ready() -> void:
	var count := 64
	var frames := 300
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			count = argument.get_slice("=", 1).to_int()
		elif argument.begins_with("--frames="):
			frames = argument.get_slice("=", 1).to_int()
	_rules = CombatRules.load_from(Balance)
	var eye := Camera3D.new()
	add_child(eye)
	eye.look_at_from_position(Vector3(0, 14, 16), Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	add_child(sun)
	for i in count:
		var def := FighterDef.load_from(Balance, KINDS[i % KINDS.size()])
		var view := FighterView.for_kind(def.kind, Color(0.42, 0.2, 0.13))
		add_child(view)
		view.setup(def)
		var s := FighterState.new()
		s.id = i + 1
		s.kind = def.kind
		s.gear = def.gear.duplicate()
		s.health = def.health * (0.3 + 0.7 * (i % 5) / 4.0)
		s.position = Vector3(i % 10 - 4.5, 0, i / 10 - 3.0) * 1.8
		_views.append(view)
		_states.append(s)
		_defs.append(def)
	await get_tree().process_frame
	var spent := 0
	for frame in frames:
		for i in count:
			_advance(i, frame + i * 7)
		var before := _snapshot()
		var start := Time.get_ticks_usec()
		for i in count:
			_views[i].show_state(before[i], _states[i], _defs[i], _rules, 1.0, 1.0 / 60.0)
		spent += Time.get_ticks_usec() - start
		if frame % 30 == 0:
			await get_tree().process_frame
	print("görünüm: %d savaşçı, kare başına %.2f ms, savaşçı başına %.1f µs" % [count, spent / 1000.0 / frames, float(spent) / frames / count])
	if DisplayServer.get_name() != "headless":
		for i in 5:
			await get_tree().process_frame
		var screen := get_viewport().get_viewport_rid()
		for type: Array in [["görünen", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["gölge", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
			print("%s: çizim çağrısı %d, üçgen %d" % [type[0],
					RenderingServer.viewport_get_render_info(screen, type[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(screen, type[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


func _snapshot() -> Array[Array]:
	var before: Array[Array] = []
	for s in _states:
		before.append(s.to_array())
	return before


## Savaş kalabalığı gibi: yürür, vurur, savunur, sendeler, düşer.
func _advance(i: int, at: int) -> void:
	var s := _states[i]
	var phase := (at / 60) % 6
	var tick := at % 60
	s.velocity = Vector3(0, 0, -5.8 if phase == 1 else -3.4) if phase < 2 else Vector3.ZERO
	s.sprinting = phase == 1
	s.action = [Action.FREE, Action.FREE, Action.ATTACK, Action.BLOCK, Action.STAGGER, Action.DOWN][phase]
	s.attack_index = 0 if s.action == Action.ATTACK else -1
	s.action_tick = tick
	s.action_length = 60
