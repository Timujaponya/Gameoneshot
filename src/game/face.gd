class_name Face
extends RefCounted
## Yaratımda seçilen yüz, saç ve sakal (B8 Karakter yaratımı). Geçici basit şekillerden kurulur (ASSETS_TODO.md).
## Yer ve ölçü chr_wanderer.glb başlığına göredir: boyun 1,53 m, yüzün önü -Z.

const Trait := CharacterSheet.Trait
const CENTER := Vector3(0, 1.67, -0.015)
## Hazır yüzler: [kafa eni, boyu, çene eni, elmacık çöküklüğü].
const SHAPES: Array[Vector4] = [
	Vector4(0.092, 0.122, 0.074, 0.0), Vector4(0.099, 0.114, 0.07, 0.0), Vector4(0.086, 0.132, 0.06, 0.0), Vector4(0.088, 0.125, 0.056, 0.5),
]
## Vücut tipinin eni ve derinliği. Yalnızca görünüştür; isabet kutusu aynıdır.
const BODIES: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(1.13, 1.16), Vector2(0.9, 0.9)]


## Parçaları [ağ düğümü, rengi] olarak verir; malzemeyi çizen takar ki yara ve parlama işlesin.
static func build(look: PackedByteArray, balance: Node) -> Array[Array]:
	var parts: Array[Array] = []
	var skin := CharacterSheet.color_of(balance, look, Trait.SKIN)
	var hair := CharacterSheet.color_of(balance, look, Trait.HAIR_COLOR)
	var shape := SHAPES[mini(look[Trait.FACE], SHAPES.size() - 1)]
	var jaw := shape.z * (1.0 + 0.1 * (look[Trait.JAW] - CharacterSheet.MIDDLE))
	var nose := 1.0 + 0.2 * (look[Trait.NOSE] - CharacterSheet.MIDDLE)
	var brow := 0.004 * (CharacterSheet.MIDDLE - look[Trait.BROW])
	var front := -0.1

	var neck := CylinderMesh.new()
	neck.top_radius = 0.05
	neck.bottom_radius = 0.062
	neck.height = 0.14
	_put(parts, neck, Vector3(0, -0.13, 0.015), skin.darkened(0.08))
	_put(parts, _ball(shape.x, shape.y, 0.105), Vector3(0, 0.02, 0), skin)
	_put(parts, _ball(jaw, 0.062, 0.078), Vector3(0, -0.068, -0.022), skin)
	for side: float in [-1.0, 1.0]:
		_put(parts, _ball(0.013, 0.027, 0.018), Vector3(shape.x * side, 0.0, 0.008), skin.darkened(0.06))
		# Göz çukuru, ak ve iris.
		_put(parts, _ball(0.02, 0.013, 0.01), Vector3(0.034 * side, 0.014, front + 0.0105), skin.darkened(0.3))
		_put(parts, _ball(0.0155, 0.0085, 0.008), Vector3(0.034 * side, 0.013, front + 0.0065), Color(0.78, 0.75, 0.7))
		_put(parts, _ball(0.0068, 0.007, 0.0035), Vector3(0.0345 * side, 0.013, front + 0.0008), CharacterSheet.color_of(balance, look, Trait.EYES))
		var ridge := _put(parts, _box(0.042, 0.0095, 0.016), Vector3(0.036 * side, 0.036 + brow, front + 0.009), hair.darkened(0.25))
		ridge.rotation = Vector3(0, -0.3 * side, side * (0.12 + brow * -18.0))
		if shape.w > 0.0:
			_put(parts, _ball(0.011, 0.024, 0.01), Vector3(0.055 * side, -0.034, front + 0.039), skin.darkened(0.1))
	var bridge := _put(parts, _wedge(0.026 * nose, 0.054, 0.046 * nose), Vector3(0, -0.008, front - 0.006 * nose), skin.lightened(0.03))
	bridge.rotation.x = -0.12
	_put(parts, _box(0.04, 0.0055, 0.008), Vector3(0, -0.062, front + 0.004), skin.lerp(Color(0.35, 0.12, 0.1), 0.55))
	_add_hair(parts, look[Trait.HAIR], shape, hair, skin)
	_add_beard(parts, look[Trait.BEARD], jaw, hair, skin)
	for part in parts:
		(part[0] as Node3D).position += CENTER
	return parts


