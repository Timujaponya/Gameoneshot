class_name MountShape
extends Node3D
## Bineğin ve arabanın koşum hayvanının modeli. Ayakları kökün hizasındadır, -Z'ye bakar.

const MODELS: Array[PackedScene] = [
	preload("res://assets/models/chr_horse.glb"), preload("res://assets/models/chr_mule.glb"),
	preload("res://assets/models/chr_mountain_goat.glb"), preload("res://assets/models/chr_marsh_strider.glb"),
]

const SADDLE_HEIGHT := 1.15

var _gait: HoofGait
var _model: Node3D
var _neck: Node3D
var _rig: SkinRig


## kind: Mounts.KEYS sırası.
func _init(kind: int, has_saddle: bool = true) -> void:
	var model: Node3D = BodyFrame.open_hoofed(MODELS[kind])
	add_child(model)
	_gait = HoofGait.new(model)
	_model = model
	_rig = SkinRig.of(model)
	_neck = model.find_child("Neck")
	(model.find_child("Saddle") as Node3D).visible = has_saddle


## Binicinin kazandığı eyer örtüsü rengi (CharacterSheet.worn).
func dress_saddle(worn: PackedByteArray) -> void:
	if worn.is_empty():
		return
	var cloth := Profiles.worn(Balance, Profiles.Kind.SADDLE, worn[Profiles.Kind.SADDLE])
	if cloth:
		ModelPaint.paint(self, "mat_red", Color(cloth.color))


func stride(speed: float, delta: float, is_alive: bool = true) -> void:
	_gait.step(speed if is_alive else 0.0, delta)
	# Sırtın altında sallanır: eyer binicinin altından kaymaz.
	_model.position.z = -SADDLE_HEIGHT * _model.rotation.x
	_neck.rotation.x = 0.07 * sin(_gait.phase * TAU * 2.0) * _gait.share
	if _rig:
		_rig.step_hoofed(speed, _gait.phase, delta, is_alive)


## Sırtın bu karedeki inip çıkışı, metre.
func bob() -> float:
	return _model.position.y
