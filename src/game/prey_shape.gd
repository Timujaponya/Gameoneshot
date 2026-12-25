class_name PreyShape
extends Node3D
## Av hayvanının ve dört ayaklı bossun modeli. -Z'ye bakar, ayakları kökün hizasındadır; duruşu yalnızca görüntüdür.

const MODELS: Dictionary[String, PackedScene] = {
	"deer": preload("res://assets/models/chr_deer.glb"), "hare": preload("res://assets/models/chr_hare.glb"),
	"boar": preload("res://assets/models/chr_boar.glb"), "wolf": preload("res://assets/models/chr_wolf.glb"),
	"stone_bull": preload("res://assets/models/chr_stone_bull.glb"),
}
## Otlarken boynun eğildiği açı; avcı yalnızca yeri koklar.
const GRAZE: Dictionary[String, float] = {"deer": -1.45, "hare": -0.45, "boar": -0.4, "wolf": -0.35, "stone_bull": -0.3}
## Başın yerde ve yukarıda geçirdiği sürenin toplamı, sn.
const GRAZE_S := 9.0

## Yana devrilince yerden yüksekliği.
var half_width := 0.0
var _gait: HoofGait
var _model: Node3D
var _neck: Node3D
var _rig: SkinRig
var _dip := 0.0
var _time := randf() * GRAZE_S


func _init(kind: String) -> void:
	_dip = GRAZE[kind]
	_model = BodyFrame.open_hoofed(MODELS[kind])
	add_child(_model)
	_gait = HoofGait.new(_model)
	_neck = _model.find_child("Neck")
	_rig = SkinRig.of(_model)
	half_width = 0.12


## is_striking: duruşu bu karede ayrıca lunge verir. Duran hayvan ara ara başını yere eğer. Leşin başı yana düşer, ayakları toplanmaz.
func stride(speed: float, delta: float, is_alive: bool = true, is_striking: bool = false) -> void:
	_gait.step(speed if is_alive else 0.0, delta)
	_model.position.z = lerpf(_model.position.z, 0.0, 1.0 - exp(-10.0 * delta))
	if not is_alive:
		_neck.rotation.x = lerpf(_neck.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
		if _rig:
			_rig.step_hoofed(0.0, _gait.phase, delta, false)
		return
	_time = fposmod(_time + delta, GRAZE_S)
	var is_grazing := speed < 0.2 and _time < GRAZE_S * 0.6
	var bow := _dip + 0.04 * sin(_time * 7.0) if is_grazing else 0.08 * sin(_gait.phase * TAU * 2.0) * _gait.share
	_neck.rotation.x = lerpf(_neck.rotation.x, bow, 1.0 - exp(-(3.0 if is_grazing else 12.0) * delta))
	if _rig and not is_striking:
		_rig.step_hoofed(speed, _gait.phase, delta, true)


## Saldırı: hazırlıkta geri çöküp boynunu toplar, vuruşta öne atılır, sonra yerine döner (9.23).
func lunge(attack: AttackDef, tick: float) -> void:
	var coil := smoothstep(0.0, 0.7, tick / attack.windup)
	var out := smoothstep(-0.15, 0.7, (tick - attack.windup) / attack.active)
	var back := smoothstep(0.2, 1.0, (tick - attack.windup - attack.active) / attack.recovery)
	_neck.rotation.x = (0.4 * coil - 0.85 * out) * (1.0 - back)
	_model.rotation.x += (0.06 * coil - 0.07 * out) * (1.0 - back)
	_model.position.z = (0.16 * coil - 0.5 * out) * (1.0 - back)
	_model.position.y -= 0.05 * coil * (1.0 - out)
	_gait.brace((0.3 * coil - 0.95 * out) * (1.0 - back))
	if _rig:
		_rig.strike_hoofed(attack, tick)
