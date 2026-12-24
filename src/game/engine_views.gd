class_name EngineViews
extends Node3D
## Kuşatma araçları (9.59–9.64). Hasar ve sabotaj gözle görülür. Modeller geçici şekildir (ASSETS_TODO.md).

const WOOD := Color(0.3, 0.22, 0.14)
const IRON := Color(0.33, 0.34, 0.37)
const BROKEN := Color(0.06, 0.05, 0.045)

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
		view.position = view.position.lerp(engine.position, part)
		var arm: Node3D = view.get_node("Arm")
		if engine.kind == SiegeEngine.Kind.RAM:
			# Doldukça geri çekilir, darbede öne fırlar.
			var full := float(maxi(1, _reload_of(engine)))
			var back := 0.55 * (1.0 - engine.reload_ticks / full) if engine.reload_ticks > 0 else 0.55
			if engine.reload_ticks > full * 0.9:
				back = -0.45
			arm.position.z = lerpf(arm.position.z, back, part)
			continue
		if engine.kind == SiegeEngine.Kind.WAGON:
			(view.get_node("Ox") as MountShape).stride(view.position.distance_to(engine.position) * 14.0, delta)
		if engine.kind >= SiegeEngine.Kind.TOWER:
			continue
		# Mancınığın kolu atınca kalkar, doldukça iner; balistanın namlusu yükselişi gösterir.
		var goal := engine.pitch if engine.kind == SiegeEngine.Kind.BALLISTA else (0.35 if engine.reload_ticks == 0 else -1.0)
		arm.rotation.x = lerpf(arm.rotation.x, goal, part)
		var load: Node3D = arm.get_node("Load")
		load.visible = engine.reload_ticks == 0 and not engine.is_sabotaged


static func _look_of(engine: SiegeEngine) -> int:
	return engine.kind << 12 | engine.parts << 2 | engine.band() << 6 | int(engine.is_sabotaged) << 8 | int(engine.ward > 0.0) << 9 \
			| int(engine.is_burning) << 10 | int(engine.is_charred()) << 11


static func _reload_of(engine: SiegeEngine) -> int:
	return CombatRules.to_ticks(Balance.num("engines.%s.reload_s" % SiegeEngine.KEYS[engine.kind]))


func _build(engine: SiegeEngine) -> Node3D:
	var root := Node3D.new()
	var arm := Node3D.new()
	arm.name = "Arm"
	root.add_child(arm)
	var load := Node3D.new()
	load.name = "Load"
	arm.add_child(load)
	var wood := WOOD.darkened(0.75 if engine.is_charred() else 0.2 * engine.band())
	if engine.is_burning:
		var size := SiegeEngine.SIZES[engine.kind]
		root.add_child(Blaze.over(Vector3.UP * size.y * 0.5, size, true))
	if engine.kind == SiegeEngine.Kind.RAM:
		_build_ram(root, arm, engine, wood)
	elif engine.kind == SiegeEngine.Kind.TOWER:
		_build_tower(root, engine, wood)
	elif engine.kind == SiegeEngine.Kind.WAGON:
		_build_wagon(root, engine, wood)
	elif engine.kind == SiegeEngine.Kind.BALLISTA:
		for side: float in [-1.0, 1.0]:
			_add(root, Vector3(0.12, 0.95, 0.12), Vector3(0.4 * side, 0.45, 0.35), wood).rotation.x = -0.35
			_add(root, Vector3(0.12, 0.95, 0.12), Vector3(0.4 * side, 0.45, -0.35), wood).rotation.x = 0.35
			var bow := _add(arm, Vector3(0.95, 0.1, 0.1), Vector3(0.5 * side, 0.08, -0.62), IRON)
			bow.rotation.y = -0.3 * side
			if engine.is_sabotaged and side > 0.0:
				bow.rotation.z = -1.0
				bow.position.y = -0.25
		_add(root, Vector3(1.0, 0.12, 0.5), Vector3(0, 0.88, 0), wood)
		arm.position.y = 1.1
		_add(arm, Vector3(0.2, 0.16, 1.9), Vector3.ZERO, wood)
		_add(load, Vector3(0.06, 0.06, 1.3), Vector3(0, 0.13, -0.35), IRON)
	else:
		for side: float in [-1.0, 1.0]:
			_add(root, Vector3(0.2, 0.24, 2.3), Vector3(0.75 * side, 0.2, 0), wood)
			if engine.parts > 1:
				_add(root, Vector3(0.18, 1.5, 0.18), Vector3(0.75 * side, 0.9, -0.3), wood)
		_add(root, Vector3(1.6, 0.2, 0.2), Vector3(0, 0.2, 0.9), wood)
		if engine.parts > 1:
			_add(root, Vector3(1.7, 0.2, 0.2), Vector3(0, 1.65, -0.3), wood)
		arm.position = Vector3(0, 0.55, -0.3)
		if engine.parts > 2:
			_add(arm, Vector3(0.16, 0.16, 2.3), Vector3(0, 0, 0.9), wood)
			_add(arm, Vector3(0.55, 0.16, 0.5), Vector3(0, 0.08, 1.95), IRON)
			var stone := _add(load, Vector3(0.42, 0.38, 0.42), Vector3(0, 0.3, 1.95), Color(0.36, 0.36, 0.37))
			stone.rotation = Vector3(0.4, 0.5, 0.2)
	if engine.ward > 0.0:
		_add_ward(root, engine)
	var face := SiegeEngine.SIZES[engine.kind].z * 0.5 + 0.03 if engine.is_wheeled() else 0.42
	for i in engine.band() * 2:
		_add(root, Vector3(0.5, 0.05, 0.06), Vector3(0.25 * (i % 3 - 1), 0.5 + 0.2 * i, face), BROKEN).rotation.z = 0.7 * (i - 1)
	return root


