class_name CombatFeedback
extends Node3D
## Savaş olaylarını duraksama, sarsıntı, parçacık ve sese çevirir (B2 Okunabilirlik, 9.23).

const Type := CombatEvent.Type
const VOICES := 14
## Aynı kayıt art arda gelince fark edilmesin diye perdenin oynadığı pay.
const DETUNE := 0.05

var views: Dictionary[int, FighterView] = {}
var camera: CameraRig
var listener_id := 0

const SPRAY := Color(0.82, 0.9, 0.92)
## Yüzmede bıçağın iki darbesi arasındaki adım sayısı.
const CUT_TICKS := 42
## Balık oltadayken suyun sıçrama aralığı, adım.
const SPLASH_TICKS := 14

var _players: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
## Savaşçının son görülen oltası (Fishing.Line) ve yüzmede kaçıncı kesikte olduğu.
var _lines: Dictionary[int, int] = {}
var _cuts: Dictionary[int, int] = {}
var _erupted_at := -1000


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = 14.0
		player.max_db = 0.0
		add_child(player)
		_players.append(player)


## Tarafları görünmeyen olay da duyulur; yalnızca duraksama görünüm ister.
func show_event(event: CombatEvent, is_heavy: bool) -> void:
	var at := event.position
	match event.type:
		Type.CAST_STARTED:
			_play(&"charge", at)
		Type.CAST:
			_play(&"cast", at)
		Type.SHOT:
			_play(&"shot", at)
		Type.BURST:
			var spell := AbilityBook.shared(Balance).by_id(event.ability)
			var erupts := spell != null and spell.erupts
			# Aynı anda kabaranlar tek ses verir, ekranı üst üste sarsmaz.
			if not erupts or Time.get_ticks_msec() - _erupted_at > 60:
				_play(&"hit_heavy", at)
				camera.add_shake(0.15 if not erupts else 0.06)
			if erupts:
				_erupted_at = Time.get_ticks_msec()
			_burst(at + Vector3.UP * 0.2, MagicViews.color_of(spell) if erupts else Color(0.9, 0.5, 0.2), 14 if erupts else 30, 5.0, 0.06, true)
		Type.HEALED:
			_play(&"heal", at)
		Type.INTERRUPTED, Type.DISPELLED:
			_play(&"stagger", at)
		Type.LOADED:
			_play(&"block", at)
		Type.THROWN:
			_play(&"swing_heavy", at)
		Type.DISARMED:
			_play(&"wall", at)
		Type.SWAPPED:
			_play(&"wall", at)
		Type.AFFLICTED:
			if event.zone == Effects.Status.ROOT or event.zone == Effects.Status.STUN:
				_play(&"critical", at)
		Type.SWING:
			_play(&"swing_heavy" if is_heavy else &"swing", at)
		Type.HIT:
			var heavy := event.power >= 0.8
			var wooden := views.has(event.target) and views[event.target].is_wooden
			_play(&"hit_wood" if wooden else (&"hit_heavy" if heavy else &"hit"), at)
			if event.critical:
				_play(&"critical", at)
			_impact(event, "heavy" if heavy else "light")
			if views.has(event.target):
				views[event.target].flash_zone(event.zone)
				_recoil(event.target, event.source, at, 1.0 if heavy else event.power * 0.6, event.zone)
				if not views[event.target].look.is_empty():
					play_voice(views[event.target].look[CharacterSheet.Trait.VOICE], at)
				elif views[event.target].is_beast:
					_play(&"growl", at)
			_burst(at, Color(0.5, 0.36, 0.2) if wooden else Color(0.4, 0.03, 0.03), 34 if heavy else 18, 3.4, 0.055)
		Type.BLOCKED:
			_play(&"block", at)
			_impact(event, "block")
			_recoil(event.target, event.source, at, 0.15)
			_burst(at, Color(1.0, 0.72, 0.35), 14, 4.0, 0.025, true)
		Type.PARRIED:
			_play(&"parry", at)
			_impact(event, "parry")
			_recoil(event.target, event.source, at, 0.7, BodyZones.Zone.ARMS)
			_burst(at, Color(1.0, 0.86, 0.55), 40, 6.0, 0.03, true)
		Type.GUARD_BROKEN:
			_play(&"hit_heavy", at)
			_burst(at, Color(1.0, 0.72, 0.35), 30, 5.0, 0.03, true)
		Type.HIT_WALL:
			_play(&"wall", at)
			if event.ability == 0:
				_freeze(event.source, Balance.num("feel.hit_stop_block_s"))
			_burst(at, Color(0.55, 0.55, 0.52), 14, 3.0, 0.035)
		Type.CRUMBLED:
			_play(&"crumble", at)
			camera.add_shake(0.25)
			_burst(at, Color(0.42, 0.38, 0.33), 60, 4.0, 0.14)
		Type.STAGGERED:
			_play(&"stagger", at)
		Type.DODGED, Type.JUMPED:
			_play(&"dodge", at)
			_burst(at + Vector3.UP * 0.05, Color(0.3, 0.29, 0.25), 10, 1.6, 0.07)
		Type.GRABBED:
			_play(&"block", at)
		Type.DOWNED:
			_play(&"down", at)
			if views.has(event.target) and views[event.target].is_beast:
				_play(&"howl", at)
			camera.add_shake(0.4)
			_burst(at + Vector3.UP * 0.1, Color(0.3, 0.29, 0.25), 30, 2.4, 0.08)
		Type.REVIVED:
			_play(&"stagger", at)
		Type.PICKED_UP:
			if event.source == listener_id:
				_play(&"loot", at)
		Type.DRANK:
			_play(&"drink", at)
		Type.TREATED, Type.BOUND:
			if event.source == listener_id:
				_play(&"step", at)
		Type.DENIED:
			if event.source == listener_id:
				_play(&"denied", at)


