class_name MeshKit
extends RefCounted
## Koddan kurulan modelin ağı: kutu ve üçgen toplar, malzemesine göre ayırır. Malzeme adları hazır modellerinkiyle aynı
## düzendedir; LookPaint yüzeyi adından seçer.

const COLORS: Dictionary[String, Color] = {
	"mat_wood": Color(0.2, 0.145, 0.1), "mat_wood_dark": Color(0.115, 0.085, 0.062), "mat_stone": Color(0.27, 0.275, 0.27),
	"mat_plaster": Color(0.37, 0.335, 0.275), "mat_shingle": Color(0.16, 0.135, 0.12), "mat_straw": Color(0.27, 0.215, 0.125),
	"mat_cloth": Color(0.3, 0.12, 0.1), "mat_cloth_pale": Color(0.42, 0.39, 0.33), "mat_iron": Color(0.13, 0.13, 0.14),
	"mat_glow": Color(1.0, 0.62, 0.28), "mat_pane": Color(0.75, 0.47, 0.2), "mat_ember": Color(0.34, 0.075, 0.02),
	"mat_slab": Color(0.232, 0.228, 0.27), "mat_slab_dark": Color(0.187, 0.183, 0.227), "mat_essence_line": Color(0.5, 0.42, 0.85),
}
## Kendi ışıyanlar.
const GLOWS: Dictionary[String, float] = {"mat_glow": 1.1, "mat_pane": 0.35, "mat_ember": 0.9, "mat_essence_line": 0.7}

class Heap:
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var indices: PackedInt32Array = []

static var _materials: Dictionary[String, StandardMaterial3D] = {}

var _heaps: Dictionary[String, Heap] = {}


static func material(name: String) -> StandardMaterial3D:
	if not _materials.has(name):
		var made := StandardMaterial3D.new()
		made.resource_name = name
		made.albedo_color = COLORS[name]
		made.roughness = 0.9
		if GLOWS.has(name):
			made.emission_enabled = true
			made.emission = COLORS[name]
			made.emission_energy_multiplier = GLOWS[name]
		_materials[name] = made
	return _materials[name]


func box(name: String, center: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] * 0.5
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = size[(axis + 2) % 3] * 0.5
			var middle := center + turn * (out * size[axis] * 0.5)
			quad(name, middle + turn * (-u - v), middle + turn * (u - v), middle + turn * (u + v), middle + turn * (v - u), turn * out)


func quad(name: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	tri(name, a, b, c, out)
	tri(name, a, c, d, out)


## Yüzü out yönüne bakan üçgen.
func tri(name: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.dot(out) < 0.0:
		var spare := b
		b = c
		c = spare
		normal = -normal
	var heap: Heap = _heaps.get_or_add(name, Heap.new())
	for point: Vector3 in [a, b, c]:
		heap.indices.append(heap.points.size())
		heap.points.append(point)
		heap.normals.append(normal.normalized())


## Çokgenin içi, y yüksekliğinde.
func sheet(name: String, ring: PackedVector2Array, y: float, out: Vector3) -> void:
	var corners := Geometry2D.triangulate_polygon(ring)
	for i in range(0, corners.size(), 3):
		var at: Array[Vector3] = []
		for k in 3:
			at.append(Vector3(ring[corners[i + k]].x, y, ring[corners[i + k]].y))
		tri(name, at[0], at[1], at[2], out)


func is_empty() -> bool:
	return _heaps.is_empty()


## Toplananın düğümü.
func build() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for name in _heaps:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _heaps[name].points
		arrays[Mesh.ARRAY_NORMAL] = _heaps[name].normals
		arrays[Mesh.ARRAY_INDEX] = _heaps[name].indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(name))
	var part := MeshInstance3D.new()
	part.mesh = mesh
	return part