## Büyülü koruma: tabanın çevresinde soluk ışıklı rünler (9.62).
static func _add_ward(root: Node3D, engine: SiegeEngine) -> void:
	var size := SiegeEngine.SIZES[engine.kind]
	for i in 12:
		var at := Vector3(sin(i * TAU / 12) * (size.x * 0.5 + 0.35), 0.06, cos(i * TAU / 12) * (size.z * 0.5 + 0.35))
		var rune := _add(root, Vector3(0.09, 0.03, 0.34), at, Color(0.35, 0.6, 0.75))
		rune.rotation.y = i * TAU / 12 + 0.5 * (i % 2)
		var material := (rune.mesh as BoxMesh).material as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color(0.25, 0.6, 0.85)
		material.emission_energy_multiplier = 1.6


## Çatılı, dört tekerlekli koçbaşı; kütüğü zincirle sallanır.
static func _build_ram(root: Node3D, arm: Node3D, engine: SiegeEngine, wood: Color) -> void:
	_add_wheels(root, 1.6, 3.0, engine.is_sabotaged)
	for side: float in [-1.0, 1.0]:
		_add(root, Vector3(0.16, 0.18, 3.0), Vector3(0.62 * side, 0.45, 0), wood)
		if engine.is_whole:
			for z: float in [-1.35, 1.35]:
				_add(root, Vector3(0.14, 1.3, 0.14), Vector3(0.62 * side, 1.05, z), wood)
			var roof := _add(root, Vector3(1.0, 0.09, 3.1), Vector3(0.42 * side, 1.78, 0), wood.darkened(0.25))
			roof.rotation.z = -0.5 * side
	if not engine.is_whole:
		return
	arm.position = Vector3(0, 1.0, 0)
	var log := _add(arm, Vector3(0.34, 0.34, 3.0), Vector3(0, 0, -0.25), wood.lightened(0.08))
	_add(arm, Vector3(0.44, 0.44, 0.4), Vector3(0, 0, -1.7), IRON)
	for z: float in [-0.9, 0.7]:
		_add(arm, Vector3(0.05, 0.7, 0.05), Vector3(0, 0.45, z), IRON)
	if engine.is_sabotaged:
		log.rotation.x = 0.22
		log.position.y = -0.3


