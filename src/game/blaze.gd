class_name Blaze
extends Node3D
## Yanan parçanın ya da aracın alevi ve dumanı (9.52).

const FLAMES := preload("res://assets/textures/tex_flame_sheet.png")
const PUFF := preload("res://assets/textures/tex_smoke_puff.png")
const SMOKE := Color(0.24, 0.24, 0.25, 0.8)
## Alev dokusu SIDE x SIDE karedir.
const SIDE := 4
const RATE := 14.0

static var _frames: Array[StandardMaterial3D] = []
static var _smoke: StandardMaterial3D

var _flames: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _height := 1.0
var _time := 0.0


## center, size: yanan kutu. has_light: kalabalık yangında her alev ışık saçmaz.
static func over(center: Vector3, size: Vector3, has_light: bool) -> Blaze:
	_prepare()
	var blaze := Blaze.new()
	blaze.position = center
	blaze._time = center.x * 1.7 + center.z * 2.3
	blaze._height = size.y
	var count := 7
	for i in count:
		var spot := Vector3(fposmod(i * 0.62 + 0.1, 1.0) - 0.5, 0, fposmod(i * 0.38 + 0.3, 1.0) - 0.5) * (size + Vector3(0.12, 0, 0.12))
		# Bir kısmı üstte, bir kısmı yüzünde yanar.
		spot.y = size.y * (0.5 if i % 2 == 0 else fposmod(i * 0.29, 1.0) - 0.5)
		if i % 2 == 1:
			var side := 1.0 if i % 4 == 1 else -1.0
			if size.x > size.z:
				spot.z = (size.z * 0.5 + 0.08) * side
			else:
				spot.x = (size.x * 0.5 + 0.08) * side
		blaze._flames.append(blaze._add(Vector2(0.95, 1.5), spot, _frames[0]))
	for i in 3:
		blaze._puffs.append(blaze._add(Vector2.ONE * 2.4, Vector3.ZERO, _smoke))
	if has_light:
		blaze._light = OmniLight3D.new()
		blaze._light.light_color = Color(1.0, 0.55, 0.25)
		blaze._light.omni_range = 9.0
		blaze._light.position = Vector3(0, size.y * 0.5 + 0.8, 0)
		blaze.add_child(blaze._light)
		SoundBank.add_loop(blaze, SoundBank.FIRE, -4.0, 34.0)
	blaze._flicker()
	return blaze


func _process(delta: float) -> void:
	_time += delta
	_flicker()


func _flicker() -> void:
	for i in _flames.size():
		_flames[i].material_override = frame_at(_time, i)
		_flames[i].scale = Vector3.ONE * (0.9 + 0.12 * (i % 3) + 0.06 * sin(_time * 7.0 + i))
	for i in _puffs.size():
		var rise := fposmod(_time * 0.22 + i / 3.0, 1.0)
		_puffs[i].position = Vector3(rise * 1.4, _height * 0.5 + 0.8 + rise * 5.0, 0.3 * i - 0.3)
		_puffs[i].scale = Vector3.ONE * (0.4 + rise * 1.7)
		_puffs[i].transparency = 0.3 + 0.7 * rise
	if _light:
		_light.light_energy = 2.2 + 0.5 * sin(_time * 11.0) + 0.3 * sin(_time * 23.0)


## Alevin o andaki karesi; seed aynı anda yanan alevleri ayırır.
static func frame_at(time: float, seed: int) -> StandardMaterial3D:
	_prepare()
	return _frames[(int(time * RATE) + seed * 5) % _frames.size()]


## Verilen renkte, kameraya dönük duman topağı.
static func puff(color: Color) -> StandardMaterial3D:
	return ModelPaint.painted(_smoke_of(), color)


static func _smoke_of() -> StandardMaterial3D:
	_prepare()
	return _smoke


static func _prepare() -> void:
	if _smoke:
		return
	for i in SIDE * SIDE:
		var frame := _billboard(FLAMES, BaseMaterial3D.BILLBOARD_FIXED_Y)
		frame.uv1_scale = Vector3(1.0 / SIDE, 1.0 / SIDE, 1.0)
		frame.uv1_offset = Vector3(i % SIDE, i / SIDE, 0) / SIDE
		_frames.append(frame)
	_smoke = _billboard(PUFF, BaseMaterial3D.BILLBOARD_ENABLED)
	_smoke.albedo_color = SMOKE


static func _billboard(texture: Texture2D, mode: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = mode
	material.billboard_keep_scale = true
	return material


func _add(size: Vector2, at: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
