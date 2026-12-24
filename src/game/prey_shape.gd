class_name PreyShape
extends Node3D
## Av hayvanının geçici modeli (ASSETS_TODO): kutu gövde, dört ayak, baş. -Z'ye bakar, ayakları kökün hizasındadır.

## [omuz yüksekliği, gövde boyu, gövde eni, renk, kulak ya da boynuz boyu, boynuz mu]
const LOOKS: Dictionary[String, Array] = {
	"deer": [0.95, 1.15, 0.34, Color(0.42, 0.28, 0.17), 0.45, true],
	"hare": [0.42, 0.62, 0.28, Color(0.45, 0.39, 0.31), 0.32, false],
	"boar": [0.62, 1.15, 0.48, Color(0.2, 0.16, 0.13), 0.14, true],
	"wolf": [0.72, 1.1, 0.32, Color(0.3, 0.31, 0.33), 0.14, false],
}

var _legs: Array[Node3D] = []
var _head := Node3D.new()
var _phase := 0.0


func _init(kind: String) -> void:
	var look: Array = LOOKS[kind]
	var tall: float = look[0]
	var long: float = look[1]
	var wide: float = look[2]
	var color: Color = look[3]
	add_box(self, Vector3(wide, tall * 0.42, long), Vector3(0, tall * 0.8, 0), color)
	add_box(self, Vector3(wide * 0.3, tall * 0.14, 0.12), Vector3(0, tall * 0.92, long * 0.55), color.lightened(0.3))
	for i in 4:
		var leg := Node3D.new()
		leg.position = Vector3(wide * (0.34 if i % 2 else -0.34), tall * 0.62, long * (0.38 if i > 1 else -0.38))
		add_box(leg, Vector3(0.09, tall * 0.62, 0.09), Vector3(0, -tall * 0.31, 0), color.darkened(0.25))
		add_child(leg)
		_legs.append(leg)
	_head.position = Vector3(0, tall * (1.0 if kind != "boar" else 0.85), -long * 0.5)
	add_child(_head)
	var up := tall * (0.38 if kind == "deer" else 0.12)
	add_box(_head, Vector3(wide * 0.5, up + tall * 0.2, 0.18), Vector3(0, up * 0.5, -0.04), color)
	add_box(_head, Vector3(wide * 0.52, tall * 0.22, 0.34), Vector3(0, up + tall * 0.06, -0.2), color.lightened(0.06))
	for side: float in [-1.0, 1.0]:
		var horn := add_box(_head, Vector3(0.035, look[4], 0.05), Vector3(side * wide * 0.24, up + tall * 0.15 + look[4] * 0.5, -0.1),
				Color(0.68, 0.62, 0.5) if look[5] else color.darkened(0.15))
		horn.rotation.z = -side * (0.4 if look[5] else 0.12)


static func add_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	mesh.material = material
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position = at
	parent.add_child(view)
	return view


## Yürüyüş: çapraz ayaklar birlikte atılır.
func stride(speed: float, delta: float) -> void:
	_phase = fposmod(_phase + speed * delta * 2.6, TAU)
	var swing := clampf(speed / 4.0, 0.0, 1.0) * 0.7 * sin(_phase)
	for i in 4:
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * (1.0 if i in [0, 3] else -1.0), 1.0 - exp(-20.0 * delta))
	_head.rotation.x = 0.07 * sin(_phase * 2.0) * clampf(speed / 4.0, 0.0, 1.0)


## Saldırırken başını savurur.
func lunge(share: float) -> void:
	_head.rotation.x = -0.6 * sin(share * PI)
