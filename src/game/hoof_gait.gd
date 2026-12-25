class_name HoofGait
extends RefCounted
## Dört ayaklının adımı: yavaşken çapraz ayaklar birlikte (tırıs), hızlanınca ön ve arka çiftler ardışık (dörtnal).
## Basan ayak yerde kaymasın diye adımın uzunluğu bacağın açısından çıkar.

## Dörtnalın başladığı ve tam olduğu hız, m/sn.
const GALLOP := Vector2(4.5, 6.5)
const TROT_PHASES: Array[float] = [0.0, 0.5, 0.5, 0.0]
const GALLOP_PHASES: Array[float] = [0.0, 0.12, 0.55, 0.67]

var phase := 0.0
## Yürüyüşün payı, 0..1.
var share := 0.0
var _model: Node3D
var _legs: Array[Node3D] = []
var _length := 1.0


func _init(model: Node3D) -> void:
	_model = model
	for i in 4:
		_legs.append(model.find_child("Leg_%d" % (i + 1)))
	_length = _legs[0].position.y


func step(speed: float, delta: float) -> void:
	share = lerpf(share, smoothstep(0.05, 1.2, speed), 1.0 - exp(-12.0 * delta))
	var gallop := smoothstep(GALLOP.x, GALLOP.y, speed)
	var reach := lerpf(0.3, 0.7, clampf(speed / 7.0, 0.0, 1.0))
	var stance := lerpf(0.55, 0.36, clampf(speed / 7.0, 0.0, 1.0))
	phase = fposmod(phase + speed * delta * stance / (2.0 * _length * sin(reach)), 1.0)
	for i in 4:
		var at := fposmod(phase + lerpf(TROT_PHASES[i], GALLOP_PHASES[i], gallop), 1.0)
		var along := 1.0 - 2.0 * at / stance if at < stance else 2.0 * smoothstep(0.0, 1.0, (at - stance) / (1.0 - stance)) - 1.0
		_legs[i].rotation.x = reach * along * share
	var wave := phase * TAU
	# Tırısta her adımda iner çıkar, dörtnalda bir döngüde bir kez öne arkaya sallanır.
	_model.position.y = share * _length * lerpf(0.02 * sin(2.0 * wave), 0.07 * sin(wave), gallop)
	_model.rotation.x = share * lerpf(0.012 * sin(2.0 * wave), 0.12 * cos(wave), gallop)


## Saldırıda ön bacaklar öne basar, arka bacaklar iter: along artı değerde beden geri çöker, eksi değerde öne atılır.
func brace(along: float) -> void:
	for i in 4:
		_legs[i].rotation.x += 0.55 * absf(along) if i < 2 else 0.6 * along
