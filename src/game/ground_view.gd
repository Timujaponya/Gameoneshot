class_name GroundView
extends Node3D
## Çizilen zemin. Bütün dünya seyrek ağla hep durur; oyuncunun çevresindeki parçalar sık ağla, arka planda kurulur.
## Uzaklıklar kaliteye bağlı değildir. Yükseklik ve biyom payı hem ağa hem LookLand'in haritalarına buradan gider.

## Sık ağın aralığı ve parçanın kenarındaki kare sayısı (128 m).
const STEP := 2.0
const CELLS := 64
## Seyrek ağ her kaçıncı noktayı kullanır.
const HOP := 4
## Bu uzaklıktaki her parça sık ağlıdır; görüş uzaklığından (net.view_range) ve ağaçlardan (RegionView.FAR) büyüktür.
const NEAR := 180.0
const KEEP := 60.0
const SKIRT := 8.0
const JOBS := 3
## Yolun rengi; her biyomun zemininden açıktır.
const PATH := Color(0.4, 0.34, 0.26)
## Açık zeminde (bozkır) yol açık değil, koyu görünür; yoksa ikisi aynı renge düşer.
const RUT := Color(0.2, 0.15, 0.11)
const DIRT := Color(0.25, 0.22, 0.18)
const SHADER := """shader_type spatial;
render_mode specular_disabled;
uniform sampler2D maps[5] : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tones[5] : source_color;
varying vec4 share;
void vertex() { share = CUSTOM0; }
void fragment() {
	float parts[5] = float[](max(0.0, 1.0 - dot(share, vec4(1.0))), share.r, share.g, share.b, share.a);
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	vec3 grain = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		if (parts[i] > 0.004) { grain += parts[i] * textureGrad(maps[i], UV, dx, dy).rgb / tones[i]; }
	}
	vec3 dark = COLOR.rgb;
	ALBEDO = mix(dark / 12.92, pow((dark + 0.055) / 1.055, vec3(2.4)), step(0.04045, dark)) * grain;
	ROUGHNESS = 0.95;
}"""
const BLEND: Array[Vector2] = [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]
const TILE := 4.0


class Job:
	var task := -1
	var arrays: Array = []


## Arazinin kuşbakışı resmi, nokta başına STEP metre; kenarı picture_across metredir.
var picture: Image
var picture_across := 0.0

var _layout: RegionLayout
var _edge := 0.0
## Bir kenardaki nokta sayısı; ilk nokta (-_edge, -_edge).
var _side := 0
var _heights: PackedFloat32Array = []
## Nokta başına dört bayt: RegionView.GROUNDS'un ikincisinden başlayarak paylar.
var _shares: PackedByteArray = []
var _tones: Array[Color] = []
var _material := ShaderMaterial.new()
var _survey_task := -1
var _is_abandoned := false
var _far_shapes: Dictionary[Vector2i, Array] = {}
var _far: Dictionary[Vector2i, MeshInstance3D] = {}
var _near: Dictionary[Vector2i, MeshInstance3D] = {}
var _jobs: Dictionary[Vector2i, Job] = {}


## Ölçüm arka planda başlar; is_ready() doğru dönene dek çizilecek bir şey yoktur.
func start(layout: RegionLayout) -> void:
	_layout = layout
	_edge = layout.arena.half_extent + RegionView.RIM
	_side = roundi(_edge * 2.0 / STEP) + 1
	_material.shader = Shader.new()
	_material.shader.code = SHADER
	_material.set_shader_parameter("maps", RegionView.GROUNDS.values().map(func(one: Array) -> Texture2D: return one[0]))
	_material.set_shader_parameter("tones", PackedColorArray(RegionView.GROUNDS.values().map(func(one: Array) -> Color: return one[1])))
	for kind in RegionView.GROUNDS:
		_tones.append(RegionView.BIOMES[kind][0])
	_survey_task = WorkerThreadPool.add_task(_survey, true, "zemin")


