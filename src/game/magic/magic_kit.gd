class_name MagicKit
extends RefCounted
## Büyü efektlerinin parçaları: yere düşen iz, zerre öbeği, şerit, biçme yayı, küre. Her parça bir çizim çağrısıdır;
## ağlar ve malzemeler ortaktır, ayrılan her şey düğümün kendi gölgelendirici değerleridir.

## motes.gdshader ve ribbon.gdshader'daki numaralarla aynı sırada.
enum Motion { BURST, RING, RISE, GATHER, JET, ORBIT, WAKE, FALL }
enum Grain { DOT, SPARK, SHARD, FLAKE, PUFF, FLAME }
enum Weave { TAIL, BRAID, FORK }
## seal.gdshader: tek seferlik dalga, kurulu alan, toplanan büyü.
enum Seal { WAVE, GROUND, CHARGE }

const SEAL := preload("res://src/game/magic/seal.gdshader")
const MOTES := preload("res://src/game/magic/motes.gdshader")
const RIBBON := preload("res://src/game/magic/ribbon.gdshader")
const SWEEP := preload("res://src/game/magic/sweep.gdshader")
const SHELL := preload("res://src/game/magic/shell.gdshader")
## Bir öbekteki en çok zerre.
const MOST := 64
const STRIP := 40
## İz tekerinin dilim ve halka sayısı.
const SLICES := 48
const RINGS := 6
## Telegraph (10) her şeyin üstünde kalır (B19).
const FLOOR_ORDER := -1

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _paints: Dictionary[StringName, ShaderMaterial] = {}
static var _count := 0


## at yerdeki noktadır; radius kuralın yarıçapı. Yeri ve eğimi çağıran verir.
static func seal(look: MagicLook, radius: float, mode: Seal, strength: float = 1.0, half_arc: float = PI) -> MeshInstance3D:
	var part := _part(&"seal", look, strength)
	part.scale = Vector3(radius, 1.0, radius)
	part.custom_aabb = AABB(Vector3(-1, -radius, -1), Vector3(2, radius * 2.0, 2))
	part.set_instance_shader_parameter(&"half_arc", half_arc)
	part.set_instance_shader_parameter(&"wide", radius)
	part.set_instance_shader_parameter(&"element", look.element)
	part.set_instance_shader_parameter(&"mode", mode)
	return part


## wide: yarıçap ya da saçılma, reach: yükseklik ya da boy, m. age eksi: sürekli.
static func motes(look: MagicLook, motion: Motion, amount: int, wide: float, reach: float, size: float, age: float = 0.0,
		strength: float = 1.0) -> MeshInstance3D:
	var part := _part(&"motes", look, strength)
	part.set_instance_shader_parameter(&"motion", motion)
	part.set_instance_shader_parameter(&"grain_kind", look.grain)
	part.set_instance_shader_parameter(&"amount", float(mini(amount, MOST)))
	part.set_instance_shader_parameter(&"wide", wide)
	part.set_instance_shader_parameter(&"reach", reach)
	part.set_instance_shader_parameter(&"size", size)
	part.set_instance_shader_parameter(&"age", age)
	var far := wide + absf(reach) + size * 3.0
	part.custom_aabb = AABB(-Vector3.ONE * far, Vector3.ONE * far * 2.0)
	return part


## Yerel -Z boyunca uzanır.
static func ribbon(look: MagicLook, weave: Weave, length: float, size: float, strength: float = 1.0) -> MeshInstance3D:
	var part := _part(&"ribbon", look, strength)
	part.set_instance_shader_parameter(&"weave", weave)
	part.set_instance_shader_parameter(&"size", size)
	stretch(part, length)
	return part


static func stretch(part: MeshInstance3D, length: float) -> void:
	part.set_instance_shader_parameter(&"reach", length)
	part.custom_aabb = AABB(Vector3(-1, -1, -length - 0.5), Vector3(2, 2, length + 1.0))


static func sweep(look: MagicLook, radius: float, half_arc: float, swing: float, strength: float = 1.0) -> MeshInstance3D:
	var part := _part(&"sweep", look, strength)
	part.set_instance_shader_parameter(&"wide", radius)
	part.set_instance_shader_parameter(&"half_arc", half_arc)
	part.set_instance_shader_parameter(&"swing", swing)
	part.custom_aabb = AABB(Vector3(-radius, -0.3, -radius), Vector3(radius * 2.0, 0.6, radius * 2.0))
	return part


