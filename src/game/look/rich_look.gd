class_name RichLook
extends Node3D
## Zengin görünüm (B20): ışık, gök, sis, malzeme, ot ve çevre ayrıntısı. Yalnızca görüntüdür, kurala dokunmaz. Kalite 0
## iken hiçbir şey kurmaz; sahne sade görünümüyle (RegionView, DaySky) çizilir. Kurulumun uzun işi arka plandadır.

const HAZE := preload("res://src/game/look/haze.gdshader")
const TORCH := preload("res://assets/models/prop_torch.glb")
const CROWD_CHUNK := 28.0
## Alandan çıkılamayan yamaçta duran ağaçlar: dünya boşluğa değil ormana bakar. Metrekareye düşen sayı.
const BACKDROP := 0.035
const PEBBLES := 0.1
const PEBBLE_FAR := 34.0
const LAMP_GROUP := &"look_lamp"

var quality := 0
var air := LookAir.new()

var _layout: RegionLayout
var _region: RegionView
var _land: LookLand
## Arka planda kurulan; iş bitince _land olur. Bu sürerken kalite değişebilir.
var _planned: LookLand
var _grass := LookGrass.new()
var _haze := FogVolume.new()
var _haze_paint := ShaderMaterial.new()
## Yalnızca zengin görünümde duran çevre ayrıntısı.
var _extras: Node3D
## Titreyen ışık -> asıl gücü.
var _fires: Dictionary[int, float] = {}
var _time := 0.0
var _drift := Vector3.ZERO
var _task := -1
## Sınırın dışındaki ağaçlar, kare -> {["tree", biyom]: dönüşümler}; arka planda dolar.
var _rim_trees: Dictionary[Vector2i, Dictionary] = {}
var _backdrop: Patches
var _pebbles: Patches
var _is_abandoned := false


func _ready() -> void:
	add_child(_grass)
	_haze.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_haze.size = Vector3(170, 26, 170)
	_haze_paint.shader = HAZE
	_haze.material = _haze_paint
	_haze.visible = false
	add_child(_haze)


## is_waiting: hazır olana dek bekler (antrenman, deneme sahnesi).
func build(layout: RegionLayout, region: RegionView, is_waiting: bool = true) -> void:
	_drop()
	_layout = layout
	_region = region
	if quality > 0:
		_start()
		while is_waiting and not is_ready():
			OS.delay_msec(2)


## Zemin ve çevre yerine konduysa doğru.
func is_ready() -> bool:
	if _region == null or not _region.is_ready():
		return false
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish()
	return _task < 0


func set_quality(wanted: int, sun: DirectionalLight3D) -> void:
	var old := quality
	quality = wanted
	LookPaint.set_rich(get_tree(), quality > 0)
	if quality > 0:
		air.set_quality(quality)
	elif old > 0:
		air.let_go(sun)
	_haze.visible = quality >= 2
	_grass.visible = quality > 0
	if _region == null or old == quality:
		return
	if quality > 0 and _land == null and _task < 0:
		_start()
	elif _land:
		_extras.visible = quality > 0
		_grass.build(_layout.arena, quality)
	tune_lamps()


## Oyuncunun çevresini izler. is_inside: Inner Domain ya da kapalı zindan.
func follow(at: Vector3, wind: Vector2, is_inside: bool, delta: float) -> void:
	if quality == 0:
		return
	_grass.visible = not is_inside and _land != null
	_haze.visible = quality >= 2 and not is_inside
	if is_inside:
		return
	_grass.follow(at)
	if _land and _pebbles:
		_pebbles.follow(at)
		_backdrop.follow(at)
	_haze.position = at + Vector3.UP * 5.0
	_drift += Vector3(wind.x, 0, wind.y) * delta * 0.25
	_haze_paint.set_shader_parameter("drift", _drift)


## Yapının altında ot bitmez.
func clear_under(building: Building) -> void:
	if _land == null:
		return
	for slot in building.pieces:
		if slot.z == 0:
			_land.tread(building.origin + Piece.place_of(slot).rotated(Vector3.UP, building.yaw), 2.0)


func _exit_tree() -> void:
	_drop()


func _process(delta: float) -> void:
	if quality == 0:
		return
	if _task >= 0:
		is_ready()
	if _land:
		_land.refresh()
	_time += delta
	for id: int in _fires.keys():
		var lamp := instance_from_id(id) as OmniLight3D
		# Uzaklaşılan yapı ve Inner Domain, ışığıyla birlikte silinir.
		if lamp == null:
			_fires.erase(id)
			continue
		var seed: float = lamp.position.x * 3.7
		lamp.light_energy = _fires[id] * (1.0 + 0.1 * sin(_time * 9.0 + seed) + 0.07 * sin(_time * 21.0 + seed * 2.0))


