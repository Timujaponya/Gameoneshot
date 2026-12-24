class_name CharacterPanel
extends CanvasLayer
## Karakter yaratımı (B8): solda karakterin kendisi, sağda ad ve görünüş. Adın uygunluğuna sunucu karar verir.

signal chosen(sheet: CharacterSheet)
signal code_given(token: PackedByteArray)
## Var olan karakterinin adı ve parolasıyla girmek istiyor.
signal password_given(name: String, password: String)

const Trait := CharacterSheet.Trait
const TITLES: Array[String] = ["Vücut", "Yüz", "Çene", "Burun", "Kaş", "Saç", "Saç rengi", "Sakal", "Ten", "Göz", "Ses", "Pelerin"]
const ORDER: Array[Trait] = [Trait.BODY, Trait.FACE, Trait.JAW, Trait.NOSE, Trait.BROW, Trait.EYES, Trait.SKIN, Trait.HAIR,
		Trait.HAIR_COLOR, Trait.BEARD, Trait.VOICE, Trait.CLOAK]
## Değişince bütün bedenin görünmesi gerekenler; ötekilerde yüze yaklaşılır.
const WHOLE: Array[Trait] = [Trait.BODY, Trait.CLOAK, Trait.VOICE]
const NEAR := Vector3(0, 1.66, -0.85)
const FAR := Vector3(0, 0.95, -3.9)

var sheet := CharacterSheet.new()

var _name := LineEdit.new()
var _problem: Label
var _enter: Button
var _values: Dictionary[int, Label] = {}
var _swatches: Dictionary[int, ColorRect] = {}
var _is_sure := false
var _is_near := true
var _turn := 0.35
var _dice := RandomNumberGenerator.new()
var _rules: CombatRules
var _def: FighterDef
var _state := FighterState.new()
var _stage := Node3D.new()
var _camera := Camera3D.new()
var _view: FighterView
var _voice := AudioStreamPlayer.new()


func _ready() -> void:
	layer = 5
	_dice.randomize()
	_rules = CombatRules.load_from(Balance)
	_def = FighterDef.for_gear(Balance, FighterDef.KINDS.find(GameWorld.PLAYER_KIND), _starting_gear())
	_state.health = _def.health
	_state.grounded = true
	_state.gear = _def.gear.duplicate()
	_voice.stream = SoundBank.build()[&"grunt"]
	add_child(_voice)
	_build_stage()
	_build_form()
	_shuffle()


## Yeni oyuncunun ücretsiz takımı, silahsız: el boş durur ki beden görünsün.
static func _starting_gear() -> PackedInt32Array:
	var inventory := Inventory.new(Vector2i.ZERO)
	inventory.fill_with(FighterDef.starter_gear(Balance, GameWorld.PLAYER_KIND))
	inventory.worn[ItemDef.Slot.WEAPON] = null
	return inventory.gear(0.0)


func show_refusal(problem: CharacterSheet.Refusal) -> void:
	show_problem({
		CharacterSheet.Refusal.NAME_TAKEN: "Bu ad ya da çok benzeri bu dünyada alınmış.",
		CharacterSheet.Refusal.BAD_NAME: _name_rule(),
		CharacterSheet.Refusal.BAD_LOOK: "Bu görünüş sunucuda yok. İki taraf da aynı sürümü açmalı.",
	}.get(problem, ""))


func show_problem(text: String) -> void:
	_problem.text = text
	_be_unsure()


func _process(delta: float) -> void:
	if _view:
		_view.show_state(_state.to_array(), _state, _def, _rules, 1.0, delta)
		_view.rotation.y = _turn
	_camera.position = _camera.position.lerp(NEAR if _is_near else FAR, 1.0 - exp(-7.0 * delta))


func _build_stage() -> void:
	var back := ColorRect.new()
	back.color = Color(0.03, 0.035, 0.04)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.anchor_right = 0.58
	frame.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	frame.gui_input.connect(_on_stage_input)
	add_child(frame)
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	frame.add_child(port)
	port.add_child(_stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.045, 0.05, 0.058)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.5, 0.56, 0.66)
	world.environment.ambient_light_energy = 0.45
	_stage.add_child(world)
	# Yandan ateş, arkadan soğuk ışık (B20).
	for one: Array in [[Vector3(-1.6, 2.4, -2.2), Color(1.0, 0.8, 0.6), 2.2], [Vector3(1.8, 2.0, 1.6), Color(0.5, 0.65, 0.9), 2.4]]:
		var lamp := OmniLight3D.new()
		lamp.position = one[0]
		lamp.light_color = one[1]
		lamp.light_energy = one[2]
		lamp.omni_range = 7.0
		_stage.add_child(lamp)
	var floor_disc := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 1.0
	disc.height = 0.1
	floor_disc.mesh = disc
	floor_disc.position.y = -0.05
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.16, 0.16, 0.17)
	floor_disc.material_override = stone
	_stage.add_child(floor_disc)
	_camera.fov = 32.0
	_camera.position = NEAR
	_camera.rotation.y = PI
	_stage.add_child(_camera)


