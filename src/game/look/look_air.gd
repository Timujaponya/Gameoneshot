class_name LookAir
extends RefCounted
## Zengin görünümün göğü, ışığı ve sisi (B20). DaySky ile aynı girdileri alır. Görüş uzaklığı kaliteye göre değişmez:
## hacimsel sis kapanınca payı uzak sise eklenir, düşük ayar rakibi daha uzaktan göstermez.

const SKY := preload("res://src/game/look/sky.gdshader")

## Karanlığa göre sıra: gündüz, akşam, gece. Güneşin geldiği yön, rengi ve gücü.
const SUN_FROM: Array[Vector3] = [Vector3(-0.55, 0.62, -0.5), Vector3(-0.62, 0.3, -0.72), Vector3(-0.5, 0.6, -0.62)]
const SUN_COLOR: Array[Color] = [Color(1.0, 0.93, 0.8), Color(1.0, 0.62, 0.36), Color(0.66, 0.76, 0.95)]
const SUN_ENERGY: Array[float] = [3.0, 3.2, 0.9]
const SKY_TOP: Array[Color] = [Color(0.36, 0.43, 0.5), Color(0.13, 0.18, 0.27), Color(0.035, 0.045, 0.065)]
const SKY_RIM: Array[Color] = [Color(0.6, 0.62, 0.6), Color(0.36, 0.33, 0.35), Color(0.1, 0.12, 0.15)]
const CLOUD: Array[Color] = [Color(0.5, 0.52, 0.54), Color(0.36, 0.29, 0.31), Color(0.06, 0.075, 0.105)]
const SKY_GLOW: Array[Color] = [Color(0.7, 0.66, 0.55), Color(1.0, 0.5, 0.22), Color(0.3, 0.38, 0.5)]
const AMBIENT: Array[Color] = [Color(0.52, 0.58, 0.64), Color(0.38, 0.47, 0.64), Color(0.36, 0.42, 0.5)]
const AMBIENT_ENERGY: Array[float] = [0.85, 1.25, 1.2]
const MIST: Array[Color] = [Color(0.62, 0.66, 0.68), Color(0.5, 0.54, 0.62), Color(0.45, 0.5, 0.56)]
const EXPOSURE: Array[float] = [1.0, 1.1, 1.35]
## Kapalı havanın göğü (DaySky.CLOUD kadar koyu: açık renkli iskelet sisin önünde seçilir) ve toz fırtınasının göğü.
const OVERCAST: Array[Color] = [Color(0.27, 0.295, 0.32), Color(0.19, 0.2, 0.235), Color(0.05, 0.06, 0.08)]
const DUST: Array[Color] = [Color(0.5, 0.4, 0.28), Color(0.34, 0.23, 0.16), Color(0.08, 0.065, 0.05)]
## Mevsim sırasıyla: otun kuruluğu, dağdaki karın kalınlığı.
const DRY: Array[float] = [0.1, 0.35, 0.85, 0.7]
const SNOW: Array[float] = [0.65, 0.5, 0.6, 1.0]
## Hacimsel sisle toplamı DaySky.FOG'dur.
const FOG := 0.0075
const VOLUME_FOG := 0.004

var environment := Environment.new()

var _sky := ShaderMaterial.new()
## Sahnenin kendi güneşi; görünüm kapanınca geri konur.
var _rest: Dictionary[StringName, Variant] = {}


func _init() -> void:
	_sky.shader = SKY
	_sky.set_shader_parameter("paint", LookPaint.paint())
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.4
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.14
	environment.adjustment_saturation = 1.02
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 2.6
	environment.ssao_light_affect = 0.15
	environment.ssil_intensity = 0.8
	environment.ssr_max_steps = 48
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.fog_enabled = true
	environment.fog_sun_scatter = 0.25
	environment.volumetric_fog_density = VOLUME_FOG
	environment.volumetric_fog_anisotropy = 0.55
	environment.volumetric_fog_length = 80.0
	environment.volumetric_fog_ambient_inject = 0.35


## Görünen pahalı işler kaliteyle açılır (Settings.quality).
func set_quality(quality: int) -> void:
	environment.ssao_enabled = quality >= 2
	environment.volumetric_fog_enabled = quality >= 2
	environment.ssil_enabled = quality >= 3
	environment.ssr_enabled = quality >= 3
	# Az örnekli yumuşak gölgenin kenarı noktalı görünür.
	_soften([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
			RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality])


