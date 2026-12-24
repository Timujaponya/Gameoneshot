class_name EngineViews
extends Node3D
## Kuşatma araçları (9.59–9.64). Hasar ve sabotaj gözle görülür.

const MODELS: Array[PackedScene] = [
	preload("res://assets/models/prop_ballista.glb"),
	preload("res://assets/models/prop_catapult.glb"),
	preload("res://assets/models/prop_ram.glb"),
	preload("res://assets/models/prop_siege_tower.glb"),
	preload("res://assets/models/prop_wagon.glb"),
]
const RAM_PART := preload("res://assets/models/prop_ram_part.glb")
const TOWER_PART := preload("res://assets/models/prop_tower_part.glb")
const RING := preload("res://assets/textures/tex_ward_ring.png")
const WARD := Color(0.35, 0.7, 0.95)
const WHEEL_RADIUS := 0.38
## Yükü inik kolun açısı; kepçe yere değmez.
const CATAPULT_REST := 0.15

var _views: Dictionary[int, Node3D] = {}
var _looks: Dictionary[int, int] = {}


func show_engines(engines: Dictionary[int, SiegeEngine], delta: float) -> void:
	for id: int in _views.keys():
		if not engines.has(id) or _look_of(engines[id]) != _looks[id]:
			_views[id].queue_free()
			_views.erase(id)
	for id in engines:
		var engine := engines[id]
		if not _views.has(id):
			_views[id] = _build(engine)
			_looks[id] = _look_of(engine)
			add_child(_views[id])
			_views[id].position = engine.position
			_views[id].rotation.y = engine.yaw
		var view := _views[id]
		var part := 1.0 - exp(-14.0 * delta)
		view.rotation.y = lerp_angle(view.rotation.y, engine.yaw, part)
		var before := view.position
		view.position = view.position.lerp(engine.position, part)
		if engine.is_wheeled():
			_roll(view, engine, before)
			var speed := before.distance_to(view.position) / maxf(delta, 0.001)
			var creak: AudioStreamPlayer3D = view.get_node("Creak")
			creak.volume_db = lerpf(creak.volume_db, linear_to_db(clampf(speed, 0.0, 1.0) * 0.6 + 0.0001), part)
		var arm: Node3D = view.get_node("Model").find_child("Arm")
		if engine.kind == SiegeEngine.Kind.RAM:
			if arm == null:
				continue
			# Doldukça geri çekilir, darbede öne fırlar.
			var full := float(maxi(1, _reload_of(engine)))
			var back := 0.55 * (1.0 - engine.reload_ticks / full) if engine.reload_ticks > 0 else 0.55
			if engine.reload_ticks > full * 0.9:
				back = -0.45
				if not view.has_meta(&"struck"):
					view.set_meta(&"struck", true)
					_boom(view)
			elif engine.reload_ticks < full * 0.5:
				view.remove_meta(&"struck")
			arm.position.z = lerpf(arm.position.z, back, part)
			continue
		if engine.kind == SiegeEngine.Kind.WAGON:
			(view.get_node("Ox") as MountShape).stride(view.position.distance_to(engine.position) * 14.0, delta)
		if engine.kind >= SiegeEngine.Kind.TOWER:
			continue
		# Mancınığın kolu atınca kalkar, doldukça iner; balistanın namlusu yükselişi gösterir.
		var goal := engine.pitch if engine.kind == SiegeEngine.Kind.BALLISTA else (CATAPULT_REST if engine.reload_ticks == 0 else -1.0)
		arm.rotation.x = lerpf(arm.rotation.x, goal, part)
		var load: Node3D = arm.find_child("Load")
		load.visible = engine.reload_ticks == 0 and not engine.is_sabotaged


static func _look_of(engine: SiegeEngine) -> int:
	return engine.kind << 12 | engine.parts << 2 | engine.band() << 6 | int(engine.is_sabotaged) << 8 | int(engine.ward > 0.0) << 9 \
			| int(engine.is_burning) << 10 | int(engine.is_charred()) << 11


static func _reload_of(engine: SiegeEngine) -> int:
	return CombatRules.to_ticks(Balance.num("engines.%s.reload_s" % SiegeEngine.KEYS[engine.kind]))


func _build(engine: SiegeEngine) -> Node3D:
	var root := Node3D.new()
	var scene := MODELS[engine.kind]
	if engine.is_wheeled() and not engine.is_whole:
		scene = RAM_PART if engine.kind == SiegeEngine.Kind.RAM else TOWER_PART
	var model: Node3D = scene.instantiate()
	model.name = "Model"
	root.add_child(model)
	ModelPaint.shade(model, -0.15 * engine.band())
	Wear.show_on(model, engine.band(), engine.is_charred())
	var size := SiegeEngine.SIZES[engine.kind]
	if engine.is_burning:
		root.add_child(Blaze.over(Vector3.UP * size.y * 0.5, size, true))
	match engine.kind:
		SiegeEngine.Kind.BALLISTA:
			if engine.is_sabotaged:
				# Kesik yayın bir kolu sarkar.
				(model.find_child("Bow_R") as Node3D).rotation.z = -1.0
		SiegeEngine.Kind.CATAPULT:
			(model.find_child("Frame") as Node3D).visible = engine.parts > 1
			(model.find_child("Arm") as Node3D).visible = engine.parts > 2
		SiegeEngine.Kind.RAM:
			if engine.is_sabotaged and engine.is_whole:
				(model.find_child("Arm") as Node3D).rotation.x = 0.22
				(model.find_child("Arm") as Node3D).position.y -= 0.3
		SiegeEngine.Kind.TOWER:
			for i in 0 if engine.is_whole else 3:
				(model.find_child("Stack_%d" % (i + 1)) as Node3D).visible = i < engine.parts
		SiegeEngine.Kind.WAGON:
			model.position.z = 0.85
			var ox := MountShape.new(1, false)
			ox.name = "Ox"
			ox.position.z = -1.35
			root.add_child(ox)
	if engine.is_sabotaged and engine.is_wheeled():
		var wheel: Node3D = model.find_child("Wheel_3")
		wheel.rotation.z = PI * 0.5 - 0.25
		wheel.position.y = 0.1
	if engine.is_wheeled():
		SoundBank.add_loop(root, SoundBank.WHEEL, -80.0, 40.0).name = "Creak"
	if engine.ward > 0.0:
		_add_ward(root, size)
	LookPaint.dress(root)
	return root


static func _boom(view: Node3D) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = SoundBank.pick(&"ram")
	player.unit_size = 25.0
	player.finished.connect(player.queue_free)
	view.add_child(player)
	player.play()


## Tekerlekler gidilen yol kadar döner.
static func _roll(view: Node3D, engine: SiegeEngine, before: Vector3) -> void:
	if engine.is_sabotaged:
		return
	var ahead := (view.position - before).dot(-view.basis.z)
	for wheel: Node3D in view.get_node("Model").find_children("Wheel_*", "Node3D"):
		wheel.rotate_x(-ahead / WHEEL_RADIUS)


## Büyülü koruma: tabanın çevresinde soluk ışıklı rünler (9.62).
static func _add_ward(root: Node3D, size: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(size.x + 1.4, size.z + 1.4)
	var material := StandardMaterial3D.new()
	material.albedo_texture = RING
	material.albedo_color = WARD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	ring.mesh = mesh
	ring.position.y = 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
