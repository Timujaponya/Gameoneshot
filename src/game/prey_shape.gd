class_name PreyShape
extends Node3D
## Av hayvanının modeli. -Z'ye bakar, ayakları kökün hizasındadır; duruşu yalnızca görüntüdür.

const MODELS: Dictionary[String, PackedScene] = {
	"deer": preload("res://assets/models/chr_deer.glb"), "hare": preload("res://assets/models/chr_hare.glb"),
	"boar": preload("res://assets/models/chr_boar.glb"), "wolf": preload("res://assets/models/chr_wolf.glb"),
}
## Otlarken boynun eğildiği açı; avcı yalnızca yeri koklar.
const GRAZE: Dictionary[String, float] = {"deer": -1.45, "hare": -0.45, "boar": -0.4, "wolf": -0.35}
## Başın yerde ve yukarıda geçirdiği sürenin toplamı, sn.
const GRAZE_S := 9.0

var _legs: Array[Node3D] = []
var _neck: Node3D
var _phase := 0.0
var _dip := 0.0
var _time := randf() * GRAZE_S


func _init(kind: String) -> void:
	_dip = GRAZE[kind]
	var model: Node3D = MODELS[kind].instantiate()
	add_child(model)
	for i in 4:
		_legs.append(model.find_child("Leg_%d" % (i + 1)))
	_neck = model.find_child("Neck")


## Yürüyüş: çapraz ayaklar birlikte atılır. Duran hayvan ara ara başını yere eğer.
func stride(speed: float, delta: float) -> void:
	_phase = fposmod(_phase + speed * delta * 2.6, TAU)
	_time = fposmod(_time + delta, GRAZE_S)
	var share := clampf(speed / 4.0, 0.0, 1.0)
	var swing := share * 0.7 * sin(_phase)
	for i in 4:
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing * (1.0 if i in [0, 3] else -1.0), 1.0 - exp(-20.0 * delta))
	var is_grazing := speed < 0.2 and _time < GRAZE_S * 0.6
	var bow := _dip + 0.04 * sin(_time * 7.0) if is_grazing else 0.07 * sin(_phase * 2.0) * share
	_neck.rotation.x = lerpf(_neck.rotation.x, bow, 1.0 - exp(-(3.0 if is_grazing else 12.0) * delta))


## Saldırırken başını savurur.
func lunge(share: float) -> void:
	_neck.rotation.x = -0.6 * sin(share * PI)


## Leşin başı yana düşer, ayakları toplanmaz.
func rest() -> void:
	_neck.rotation.x = 0.0