## Sürmekte olan işin sesi: olta ve leş yüzme (B12 Toplama). Durumdan okunur; sunucu bunun için olay yollamaz.
func show_work(states: Dictionary[int, FighterState], veins: VeinViews, reach: float) -> void:
	for id: int in _lines.keys():
		if not states.has(id):
			_lines.erase(id)
			_cuts.erase(id)
	for id in states:
		var s := states[id]
		var old: int = _lines.get(id, Fishing.Line.IN)
		if s.line != old:
			_show_line(s, old, veins)
		elif s.line == Fishing.Line.BITING and Engine.get_physics_frames() % SPLASH_TICKS == 0 and views.has(id) and views[id].water_at.is_finite():
			_burst(views[id].water_at, SPRAY, 12, 3.4, 0.075)
		_lines[id] = s.line
		if s.channel_length == 0:
			_cuts.erase(id)
		elif s.channel_tick / CUT_TICKS != _cuts.get(id, -1) and _is_skinning(s, states, reach):
			_cuts[id] = s.channel_tick / CUT_TICKS
			_play(&"skin", s.position)


func _show_line(s: FighterState, old: int, veins: VeinViews) -> void:
	var water := veins.fish_near(s.position)
	if not water.is_finite():
		water = s.position
	match s.line:
		Fishing.Line.WAITING:
			if views.has(s.id):
				views[s.id].water_at = water
			_play(&"rod_cast", s.position)
		Fishing.Line.BITING:
			_play(&"fish_bite", water)
			_burst(water, SPRAY, 26, 4.2, 0.08)
		_:
			_play(&"fish_pull" if old == Fishing.Line.BITING else &"rod_reel", s.position)


## Yanında avlanmış hayvan varken basılı tutulan iş yüzmedir (Interaction.for_interact).
static func _is_skinning(s: FighterState, states: Dictionary[int, FighterState], reach: float) -> bool:
	for id in states:
		if Wildlife.is_one(id) and states[id].is_dead() and s.position.distance_to(states[id].position) < reach + Interaction.STATION_EXTRA:
			return true
	return false


func play_step(at: Vector3) -> void:
	_play(&"step", at)


func play_voice(voice: int, at: Vector3) -> void:
	_play_stream(SoundBank.voice(voice), at, SoundBank.VOICE)


func _impact(event: CombatEvent, kind: String) -> void:
	var stop: float = Balance.num("feel.hit_stop_%s_s" % kind)
	# Uzaktan ve kanalize vuran duraksamaz.
	if event.ability == 0:
		_freeze(event.source, stop)
		_freeze(event.target, stop)
	if event.source == listener_id or event.target == listener_id:
		camera.add_shake(Balance.num("feel.shake_" + kind))


## Beden darbenin geldiği yerden öteye savrulur; vuran görünmüyorsa (ok, tuzak) isabet noktasından.
func _recoil(id: int, from: int, at: Vector3, strength: float, zone: int = BodyZones.Zone.TORSO) -> void:
	if views.has(id):
		var origin := views[from].body_position() if views.has(from) and from != id else at
		views[id].recoil(views[id].body_position() - origin, strength, zone)


func _freeze(id: int, seconds: float) -> void:
	if views.has(id):
		views[id].freeze(seconds)


func _play(sound: StringName, at: Vector3) -> void:
	_play_stream(SoundBank.pick(sound), at)


func _play_stream(stream: AudioStream, at: Vector3, bus: StringName = SoundBank.EFFECTS) -> void:
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	player.stream = stream
	player.bus = bus
	player.pitch_scale = randf_range(1.0 - DETUNE, 1.0 + DETUNE)
	player.global_position = at
	player.play()


func _burst(at: Vector3, color: Color, amount: int, speed: float, size: float, glowing: bool = false) -> void:
	var burst := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if glowing:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	burst.mesh = mesh
	burst.amount = amount
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.lifetime = 0.55
	burst.direction = Vector3.UP
	burst.spread = 85.0
	burst.initial_velocity_min = speed * 0.4
	burst.initial_velocity_max = speed
	burst.gravity = Vector3(0, -12, 0)
	burst.scale_amount_min = 0.4
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.global_position = at
	burst.emitting = true
