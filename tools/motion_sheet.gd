extends Node3D
## Hareketlerin film şeridi: her satır bir hareket, soldan sağa zaman. Kural çalışmaz; durum elle kurulur, görünüm oyundakidir.
##   xvfb-run -a godot --path . --resolution 1600x900 res://tools/motion_sheet.tscn -- --out=out/motion [--only=ghoul]
## --body=yeni.glb aday modeli (iskeletli ya da ayrı parçalı) dener: oyuncu, sakin ve gulyabani satırlarında onun bedeni görünür.
## "bak-" satırları modeli döndürür; adı FighterDef.KINDS'ta olmayan, türü henüz eklenmemiş yaratıktır.
## Karakterler sağa bakar, kamera sağ yanlarından ve biraz önden görür.

const Action := FighterState.Action
const COLUMNS := 8
const ROWS := 3
const STEP := Vector2(1.75, 2.5)
const DT := 1.0 / 60.0

## Ad, tür, silah eşyası (boşsa kendi takımı), eylem, saldırı sırası (ya da FighterDef.moves adı), yerel hız, ilk ve son adım, ek alanlar.
var _strips: Array[Array] = [
	["yuru", "player", "", Action.FREE, -1, Vector3(0, 0, -3.4), 60, 92, {}],
	["kos", "player", "", Action.FREE, -1, Vector3(0, 0, -5.8), 60, 90, {"sprinting": true}],
	["yan", "player", "", Action.FREE, -1, Vector3(3.2, 0, 0), 60, 95, {}],
	["geri", "player", "", Action.FREE, -1, Vector3(0, 0, 2.5), 60, 100, {}],
	["dur", "player", "", Action.FREE, -1, Vector3.ZERO, 10, 130, {}],
	["zipla", "player", "", Action.FREE, -1, Vector3(0, 0, -3.4), 2, 34, {"grounded": false}],
	["savur-sag", "player", "", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["savur-sol", "player", "", Action.ATTACK, 1, Vector3.ZERO, 0, -1, {}],
	["sapla", "player", "", Action.ATTACK, 2, Vector3.ZERO, 0, -1, {}],
	["tepeden", "player", "", Action.ATTACK, 3, Vector3.ZERO, 0, -1, {}],
	["blok", "player", "", Action.BLOCK, -1, Vector3.ZERO, 0, 24, {}],
	["parry", "player", "", Action.PARRY, -1, Vector3.ZERO, 0, -1, {}],
	["sendele", "player", "", Action.STAGGER, -1, Vector3(0, 0, 1.5), 0, 45, {}],
	["kacis-on", "player", "", Action.DODGE, -1, Vector3(0, 0, -6), 0, 33, {"dodge_direction": Vector2(0, -1)}],
	["kacis-yan", "player", "", Action.DODGE, -1, Vector3(6, 0, 0), 0, 33, {"dodge_direction": Vector2(1, 0)}],
	["dus", "player", "", Action.DOWN, -1, Vector3.ZERO, 0, 44, {}],
	["kalk", "player", "", Action.FREE, -1, Vector3.ZERO, 0, 36, {"after": Action.DOWN}],
	["yarali-yuru", "player", "", Action.FREE, -1, Vector3(0, 0, -2.6), 60, 100, {"health": 12.0}],
	["tekme", "player", "", Action.ATTACK, -2, Vector3.ZERO, 0, -1, {}],
	["yumruk-sol", "player", "fists", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["yumruk-kos", "player", "fists", Action.FREE, -1, Vector3(0, 0, -5.8), 60, 90, {"sprinting": true}],
	["yay-ger", "player", "bow", Action.DRAW, -1, Vector3.ZERO, 0, 60, {}],
	["kalkan-blok", "player", "sword_shield", Action.BLOCK, -1, Vector3.ZERO, 0, 24, {}],
	["kalkan-vur", "player", "sword_shield", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["buyuk-sag", "player", "greatsword", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["buyuk-tepe", "player", "greatsword", Action.ATTACK, -3, Vector3.ZERO, 0, -1, {}],
	["binek", "player", "", Action.FREE, -1, Vector3(0, 0, -7), 60, 90, {"mount": 1}],
	["ghoul-dur", "ghoul", "", Action.FREE, -1, Vector3.ZERO, 10, 130, {}],
	["ghoul-yuru", "ghoul", "", Action.FREE, -1, Vector3(0, 0, -3.1), 60, 95, {}],
	["ghoul-sag", "ghoul", "", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["ghoul-sol", "ghoul", "", Action.ATTACK, 1, Vector3.ZERO, 0, -1, {}],
	["ghoul-atil", "ghoul", "", Action.ATTACK, 2, Vector3(0, 0, -2), 0, -1, {}],
	["ghoul-sendele", "ghoul", "", Action.STAGGER, -1, Vector3(0, 0, 1.5), 0, 45, {}],
	["ghoul-dus", "ghoul", "", Action.DOWN, -1, Vector3.ZERO, 0, 44, {}],
	["wraith-yuru", "wraith", "", Action.FREE, -1, Vector3(0, 0, -3.4), 60, 95, {}],
	["wraith-sag", "wraith", "", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["hound-yuru", "hound", "", Action.FREE, -1, Vector3(0, 0, -4), 60, 92, {}],
	["demon-sol", "demon", "", Action.ATTACK, 1, Vector3.ZERO, 0, -1, {}],
	["bekci-ozel", "warden", "", Action.ATTACK, -4, Vector3.ZERO, 0, -1, {}],
	["ayaz-ozel", "frost_ghoul", "", Action.ATTACK, -4, Vector3.ZERO, 0, -1, {}],
	["kul-atil", "ash_ghoul", "", Action.ATTACK, -3, Vector3(0, 0, -3), 0, -1, {}],
	["kul-ozel", "ash_ghoul", "", Action.ATTACK, -4, Vector3.ZERO, 0, -1, {}],
	["kor-agir", "ember_warden", "", Action.ATTACK, -3, Vector3.ZERO, 0, -1, {}],
	["kor-ozel", "ember_warden", "", Action.ATTACK, -4, Vector3.ZERO, 0, -1, {}],
	["yeni-kok", "root_mother", "", Action.ATTACK, "root_line", Vector3.ZERO, 0, -1, {}],
	["yeni-hucum", "stone_bull", "", Action.ATTACK, "charge", Vector3(0, 0, -11), 0, -1, {}],
	["yeni-tepinme", "stone_bull", "", Action.ATTACK, -3, Vector3.ZERO, 0, -1, {}],
	["yeni-kiymik", "rime_mother", "", Action.ATTACK, "shards", Vector3.ZERO, 0, -1, {}],
	["yeni-ayaz", "rime_mother", "", Action.ATTACK, -4, Vector3.ZERO, 0, -1, {}],
	["yeni-sapla", "ash_soldier", "", Action.ATTACK, -3, Vector3(0, 0, -2), 0, -1, {}],
	["yeni-durus", "black_regent", "", Action.ATTACK, "stance", Vector3.ZERO, 0, -1, {}],
	["yeni-hamle", "black_regent", "", Action.ATTACK, "lunge", Vector3(0, 0, -3), 0, -1, {}],
	["yeni-catlak", "keep_lord", "", Action.ATTACK, "cracks", Vector3.ZERO, 0, -1, {}],
	["yeni-kapi", "keep_lord", "", Action.ATTACK, "gate", Vector3.ZERO, 0, -1, {}],
	["yeni-curuf", "sleeping_forge", "", Action.ATTACK, "bombs", Vector3.ZERO, 0, -1, {}],
	["yeni-ates", "sleeping_forge", "", Action.ATTACK, "vents", Vector3.ZERO, 0, -1, {}],
	["okcu-ger", "raider_archer", "", Action.DRAW, -1, Vector3.ZERO, 0, 62, {}],
	["kurt-kos", "wolf", "", Action.FREE, -1, Vector3(0, 0, -6.5), 60, 92, {}],
	["kurt-saldir", "wolf", "", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}],
	["geyik-dus", "deer", "", Action.DOWN, -1, Vector3.ZERO, 0, 44, {}],
]
## Kıyafeti ya da bedeni olanlar ("folk_" yerleşim sakinleri) ve hareketini ödünç aldığı tür; dünyada olan kendi türüyledir.
const FOES: Dictionary[String, String] = {
	"starved_ghoul": "starved_ghoul", "frost_ghoul": "frost_ghoul", "ash_ghoul": "ash_ghoul", "ember_warden": "ember_warden", "raider": "raider", "raider_archer": "raider_archer", "raid_chief": "raid_chief", "ash_soldier": "ash_soldier", "keep_lord": "keep_lord",
	"black_regent": "black_regent", "root_mother": "root_mother", "rime_mother": "rime_mother", "sleeping_forge": "sleeping_forge", "stone_bull": "stone_bull",
	"house_guard": "house_guard", "guard": "guard", "soldier": "soldier", "escort": "escort",
	"folk_elder": "townsman", "folk_trader": "townsman", "folk_smith": "townsman", "folk_healer": "townsman", "folk_hunter": "townsman", "folk_innkeeper": "townsman",
}
var _rules: CombatRules
var _body: PackedScene
var _holder: Node3D


func _ready() -> void:
	var folder := "out/motion"
	var only := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			folder = argument.get_slice("=", 1)
		elif argument.begins_with("--only="):
			only = argument.get_slice("=", 1)
		elif argument.begins_with("--body="):
			_body = LookBook.open_file(argument.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(folder)
	_rules = CombatRules.load_from(Balance)
	# Soluğun yeri rastgeledir; iki koşu piksel piksel karşılaştırılabilsin.
	seed(7)
	_build_stage()
	for foe: String in FOES:
		_strips.append(["bak-" + foe, foe, "", Action.FREE, -1, Vector3.ZERO, 20, 20, {"spin": true}])
		_strips.append([foe + "-yuru", foe, "", Action.FREE, -1, Vector3(0, 0, -3.1), 60, 95, {}])
		# Sakin silahsızdır, saldırmaz.
		if not foe.begins_with("folk_"):
			_strips.append([foe + "-saldir", foe, "", Action.ATTACK, 0, Vector3.ZERO, 0, -1, {}])
		_strips.append([foe + "-dus", foe, "", Action.DOWN, -1, Vector3.ZERO, 0, 44, {}])
	var wanted := _strips.filter(func(strip: Array) -> bool: return only.is_empty() or (strip[0] as String).contains(only))
	for page in ceili(wanted.size() / float(ROWS)):
		if _holder:
			_holder.free()
		_holder = Node3D.new()
		add_child(_holder)
		for row in mini(ROWS, wanted.size() - page * ROWS):
			_add_strip(wanted[page * ROWS + row], row)
		for i in 3:
			await RenderingServer.frame_post_draw
		var path := "%s/%02d.jpg" % [folder, page + 1]
		get_viewport().get_texture().get_image().save_jpg(path, 0.9)
		print(path, ": ", ", ".join(wanted.slice(page * ROWS, page * ROWS + ROWS).map(func(strip: Array) -> String: return strip[0])))
	get_tree().quit()


func _build_stage() -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.42, 0.45, 0.48)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	air.environment.ambient_light_energy = 0.9
	add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.5, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = STEP.y * ROWS + 0.4
	add_child(eye)
	var middle := Vector3(0, (ROWS - 1) * STEP.y * 0.5 + 1.0, 0)
	eye.look_at_from_position(middle + Vector3(0.0, 2.5, 20.0), middle)


func _add_strip(strip: Array, row: int) -> void:
	var base := Vector3(0, (ROWS - 1 - row) * STEP.y, 0)
	var ground := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(COLUMNS * STEP.x, 0.04, 1.6)
	ground.mesh = plate
	ground.position = base + Vector3.DOWN * 0.02
	_holder.add_child(ground)
	var label := Label3D.new()
	label.text = strip[0]
	label.pixel_size = 0.008
	label.position = base + Vector3(-COLUMNS * STEP.x * 0.5 + 0.9, 2.15, 0.9)
	_holder.add_child(label)
	var stand_in: String = FOES.get(strip[1], strip[1])
	var kind := FighterDef.KINDS.find(stand_in)
	var def := FighterDef.load_from(Balance, stand_in)
	if strip[2] == "fists":
		def = FighterDef.for_gear(Balance, kind, [0, 0, 0, 0, 0, 0])
	elif strip[2]:
		var gear := def.gear.duplicate()
		var catalog := ItemCatalog.shared(Balance)
		for id in range(1, catalog.size() + 1):
			if catalog.by_id(id) and catalog.by_id(id).weapon == strip[2]:
				gear[ItemDef.Slot.WEAPON] = gear[ItemDef.Slot.WEAPON] & ~0xff | id
				break
		def = FighterDef.for_gear(Balance, kind, gear)
	var attack: int = def.moves[strip[4]] if strip[4] is String else {-2: def.kick_index, -3: def.heavy_index, -4: def.special_index}.get(strip[4], strip[4])
	var last: int = strip[7]
	if last < 0:
		last = def.attacks[attack].total() if attack >= 0 else _rules.parry_startup_ticks + _rules.parry_window_ticks + _rules.parry_recovery_ticks
	for column in COLUMNS:
		var stop := int(lerpf(strip[6], last, column / float(COLUMNS - 1)))
		var at := base + Vector3((column - (COLUMNS - 1) * 0.5) * STEP.x, 0, 0)
		_act(def, strip, attack, last, stop, at, column)


func _act(def: FighterDef, strip: Array, attack: int, last: int, stop: int, at: Vector3, column: int) -> void:
	var view := FighterView.for_resident((strip[1] as String).trim_prefix("folk_"), column) if (strip[1] as String).begins_with("folk_") \
			else FighterView.for_name(strip[1], Color(0.42, 0.2, 0.13))
	if _body:
		view.body_model = _body
		if view.beast_model == FighterView.BEAST_MODEL:
			view.beast_model = _body
	_holder.add_child(view)
	view.setup(def)
	if FOES.has(strip[1]):
		view.scale = Vector3.ONE
	var s := FighterState.new()
	s.kind = def.kind
	s.gear = def.gear.duplicate()
	s.health = def.health
	s.position = at
	# Sağa ve biraz kameraya dönük.
	s.yaw = -PI / 2 - 0.35
	if strip[8].has("spin"):
		s.yaw = PI + column * TAU / COLUMNS
	view.global_position = at
	var extra: Dictionary = strip[8]
	for i in 40:
		if extra.has("after"):
			s.action = extra["after"]
			s.action_tick = i + 20
		view.show_state(s.to_array(), s, def, _rules, 1.0, DT)
	for key: String in extra:
		if key not in ["after", "spin"]:
			s.set(key, extra[key])
	if extra.has("dodge_direction"):
		s.dodge_direction = (extra["dodge_direction"] as Vector2).rotated(-s.yaw)
	s.velocity = (strip[5] as Vector3).rotated(Vector3.UP, s.yaw)
	s.action = strip[3]
	s.attack_index = attack
	s.action_length = last
	for i in stop + 1:
		s.action_tick = i
		if not s.grounded:
			s.velocity.y = 6.2 - 20.0 * i * DT
		if s.action == Action.ATTACK and i >= last:
			break
		view.show_state(s.to_array(), s, def, _rules, 1.0, DT)
