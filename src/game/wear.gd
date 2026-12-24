class_name Wear
extends RefCounted
## Yapıların ve araçların gözle görülen hasarı (9.52, 9.55): çatlak ve kömürleşme.

const CRACK := preload("res://assets/textures/tex_crack_albedo.png")
const DEEP_CRACK := preload("res://assets/textures/tex_crack_deep_albedo.png")
const CHARRED := preload("res://assets/textures/tex_charred_wood_albedo.png")

static var _cracks: Array[StandardMaterial3D] = []
static var _char: StandardMaterial3D


## band: Mendable.band(). 1 çatlak, 2 çökmeye yakın.
static func show_on(model: Node3D, band: int, is_charred: bool) -> void:
	if _char == null:
		_char = _wrapped(CHARRED, 0.6)
		_cracks = [_wrapped(CRACK, 0.45), _wrapped(DEEP_CRACK, 0.5)]
		for one in _cracks:
			one.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cracks[0].albedo_color.a = 0.75
	if is_charred:
		ModelPaint.cover(model, _char)
	if band > 0:
		ModelPaint.overlay(model, _cracks[band - 1])


static func _wrapped(texture: Texture2D, tiles: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * tiles
	material.roughness = 1.0
	return material
