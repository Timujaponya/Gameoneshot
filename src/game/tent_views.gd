class_name TentViews
extends Node3D
## Oyuncu kampları (B16 Kamp): çadır, yatak, sandık, ateş. Yanan ateşin ışığı ve dumanı uzaktan görünür.
## Eşyalar hazır modeldir; alev, ışık ve duman burada kurulur.

const TENT := preload("res://assets/models/prop_tent.glb")
const TENT_RUINED := preload("res://assets/models/prop_tent_ruined.glb")
const BEDROLL := preload("res://assets/models/prop_bedroll.glb")
const CHEST := preload("res://assets/models/prop_camp_chest.glb")
const CAMPFIRE := preload("res://assets/models/prop_campfire.glb")
const FIRE_AT := Vector3(0, 0, 0.9)

var _views: Dictionary[int, Node3D] = {}
var _looks: Dictionary[int, Vector2i] = {}
var _time := 0.0


func show_tents(tents: Dictionary[int, Campsites.Tent], delta: float) -> void:
	_time += delta
	for id: int in _views.keys():
		if not tents.has(id) or _look_of(tents[id]) != _looks[id]:
			_views[id].queue_free()
			_views.erase(id)
	for id in tents:
		var tent := tents[id]
		if not _views.has(id):
			_looks[id] = _look_of(tent)
			_views[id] = _build(tent.is_abandoned, _looks[id].y)
			add_child(_views[id])
			_views[id].position = tent.position
			_views[id].rotation.y = tent.yaw
		var fire: Node3D = _views[id].get_node("Fire")
		fire.visible = tent.is_burning()
		(fire.get_node("Crackle") as AudioStreamPlayer3D).stream_paused = not fire.visible
		var light: OmniLight3D = fire.get_node("Light")
		light.light_energy = 2.6 + 0.5 * sin(_time * 11.0 + id) + 0.3 * sin(_time * 23.0)
		for i in 5:
			var puff: MeshInstance3D = fire.get_node("Smoke%d" % i)
			var rise := fposmod(_time * 0.14 + i * 0.2, 1.0)
			puff.position = Vector3(rise * 2.4, 1.2 + rise * 16.0, 0)
			puff.scale = Vector3.ONE * (0.45 + rise * 2.4)
			puff.transparency = 0.2 + 0.75 * rise


## (terk edilmiş mi, sahibinin çadır bezi numarası).
static func _look_of(tent: Campsites.Tent) -> Vector2i:
	var sheet: CharacterSheet = People.sheets.get(tent.owner_id)
	return Vector2i(int(tent.is_abandoned), sheet.worn[Profiles.Kind.TENT] if sheet else 0)


func _build(is_old: bool, canvas: int) -> Node3D:
	var root := Node3D.new()
	var tent := _place(root, TENT_RUINED if is_old else TENT, Vector3(0, 0, -0.9))
	var cloth := Profiles.worn(Balance, Profiles.Kind.TENT, canvas)
	if cloth:
		ModelPaint.paint(tent, "mat_canvas", Color(cloth.color))
	_place(root, BEDROLL, Vector3(-1.0, 0, 0.5))
	_place(root, CHEST, Vector3(1.1, 0, 0.35))
	_place(root, CAMPFIRE, FIRE_AT)
	var fire := Node3D.new()
	fire.name = "Fire"
	root.add_child(fire)
	for i in 3:
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = 0.17 - i * 0.03
		flame.height = 0.6 - i * 0.12
		flame.radial_segments = 6
		_glow(_add(fire, flame, FIRE_AT + Vector3(0.12 * (i - 1), 0.36, 0.07 * (i % 2)), Color.WHITE), Color(1.0, 0.5 + i * 0.14, 0.16))
	for i in 5:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 8
		ball.rings = 4
		var puff := _add(fire, ball, Vector3.ZERO, Color.WHITE)
		puff.name = "Smoke%d" % i
		var smoke := StandardMaterial3D.new()
		smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.albedo_color = Color(0.3, 0.31, 0.32, 0.6)
		puff.material_override = smoke
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = FIRE_AT + Vector3.UP * 1.0
	SoundBank.add_loop(fire, SoundBank.FIRE, -9.0, 22.0).name = "Crackle"
	light.light_color = Color(1.0, 0.6, 0.3)
	light.omni_range = 11.0
	fire.add_child(light)
	LookPaint.dress(root)
	return root


static func _place(parent: Node3D, model: PackedScene, at: Vector3) -> Node3D:
	var made: Node3D = model.instantiate()
	made.position = at
	parent.add_child(made)
	return made


static func _glow(part: MeshInstance3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	part.material_override = material


static func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