func is_ready() -> bool:
	if _survey_task >= 0 and WorkerThreadPool.is_task_completed(_survey_task):
		finish()
	return _survey_task < 0


## Ölçümün bitmesini bekler ve bütün dünyanın seyrek ağını kurar.
func finish() -> void:
	if _survey_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_survey_task)
	_survey_task = -1
	for chunk in _far_shapes:
		_far[chunk] = _show(chunk, _far_shapes[chunk])
	_far_shapes.clear()


## Zeminin renginde ek yüzey: points saat yönünde dizilmiş üçgenlerdir. Ölçüm bitmiş olmalıdır.
func skin(points: PackedVector3Array) -> MeshInstance3D:
	var sums: Dictionary[Vector3, Vector3] = {}
	for i in range(0, points.size(), 3):
		var normal := (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
		for k in 3:
			sums[points[i + k]] = sums.get(points[i + k], Vector3.ZERO) + normal
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	var uvs: PackedVector2Array = []
	var custom: PackedByteArray = []
	var none: Array[RegionLayout.Place] = []
	for at in points:
		var i := clampi(roundi((at.z + _edge) / STEP), 0, _side - 1) * _side + clampi(roundi((at.x + _edge) / STEP), 0, _side - 1)
		normals.append(sums[at].normalized())
		colors.append(_tint(i, at.x, at.z, at.y, none, false))
		uvs.append(Vector2(at.x, at.z) / TILE)
		for k in 4:
			custom.append(_shares[i * 4 + k])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material
	return part


func share_image() -> Image:
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, _shares)


func height_image() -> Image:
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RF, _heights.to_byte_array())


## Her karede çağrılır. is_whole ise çevredeki bütün sık parçalar hemen kurulur; yeni varılan yerde ayağın altındaki
## parça her durumda beklenir.
func follow(at: Vector3, is_whole: bool = false) -> void:
	if not is_ready() or maxf(absf(at.x), absf(at.z)) > _edge:
		return
	_start_near(at, JOBS, is_whole)
	for chunk: Vector2i in _jobs.keys():
		if is_whole or _away(chunk, at) < STEP or WorkerThreadPool.is_task_completed(_jobs[chunk].task):
			_take(chunk)


## Varılan yerin sık parçalarını arka planda kurar, biteni saat until'e (Time.get_ticks_msec) varana dek yerine koyar; hepsi yerindeyse true.
func gather(at: Vector3, until: int) -> bool:
	if not is_ready():
		return false
	if maxf(absf(at.x), absf(at.z)) > _edge:
		return true
	_start_near(at, 1 << 20, false)
	for chunk: Vector2i in _jobs.keys():
		if Time.get_ticks_msec() < until and WorkerThreadPool.is_task_completed(_jobs[chunk].task):
			_take(chunk)
	return _jobs.is_empty()


## Uzaklaşılan sık parçaları bırakır, eksikleri arka planda en çok most iş olana dek başlatır.
func _start_near(at: Vector3, most: int, is_whole: bool) -> void:
	var wanted: Array[Vector2i] = []
	for chunk in _far:
		var away := _away(chunk, at)
		if away < NEAR and not _near.has(chunk):
			wanted.append(chunk)
		elif away > NEAR + KEEP and _near.has(chunk):
			_near[chunk].queue_free()
			_near.erase(chunk)
			_far[chunk].visible = true
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _away(a, at) < _away(b, at))
	for chunk in wanted:
		if not _jobs.has(chunk) and (is_whole or _jobs.size() < most or _away(chunk, at) < STEP):
			var job := Job.new()
			_jobs[chunk] = job
			job.task = WorkerThreadPool.add_task(func() -> void: job.arrays = _shape(chunk, 1), true, "zemin parçası")


