class_name EssenceSpark
extends Node3D
## Havada asılı öz ışığı, sönmüş bir fenerin iskeletinde yanan alev: Inner Domain'deki Yankı ve hikâyenin yalnızca sahibine görünen izi (B18). Yavaşça süzülür.

const HEIGHT := 1.35
## Yolun rengi (sınıf sırasıyla); ilki sınıfı olmayanın.
const COLORS: Array[Color] = [Color(0.72, 0.7, 0.95), Color(0.95, 0.5, 0.32), Color(0.55, 0.85, 0.45), Color(0.5, 0.65, 1.0), Color(1.0, 0.86, 0.55),
	Color(0.68, 0.45, 0.9), Color(0.4, 0.88, 0.8), Color(0.95, 0.7, 0.35)]
const MODEL := preload("res://assets/models/prop_echo_light.glb")
## Modelin yolun rengini alan malzemesi.
const ACCENT := "mat_essence_accent"

static var _haze: GradientTexture2D

var _core := Node3D.new()
var _clock := 0.0
var _flame: Node3D
var _ribs: Node3D
var _crumbs: Node3D


func _init(color: Color, size: float = 1.0) -> void:
	add_child(_core)
	_core.position.y = HEIGHT
	var model: Node3D = MODEL.instantiate()
	model.scale = Vector3.ONE * size
	ModelPaint.paint(model, ACCENT, color.lightened(0.2), 1.1)
	_flame = model.find_child("Flame", true, false)
	_ribs = model.find_child("Ribs", true, false)
	_crumbs = model.find_child("Crumbs", true, false)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.add_child(model)
	_core.add_child(_halo(1.5 * size, color))
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6 * size
	light.omni_range = 6.0
	light.add_to_group(RichLook.LAMP_GROUP)
	_core.add_child(light)


static func of_path(path: int, size: float = 1.0) -> EssenceSpark:
	return EssenceSpark.new(color_of(path), size)


static func color_of(path: int) -> Color:
	return COLORS[path] if path > 0 and path < COLORS.size() else COLORS[0]


func _process(delta: float) -> void:
	_clock += delta
	_core.position.y = HEIGHT + 0.12 * sin(_clock * 1.3)
	_ribs.rotation.y = _clock * 0.35
	_crumbs.rotation.y = -_clock * 0.8
	_crumbs.position.y = 0.05 * sin(_clock * 0.9)
	_flame.rotation.y = _clock * 1.1
	_flame.scale = Vector3(1.0, 1.0 + 0.1 * sin(_clock * 3.1) + 0.05 * sin(_clock * 7.3), 1.0)


## Alevin çevresinde kenarı olmayan parıltı.
static func _halo(wide: float, color: Color) -> MeshInstance3D:
	if _haze == null:
		_haze = GradientTexture2D.new()
		_haze.gradient = Gradient.new()
		_haze.gradient.offsets = [0.0, 0.25, 0.6, 1.0]
		_haze.gradient.colors = [Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0)]
		_haze.fill = GradientTexture2D.FILL_RADIAL
		_haze.fill_from = Vector2(0.5, 0.5)
		_haze.fill_to = Vector2(1.0, 0.5)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_color = color
	glow.albedo_texture = _haze
	var part := MeshInstance3D.new()
	part.mesh = QuadMesh.new()
	(part.mesh as QuadMesh).size = Vector2.ONE * wide
	part.material_override = glow
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
