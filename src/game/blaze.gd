class_name Blaze
extends Node3D
## Yanan parçanın ya da aracın alevi ve dumanı (9.52). Geçici şekildir (ASSETS_TODO.md).

const FLAME := Color(1.0, 0.5, 0.16)
const SMOKE := Color(0.2, 0.2, 0.21)

var _flames: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _height := 1.0
var _time := 0.0


## center, size: yanan kutu. has_light: kalabalık yangında her alev ışık saçmaz.
static func over(center: Vector3, size: Vector3, has_light: bool) -> Blaze:
	var blaze := Blaze.new()
	blaze.position = center
	blaze._time = center.x * 1.7 + center.z * 2.3
	blaze._height = size.y
	var count := 7
	for i in count:
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = 0.32
		flame.height = 1.2
		flame.radial_segments = 6
		var spot := Vector3(fposmod(i * 0.62 + 0.1, 1.0) - 0.5, 0, fposmod(i * 0.38 + 0.3, 1.0) - 0.5) * (size + Vector3(0.12, 0, 0.12))
		# Bir kısmı üstte, bir kısmı yüzünde yanar.
		spot.y = size.y * (0.5 if i % 2 == 0 else fposmod(i * 0.29, 1.0) - 0.5)
		if i % 2 == 1:
			var side := 1.0 if i % 4 == 1 else -1.0
			if size.x > size.z:
				spot.z = (size.z * 0.5 + 0.08) * side
			else:
				spot.x = (size.x * 0.5 + 0.08) * side
		blaze._flames.append(blaze._add(flame, spot, FLAME.lightened(0.12 * (i % 3)), 0.12))
	for i in 3:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 8
		ball.rings = 4
		blaze._puffs.append(blaze._add(ball, Vector3.ZERO, SMOKE, 0.2))
	if has_light:
		blaze._light = OmniLight3D.new()
		blaze._light.light_color = Color(1.0, 0.55, 0.25)
		blaze._light.omni_range = 9.0
		blaze._light.position = Vector3(0, size.y * 0.5 + 0.8, 0)
		blaze.add_child(blaze._light)
	blaze._flicker()
	return blaze


func _process(delta: float) -> void:
	_time += delta
	_flicker()


func _flicker() -> void:
	for i in _flames.size():
		var tall := 0.75 + 0.3 * sin(_time * 9.0 + i * 2.1) + 0.15 * sin(_time * 17.0 + i)
		_flames[i].scale = Vector3(0.8 + 0.2 * sin(_time * 7.0 + i), tall, 0.8 + 0.2 * cos(_time * 8.0 + i))
	for i in _puffs.size():
		var rise := fposmod(_time * 0.22 + i / 3.0, 1.0)
		_puffs[i].position = Vector3(rise * 1.4, _height * 0.5 + 0.8 + rise * 5.0, 0.3 * i - 0.3)
		_puffs[i].scale = Vector3.ONE * (0.4 + rise * 1.7)
		_puffs[i].transparency = 0.3 + 0.7 * rise
	if _light:
		_light.light_energy = 2.2 + 0.5 * sin(_time * 11.0) + 0.3 * sin(_time * 23.0)


func _add(mesh: Mesh, at: Vector3, color: Color, clear: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color, 1.0 - clear)
	mesh.surface_set_material(0, material)
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
