class_name KneeCut
extends RefCounted
## Tek parça bacak modelini dizinden ikiye ayırır; model dosyaları ve düğüm adları değişmez. Aynı ağ bir kez kesilir.

## Dizin ve tabanın kalçadan uzaklığı.
const KNEE := 0.42
const SOLE := 0.8
## İki parça dizde bu kadar iç içe geçer.
const LAP := 0.04

## Kaynak ağ -> [üst parça, alt parça]; boş parça null.
static var _made: Dictionary[Mesh, Array] = {}


## Baldır düğümünü ekler ve verir. Dizlik ve kaval zırhı bütünüyle baldırla döner.
static func split(leg: MeshInstance3D) -> Node3D:
	var shin := MeshInstance3D.new()
	shin.name = leg.name + "_Shin"
	# İskeletli bedenin iskelesinde (BodyFrame) bacak ağsızdır.
	if leg.mesh:
		if not _made.has(leg.mesh):
			_made[leg.mesh] = _cut(leg.mesh)
		var halves := _made[leg.mesh]
		leg.mesh = halves[0]
		shin.mesh = halves[1]
	for armor in leg.get_children():
		leg.remove_child(armor)
		armor.owner = null
		shin.add_child(armor)
	leg.add_child(shin)
	return shin


## Baldırın diz açısındaki yeri; köşeler kalçaya göre yazılıdır, dönüş dizin çevresindedir.
static func bent(angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, angle), Vector3(0, KNEE * (cos(angle) - 1.0), KNEE * sin(angle)))


static func _cut(mesh: Mesh) -> Array:
	# Fırça izinin tonu adacıktan çıkar; kesmeden önce yazılır ki iki parça aynı tonda kalsın.
	var source := ModelIslands.marked(mesh)
	var halves: Array[ImporterMesh] = [null, null]
	for half in 2:
		var has_ball := false
		var sign_y := 1.0 if half == 0 else -1.0
		var edge := -KNEE - LAP * sign_y
		for i in source.get_surface_count():
			var tool := _clip(source.surface_get_arrays(i), sign_y, edge)
			if tool.is_empty():
				continue
			if not has_ball:
				has_ball = _add_ball(tool, half == 1)
			if halves[half] == null:
				halves[half] = ImporterMesh.new()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = tool[0]
			arrays[Mesh.ARRAY_NORMAL] = tool[1]
			arrays[Mesh.ARRAY_COLOR] = tool[2]
			if not tool[3].is_empty():
				arrays[Mesh.ARRAY_TEX_UV] = tool[3]
			# Ortak köşeler birleştirilir ki uzak hâller (LOD) üretilebilsin; içe aktarılan modelde de vardır.
			var joined := SurfaceTool.new()
			joined.create_from_arrays(arrays)
			joined.index()
			if not tool[3].is_empty():
				joined.generate_tangents()
			halves[half].add_surface(Mesh.PRIMITIVE_TRIANGLES, joined.commit_to_arrays(), [], {}, source.surface_get_material(i))
	var made: Array = [null, null]
	for half in 2:
		if halves[half]:
			halves[half].generate_lods(60.0, 0.0, [])
			made[half] = halves[half].get_mesh()
	return made


## Yüzeyin düzlemin bir yanında kalanı: [köşeler, dikmeler, renkler, doku yerleri (dokusuz modelde boş)]. Yalnız iç içe geçme payında kalan ince şerit atılır.
static func _clip(arrays: Array, sign_y: float, edge: float) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var has_uv := arrays[Mesh.ARRAY_TEX_UV] != null
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
	if not has_uv:
		uvs.resize(points.size())
	var out_uvs := PackedVector2Array()
	var out_points := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_colors := PackedColorArray()
	var farthest := 0.0
	for i in range(0, order.size(), 3):
		var corners: Array[Array] = []
		for k in 3:
			var a := order[i + k]
			var b := order[i + (k + 1) % 3]
			var depth_a := (points[a].y - edge) * sign_y
			var depth_b := (points[b].y - edge) * sign_y
			farthest = maxf(farthest, depth_a)
			if depth_a >= 0.0:
				corners.append([points[a], normals[a], colors[a], uvs[a]])
			if (depth_a >= 0.0) != (depth_b >= 0.0):
				var part := depth_a / (depth_a - depth_b)
				corners.append([points[a].lerp(points[b], part), normals[a].lerp(normals[b], part).normalized(), colors[a], uvs[a].lerp(uvs[b], part)])
		for k in range(1, corners.size() - 1):
			for corner: Array in [corners[0], corners[k], corners[k + 1]]:
				out_points.append(corner[0])
				out_normals.append(corner[1])
				out_colors.append(corner[2])
				if has_uv:
					out_uvs.append(corner[3])
	return [] if farthest < LAP * 2.5 else [out_points, out_normals, out_colors, out_uvs]


## Bükülünce önde açılan aralığı kapatan diz yuvarlağı; baldırda çizmenin ağzını örten yassı kapaktır. Kendi parçanın yüzeyine katılır, ayrı çizim çağrısı istemez.
static func _add_ball(tool: Array, is_lid: bool) -> bool:
	var low := Vector2.INF
	var high := -Vector2.INF
	for point: Vector3 in tool[0]:
		if absf(point.y + KNEE) < LAP * 1.6:
			low = low.min(Vector2(point.x, point.z))
			high = high.max(Vector2(point.x, point.z))
	if not low.is_finite():
		return false
	var middle := (low + high) * 0.5
	var size := (high - low) * (0.56 if is_lid else 0.46)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var tall := 0.085 if is_lid else minf(size.x, size.y)
	var arrays := ball.get_mesh_arrays()
	var tone: Color = tool[2][0]
	# Dokulu bacakta yuvarlak, kesiğin dokusundan tek noktanın rengini alır.
	var spot := Vector2.ZERO
	if not tool[3].is_empty():
		for i in (tool[0] as PackedVector3Array).size():
			if absf(tool[0][i].y + KNEE) < LAP * 1.6:
				spot = tool[3][i]
				break
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
		tool[0].append(Vector3(middle.x + at.x * size.x, -KNEE + at.y * tall, middle.y + at.z * size.y))
		tool[1].append(arrays[Mesh.ARRAY_NORMAL][index])
		tool[2].append(tone)
		if not tool[3].is_empty():
			tool[3].append(spot)
	return true
