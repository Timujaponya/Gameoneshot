class_name BodyClips
extends RefCounted
## İskeletli modelin klipleri: hangi durumda hangisi, hangi anı. Süreyi klip değil kural verir; klip kurala uydurulur, bu yüzden
## daha uzun ya da kısa bir animasyon hiçbir savaş zamanını değiştirmez (9.23). Adlar data/look/rigs.json'da anlatılır.

const Action := FighterState.Action
const NAMES: Dictionary[Action, String] = {
	Action.DODGE: "dodge", Action.BLOCK: "block", Action.PARRY: "parry", Action.STAGGER: "stagger", Action.DOWN: "down",
	Action.DRAW: "draw", Action.LOOSE: "loose", Action.SWAP: "swap", Action.GRAB: "grab", Action.HOLD: "hold", Action.HELD: "held",
	Action.THROW: "throw", Action.RELOAD: "reload", Action.CLIMB: "climb",
}
## Süresi kuralda belli olanlar baştan sona bir kez yayılır; ötekiler gerçek hızında akar ya da son karede durur.
const TIMED: Array[Action] = [Action.DODGE, Action.PARRY, Action.STAGGER, Action.LOOSE, Action.SWAP, Action.GRAB, Action.RELOAD]
const LOOPED: Array[Action] = [Action.HELD, Action.CLIMB, Action.HOLD]
## Vuruşun klipteki yeri yazılmamışsa.
const MARKS: Array = [0.4, 0.6]
## Koşu klibinin başladığı hız, m/sn.
const RUN_AT := 4.6

class Cue:
	var clip := ""
	var time := 0.0

var _player: AnimationPlayer
var _skeleton: Skeleton3D
## Hareket -> [klip, süresi, marks, hands].
var _clips: Dictionary[String, Array] = {}
var _shown := ""
var _time := 0.0


## Klip yoksa null.
static func open(player: AnimationPlayer, model: Node3D, skeleton: Skeleton3D, notes: Dictionary) -> BodyClips:
	var made := BodyClips.new()
	made._skeleton = skeleton
	if notes.has("animations"):
		if player == null:
			player = AnimationPlayer.new()
			model.add_child(player)
		for file: String in notes["animations"]:
			_borrow(player, LookBook.model(file), skeleton)
	if player == null:
		return null
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	made._player = player
	var named: Dictionary = notes.get("clips", {})
	for clip in player.get_animation_list():
		var plain := clip.get_slice("/", clip.get_slice_count("/") - 1).to_snake_case()
		made._clips[plain] = [clip, player.get_animation(clip).length, MARKS, false]
	for move: String in named:
		var note: Dictionary = named[move]
		if not player.has_animation(note["clip"]):
			push_error("rigs.json: %s klibi modelde yok" % note["clip"])
			continue
		made._clips[move] = [note["clip"], player.get_animation(note["clip"]).length, note.get("marks", MARKS), note.get("hands", false)]
	return null if made._clips.is_empty() else made


## Başka dosyadaki klipler: kemik adları aynı olunca iskeletin yerine göre yeniden yazılır.
static func _borrow(player: AnimationPlayer, scene: PackedScene, skeleton: Skeleton3D) -> void:
	var source := scene.instantiate()
	var path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var library := AnimationLibrary.new()
	for one: AnimationPlayer in source.find_children("*", "AnimationPlayer", true, false):
		for clip in one.get_animation_list():
			var own: Animation = one.get_animation(clip).duplicate(true)
			for i in range(own.get_track_count() - 1, -1, -1):
				var bone := own.track_get_path(i).get_concatenated_subnames()
				if skeleton.find_bone(bone) < 0:
					own.remove_track(i)
				else:
					own.track_set_path(i, NodePath(path + ":" + bone))
			library.add_animation(clip.get_slice("/", clip.get_slice_count("/") - 1), own)
	source.free()
	player.add_animation_library(StringName(scene.resource_path.get_file().get_basename()), library)


func has(move: String) -> bool:
	return _clips.has(move)


