class_name WeatherView
extends Node3D
## Oyuncunun çevresindeki yağmur, kar, toz ve rüzgâr sesi (B17 yağış). Biyom sınırında hava birkaç saniyede geçer.

const FLAKE := preload("res://assets/textures/tex_snowflake.png")
const ASH_FLAKE := preload("res://assets/textures/tex_ash_flake.png")
const PUFF := preload("res://assets/textures/tex_dust_puff.png")
const AREA := Vector3(16, 5, 16)
const HEIGHT := 7.0
## Biyomdan biyoma geçişte saniyede kapanan pay.
const EASE := 1.2
const MUFFLED := 0.35
const ASH := Color(0.62, 0.6, 0.58, 0.8)
## Tipide savrulan kar bulutu; yanında rüzgârın çizgi gibi sürdüğü taneler (_gale) olur.
const DRIFT := Color(0.86, 0.89, 0.95, 0.28)
const DUST := Color(0.62, 0.5, 0.34, 0.06)

## Ekranda gösterilen, yumuşatılmış hava.
var sky := Climate.Air.new()

var _rain := GPUParticles3D.new()
var _snow := GPUParticles3D.new()
var _dust := GPUParticles3D.new()
var _drift := GPUParticles3D.new()
var _gale := GPUParticles3D.new()
var _ash := GPUParticles3D.new()
var _wind_sound := AudioStreamPlayer.new()
var _rain_sound := AudioStreamPlayer.new()
var _has_sky := false


func _ready() -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.42, 0.012)
	_set_up(_rain, drop, Color(0.72, 0.78, 0.86, 0.4), 1800, 0.5, Vector2(17, 21), null)
	var flake := QuadMesh.new()
	flake.size = Vector2(0.16, 0.16)
	_set_up(_snow, flake, Color(0.93, 0.95, 1.0, 0.9), 3600, 4.0, Vector2(1.6, 2.4), FLAKE)
	_set_up(_ash, flake, ASH, 500, 6.0, Vector2(0.9, 1.5), ASH_FLAKE)
	var cloud := QuadMesh.new()
	cloud.size = Vector2(1.7, 1.1)
	_set_up(_dust, cloud, DUST, 170, 3.0, Vector2(0.1, 0.5), PUFF)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.022, 0.4, 0.022)
	_set_up(_gale, streak, Color(0.94, 0.96, 1.0, 0.7), 4800, 2.2, Vector2(1.6, 2.4), null)
	cloud = cloud.duplicate()
	cloud.size = Vector2(3.2, 0.9)
	_set_up(_drift, cloud, DRIFT, 420, 3.0, Vector2(0.1, 0.5), PUFF)
	for pair: Array in [[_wind_sound, SoundBank.WIND], [_rain_sound, SoundBank.RAIN]]:
		pair[0].stream = pair[1]
		pair[0].volume_db = -80.0
		pair[0].bus = SoundBank.AMBIENCE
		add_child(pair[0])
		pair[0].play()


## is_indoors: damın altında yağış görünmez, sesi boğuk gelir.
func show_sky(now: Climate.Air, is_snow: bool, at: Vector3, delta: float, is_indoors: bool = false) -> void:
	var share := 1.0 - exp(-EASE * delta) if _has_sky else 1.0
	_has_sky = true
	for field: StringName in [&"rain", &"grit", &"sight", &"hush", &"wind", &"mud"]:
		sky.set(field, lerp(sky.get(field), now.get(field), share))
	sky.kind = now.kind
	global_position = at + Vector3.UP * HEIGHT
	var falls := 0.0 if is_indoors else 1.0
	var hush := MUFFLED if is_indoors else 1.0
	_pour(_rain, 0.0 if is_snow else sky.rain * falls)
	_pour(_snow, sky.rain * falls if is_snow else 0.0)
	_pour(_ash, sky.grit * falls if now.kind == Climate.Kind.ASH else 0.0)
	_pour(_dust, sky.grit * falls if now.kind == Climate.Kind.DUST else 0.0)
	var gale := clampf(sky.rain * 2.0 - 1.0, 0.0, 1.0) if is_snow else 0.0
	_pour(_drift, gale * falls)
	_pour(_gale, gale * falls)
	for one: GPUParticles3D in [_dust, _drift]:
		one.position.y = 2.0 - HEIGHT
	_wind_sound.volume_db = linear_to_db(clampf(sky.wind.length() / 12.0, 0.0, 1.0) ** 1.5 * 0.5 * hush + 0.0001)
	_rain_sound.volume_db = linear_to_db((0.0 if is_snow else sky.rain) * 0.22 * hush + 0.0001)


## Kapalı yerde hava görünmez, duyulmaz.
func hush() -> void:
	for one: GPUParticles3D in [_rain, _snow, _dust, _drift, _gale, _ash]:
		one.emitting = false
	_wind_sound.volume_db = -80.0
	_rain_sound.volume_db = -80.0
	_has_sky = false


## Taneler kendi hızıyla düşer, rüzgârın hızıyla yana gider. Yağdıkları kutu rüzgârın geldiği yana kayar; yoksa sert
## rüzgârda hepsi oyuncuya varmadan geçer, tipi seyrek kalır.
func _pour(what: GPUParticles3D, amount: float) -> void:
	what.emitting = amount > 0.02
	if not what.emitting:
		return
	what.amount_ratio = clampf(amount, 0.05, 1.0)
	var fall: Vector2 = what.get_meta(&"fall")
	var speed := (fall.x + fall.y) * 0.5 * (1.0 + sky.wind.length() * 0.05)
	var way := Vector3(sky.wind.x, -speed, sky.wind.y)
	var drift := sky.wind * (HEIGHT - 1.5) / speed
	if what not in [_dust, _drift]:
		what.position = Vector3(-drift.x, 0.0, -drift.y)
	var flow: ParticleProcessMaterial = what.process_material
	flow.direction = way.normalized()
	flow.initial_velocity_min = way.length() * 0.9
	flow.initial_velocity_max = way.length() * 1.1


func _set_up(what: GPUParticles3D, mesh: PrimitiveMesh, color: Color, amount: int, life: float, fall: Vector2, texture: Texture2D) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	# Kameranın burnundaki tane ekranı kapatmaz.
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 1.5
	paint.distance_fade_max_distance = 6.0
	if texture:
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.albedo_texture = texture
	mesh = mesh.duplicate()
	mesh.material = paint
	what.draw_pass_1 = mesh
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = AREA
	flow.spread = 3.0
	flow.particle_flag_align_y = texture == null
	what.process_material = flow
	what.set_meta(&"fall", fall)
	what.amount = amount
	what.lifetime = life
	what.preprocess = life
	what.local_coords = false
	what.emitting = false
	what.visibility_aabb = AABB(-Vector3.ONE * 40.0, Vector3.ONE * 80.0)
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(what)
