class_name MeshKit
extends RefCounted
## Yan yana dizilen hazır parçalardan (prop_city_*, Inner Domain'in prop_domain_* ve prop_isle_* parçaları) ve koddan kurulan
## kutu ile üçgenlerden tek ağ toplar, malzemesine göre ayırır. Rengi parçanın kendisi değil COLORS verir (dokulu parça ve
## COLORS'ta olmayan ad kendi malzemesiyle basılır); LookPaint yüzeyi malzemenin adından seçer.

const COLORS: Dictionary[String, Color] = {
	"mat_wood": Color(0.2, 0.145, 0.1), "mat_wood_dark": Color(0.115, 0.085, 0.062), "mat_stone": Color(0.27, 0.275, 0.27),
	"mat_plaster": Color(0.45, 0.41, 0.35), "mat_shingle": Color(0.16, 0.135, 0.12), "mat_shingle_dark": Color(0.115, 0.085, 0.062), "mat_straw": Color(0.27, 0.215, 0.125),
	"mat_wood_light": Color(0.31, 0.24, 0.17), "mat_stone_dark": Color(0.17, 0.173, 0.173), "mat_stone_light": Color(0.34, 0.345, 0.33),
	"mat_rope": Color(0.35, 0.29, 0.2), "mat_bark": Color(0.14, 0.11, 0.085), "mat_moss": Color(0.245, 0.275, 0.205),
	"mat_cloth": Color(0.3, 0.12, 0.1), "mat_cloth_pale": Color(0.42, 0.39, 0.33), "mat_iron": Color(0.13, 0.13, 0.14),
	"mat_glow": Color(1.0, 0.62, 0.28), "mat_pane": Color(0.75, 0.47, 0.2), "mat_ember": Color(0.34, 0.075, 0.02),
	"mat_adobe": Color(0.42, 0.345, 0.265), "mat_adobe_dark": Color(0.28, 0.22, 0.165), "mat_adobe_pale": Color(0.55, 0.48, 0.38),
	"mat_sand": Color(0.4, 0.335, 0.245), "mat_sand_dark": Color(0.25, 0.205, 0.15), "mat_sand_light": Color(0.48, 0.415, 0.315),
	"mat_cloth_dusk": Color(0.17, 0.21, 0.25), "mat_log": Color(0.21, 0.155, 0.115), "mat_log_dark": Color(0.14, 0.105, 0.082),
	"mat_slate": Color(0.2, 0.215, 0.235), "mat_slate_dark": Color(0.14, 0.15, 0.165),
	"mat_crag": Color(0.26, 0.275, 0.295), "mat_crag_light": Color(0.335, 0.35, 0.37), "mat_hide": Color(0.29, 0.22, 0.157),
	"mat_hide_dark": Color(0.2, 0.15, 0.11), "mat_bone": Color(0.49, 0.455, 0.376), "mat_ice": Color(0.5, 0.58, 0.64),
	"mat_snow": Color(0.64, 0.67, 0.69), "mat_leaf": Color(0.18, 0.22, 0.125), "mat_pool": Color(0.07, 0.1, 0.115), "mat_trod": Color(0.14, 0.152, 0.17),
	"mat_slab": Color(0.232, 0.228, 0.27), "mat_slab_dark": Color(0.187, 0.183, 0.227), "mat_slab_light": Color(0.33, 0.325, 0.385),
	"mat_essence_line": Color(0.5, 0.42, 0.85),
}
## Kendi ışıyanlar.
const GLOWS: Dictionary[String, float] = {"mat_glow": 1.1, "mat_pane": 0.35, "mat_ember": 0.9, "mat_essence_line": 0.7}

## stamp ile basılan modellerin ad başları.
const STAMPED: Array[String] = ["prop_city_", "prop_domain_paver", "prop_domain_pillar", "prop_domain_lintel", "prop_domain_deck", "prop_isle_",
	"prop_memory_wall", "prop_guest_circle", "prop_echo_circle"]

## Aynı parça her basışta aynı tonda görünmesin diye hazırlanan renk takımı sayısı.
const SHADES := 4

