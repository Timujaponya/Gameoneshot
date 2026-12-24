class_name LookGrass
extends Node3D
## Kameranın çevresindeki ot. Kareler oyuncuyla gezer, hepsi aynı küme listesini çizer; nerede ne biteceğine gölgelendirici
## arazi haritalarından karar verir. Dünya büyüdükçe bellek ve kurulum süresi artmaz.

const GRASS := preload("res://src/game/look/grass.gdshader")
const CHUNK := 10.0
## Bundan yakındaki karede bütün kümeler ve yapraklar vardır.
const NEAR := 20.0
const THIN := 0.45
## Kaliteye göre [görüldüğü uzaklık, metrekareye düşen küme].
const REACH: Array[Array] = [[0.0, 0.0], [30.0, 8.0], [46.0, 12.0], [58.0, 14.0]]

var _arena: CombatArena
var _views: Array[MultiMeshInstance3D] = []
var _full: MultiMesh
var _sparse: MultiMesh
var _paint := ShaderMaterial.new()
var _reach := 0.0
var _middle := Vector2i(1 << 20, 0)


func build(arena: CombatArena, quality: int) -> void:
	_arena = arena
	for one in _views:
		one.queue_free()
	_views.clear()
	_middle = Vector2i(1 << 20, 0)
	_reach = REACH[quality][0]
	if _reach <= 0.0:
		return
	_paint.shader = GRASS
	_paint.set_shader_parameter("paint", LookPaint.paint())
	_paint.set_shader_parameter("reach", _reach)
	_paint.set_shader_parameter("thin", THIN)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var rows: Array[PackedFloat32Array] = [[], []]
	for i in int(CHUNK * CHUNK * REACH[quality][1]):
		var size := dice.randf_range(0.6, 1.15)
		var turn := dice.randf() * TAU
		var c := cos(turn) * size
		var s := sin(turn) * size
		var rank := dice.randf()
		var row: PackedFloat32Array = [c, 0.0, s, dice.randf() * CHUNK, 0.0, size, 0.0, 0.0, -s, 0.0, c, dice.randf() * CHUNK, dice.randf(), rank, 0.0, 0.0]
		rows[0].append_array(row)
		if rank < THIN:
			rows[1].append_array(row)
	_full = _many(tuft(7, true), rows[0])
	_sparse = _many(tuft(4, false), rows[1])


func _many(mesh: ArrayMesh, rows: PackedFloat32Array) -> MultiMesh:
	mesh.surface_set_material(0, _paint)
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = mesh
	made.instance_count = rows.size() / 16
	made.buffer = rows
	return made


## at: oyuncunun yeri. Kare değişmedikçe iş yapmaz.
func follow(at: Vector3) -> void:
	var middle := Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))
	if middle == _middle or _reach <= 0.0:
		return
	_middle = middle
	var used := 0
	var span := ceili(_reach / CHUNK)
	for x in range(middle.x - span, middle.x + span + 1):
		for z in range(middle.y - span, middle.y + span + 1):
			var corner := Vector3(x, 0, z) * CHUNK
			var center := corner + Vector3(0.5, 0, 0.5) * CHUNK
			# Oyuncu ortadaki karenin her yerinde olabilir: karenin ona en yakın olabileceği uzaklık.
			var away := Vector2(maxi(absi(x - middle.x) - 1, 0), maxi(absi(z - middle.y) - 1, 0)).length() * CHUNK
			if away > _reach or maxf(absf(center.x), absf(center.z)) - CHUNK > _arena.half_extent + RegionView.RIM:
				continue
			if used == _views.size():
				var made := MultiMeshInstance3D.new()
				made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_views.append(made)
				add_child(made)
			var view := _views[used]
			used += 1
			view.visible = true
			view.position = corner
			view.multimesh = _full if away < NEAR else _sparse
			# Yükseklik gölgelendiricide eklenir; ayıklama kutusu arazinin olduğu yeri göstermeli.
			var ground := RegionView.shown_height(_arena, center.x, center.z)
			view.custom_aabb = AABB(Vector3(-1, ground - 12.0, -1), Vector3(CHUNK + 2.0, 24.0, CHUNK + 2.0))
	for i in range(used, _views.size()):
		_views[i].visible = false


## Eğik yapraklı ot kümesi; en uzunu 0,34 m. Uzaktaki kümenin yaprağı tek üçgendir, buna karşılık daha geniştir.
static func tuft(blades: int, is_bent: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := 1.0 if is_bent else 1.9
	for i in blades:
		var turn := i * 2.4
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := out.cross(Vector3.UP) * (0.01 + 0.003 * (i % 3)) * wide
		var root := out * (0.02 + 0.02 * (i % 4))
		var tall := 0.16 + 0.06 * (i % 4)
		var middle := root + out * 0.05 + Vector3.UP * tall * 0.6
		var tip := root + out * (0.13 + 0.03 * (i % 3)) + Vector3.UP * tall
		var corners: Array[Array] = [[root - side, 0.0], [root + side, 0.0], [tip, 1.0]]
		if is_bent:
			corners = [[root - side, 0.0], [root + side, 0.0], [middle + side * 0.8, 0.6], [root - side, 0.0], [middle + side * 0.8, 0.6],
					[middle - side * 0.8, 0.6], [middle - side * 0.8, 0.6], [middle + side * 0.8, 0.6], [tip, 1.0]]
		for corner in corners:
			tool.set_normal((out + Vector3.UP * 0.5).normalized())
			tool.set_uv(Vector2(0, corner[1]))
			tool.add_vertex(corner[0])
	tool.index()
	return tool.commit()
