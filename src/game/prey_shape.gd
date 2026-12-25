class_name PreyShape
extends Node3D
## Av hayvanının ve dört ayaklı bossun modeli. -Z'ye bakar, ayakları kökün hizasındadır; duruşu yalnızca görüntüdür.

static var MODELS := LookBook.models_of("fighters", "kinds", "prey")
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
## Modelin, burnu kuraldaki yere gelsin diye kaydığı yer.
var _place := 0.0
## Vuruşta gerilediği ve öne atıldığı yol. Burnu kuraldan bilinen beden yerinden ileri gitmez: vurduğunun içine girer.
var _draw_back := 0.16
var _thrust := 0.34


func _init(kind: String) -> void:
	# Otlarken boynun eğildiği açı; avcı yalnızca yeri koklar.
	_dip = LookBook.section("fighters", "kinds")[kind]["graze"]
	_model = BodyFrame.open_hoofed(MODELS[kind])
	add_child(_model)
	_gait = HoofGait.new(_model)
	_neck = _model.find_child("Neck")
	_rig = SkinRig.of(_model)
	half_width = 0.12


## Bedeninin önü kuralda yazılı olan (BodyShape) modelin burnunu oraya oturtur: yeni model ayar istemeden rakibine değer, içine girmez.
func fit(front: float) -> void:
	var nose := INF
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var to_model := Transform3D.IDENTITY
		var node: Node = part
		while node != _model:
			if node is Node3D:
				to_model = (node as Node3D).transform * to_model
			node = node.get_parent()
		nose = minf(nose, (to_model * part.get_aabb()).position.z)
	if is_inf(nose):
		return
	_place = -front - nose
	_model.position.z = _place
	_draw_back = 0.4
	_thrust = 0.0


## is_striking: duruşu bu karede ayrıca lunge verir. Duran hayvan ara ara başını yere eğer. Leşin başı yana düşer, ayakları toplanmaz.
func stride(speed: float, delta: float, is_alive: bool = true, is_striking: bool = false) -> void:
	_gait.step(speed if is_alive else 0.0, delta)
	_model.position.z = lerpf(_model.position.z, _place, 1.0 - exp(-10.0 * delta))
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
	# Hücumda öne atılış yolun başındadır, sonra o duruşla koşar.
	var out := smoothstep(-0.15, 0.7, (tick - attack.windup) / (attack.active * (0.2 if attack.crash > 0 else 1.0)))
	var back := smoothstep(0.2, 1.0, (tick - attack.windup - attack.active) / attack.recovery)
	_neck.rotation.x = (0.4 * coil - 0.85 * out) * (1.0 - back)
	_model.rotation.x += (0.06 * coil - 0.07 * out) * (1.0 - back)
	_model.position.z = _place + (_draw_back * coil * (1.0 - out) - _thrust * out) * (1.0 - back)
	_model.position.y -= 0.05 * coil * (1.0 - out)
	# Hücumda ayaklar yere basıp kalmaz, koşar.
	_gait.brace((0.3 * coil * (1.0 - out) if attack.crash > 0 else 0.3 * coil - 0.95 * out) * (1.0 - back))
	if _rig:
		_rig.strike_hoofed(attack, tick)