## Parçaların seyrek eşi (Far ağı) bu kadar metrelik ayrıntı bir piksele inince çizilir: 1080p'de yaklaşık 28 m.
const FAR_DETAIL := 0.036

## build'in çıkardığı düğümün altındaki, yalnızca gölge atan ağın adı.
const SHADE := &"Shade"

class Heap:
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	## Yalnızca dokulu modelin köşelerinde; ötekilerde boş.
	var uvs: PackedVector2Array = []
	## Uzaktan çizilen seyrek hâl.
	var far: Heap
	## Tek tek eklenen üçgenler; hangileri bitişik, build'de bulunur.
	var loose: PackedVector3Array = []
	var loose_normals: PackedVector3Array = []

## Hazır parçanın bir malzemesi, sırasız köşelerle.
class Stamp:
	var material := ""
	var is_far := false
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	## Önce ton, sonra parça yan dönükse x ve z'si yer değişmiş eksen.
	var colors: Array[PackedColorArray] = []

static var _materials: Dictionary[String, StandardMaterial3D] = {}
static var _shade: StandardMaterial3D
static var _stamps: Dictionary[String, Array] = {}

## Bundan sonra eklenecek malzemenin yerine geçeni (HouseStyle.paints).
var paints: Dictionary[String, String] = {}

var _heaps: Dictionary[String, Heap] = {}


## Ortak önbellekleri baştan doldurur: sonra ayrı iş parçacıkları aynı anda yalnızca okur.
static func warm() -> void:
	for name in COLORS:
		material(name)
	shade_material()
	for file in ResourceLoader.list_directory("res://assets/models"):
		if STAMPED.any(func(kind: String) -> bool: return file.begins_with(kind)) and file.ends_with(".glb"):
			_stamps_of(file.trim_suffix(".glb"))


static func material(name: String) -> StandardMaterial3D:
	if not _materials.has(name):
		var made := StandardMaterial3D.new()
		# Kesilmiş odun ağaç gövdesi gibi rüzgârda sallanmaz (LookPaint.SWAYING).
		made.resource_name = "mat_bark_cut" if name == "mat_bark" else name
		made.albedo_color = COLORS[name]
		made.roughness = 0.9
		if GLOWS.has(name):
			made.emission_enabled = true
			made.emission = COLORS[name]
			made.emission_energy_multiplier = GLOWS[name]
		_materials[name] = made
	return _materials[name]


static func shade_material() -> StandardMaterial3D:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.resource_name = "mat_shade"
	return _shade


## Hazır parçayı (assets/models/<name>.glb) yerine basar; at ölçek de taşır.
func stamp(name: String, at: Transform3D) -> void:
	var turned := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO)
	var shade := absi(int(at.origin.x * 7.0) * 3 + int(at.origin.y * 5.0) + int(at.origin.z * 11.0)) % SHADES
	var is_across := absf(at.basis.x.z) > absf(at.basis.x.x)
	for part: Stamp in _stamps_of(name):
		var heap: Heap = _heaps.get_or_add(paints.get(part.material, part.material), Heap.new())
		if part.is_far:
			if heap.far == null:
				heap.far = Heap.new()
			heap = heap.far
		heap.points.append_array(at * part.points)
		heap.normals.append_array(turned * part.normals)
		heap.uvs.append_array(part.uvs)
		heap.colors.append_array(part.colors[shade * 2 + int(is_across)])


## Şu ana dek basılanların yeri; bend buradan sonrasını büker.
func mark() -> Dictionary[Heap, int]:
	var sizes: Dictionary[Heap, int] = {}
	for heap: Heap in _heaps.values():
		sizes[heap] = heap.points.size()
		if heap.far:
			sizes[heap.far] = heap.far.points.size()
	return sizes


## since'ten sonra basılan köşeleri reshape(Vector3) -> Vector3 ile yerinden oynatır.
func bend(since: Dictionary[Heap, int], reshape: Callable) -> void:
	for near: Heap in _heaps.values():
		for heap: Heap in [near, near.far]:
			if heap:
				for i in range(since.get(heap, 0), heap.points.size()):
					heap.points[i] = reshape.call(heap.points[i])