func _build_form() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left = 0.58
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	scroll.add_child(column)
	UiKit.label(column, "Karakterini yarat", UiKit.TITLE, 22)
	UiKit.row_label(column, "Bu dünyada tek karakterin olur. Adın ve görünüşün sonradan değişmez, ünün onunla yürür. Görünüş güç vermez.", UiKit.DIM)
	_name.placeholder_text = "Adın"
	_name.max_length = int(Balance.num("character.name_max"))
	_name.add_theme_font_size_override("font_size", 18)
	_name.text_changed.connect(func(_text: String) -> void: show_problem(""))
	_name.text_submitted.connect(func(_text: String) -> void: _confirm())
	column.add_child(_name)
	_name.grab_focus.call_deferred()
	for one in ORDER:
		_add_row(column, one)
	var line := UiKit.row(column)
	UiKit.button(line, "Rastgele görünüş", _shuffle)
	UiKit.button(line, "Yakın / uzak", func() -> void: _is_near = not _is_near)
	UiKit.row_label(line, "Döndürmek için karakteri sürükle", UiKit.DIM)
	_problem = UiKit.row_label(column, "", UiKit.WARN)
	_enter = UiKit.button(column, "", _confirm)
	_enter.custom_minimum_size.y = 40
	_be_unsure()
	column.add_child(HSeparator.new())
	UiKit.row_label(column, "Bu dünyada zaten karakterin var mı? Hesap kodunu ya da adını ve parolanı yaz (ikisi de oyunda K ekranında, Hesabım altında).", UiKit.DIM)
	line = UiKit.row(column)
	var code := LineEdit.new()
	code.placeholder_text = "XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX"
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.add_theme_font_size_override("font_size", 13)
	line.add_child(code)
	UiKit.button(line, "Karakterime dön", func() -> void:
		var token := AccountCode.read(code.text)
		if token.is_empty():
			show_problem("Kod yanlış yazılmış.")
		else:
			show_problem("")
			code_given.emit(token))
	line = UiKit.row(column)
	var known_name := LineEdit.new()
	known_name.placeholder_text = "Karakterinin adı"
	known_name.max_length = int(Balance.num("character.name_max"))
	var password := LineEdit.new()
	password.placeholder_text = "Parolan"
	password.secret = true
	password.max_length = 64
	for box: LineEdit in [known_name, password]:
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_font_size_override("font_size", 13)
		line.add_child(box)
	var enter := func() -> void:
		show_problem("Parola sınanıyor...")
		password_given.emit(CharacterSheet.clean_name(known_name.text), password.text)
	password.text_submitted.connect(func(_text: String) -> void: enter.call())
	UiKit.button(line, "Gir", enter)


func _add_row(column: Control, which: Trait) -> void:
	var line := UiKit.row(column)
	var title := UiKit.label(line, TITLES[which], UiKit.DIM)
	title.custom_minimum_size.x = 86
	UiKit.button(line, "◀", _step.bind(which, -1)).custom_minimum_size.x = 34
	var value := UiKit.label(line, "")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_values[which] = value
	if CharacterSheet.options(Balance, which)[0] is Array:
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(22, 18)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(swatch)
		_swatches[which] = swatch
	UiKit.button(line, "▶", _step.bind(which, 1)).custom_minimum_size.x = 34


func _step(which: Trait, by: int) -> void:
	sheet.look[which] = posmod(sheet.look[which] + by, CharacterSheet.options(Balance, which).size())
	_is_near = not WHOLE.has(which)
	if which == Trait.VOICE:
		_voice.pitch_scale = CombatFeedback.PITCHES[sheet.look[which]]
		_voice.play()
	_refresh()


func _shuffle() -> void:
	sheet.look = CharacterSheet.random(Balance, _dice).look
	_refresh()


func _refresh() -> void:
	_be_unsure()
	for which in _values:
		var option: Variant = CharacterSheet.options(Balance, which)[sheet.look[which]]
		_values[which].text = CharacterSheet.label_of(option)
		if _swatches.has(which):
			_swatches[which].color = Color(option[1])
	if _view:
		_view.queue_free()
	_view = FighterView.for_sheet(sheet.copy())
	_stage.add_child(_view)
	_view.setup(_def)
	_view.show_state(_state.to_array(), _state, _def, _rules, 1.0, 1.0)
	_view.rotation.y = _turn


## Karakter kalıcıdır: ikinci basış onaydır.
func _confirm() -> void:
	sheet.name = CharacterSheet.clean_name(_name.text)
	var problem := sheet.problem(Balance)
	if problem != CharacterSheet.Refusal.NONE:
		show_refusal(problem)
		return
	if not _is_sure:
		_is_sure = true
		_enter.text = "%s adıyla gir. Eminsen bir daha bas" % sheet.name
		return
	chosen.emit(sheet.copy())


func _be_unsure() -> void:
	_is_sure = false
	if _enter:
		_enter.text = "Dünyaya gir"


static func _name_rule() -> String:
	return "Ad %d–%d harf olmalı; yalnızca harf, aralarda en çok iki boşluk, kesme ya da kısa çizgi." % [
			int(Balance.num("character.name_min")), int(Balance.num("character.name_max"))]


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn += event.relative.x * 0.01
	elif event.is_action_pressed(&"zoom_in"):
		_is_near = true
	elif event.is_action_pressed(&"zoom_out"):
		_is_near = false
