extends Node
## Büyülerin film şeridi: her satır bir yetenek, soldan sağa zaman. Antrenman alanında kuralın kendisi çalışır.
##   xvfb-run -a godot --path . --resolution 480x320 res://tools/magic_sheet.tscn -- --out=out/magic [--only=frost,flame] [--quality=2] [--part=1/3]
## Yaratıkların kendi hareketleri "tür-hareket" adıyla gelir (--only=rime_mother); hedef orada oyuncudur. --only verilince iri
## yaratıkların silah vuruşları da gelir (--only=drake); onlar yandan ve yakından çekilir, silahın nereye değdiği görülür.
## Kullanan sağa dönük durur; önünde bir kukla vardır. Kare başına yaklaşık 0,2 sn.

const MAIN := preload("res://scenes/main.tscn")
const COLUMNS := 6
const ROWS := 5
## Etkilerin ayrı satırları: bedende görünen süreli etkiler.
const STATUSES: Array[Array] = [["burn", "poison"], ["frost", "root"], ["stun", "ward"], ["silence", "wet"], ["plague", "counter"]]

## Hareketleri çekilen yaratığın numarası.
const FOE := 3

var _stage: TrainingGround
var _eye := Camera3D.new()
## Kameranın yandan izlediği yaratık; yoksa null.
var _followed: FighterState
var _sheet: Image
var _names: PackedStringArray = []
var _page := 0
var _folder := "out/magic"


func _ready() -> void:
	# Oyundaki kenar yumuşatma: açıkken bozulan gölgelendirici burada da görünsün.
	get_viewport().msaa_3d = Settings.current.smoothing as Viewport.MSAA
	var only: PackedStringArray = []
	var part: PackedStringArray = ["1", "1"]
	Settings.current.quality = 2
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_folder = argument.get_slice("=", 1)
		elif argument.begins_with("--only="):
			only = argument.get_slice("=", 1).split(",")
		elif argument.begins_with("--part="):
			part = argument.get_slice("=", 1).split("/")
		elif argument.begins_with("--quality="):
			Settings.current.quality = argument.get_slice("=", 1).to_int()
	DirAccess.make_dir_recursive_absolute(_folder)
	_stage = MAIN.instantiate()
	add_child(_stage)
	_stage.set_physics_process(false)
	_stage.set_process(false)
	_stage.get_node("Hud").visible = false
	add_child(_eye)
	_eye.fov = 50.0
	_eye.make_current()
	var book := _stage.rules.book
	var wanted: Array[Callable] = []
	for id in range(1, 100):
		var ability := book.by_id(id)
		# Ölü isteyen çağrının ölüsü burada yoktur.
		if ability and not ability.is_natural and ability.needs_body == 0.0 and _is_wanted(ability.key, only):
			wanted.append(_film.bind(ability))
	for pair in STATUSES:
		if _is_wanted("%s-%s" % pair, only):
			wanted.append(_film_effects.bind(pair))
	for creature in FighterDef.KINDS:
		var def := FighterDef.load_from(Balance, creature)
		var is_big := def.scale > 1.2 and not only.is_empty()
		if def.moves.is_empty() and not is_big:
			continue
		var moves := def.moves.duplicate()
		moves["special"] = def.special_index
		for i in def.attacks.size() if is_big else 0:
			if not def.attacks[i].is_area() and not def.is_brawl(i) and i not in moves.values():
				moves[def.attacks[i].name] = i
		for move: String in moves:
			if moves[move] >= 0 and _is_wanted("%s-%s" % [creature, move], only):
				wanted.append(_film_foe.bind(def, "%s-%s" % [creature, move], moves[move]))
	# Parçalar ayrı süreçlerde koşar; her biri kendi sayfalarını yazar.
	var each := ceili(wanted.size() / (part[1].to_float() * ROWS)) * ROWS
	var first := (part[0].to_int() - 1) * each
	_page = first / ROWS
	for film in wanted.slice(first, first + each):
		await film.call()
	_save()
	get_tree().quit()


## Deneyen ve kukla yerlerine döner; ortada kalan her şey temizlenir.
func _reset() -> void:
	var world := _stage.world
	world.projectiles.clear()
	world.fields.clear()
	if world.fighters.has(FOE):
		world.remove_fighter(FOE)
	for id: int in _stage.servants.all.keys():
		_stage.servants._dismiss(id)
	world.reset_fighter(TrainingGround.PLAYER, Vector3.ZERO, -PI / 2)
	world.reset_fighter(TrainingGround.DUMMY, Vector3(3.2, 0, 0), PI / 2)
	for i in 90:
		_step()