func _take(chunk: Vector2i) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[chunk].task)
	_near[chunk] = _show(chunk, _jobs[chunk].arrays)
	_far[chunk].visible = false
	_jobs.erase(chunk)


func _exit_tree() -> void:
	_is_abandoned = true
	if _survey_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_survey_task)
		_survey_task = -1
	for job: Job in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()


## Noktanın parçaya uzaklığı; içindeyse 0.
func _away(chunk: Vector2i, at: Vector3) -> float:
	var low := Vector2(chunk) * CELLS * STEP - Vector2.ONE * _edge
	var flat := Vector2(at.x, at.z)
	return flat.distance_to(flat.clamp(low, (low + Vector2.ONE * CELLS * STEP).minf(_edge)))


func _show(chunk: Vector2i, arrays: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material
	part.position = _corner(chunk)
	add_child(part)
	LookPaint.dress_ground(part)
	return part


func _corner(chunk: Vector2i) -> Vector3:
	return Vector3(chunk.x * CELLS * STEP - _edge, 0, chunk.y * CELLS * STEP - _edge)


## Arka planda çalışır; sahneye dokunmaz.
func _survey() -> void:
	if _layout.ground:
		_copy_ground()
	else:
		_measure()
	if _is_abandoned:
		return
	var count := ceili((_side - 1) / float(CELLS))
	for z in count:
		for x in count:
			if _is_abandoned:
				return
			_far_shapes[Vector2i(x, z)] = _shape(Vector2i(x, z), HOP)


## Pişmiş zeminden bu dünyanın payı; sınırın dışı yamaç olarak yükselir.
func _copy_ground() -> void:
	var ground := _layout.ground
	var skip := roundi((ground.edge - _edge) / STEP)
	if skip == 0:
		_heights = ground.heights.duplicate()
		_shares = ground.shares
	else:
		for z in _side:
			var from := (z + skip) * ground.side + skip
			_heights.append_array(ground.heights.slice(from, from + _side))
			_shares.append_array(ground.shares.slice(from * 4, (from + _side) * 4))
	var rim := roundi(RegionView.RIM / STEP)
	for z in _side:
		var is_edge := z < rim or z >= _side - rim
		for x in _side if is_edge else rim * 2:
			var ix := x if is_edge or x < rim else _side - rim * 2 + x
			_heights[z * _side + ix] += RegionView.rim_rise(_layout.arena, ix * STEP - _edge, z * STEP - _edge)
	picture = ground.picture().get_region(Rect2i(skip, skip, _side, _side))
	picture_across = _side * STEP


## Formülle kurulan küçük bölgeler: her nokta kurallardan ölçülür.
func _measure() -> void:
	_heights.resize(_side * _side)
	_shares.resize(_side * _side * 4)
	picture = Image.create_empty(_side, _side, false, Image.FORMAT_RGB8)
	picture_across = _side * STEP
	var kinds := RegionView.GROUNDS.keys()
	var places := _layout.places
	for iz in _side:
		if _is_abandoned:
			return
		for ix in _side:
			var x := -_edge + ix * STEP
			var z := -_edge + iz * STEP
			var i := iz * _side + ix
			var y := RegionView.shown_height(_layout.arena, x, z)
			_heights[i] = y
			var parts := PackedInt32Array([0, 0, 0, 0, 0])
			for offset in BLEND:
				parts[kinds.find(_layout.biome_at(Vector3(x + offset.x, 0, z + offset.y)))] += 1
			for k in 4:
				_shares[i * 4 + k] = roundi(parts[k + 1] * 63.75)
			# Yamacın kuzeybatıya bakan yüzü açık, ötekisi koyudur.
			var slope := y - _layout.arena.terrain.height(x - STEP, z - STEP)
			picture.set_pixel(ix, iz, (_tint(i, x, z, y, places) * 1.5).lightened(clampf(slope * 0.12, 0.0, 0.25)).darkened(clampf(-slope * 0.2, 0.0, 0.4)))


## Sade görünümün köşe rengi.
func _tint(i: int, x: float, z: float, y: float, places: Array[RegionLayout.Place], has_wear: bool = true) -> Color:
	if maxf(absf(x), absf(z)) > _layout.arena.half_extent:
		return Color(0.16, 0.17, 0.17)
	var rest := 255
	var tint := Color(0, 0, 0)
	for k in 4:
		var share := _shares[i * 4 + k]
		if share > 0:
			tint += _tones[k + 1] * (share / 255.0)
			rest -= share
	tint += _tones[0] * (rest / 255.0)
	tint.a = 1.0
	if _layout.ground:
		return tint.lerp(DIRT, 0.15).lerp(PATH.lerp(RUT, smoothstep(0.2, 0.28, tint.get_luminance())), 0.75 * (smoothstep(-1.5, 0.8, _layout.ground.worn_at(x, z)) if has_wear else 0.0))
	tint = tint.lerp(Color(0.23, 0.21, 0.18), 0.35 * clampf(y * 0.18 + 0.4, 0.0, 1.0))
	for place in places:
		if absf(x - place.position.x) <= place.radius and absf(z - place.position.z) <= place.radius:
			var distance := Vector2(x - place.position.x, z - place.position.z).length()
			tint = tint.lerp(DIRT, 0.6 * (1.0 - smoothstep(place.radius * 0.5, place.radius, distance)))
	return tint


## Parçanın ağı, her hop noktada bir. Seyrek ağın kenarından etek sarkar: sık komşusuyla arasında yarık görünmez.
## Birkaç iş parçacığında birden çalışır; ölçülmüş dizileri yalnızca okur.
func _shape(chunk: Vector2i, hop: int) -> Array:
	var last := _side - 1
	var first := chunk * CELLS
	var nx := ceili(mini(CELLS, last - first.x) / float(hop)) + 1
	var nz := ceili(mini(CELLS, last - first.y) / float(hop)) + 1
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	var uvs: PackedVector2Array = []
	var custom: PackedByteArray = []
	var indices: PackedInt32Array = []
	var corner := _corner(chunk)
	var places := _layout.places.filter(func(one: RegionLayout.Place) -> bool:
		return _away(chunk, one.position) < one.radius) as Array[RegionLayout.Place]
	for z in nz:
		var iz := mini(first.y + z * hop, last)
		for x in nx:
			var ix := mini(first.x + x * hop, last)
			var i := iz * _side + ix
			var at := Vector3(ix * STEP - _edge, _heights[i], iz * STEP - _edge)
			points.append(at - corner)
			normals.append(Vector3(_heights[i - 1 if ix > 0 else i] - _heights[i + 1 if ix < last else i], STEP * 2.0,
					_heights[i - _side if iz > 0 else i] - _heights[i + _side if iz < last else i]).normalized())
			colors.append(_tint(i, at.x, at.z, at.y, places))
			uvs.append(Vector2(at.x, at.z) / TILE)
			for k in 4:
				custom.append(_shares[i * 4 + k])
	for z in nz - 1:
		for x in nx - 1:
			var a := z * nx + x
			indices.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	if hop > 1:
		var border: PackedInt32Array = []
		for x in nx:
			border.append(x)
		for z in range(1, nz):
			border.append(z * nx + nx - 1)
		for x in range(nx - 2, -1, -1):
			border.append((nz - 1) * nx + x)
		for z in range(nz - 2, -1, -1):
			border.append(z * nx)
		var base := points.size()
		for i in border:
			points.append(points[i] + Vector3.DOWN * SKIRT)
			normals.append(normals[i])
			colors.append(colors[i])
			uvs.append(uvs[i])
			for k in 4:
				custom.append(custom[i * 4 + k])
		for k in border.size() - 1:
			indices.append_array([border[k], base + k, border[k + 1], border[k + 1], base + k, base + k + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
