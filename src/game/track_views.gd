class_name TrackViews
extends MultiMeshInstance3D
## Yerdeki izler (10.7): ayak ve pati izi, kan, ezilmiş zemin, soğumuş kül. Yalnızca karakterin seçebildikleri gelir;
## eskidikçe silikleşir. Okunup izlenen iz sıcak renkte, uzmanın gördüğü tutarsızlık soluk mavi çizilir.

const FOOT := Color(0.03, 0.028, 0.025)
const COLORS: Array[Color] = [FOOT, FOOT, Color(0.2, 0.015, 0.01), Color(0.06, 0.05, 0.04), Color(0.16, 0.155, 0.15)]
const FOLLOWED := Color(0.62, 0.42, 0.14)
const STRANGE := Color(0.32, 0.46, 0.62)
const SIZES: Array[float] = [0.8, 0.95, 1.1, 3.0, 2.6]
const TEXEL := 48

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
uniform sampler2D atlas : filter_linear;
varying float slot;
void vertex() { slot = INSTANCE_CUSTOM.x; }
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * texture(atlas, vec2((slot + clamp(UV.x, 0.02, 0.98)) / 5.0, UV.y)).r;
}"""
	material.set_shader_parameter("atlas", ImageTexture.create_from_image(_draw_atlas()))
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


static func _draw_atlas() -> Image:
	var atlas := Image.create_empty(TEXEL * 5, TEXEL, false, Image.FORMAT_R8)
	for slot in 5:
		for x in TEXEL:
			for y in TEXEL:
				var at := (Vector2(x, y) + Vector2.ONE * 0.5) / TEXEL - Vector2.ONE * 0.5
				atlas.set_pixel(slot * TEXEL + x, y, Color(_shape(slot, at), 0, 0))
	return atlas


## Şeklin noktadaki koyuluğu; ileri yön -y'dir.
static func _shape(slot: int, at: Vector2) -> float:
	var ink := 0.0
	match slot:
		Tracks.Mark.FOOT:
			# Art arda iki ayak: taban ve topuk.
			for side: float in [-1.0, 1.0]:
				var foot := at - Vector2(0.13 * side, 0.2 * side)
				ink = maxf(ink, maxf(_blot(foot + Vector2(0, 0.05), Vector2(0.055, 0.1)), _blot(foot - Vector2(0, 0.09), Vector2(0.045, 0.05))))
		Tracks.Mark.PAW:
			for side: float in [-1.0, 1.0]:
				var paw := at - Vector2(0.15 * side, 0.2 * side)
				ink = maxf(ink, _blot(paw - Vector2(0, 0.03), Vector2(0.065, 0.06)))
				for toe in 4:
					ink = maxf(ink, _blot(paw - Vector2((toe - 1.5) * 0.05, -0.09 + absf(toe - 1.5) * 0.02), Vector2(0.018, 0.045)))
		Tracks.Mark.BLOOD:
			for i in 9:
				var out := Vector2.from_angle(i * 2.4) * 0.045 * i
				ink = maxf(ink, _blot(at - out, Vector2.ONE * (0.12 - 0.01 * i)))
		Tracks.Mark.STRUGGLE:
			for i in 14:
				var middle := Vector2.from_angle(i * 2.4) * (0.08 + 0.025 * i)
				ink = maxf(ink, 0.7 * _blot((at - middle).rotated(i * 1.3), Vector2(0.025, 0.09)))
		Tracks.Mark.ASHES:
			ink = clampf(1.6 - at.length() * 4.0, 0.0, 1.0) * (0.75 + 0.25 * sin(at.x * 60.0) * cos(at.y * 53.0))
	return ink


static func _blot(at: Vector2, size: Vector2) -> float:
	return clampf((1.0 - (at / size).length()) * 4.0, 0.0, 1.0)
