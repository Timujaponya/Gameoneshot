class_name ModelIslands
extends RefCounted
## Modelin birbirine değmeyen parçalarını (tahta, taş, kiremit) bulur ve köşe rengine yazar: r parçanın rastgele tonu,
## g parçanın uzun ekseni. Böylece doku açılımı olmayan modelde her parça ayrı boyanır.

static var _made: Dictionary[Mesh, ArrayMesh] = {}


static func marked(mesh: Mesh) -> ArrayMesh:
	# MeshKit renkleri kurarken yazar.
	if mesh is ArrayMesh and mesh.get_surface_count() > 0 and (mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR:
		return mesh
	if not _made.has(mesh):
		_made[mesh] = _mark(mesh)
	return _made[mesh]


static func _mark(mesh: Mesh) -> ArrayMesh:
	var made := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		arrays[Mesh.ARRAY_COLOR] = colors_of(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods_of(mesh, i),
				(mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if mesh is ArrayMesh else 0)
		made.surface_set_material(i, mesh.surface_get_material(i))
	return made


## İçe aktarmanın ürettiği uzak hâller: köşe sırası değişmediği için sıralar olduğu gibi geçer.
static func _lods_of(mesh: Mesh, surface: int) -> Dictionary:
	var lods := {}
	var own := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	for one: Dictionary in own.get("lods", []):
		var bytes: PackedByteArray = one["index_data"]
		var indices := PackedInt32Array()
		if own["vertex_count"] <= 65536:
			indices.resize(bytes.size() / 2)
			for k in indices.size():
				indices[k] = bytes.decode_u16(k * 2)
		else:
			indices = bytes.to_int32_array()
		lods[one["edge_length"]] = indices
	return lods


static func colors_of(points: PackedVector3Array, indices: PackedInt32Array) -> PackedColorArray:
	var parent := PackedInt32Array(range(points.size()))
	var seen: Dictionary[Vector3i, int] = {}
	for i in points.size():
		var key := Vector3i((points[i] * 2000.0).round())
		parent[i] = seen.get_or_add(key, i)
	for i in range(0, indices.size(), 3):
		var a := _root(parent, indices[i])
		for k in [1, 2]:
			parent[_root(parent, indices[i + k])] = a
	var bounds: Dictionary[int, AABB] = {}
	for i in points.size():
		var root := _root(parent, i)
		bounds[root] = bounds[root].expand(points[i]) if bounds.has(root) else AABB(points[i], Vector3.ZERO)
	var colors := PackedColorArray()
	colors.resize(points.size())
	for i in points.size():
		var box := bounds[_root(parent, i)]
		var center := box.get_center()
		var shade := fposmod(sin(center.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)
		colors[i] = Color(shade, box.size.max_axis_index() * 0.5, 0.0)
	return colors


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i