static func _add_hair(parts: Array[Array], style: int, shape: Vector4, hair: Color, skin: Color) -> void:
	# 0 kısa, 1 kazınmış, 2 uzun, 3 topuz, 4 tepeli, 5 örgü.
	var is_shaved := style == 1 or style == 4
	var over := 0.008 if is_shaved else 0.018
	var cap := _put(parts, _cap(shape.x + over, shape.y + over, 0.105 + over), Vector3(0, 0.022, 0.004), skin.lerp(hair, 0.55) if is_shaved else hair)
	cap.rotation.x = 0.5
	match style:
		2:
			_put(parts, _ball(shape.x + 0.012, 0.15, 0.05), Vector3(0, -0.055, 0.075), hair)
			for side: float in [-1.0, 1.0]:
				_put(parts, _ball(0.02, 0.105, 0.045), Vector3((shape.x + 0.002) * side, -0.045, 0.03), hair)
		3:
			_put(parts, _ball(0.042, 0.04, 0.042), Vector3(0, 0.125, 0.085), hair)
		4:
			for i in 6:
				var angle := -0.55 + i * 0.42
				var tuft := _put(parts, _box(0.026, 0.05, 0.05), Vector3(0, 0.02 + cos(angle) * shape.y * 1.07, sin(angle) * 0.118), hair)
				tuft.rotation.x = angle
		5:
			for i in 6:
				_put(parts, _ball(0.024 - i * 0.002, 0.026, 0.022), Vector3(0, 0.0 - i * 0.04, 0.115 + 0.006 * i), hair if i % 2 == 0 else hair.lightened(0.06))


static func _add_beard(parts: Array[Array], style: int, jaw: float, hair: Color, skin: Color) -> void:
	# 0 yok, 1 kirli, 2 kısa, 3 uzun, 4 bıyık, 5 keçi.
	if style in [1, 2, 3]:
		var over := 0.002 if style == 1 else 0.01
		var shell := _put(parts, _cap(jaw + over, 0.062 + over, 0.078 + over), Vector3(0, -0.07, -0.021), skin.lerp(hair, 0.45) if style == 1 else hair)
		shell.rotation.x = PI + 0.08
	if style == 3:
		_put(parts, _ball(jaw * 0.62, 0.085, 0.034), Vector3(0, -0.14, -0.066), hair)
	if style in [2, 3, 4, 5]:
		for side: float in [-1.0, 1.0]:
			var half := _put(parts, _ball(0.022, 0.007, 0.009), Vector3(0.017 * side, -0.05, -0.1), hair)
			half.rotation.z = -0.25 * side
	if style == 5:
		_put(parts, _ball(0.022, 0.04, 0.02), Vector3(0, -0.115, -0.094), hair)


static func _put(parts: Array[Array], mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parts.append([node, color])
	return node


## Yarıçapları verilen basık küre.
static func _ball(x: float, y: float, z: float) -> Mesh:
	return _round(x, y, z, false)


static func _cap(x: float, y: float, z: float) -> Mesh:
	return _round(x, y, z, true)


static func _round(x: float, y: float, z: float, is_half: bool) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.0 if is_half else 2.0
	sphere.is_hemisphere = is_half
	sphere.radial_segments = 20
	sphere.rings = 6 if is_half else 10
	var arrays := sphere.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		points[i] *= Vector3(x, y, z)
		normals[i] = (normals[i] / Vector3(x, y, z)).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(x, y, z)
	return mesh


## Burun: tepesi öne bakan, yukarı doğru incelen kama.
static func _wedge(x: float, y: float, z: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, y * 0.5, z * 0.35)
	var tip := Vector3(0, -y * 0.42, -z * 0.5)
	var left := Vector3(-x * 0.62, -y * 0.5, z * 0.5)
	var right := Vector3(x * 0.62, -y * 0.5, z * 0.5)
	for corner: Vector3 in [top, left, tip, top, tip, right, tip, left, right]:
		tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