func _drop() -> void:
	if _task >= 0:
		_is_abandoned = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_planned = null
		_is_abandoned = false
	if _land:
		_land.fold()
		_land = null
	if _extras:
		_extras.queue_free()
		_extras = null
	_fires.clear()
	_backdrop = null
	_pebbles = null
	_rim_trees.clear()
	_region = null


func _start() -> void:
	if _layout.arena.terrain == null:
		# Antrenman alanı: arazi yok, yalnızca malzeme, ışık ve sis.
		_extras = Node3D.new()
		add_child(_extras)
		tune_lamps()
		return
	_task = WorkerThreadPool.add_task(_scatter.bind(_layout), true, "çevre")


## Arka planda çalışır; sahneye dokunmaz.
func _scatter(layout: RegionLayout) -> void:
	_planned = LookLand.plan(layout)
	var arena := layout.arena
	var half := arena.half_extent
	var rim := half + RegionView.RIM - 2.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	for i in int((rim * rim - half * half) * 4.0 * BACKDROP):
		if _is_abandoned:
			return
		# Dört kenarın birinde, sınırın dışında.
		var along := dice.randf_range(-rim, rim)
		var out := dice.randf_range(half + 2.0, rim)
		var at := [Vector3(along, 0, out), Vector3(along, 0, -out), Vector3(out, 0, along), Vector3(-out, 0, along)][i % 4] as Vector3
		var tall := dice.randf_range(0.95, 1.7)
		var place := Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * tall), at)
		place.origin.y = RegionView.shown_height(arena, at.x, at.z) - 0.3 + RegionView.TREE_HEIGHT * 0.5 * tall
		var biome := layout.biome_at(at)
		# Bozkırın kenarı seyrektir.
		if biome != "steppe" or i % 3 == 0:
			_rim_trees.get_or_add(Patches.cell_of(at, CROWD_CHUNK), {}).get_or_add(["tree", biome], []).append(place)


## Karedeki taşlar; tohumu karenin yerindendir, geri dönünce aynı yerdedirler.
func _strew(cell: Vector2i) -> Node3D:
	var half := _layout.arena.half_extent
	var kinds := {}
	var dice := RandomNumberGenerator.new()
	dice.seed = (cell.x + 512) * 1024 + cell.y + 512
	for i in int(CROWD_CHUNK * CROWD_CHUNK * PEBBLES):
		var at := Vector3(cell.x + dice.randf(), 0, cell.y + dice.randf()) * CROWD_CHUNK
		var size := 0.05 + 0.17 * dice.randf() ** 3.0
		var turn := dice.randf() * TAU
		if maxf(absf(at.x), absf(at.z)) > half:
			continue
		at.y = _layout.arena.base_height(at.x, at.z)
		var shell := _layout.arena.enclosure_at(at)
		if shell and not shell.is_cave():
			continue
		kinds.get_or_add(["rock", _layout.biome_at(at)], []).append(
				Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size * 0.6, size * 0.8)), at))
	return RegionView.crowd_of(kinds, CROWD_CHUNK, cell, PEBBLE_FAR, false)


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_land = _planned
	_planned = null
	_land.spread(_region)
	_extras = Node3D.new()
	add_child(_extras)
	_backdrop = Patches.new(CROWD_CHUNK, RegionView.FAR + 50.0, func(cell: Vector2i) -> Node3D:
		return RegionView.crowd_of(_rim_trees.get(cell, {}), CROWD_CHUNK, cell, RegionView.FAR + 30.0, false))
	_pebbles = Patches.new(CROWD_CHUNK, PEBBLE_FAR + 20.0, _strew)
	_extras.add_child(_backdrop)
	_extras.add_child(_pebbles)
	_light_works()
	# Büyük haritanın kasabalarında çit yoktur; ışıkları TownKit ve iş yerleri verir.
	for point in _layout.bind_points:
		if _layout.stage == 0 and _layout.stations.any(func(one: RegionLayout.Station) -> bool: return one.kind == "terminal" and one.town == point.name):
			_hang_torches(point.position)
	_extras.visible = quality > 0
	_grass.build(_layout.arena, quality)
	if _haze_paint.get_shader_parameter("cloud") == null:
		_haze_paint.set_shader_parameter("cloud", _cloud())
	tune_lamps()


static func _cloud() -> NoiseTexture3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	var cloud := NoiseTexture3D.new()
	cloud.width = 64
	cloud.height = 32
	cloud.depth = 64
	cloud.seamless = true
	cloud.noise = noise
	return cloud