## Arkası basamaklı, önü korkuluklu sahanlık; ölçüsü çarpışma kutularıyla aynıdır.
static func _build_tower(root: Node3D, engine: SiegeEngine, wood: Color) -> void:
	var size := SiegeEngine.SIZES[SiegeEngine.Kind.TOWER]
	_add_wheels(root, size.x, size.z, engine.is_sabotaged)
	if not engine.is_whole:
		for i in engine.parts:
			_add(root, Vector3(size.x - 0.1, 0.12, 1.2), Vector3(0, 0.45 + 0.13 * i, 0.9 - 0.9 * i), wood.darkened(0.06 * i))
		return
	var shape := engine.shape()
	var deck: Vector3 = shape[0][0]
	_add(root, Vector3(size.x, 0.16, SiegeEngine.TOWER_DECK), Vector3(0, size.y - 0.08, deck.z), wood.lightened(0.06))
	for i in range(1, shape.size()):
		var step: Vector3 = shape[i][0]
		_add(root, Vector3(size.x - 0.2, 0.1, 0.34), Vector3(0, step.y * 2.0 - 0.05, step.z), wood.lightened(0.04 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		for z: float in [-size.z * 0.5 + 0.08, -size.z * 0.5 + SiegeEngine.TOWER_DECK]:
			_add(root, Vector3(0.16, size.y, 0.16), Vector3((size.x * 0.5 - 0.08) * side, size.y * 0.5, z), wood)
		for i in 5:
			_add(root, Vector3(0.07, 0.42, SiegeEngine.TOWER_DECK), Vector3((size.x * 0.5 - 0.02) * side, 0.65 + 0.5 * i, deck.z), wood.darkened(0.12 + 0.05 * (i % 2)))
		var rail := _add(root, Vector3(0.09, 0.12, 4.2), Vector3((size.x * 0.5 - 0.05) * side, size.y * 0.5, 0.65), wood)
		rail.rotation.x = 0.78
	for i in 5:
		_add(root, Vector3(size.x - 0.1, 0.44, 0.07), Vector3(0, 0.65 + 0.5 * i, -size.z * 0.5 + 0.03), wood.darkened(0.1 + 0.05 * (i % 2)))


## Önünde katır koşulu, yan tahtalı araba; üstü bezle örtülüdür.
static func _build_wagon(root: Node3D, engine: SiegeEngine, wood: Color) -> void:
	var cart := Node3D.new()
	cart.position.z = 0.85
	root.add_child(cart)
	_add_wheels(cart, 1.7, 2.7, engine.is_sabotaged)
	_add(cart, Vector3(1.4, 0.12, 2.7), Vector3(0, 0.62, 0), wood)
	for side: float in [-1.0, 1.0]:
		_add(cart, Vector3(0.07, 0.42, 2.7), Vector3(0.7 * side, 0.88, 0), wood.lightened(0.05))
		_add(cart, Vector3(0.08, 0.08, 1.9), Vector3(0.36 * side, 0.72, -2.2), wood)
	_add(cart, Vector3(1.4, 0.42, 0.07), Vector3(0, 0.88, 1.34), wood.darkened(0.08))
	var cloth := Color(0.42, 0.38, 0.3).darkened(0.12 * engine.band())
	for i in 3:
		var tilt := _add(cart, Vector3(0.62, 0.05, 2.3), Vector3((i - 1) * 0.5, 1.42 - 0.13 * absf(i - 1), 0.1), cloth)
		tilt.rotation.z = -0.55 * (i - 1)
	var ox := MountShape.new(1, false)
	ox.name = "Ox"
	ox.position.z = -1.35
	root.add_child(ox)


static func _add_wheels(root: Node3D, wide: float, long: float, is_broken: bool) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.38
			mesh.bottom_radius = 0.38
			mesh.height = 0.14
			mesh.radial_segments = 14
			var material := StandardMaterial3D.new()
			material.albedo_color = WOOD.darkened(0.35)
			mesh.material = material
			wheel.mesh = mesh
			wheel.position = Vector3((wide * 0.5 - 0.04) * side, 0.38, (long * 0.5 - 0.5) * z)
			wheel.rotation.z = PI * 0.5
			if is_broken and side > 0.0 and z > 0.0:
				wheel.rotation.z = 0.25
				wheel.position.y = 0.1
			root.add_child(wheel)


static func _add(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material = material
	part.mesh = mesh
	part.position = at
	root.add_child(part)
	return part