## fill 1: dolu çekirdek, 0: yalnızca kenarı görünen zar.
static func shell(look: MagicLook, radius: float, fill: float, age: float = -1.0, strength: float = 1.0) -> MeshInstance3D:
	var part := _part(&"shell", look, strength)
	part.scale = Vector3.ONE * radius
	part.set_instance_shader_parameter(&"fill", fill)
	part.set_instance_shader_parameter(&"age", age)
	return part


static func light(look: MagicLook, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = look.glow()
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_volumetric_fog_energy = 0.5
	return lamp


## Gölgelendiriciye giden doğrusal renk; 1'in üstündeki parlaklık çarpan olarak kalır.
static func tone(color: Color) -> Color:
	var power := maxf(1.0, maxf(color.r, maxf(color.g, color.b)))
	return Color(Color(color / power, 1.0).srgb_to_linear() * power, color.a)


static func _part(kind: StringName, look: MagicLook, strength: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _mesh_of(kind)
	part.material_override = _paint_of(kind)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	part.set_instance_shader_parameter(&"core", Color(tone(look.core), strength))
	part.set_instance_shader_parameter(&"rim", tone(look.rim))
	# Art arda gelen aynı efekt birbirinin kopyası olmasın.
	_count = (_count + 1) % 1000
	part.set_instance_shader_parameter(&"seed", fposmod(_count * 0.618, 1.0) * 10.0)
	return part


static func _paint_of(kind: StringName) -> ShaderMaterial:
	if _paints.has(kind):
		return _paints[kind]
	var paint := ShaderMaterial.new()
	paint.shader = {&"seal": SEAL, &"motes": MOTES, &"ribbon": RIBBON, &"sweep": SWEEP, &"shell": SHELL}[kind]
	if kind == &"seal":
		paint.render_priority = FLOOR_ORDER
	elif kind == &"motes":
		paint.set_shader_parameter(&"flames", Blaze.FLAMES)
		paint.set_shader_parameter(&"smoke", Blaze.PUFF)
	_paints[kind] = paint
	return paint


static func _mesh_of(kind: StringName) -> Mesh:
	if kind == &"sweep":
		kind = &"ribbon"
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh: Mesh
	match kind:
		&"seal":
			mesh = _disc()
		&"shell":
			mesh = SphereMesh.new()
			(mesh as SphereMesh).radius = 1.0
			(mesh as SphereMesh).height = 2.0
			(mesh as SphereMesh).radial_segments = 24
			(mesh as SphereMesh).rings = 12
		&"motes":
			mesh = _swarm()
		&"ribbon":
			mesh = _strip()
	_meshes[kind] = mesh
	return mesh


## Zerrelerin kareleri; UV2.x zerrenin sırasıdır.
static func _swarm() -> ArrayMesh:
	var points: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var ids: PackedVector2Array = []
	var indices: PackedInt32Array = []
	for i in MOST:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(Vector3(corner.x, corner.y, 0))
			uvs.append(Vector2(corner.x + 1.0, 1.0 - corner.y) * 0.5)
			ids.append(Vector2(i, 0))
		for k: int in [0, 1, 2, 0, 2, 3]:
			indices.append(i * 4 + k)
	return _mesh_from(points, uvs, ids, indices)


## Yarıçapı 1 olan yatay teker; zeminin eğimine oturabilsin diye halkalara bölünür.
static func _disc() -> ArrayMesh:
	var points: PackedVector3Array = [Vector3.ZERO]
	var uvs: PackedVector2Array = [Vector2.ZERO]
	var indices: PackedInt32Array = []
	for ring in RINGS:
		for i in SLICES:
			var way := Vector2.from_angle(i * TAU / SLICES) * (ring + 1.0) / RINGS
			points.append(Vector3(way.x, 0, way.y))
			uvs.append(way)
			var here := 1 + ring * SLICES + i
			var next := 1 + ring * SLICES + (i + 1) % SLICES
			if ring == 0:
				indices.append_array([0, here, next])
			else:
				indices.append_array([here - SLICES, here, next, here - SLICES, next, next - SLICES])
	return _mesh_from(points, uvs, [], indices)


static func _strip() -> ArrayMesh:
	var points: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var indices: PackedInt32Array = []
	for i in STRIP + 1:
		for side in 2:
			points.append(Vector3(side - 0.5, 0, -float(i) / STRIP))
			uvs.append(Vector2(float(i) / STRIP, side))
		if i < STRIP:
			for k: int in [0, 1, 2, 1, 3, 2]:
				indices.append(i * 2 + k)
	return _mesh_from(points, uvs, [], indices)


static func _mesh_from(points: PackedVector3Array, uvs: PackedVector2Array, ids: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not ids.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = ids
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