## Işıkların yarıçapı aynıdır; zengin görünümde gölge, sıcaklık ve titreme eklenir. Bölgeye yeni ışık konunca yeniden çağrılır.
func tune_lamps() -> void:
	_fires.clear()
	for lamp: OmniLight3D in get_tree().get_nodes_in_group(LAMP_GROUP):
		if not lamp.has_meta(LookPaint.PLAIN):
			lamp.set_meta(LookPaint.PLAIN, [lamp.light_energy, lamp.light_color])
		var own: Array = lamp.get_meta(LookPaint.PLAIN)
		var color: Color = own[1]
		var is_fire := color.r > 0.9 and color.b < 0.5
		lamp.light_energy = own[0] * ((1.9 if is_fire else 1.4) if quality > 0 else 1.0)
		lamp.light_color = Color(1.0, 0.64, 0.34) if is_fire and quality > 0 else color
		lamp.light_size = 0.12 if quality > 0 else 0.0
		lamp.light_volumetric_fog_energy = 0.6 if quality > 0 else 1.0
		# Zindanda ışık duvardan geçip öteki odayı aydınlatmaz.
		var is_indoors := _land != null and maxf(absf(lamp.global_position.x), absf(lamp.global_position.z)) > _land.edge
		lamp.shadow_enabled = quality >= 3 or (quality == 2 and (is_fire or is_indoors))
		lamp.distance_fade_shadow = 32.0 if quality >= 3 else 20.0
		lamp.distance_fade_length = 12.0
		if is_fire and quality > 0:
			_fires[lamp.get_instance_id()] = lamp.light_energy


func _light_works() -> void:
	for station in _layout.stations:
		if station.room >= 0:
			continue
		if station.kind == "forge" or station.kind == "grandmaster":
			_add_embers(station.position + Vector3(0, 1.0, 0), 46, 0.35)
			_add_smoke(station.position + Vector3(0, 2.0, 0), Color(0.12, 0.12, 0.13, 0.2))
		elif station.kind == "cauldron":
			_add_smoke(station.position + Vector3(0, 1.2, 0), Color(0.3, 0.38, 0.27, 0.14))


## Çitin iç yüzündeki meşaleler; her ikinci parçada bir (RegionLayouts._build_town).
func _hang_torches(town: Vector3) -> void:
	for i: int in [1, 4, 6, 9, 11, 12]:
		var angle := deg_to_rad(20.0 + i * 24.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		var at := town + out * 14.72
		at.y = _layout.arena.base_height(at.x, at.z) + 1.75
		var torch: Node3D = TORCH.instantiate()
		torch.position = at
		torch.rotation.y = atan2(out.x, out.z)
		_extras.add_child(torch)
		ModelPaint.light_up(torch, "mat_glow", 1.6)
		LookPaint.dress(torch)
		var lamp := OmniLight3D.new()
		lamp.position = at - out * 0.55 + Vector3.UP * 0.6
		lamp.light_color = Color(1.0, 0.6, 0.3)
		lamp.light_energy = 1.6
		lamp.omni_range = 9.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 60.0
		lamp.add_to_group(LAMP_GROUP)
		_extras.add_child(lamp)
		_add_embers(at - out * 0.25 + Vector3.UP * 0.55, 10, 0.08)


func _add_embers(at: Vector3, amount: int, reach: float) -> void:
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * 0.022
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(5.0, 1.7, 0.4)
	speck.material = paint
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	flow.emission_sphere_radius = reach
	flow.direction = Vector3.UP
	flow.spread = 22.0
	flow.initial_velocity_min = 0.4
	flow.initial_velocity_max = 1.3
	flow.gravity = Vector3(0.15, 0.25, 0.05)
	flow.turbulence_enabled = true
	flow.turbulence_noise_strength = 0.6
	flow.scale_curve = _curve(1.0, 0.0)
	_add_particles(at, speck, flow, amount, 2.6)


func _add_smoke(at: Vector3, color: Color) -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 1.3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.albedo_texture = Blaze.PUFF
	paint.albedo_color = color
	paint.vertex_color_use_as_albedo = true
	paint.proximity_fade_enabled = true
	puff.material = paint
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3(0.25, 1, 0.1)
	flow.spread = 8.0
	flow.initial_velocity_min = 0.5
	flow.initial_velocity_max = 0.8
	flow.gravity = Vector3(0.08, 0.02, 0.03)
	flow.angle_max = 360.0
	flow.scale_curve = _curve(0.35, 1.8)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	flow.color_ramp = ramp
	_add_particles(at, puff, flow, 14, 5.0)


func _add_particles(at: Vector3, mesh: Mesh, flow: ParticleProcessMaterial, amount: int, life: float) -> void:
	var what := GPUParticles3D.new()
	what.draw_pass_1 = mesh
	what.process_material = flow
	what.amount = amount
	what.lifetime = life
	what.preprocess = life
	what.position = at
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	what.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	_extras.add_child(what)


static func _curve(from: float, to: float) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 2.0
	curve.add_point(Vector2(0, from))
	curve.add_point(Vector2(1, to))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
