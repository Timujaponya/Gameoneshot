class_name Portrait
extends Control
## Sol alttaki portre ve genel seviye (B19). Karakterin kendi yüzü ve başlığı ayrı bir küçük sahnede,
## yalnızca görünüşü değişince çizilir. Gösterilecek yüz gelene kadar gizlidir.

const SIDE := 84.0
const BADGE := 26.0
## Kare başlıkla birlikte omuzları da alır.
const EYE := Vector3(0.0, 1.62, -1.05)

var _port := SubViewport.new()
var _view: FighterView
var _level := Label.new()


func _init() -> void:
	visible = false
	custom_minimum_size = Vector2(SIDE, SIDE)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	_port.own_world_3d = true
	_port.msaa_3d = Viewport.MSAA_4X
	# Arayüz büyütülünce de net kalsın.
	_port.size = Vector2i.ONE * int(SIDE * 2.0)
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_port)
	_build_stage()
	var picture := TextureRect.new()
	picture.texture = _port.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _edge(false))
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_level.add_theme_stylebox_override("normal", _edge(true))
	_level.theme_type_variation = &"Strong"
	_level.add_theme_color_override("font_color", UiKit.TITLE)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level.custom_minimum_size = Vector2(BADGE, BADGE)
	_level.position = Vector2(SIDE - BADGE * 0.7, SIDE - BADGE * 0.85)
	add_child(_level)


static func _edge(is_filled: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = is_filled
	style.bg_color = UiKit.INK
	style.border_color = UiKit.FRAME
	style.set_border_width_all(1 if is_filled else 2)
	return style


func show_face(sheet: CharacterSheet, def: FighterDef) -> void:
	if _view:
		_view.queue_free()
	_view = FighterView.for_sheet(sheet)
	_port.add_child(_view)
	_view.setup(def)
	var still := FighterState.new()
	still.health = def.health
	still.grounded = true
	still.gear = def.gear.duplicate()
	_view.show_state(still.to_array(), still, def, CombatRules.load_from(Balance), 1.0, 1.0)
	_view.rotation.y = 0.3
	# Silah yüzün önüne girmesin.
	_view.hide_weapons()
	visible = true
	_port.render_target_update_mode = SubViewport.UPDATE_ONCE


func show_level(level: int) -> void:
	_level.text = str(level)


func _build_stage() -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.06, 0.065, 0.075)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.6, 0.64, 0.72)
	air.environment.ambient_light_energy = 0.6
	_port.add_child(air)
	# Yandan ateş, arkadan soğuk ışık (B20).
	for one: Array in [[Vector3(-1.4, 2.3, -2.0), Color(1.0, 0.82, 0.62), 2.4], [Vector3(1.6, 2.0, 1.4), Color(0.5, 0.65, 0.9), 2.4]]:
		var lamp := OmniLight3D.new()
		lamp.position = one[0]
		lamp.light_color = one[1]
		lamp.light_energy = one[2]
		lamp.omni_range = 6.0
		_port.add_child(lamp)
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.position = EYE
	camera.rotation.y = PI
	_port.add_child(camera)
