class_name MountShape
extends Node3D
## Bineklerin ve arabanın koşum hayvanının geçici, kutulardan kurulu modeli (ASSETS_TODO.md). Ayakları kökün hizasındadır,
## -Z'ye bakar.

const HIDES: Array[Color] = [Color(0.26, 0.16, 0.1), Color(0.33, 0.29, 0.25), Color(0.52, 0.49, 0.43), Color(0.2, 0.27, 0.19)]
const SADDLE := Color(0.28, 0.12, 0.08)
const DARK := Color(0.09, 0.07, 0.06)

var _legs: Array[Node3D] = []
var _neck: Node3D
var _phase := 0.0


## kind: Mounts.KEYS sırası.
func _init(kind: int, has_saddle: bool = true) -> void:
	var hide := HIDES[kind]
	var tall: float = [0.78, 0.7, 0.6, 0.72][kind]
	var long: float = [1.35, 1.3, 1.0, 1.35][kind]
	var wide: float = [0.44, 0.5, 0.42, 0.56][kind]
	var deep: float = [0.5, 0.54, 0.46, 0.4][kind]
	_part(self, Vector3(wide, deep, long), Vector3(0, tall + deep * 0.3, 0), hide)
	_part(self, Vector3(wide * 1.08, deep * 1.05, long * 0.34), Vector3(0, tall + deep * 0.32, long * 0.33), hide.darkened(0.08))
	for i in 4:
		var hip := Node3D.new()
		var out := wide * (0.62 if kind == 3 else 0.36)
		hip.position = Vector3(out * (1 if i % 2 == 0 else -1), tall + 0.05, long * (0.4 if i > 1 else -0.4))
		add_child(hip)
		_part(hip, Vector3(0.13, tall * 0.55, 0.15), Vector3(0, -tall * 0.27, 0), hide.darkened(0.1))
		_part(hip, Vector3(0.09, tall * 0.5, 0.1), Vector3(0, -tall * 0.75, 0.02), hide.darkened(0.25))
		_part(hip, Vector3(0.22 if kind == 3 else 0.12, 0.08, 0.24 if kind == 3 else 0.15), Vector3(0, -tall, -0.02), DARK)
		_legs.append(hip)
	_neck = Node3D.new()
	_neck.position = Vector3(0, tall + deep * 0.55, -long * 0.46)
	add_child(_neck)
	var reach: float = [0.72, 0.62, 0.42, 0.34][kind]
	var lean: float = [-0.65, -0.75, -0.6, -1.15][kind]
	var stalk := Node3D.new()
	stalk.rotation.x = lean
	_neck.add_child(stalk)
	_part(stalk, Vector3(0.2, reach, 0.28), Vector3(0, reach * 0.45, 0), hide)
	var head := Vector3(0, reach * cos(lean), reach * sin(lean))
	_part(_neck, Vector3(0.19, 0.22, 0.46) if kind != 3 else Vector3(0.36, 0.17, 0.6), head + Vector3(0, 0.02, -0.16), hide.lightened(0.05)).rotation.x = -0.3
	match kind:
		0, 1:
			for side: float in [-1.0, 1.0]:
				_part(_neck, Vector3(0.05, 0.13 if kind == 0 else 0.26, 0.05), head + Vector3(0.07 * side, 0.2, 0.05), hide.darkened(0.15)).rotation.z = -0.2 * side
			_part(stalk, Vector3(0.06, reach * 0.95, 0.12), Vector3(0, reach * 0.5, 0.17), DARK)
			_part(self, Vector3(0.1, 0.6, 0.1), Vector3(0, tall + 0.02, long * 0.54), DARK).rotation.x = -0.2
		2:
			for side: float in [-1.0, 1.0]:
				# Geriye kıvrılan boynuz.
				_part(_neck, Vector3(0.07, 0.26, 0.08), head + Vector3(0.09 * side, 0.2, 0.1), Color(0.3, 0.26, 0.2)).rotation.x = 0.7
				_part(_neck, Vector3(0.06, 0.24, 0.07), head + Vector3(0.12 * side, 0.22, 0.29), Color(0.24, 0.2, 0.16)).rotation.x = 1.7
			_part(_neck, Vector3(0.08, 0.2, 0.07), head + Vector3(0, -0.18, -0.26), hide.lightened(0.15))
		3:
			# Alçak gövdeli, sırtı dikenli, uzun kuyruklu sürüngen.
			for i in 5:
				_part(self, Vector3(0.06, 0.2 - 0.02 * absf(i - 2), 0.12), Vector3(0, tall + deep * 0.85, -long * 0.4 + i * long * 0.2), hide.darkened(0.35)).rotation.x = -0.4
			_part(self, Vector3(0.24, 0.2, 0.7), Vector3(0, tall + 0.02, long * 0.75), hide.darkened(0.1)).rotation.x = 0.25
			_part(self, Vector3(0.12, 0.12, 0.6), Vector3(0, tall - 0.18, long * 1.15), hide.darkened(0.2)).rotation.x = 0.35
	if has_saddle:
		_part(self, Vector3(wide * 1.06, 0.08, 0.5), Vector3(0, tall + deep * 0.82, 0.02), SADDLE)
		_part(self, Vector3(wide * 0.5, 0.14, 0.09), Vector3(0, tall + deep * 0.9, -0.22), SADDLE.darkened(0.3))
		_part(self, Vector3(wide * 0.8, 0.18, 0.09), Vector3(0, tall + deep * 0.92, 0.27), SADDLE.darkened(0.3))
		var pack: float = [0.24, 0.52, 0.28, 0.3][kind]
		for side: float in [-1.0, 1.0]:
			_part(self, Vector3(0.18, pack * 0.8, pack), Vector3((wide * 0.5 + 0.1) * side, tall + deep * 0.35, 0.36), SADDLE.lightened(0.12))


## Yürüyüş: çapraz ayaklar birlikte atılır.
func stride(speed: float, delta: float) -> void:
	_phase = fposmod(_phase + speed * delta * 2.1, TAU)
	var swing := clampf(speed / 5.0, 0.0, 1.0) * 0.6 * sin(_phase)
	for i in 4:
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * (1.0 if i in [0, 3] else -1.0), 1.0 - exp(-20.0 * delta))
	_neck.rotation.x = 0.06 * sin(_phase * 2.0) * clampf(speed / 4.0, 0.0, 1.0)


func _part(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	mesh.material = material
	part.mesh = mesh
	part.position = at
	root.add_child(part)
	return part