func _step() -> void:
	_stage.advance({})
	_stage._process(CombatRules.DT)


func _film(ability: AbilityDef) -> void:
	_reset()
	var world := _stage.world
	var me := world.fighters[TrainingGround.PLAYER]
	me.start(FighterState.Action.CAST, ability.total())
	me.cast_id = ability.id
	if ability.windup == 0:
		# Anlık yetenek, başladığı adımda etki eder.
		me.action_tick = -1
		var event := CombatEvent.create(CombatEvent.Type.CAST, me.id, me.position)
		event.ability = ability.id
		_stage._play_events([event] as Array[CombatEvent], world.fighters, world.defs)
	var last := ability.windup + (ability.active if ability.is_channel() else 0)
	var stops: Array[int] = [ability.windup / 2, ability.windup + 3, ability.windup + 9, ability.windup + 18, last + 34, last + 60]
	if ability.is_channel():
		stops = [ability.windup / 2, ability.windup + 5, ability.windup + ability.active / 2, last - 2, last + 8, last + 30]
	var aim := maxf(1.6, ability.offset)
	_eye.look_at_from_position(Vector3(aim, 4.2, 6.6), Vector3(aim, 0.7, 0))
	await _shoot(ability.key, stops)


## Yaratık kaynakta, oyuncu saldırının yolunda; ikisinin de beyni yoktur.
func _film_foe(def: FighterDef, title: String, index: int) -> void:
	_reset()
	var world := _stage.world
	var attack := def.attacks[index]
	var is_swing := not attack.is_area() and not attack.is_gesture()
	var far := 7.0 if attack.is_gesture() or attack.lunge > 5.0 else (def.front() + 0.75 if is_swing else 3.6)
	world.reset_fighter(TrainingGround.PLAYER, Vector3(far, 0, 0), PI / 2)
	world.reset_fighter(TrainingGround.DUMMY, Vector3(-20, 0, 0), PI / 2)
	var foe := world.add_fighter(FOE, def, Vector3.ZERO, -PI / 2)
	_stage._match_views()
	for i in 30:
		_step()
	foe.start(FighterState.Action.ATTACK, attack.total())
	foe.attack_index = index
	_eye.look_at_from_position(Vector3(3.5, 9.0, 11.0), Vector3(3.5, 0.5, 0))
	var hit := attack.windup
	if is_swing:
		_followed = foe
		await _shoot(title, [hit / 2, hit - 1, hit + attack.active / 4, hit + attack.active / 2, hit + attack.active * 3 / 4, hit + attack.active])
		_followed = null
		return
	await _shoot(title, [hit / 2, hit - 3, hit + 8, hit + 30, hit + 60, hit + 95])


static func _is_wanted(title: String, only: PackedStringArray) -> bool:
	return only.is_empty() or Array(only).any(func(word: String) -> bool: return title.contains(word))


func _film_effects(pair: Array) -> void:
	_reset()
	for i in 2:
		var s := _stage.world.fighters[i + 1]
		s.effects[Effects.KEYS.find(pair[i])] = 200
		s.position = Vector3(1.4 + 1.8 * i, 0, 0)
	_eye.look_at_from_position(Vector3(2.2, 2.6, 4.2), Vector3(2.2, 0.9, 0))
	await _shoot("%s-%s" % pair, [2, 10, 20, 30, 45, 60])


func _shoot(title: String, stops: Array) -> void:
	var tick := 0
	for column in COLUMNS:
		while tick < stops[column]:
			_step()
			tick += 1
		if _followed:
			var middle := _followed.position + Vector3(1.4, 1.3, 0)
			_eye.look_at_from_position(middle + Vector3(0.6, 1.2, 7.2), middle)
		for i in 2:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if _sheet == null:
			_sheet = Image.create_empty(shot.get_width() * COLUMNS, shot.get_height() * ROWS, false, Image.FORMAT_RGB8)
		_sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(column * shot.get_width(), _names.size() * shot.get_height()))
	_names.append(title)
	if _names.size() == ROWS:
		_save()


func _save() -> void:
	if _sheet == null:
		return
	_page += 1
	var path := "%s/%02d.jpg" % [_folder, _page]
	_sheet.save_jpg(path, 0.9)
	print(path, ": ", ", ".join(_names))
	_sheet = null
	_names.clear()