## Bu karenin klibi ve anı; klibi olmayan hareketin clip'i boştur, onu kod çizer.
func cue(s: FighterState, def: FighterDef, rules: CombatRules, tick: float, motion: BodyMotion, delta: float) -> Cue:
	var second := tick * CombatRules.DT
	match s.action:
		Action.ATTACK:
			var attack := def.attacks[s.attack_index]
			var special: String = {def.heavy_index: "attack_heavy", def.special_index: "attack_special", def.kick_index: "attack_kick",
				def.shove_index: "attack_shove"}.get(s.attack_index, "")
			return _phased([special, "attack_" + attack.name, "attack_%d" % (s.attack_index + 1), "" if def.is_brawl(s.attack_index) else "attack"], tick, attack.windup, attack.active, attack.recovery)
		Action.CAST:
			var ability := rules.book.by_id(s.cast_id)
			return _phased(["cast_" + ability.key, "cast"], tick, ability.windup, ability.active, ability.recovery)
		Action.FREE:
			return _roam(s, motion, delta)
	var move := NAMES[s.action]
	if s.action in TIMED:
		return _at(move, _length(move) * clampf(tick / maxf(1.0, s.action_length), 0.0, 1.0))
	if s.action in LOOPED:
		return _at(move, fposmod(second, maxf(0.01, _length(move))))
	return _at(move, second)


## Yürüyüş klibi adım döngüsüyle aynı hızda döner: ayak yerde kaymaz.
func _roam(s: FighterState, motion: BodyMotion, delta: float) -> Cue:
	var local := s.velocity.rotated(Vector3.UP, -s.yaw)
	var speed := Vector2(local.x, local.z).length()
	_time += delta
	if motion.rising() >= 0.0:
		return _at("get_up", motion.rising() * _length("get_up"))
	if s.mount != 0:
		return _at("ride", fposmod(_time, maxf(0.01, _length("ride"))))
	if not s.grounded:
		return _at("jump", s.action_tick * CombatRules.DT)
	if speed < 0.4:
		return _at("idle", fposmod(_time, maxf(0.01, _length("idle"))))
	var move := "walk"
	if local.z > 0.5 * speed:
		move = "walk_back"
	elif speed > RUN_AT and has("run"):
		move = "run"
	var part := motion.phase
	if move == "walk_back" and not has(move):
		# Geri yürüyüşü yoksa yürüyüş tersten oynar.
		move = "walk"
		part = 1.0 - part
	return _at(move, part * _length(move))


## Dört ayaklı: yürüyüşün yeri HoofGait'ten.
func roam_hoofed(speed: float, phase: float, delta: float, is_alive: bool) -> Cue:
	if not is_alive:
		_time = 0.0 if _shown != "down" else _time + delta
		return _at("down", _time)
	_time += delta
	if speed < 0.2:
		return _at("idle", fposmod(_time, maxf(0.01, _length("idle"))))
	var move := "run" if speed > HoofGait.GALLOP.x and has("run") else "walk"
	return _at(move, phase * _length(move))


func strike(attack: AttackDef, tick: float) -> Cue:
	return _phased(["attack"], tick, attack.windup, attack.active, attack.recovery)


## Klip iskelete işlenir; klibin dokunmadığı kemik dinlenme duruşunda kalır.
func show(one: Cue) -> void:
	_skeleton.reset_bone_poses()
	if _player.assigned_animation != _clips[one.clip][0]:
		_player.play(_clips[one.clip][0])
	_player.seek(one.time, true)
	_shown = one.clip


func has_hands() -> bool:
	return _clips.has(_shown) and _clips[_shown][3]


## Kuraldaki hazırlık, etkin evre ve toparlanma klibin marks ile ayrılan üç parçasına yayılır.
func _phased(moves: Array[String], tick: float, windup: int, active: int, recovery: int) -> Cue:
	for move in moves:
		if not has(move):
			continue
		var marks: Array = _clips[move][2]
		var part := 0.0
		if tick < windup:
			part = float(marks[0]) * tick / windup
		elif tick < windup + active:
			part = lerpf(marks[0], marks[1], (tick - windup) / active)
		else:
			part = lerpf(marks[1], 1.0, clampf((tick - windup - active) / maxf(1.0, recovery), 0.0, 1.0))
		return _at(move, part * _length(move))
	return Cue.new()


func _at(move: String, time: float) -> Cue:
	var one := Cue.new()
	if has(move):
		one.clip = move
		one.time = minf(time, _length(move))
	return one


func _length(move: String) -> float:
	return _clips[move][1] if _clips.has(move) else 0.0