func light(sun: DirectionalLight3D, dark: float, air: Climate.Air) -> void:
	# Hava göğü kapatır, güneşi yumuşatır; en kötüsünde bile yakındaki rakip seçilir (B20 Okunabilirlik).
	var cover := clampf(sqrt((1.0 - air.sight) / 0.3), 0.0, 1.0)
	var veil := (at_hour(OVERCAST, dark) as Color).lerp(at_hour(DUST, dark), air.grit)
	_hold(sun)
	var from: Vector3 = at_hour(SUN_FROM, dark)
	sun.transform = Transform3D(Basis.looking_at(-from.normalized()), sun.position)
	sun.light_color = (at_hour(SUN_COLOR, dark) as Color).lerp(veil.lightened(0.5), cover * 0.7)
	sun.light_energy = at_hour(SUN_ENERGY, dark) * lerpf(1.0, lerpf(1.1, 0.95, dark), cover)
	sun.shadow_opacity = lerpf(1.0, 0.35, cover)
	# Kapalı havada su göğü yansıtır; güneş parıltısı zemini kırağı gibi gösterir.
	sun.light_specular = clampf(1.0 - cover * 1.6, 0.0, 1.0)
	sun.light_volumetric_fog_energy = lerpf(0.9, 1.3, 1.0 - absf(dark * 2.0 - 1.0)) * lerpf(1.0, 0.5, cover)
	var top := (at_hour(SKY_TOP, dark) as Color).lerp(veil * 0.8, cover)
	var rim := (at_hour(SKY_RIM, dark) as Color).lerp(veil, cover)
	_show_sky(top, rim, (at_hour(CLOUD, dark) as Color).lerp(veil * 0.75, cover), (at_hour(SKY_GLOW, dark) as Color) * (1.0 - cover), cover)
	environment.ambient_light_color = (at_hour(AMBIENT, dark) as Color).lerp(veil.lightened(0.3), cover * 0.4)
	# Kapalı havada güneşin, gecede ayın yerini göğün donuk ışığı tutar; savaşçılar sade görünümdeki kadar seçilir.
	environment.ambient_light_energy = at_hour(AMBIENT_ENERGY, dark) * (1.0 + lerpf(1.6, 1.3, dark) * cover)
	environment.tonemap_exposure = at_hour(EXPOSURE, dark)
	environment.fog_light_color = rim.lerp(top, 0.35 * (1.0 - cover))
	# Gök de sisin rengine döner; yoksa sisli tepe gökten parlak durur.
	environment.fog_sky_affect = lerpf(0.3, 0.95, cover)
	environment.volumetric_fog_albedo = (at_hour(MIST, dark) as Color).lerp(veil.lightened(0.3), cover * 0.6)
	_thicken(DaySky.THICKEST * (1.0 - air.sight))
	_tell(&"look_wet", minf(1.0, maxf(air.mud, air.rain) * 1.4))
	_tell(&"look_wind", air.wind if air.wind.length() > 0.5 else Vector2(0.5, 0.2))


## Inner Domain ve kapalı zindan: saat ve hava yoktur.
func light_inside(sun: DirectionalLight3D) -> void:
	_hold(sun)
	sun.light_color = Color(0.7, 0.7, 0.9)
	sun.light_energy = 0.9
	sun.shadow_opacity = 1.0
	sun.light_specular = 1.0
	sun.light_volumetric_fog_energy = 0.6
	_show_sky(Color(0.035, 0.025, 0.06), Color(0.09, 0.065, 0.14), Color(0.07, 0.05, 0.12), Color(0.2, 0.16, 0.34), 0.0)
	environment.ambient_light_color = Color(0.42, 0.4, 0.55)
	environment.ambient_light_energy = 2.0
	environment.tonemap_exposure = 1.25
	environment.fog_sky_affect = 0.3
	environment.fog_light_color = Color(0.07, 0.05, 0.11)
	environment.volumetric_fog_albedo = Color(0.5, 0.46, 0.62)
	_thicken(0.0)


func set_season(dry: float, snow: float) -> void:
	_tell(&"look_dry", dry)
	_tell(&"look_snow", snow)


## Güneşi sahnenin kendi ayarına döndürür.
func let_go(sun: DirectionalLight3D) -> void:
	_soften(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	for field in _rest:
		sun.set(field, _rest[field])
	_rest.clear()


## Üç saat arasında ara değer.
static func at_hour(values: Array, dark: float) -> Variant:
	return lerp(values[0], values[1], dark * 2.0) if dark < 0.5 else lerp(values[1], values[2], dark * 2.0 - 1.0)


func _hold(sun: DirectionalLight3D) -> void:
	if not _rest.is_empty():
		return
	for field: StringName in [&"transform", &"light_color", &"light_energy", &"light_angular_distance", &"directional_shadow_max_distance",
			&"light_volumetric_fog_energy", &"light_specular", &"shadow_blur", &"shadow_opacity"]:
		_rest[field] = sun.get(field)
	sun.light_angular_distance = 0.35
	sun.shadow_blur = 1.0
	sun.directional_shadow_max_distance = 70.0


func _show_sky(top: Color, rim: Color, cloud: Color, glow: Color, cover: float) -> void:
	_sky.set_shader_parameter("top", top)
	_sky.set_shader_parameter("rim", rim)
	_sky.set_shader_parameter("cloud", cloud)
	_sky.set_shader_parameter("glow", glow)
	_sky.set_shader_parameter("cover", cover)


func _thicken(extra: float) -> void:
	environment.fog_density = extra + (FOG if environment.volumetric_fog_enabled else DaySky.FOG)


static func _tell(what: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, value)


static func _soften(quality: RenderingServer.ShadowQuality) -> void:
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(quality)
