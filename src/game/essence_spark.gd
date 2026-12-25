class_name EssenceSpark
extends Node3D
## Havada asılı öz ışığı: Inner Domain'deki Yankı ve hikâyenin yalnızca sahibine görünen izi (B18). Yavaşça süzülür.

const HEIGHT := 1.35
## Yolun rengi (sınıf sırasıyla); ilki sınıfı olmayanın.
const COLORS: Array[Color] = [Color(0.72, 0.7, 0.95), Color(0.95, 0.5, 0.32), Color(0.55, 0.85, 0.45), Color(0.5, 0.65, 1.0), Color(1.0, 0.86, 0.55),
	Color(0.68, 0.45, 0.9), Color(0.4, 0.88, 0.8), Color(0.95, 0.7, 0.35)]
const SHARDS := 5

var _core := Node3D.new()
var _clock := 0.0


func _init(color: Color, size: float = 1.0) -> void:
	add_child(_core)
	_core.position.y = HEIGHT
	_core.add_child(_ball(0.11 * size, color.lightened(0.55), 1.0))
	_core.add_child(_ball(0.2 * size, color, 0.35))
	_core.add_child(_ball(0.36 * size, color, 0.1))
	for i in SHARDS:
		var shard := _ball(0.035 * size, color.lightened(0.3), 0.9)
		var angle := TAU * i / SHARDS
		shard.position = Vector3(cos(angle), sin(i * 2.1) * 0.6, sin(angle)) * 0.5 * size
		_core.add_child(shard)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6 * size
	light.omni_range = 6.0
	light.add_to_group(RichLook.LAMP_GROUP)
	_core.add_child(light)


static func of_path(path: int, size: float = 1.0) -> EssenceSpark:
	return EssenceSpark.new(COLORS[path] if path > 0 and path < COLORS.size() else COLORS[0], size)


func _process(delta: float) -> void:
	_clock += delta
	_core.position.y = HEIGHT + 0.12 * sin(_clock * 1.3)
	_core.rotation.y = _clock * 0.7


static func _ball(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = glow
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