static func _stamps_of(name: String) -> Array:
	if _stamps.has(name):
		return _stamps[name]
	var made: Array[Stamp] = []
	var model: Node3D = (load("res://assets/models/%s.glb" % name) as PackedScene).instantiate()
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var colors := ModelIslands.colors_of(points, indices)
			var part := Stamp.new()
			part.is_far = node.name == &"Far"
			var own: StandardMaterial3D = node.mesh.surface_get_material(i)
			part.material = own.resource_name
			if own.albedo_texture:
				# Dokulu parça kendi malzemesiyle basılır; iki modelin dokusu aynı adda karışmasın.
				part.material = "%s:%s" % [name, own.resource_name]
				_materials[part.material] = own
				for index in indices:
					part.uvs.append(arrays[Mesh.ARRAY_TEX_UV][index])
			elif not COLORS.has(part.material) and not _materials.has(part.material):
				_materials[part.material] = own
			for index in indices:
				part.points.append(points[index])
				part.normals.append(normals[index])
			for k in SHADES * 2:
				var tones: PackedColorArray = []
				for index in indices:
					var axis := colors[index].g
					tones.append(Color(fposmod(colors[index].r + (k / 2) * 0.27, 1.0), 1.0 - axis if k % 2 else axis, 0.0))
				part.colors.append(tones)
			made.append(part)
	model.free()
	_stamps[name] = made
	return made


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
	var heap: Heap = _heaps.get_or_add(paints.get(name, name), Heap.new())
	for point: Vector3 in [a, b, c]:
		heap.loose.append(point)
		heap.loose_normals.append(normal.normalized())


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


## Toplananın düğümü; gölgesini altındaki SHADE atar. Seyrek eş aynı ağın uzaklık sırasıdır (LOD): köşeleri sona eklenir, yalnızca uzakta dizilir.
func build() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for name in _heaps:
		var heap := _heaps[name]
		var far := heap.far if heap.far else Heap.new()
		var solid := heap.points.size()
		var full := solid + heap.loose.size()
		if full == 0:
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = heap.points + heap.loose + far.points
		arrays[Mesh.ARRAY_NORMAL] = heap.normals + heap.loose_normals + far.normals
		arrays[Mesh.ARRAY_COLOR] = heap.colors + ModelIslands.colors_of(heap.loose, PackedInt32Array(range(heap.loose.size()))) + far.colors
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(full))
		if not heap.uvs.is_empty() or not far.uvs.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = _padded(heap.uvs, solid) + _padded(PackedVector2Array(), heap.loose.size()) + _padded(far.uvs, far.points.size())
		var lods := {}
		if solid > 0:
			# Boş sıra kabul edilmez: seyrek eşi olmayan malzeme uzakta tek noktaya iner.
			var order := PackedInt32Array(range(solid, full + far.points.size()))
			if order.is_empty():
				order = PackedInt32Array([0, 0, 0])
			if order.size() < full:
				lods[FAR_DETAIL] = order
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(name))
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(_build_shade())
	return part


static func _padded(uvs: PackedVector2Array, size: int) -> PackedVector2Array:
	uvs.resize(size)
	return uvs


## Gölgeyi atan ağ: bütün malzemelerin seyrek eşi tek yüzeyde, yalnızca köşe yerleriyle. Gölge haritası dört kez çizildiğinden
## asıl ağın bütün ayrıntısını ve malzemelerini oraya taşımak karenin en pahalı işi olurdu.
func _build_shade() -> MeshInstance3D:
	var points: PackedVector3Array = []
	for heap: Heap in _heaps.values():
		points.append_array(heap.far.points if heap.far else heap.points)
		points.append_array(heap.loose)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.index()
	var shade := MeshInstance3D.new()
	shade.name = SHADE
	shade.mesh = tool.commit()
	shade.material_override = shade_material()
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return shade
