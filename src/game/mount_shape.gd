class_name MountShape
extends Node3D
## Bineğin ve arabanın koşum hayvanının modeli. Ayakları kökün hizasındadır, -Z'ye bakar.

const MODELS: Array[PackedScene] = [
	preload("res://assets/models/chr_horse.glb"), preload("res://assets/models/chr_mule.glb"),
	preload("res://assets/models/chr_mountain_goat.glb"), preload("res://assets/models/chr_marsh_strider.glb"),
]

var _legs: Array[Node3D] = []
var _neck: Node3D
var _phase := 0.0


## kind: Mounts.KEYS sırası.
func _init(kind: int, has_saddle: bool = true) -> void:
	var model: Node3D = MODELS[kind].instantiate()
	add_child(model)
	for i in 4:
		_legs.append(model.find_child("Leg_%d" % (i + 1)))
	_neck = model.find_child("Neck")
	(model.find_child("Saddle") as Node3D).visible = has_saddle


## Binicinin kazandığı eyer örtüsü rengi (CharacterSheet.worn).
func dress_saddle(worn: PackedByteArray) -> void:
	if worn.is_empty():
		return
	var cloth := Profiles.worn(Balance, Profiles.Kind.SADDLE, worn[Profiles.Kind.SADDLE])
	if cloth:
		ModelPaint.paint(self, "mat_red", Color(cloth.color))


## Yürüyüş: çapraz ayaklar birlikte atılır.
func stride(speed: float, delta: float) -> void:
	_phase = fposmod(_phase + speed * delta * 2.1, TAU)
	var swing := clampf(speed / 5.0, 0.0, 1.0) * 0.6 * sin(_phase)
	for i in 4:
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * (1.0 if i in [0, 3] else -1.0), 1.0 - exp(-20.0 * delta))
	_neck.rotation.x = 0.06 * sin(_phase * 2.0) * clampf(speed / 4.0, 0.0, 1.0)
