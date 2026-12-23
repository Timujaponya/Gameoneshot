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
		var arm: Node3D = view.get_node("Arm")
		# Mancınığın kolu atınca kalkar, doldukça iner; balistanın namlusu yükselişi gösterir.
		var goal := engine.pitch if engine.kind == SiegeEngine.Kind.BALLISTA else (0.35 if engine.reload_ticks == 0 else -1.0)
		arm.rotation.x = lerpf(arm.rotation.x, goal, part)
		var load: Node3D = arm.get_node("Load")
		load.visible = engine.reload_ticks == 0 and not engine.is_sabotaged


static func _look_of(engine: SiegeEngine) -> int:
	return engine.kind | engine.parts << 1 | engine.band() << 4 | int(engine.is_sabotaged) << 6


func _build(engine: SiegeEngine) -> Node3D:
	var root := Node3D.new()
	var arm := Node3D.new()
	arm.name = "Arm"
	root.add_child(arm)
	var load := Node3D.new()
	load.name = "Load"
	arm.add_child(load)
	var wood := WOOD.darkened(0.2 * engine.band())
	if engine.kind == SiegeEngine.Kind.BALLISTA:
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
	for i in engine.band() * 2:
		_add(root, Vector3(0.5, 0.05, 0.06), Vector3(0.25 * (i % 3 - 1), 0.5 + 0.2 * i, 0.42), BROKEN).rotation.z = 0.7 * (i - 1)
	return root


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
