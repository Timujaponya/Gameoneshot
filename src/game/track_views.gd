class_name TrackViews
extends MultiMeshInstance3D
## Yerdeki izler (10.7): ayak ve pati izi, kan, ezilmiş zemin, soğumuş kül. Yalnızca karakterin seçebildikleri gelir;
## eskidikçe silikleşir. Okunup izlenen iz sıcak renkte, uzmanın gördüğü tutarsızlık soluk mavi çizilir.

const FOOT := Color(0.03, 0.028, 0.025)
const COLORS: Array[Color] = [FOOT, FOOT, Color(0.2, 0.015, 0.01), Color(0.06, 0.05, 0.04), Color(0.16, 0.155, 0.15)]
const FOLLOWED := Color(0.62, 0.42, 0.14)
const STRANGE := Color(0.32, 0.46, 0.62)
const SIZES: Array[float] = [0.8, 0.95, 1.1, 3.0, 2.6]
const ATLAS := preload("res://assets/textures/tex_tracks_atlas.png")

var _shown: Array[Tracks.Print] = []


func _ready() -> void:
	var mesh := QuadMesh.new()
	mesh.orientation = PlaneMesh.FACE_Y
	mesh.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	# Atlas beş şekli yan yana tutar; INSTANCE_CUSTOM.x hangisi olduğunu söyler.
	material.shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
uniform sampler2D atlas : filter_linear_mipmap;
varying float slot;
void vertex() { slot = INSTANCE_CUSTOM.x; }
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * texture(atlas, vec2((slot + clamp(UV.x, 0.02, 0.98)) / 5.0, UV.y)).a;
}"""
	material.set_shader_parameter("atlas", ATLAS)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func show_prints(prints: Array[Tracks.Print], arena: CombatArena) -> void:
	if prints == _shown:
		return
	_shown = prints
	if multimesh.instance_count < prints.size():
		multimesh.instance_count = 64
	multimesh.visible_instance_count = prints.size()
	for i in prints.size():
		var one := prints[i]
		var step := 0.3
		var here := arena.base_height(one.at.x, one.at.y)
		# Yokuşta iz zemine yatar.
		var up := Vector3(arena.base_height(one.at.x - step, one.at.y) - arena.base_height(one.at.x + step, one.at.y), step * 2.0,
				arena.base_height(one.at.x, one.at.y - step) - arena.base_height(one.at.x, one.at.y + step)).normalized()
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, one.yaw).slide(up).normalized()
		var basis := Basis(ahead.cross(up), up, -ahead) * SIZES[one.mark]
		multimesh.set_instance_transform(i, Transform3D(basis, Vector3(one.at.x, here + 0.035 + i * 0.0002, one.at.y)))
		var color := STRANGE if one.is_strange else (FOLLOWED if one.is_followed else COLORS[one.mark])
		multimesh.set_instance_color(i, Color(color, clampf(0.25 + one.clarity * 0.75, 0.0, 0.92)))
		multimesh.set_instance_custom_data(i, Color(one.mark, 0, 0))
