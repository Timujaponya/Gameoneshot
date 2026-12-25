class_name Projectile
extends RefCounted
## Uçan ok, mızrak veya büyü mermisi: uçuş süresi ve yerçekimi vardır, yolundaki ilk şeye çarpar (9.30).

var id := 0
var source := 0
## Yetenek numarası; oklarda 0.
var ability := 0
## Fırlatılan okun eşya numarası; geri alınamayansa 0 (9.31).
var arrow := 0
## Fırlatılan silahın eşya numarası; silah değilse 0 (9.49).
var item := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var gravity := 0.0
var radius := 0.0
## Rüzgârın ivmesi ve işlemeye başladığı yol, m (9.30).
var drift := Vector3.ZERO
var drift_from := 0.0
## Sıfırdan büyükse çarptığı yerde bu yarıçapta patlar.
var burst := 0.0
var left := 0
var attack: AttackDef
## Yapılara işleyen hasarı; kuşatma aracından çıkmadıysa 0 (9.59).
var siege := 0.0
## SiegeEngine.Kind + 1; araçtan çıkmadıysa 0.
var engine := 0
## Atanın gelişimden gelen hasar payı; fırlatma anında belirlenir.
var power := 1.0
## Delip geçen mermi çarptığında durmaz; aynı savaşçıya bir kez çarpar.
var pierces := false
var hit_ids: PackedInt32Array = []


## Olaylarda görünen CombatEvent.ability.
func code() -> int:
	if item != 0:
		return CombatEvent.THROW
	return CombatEvent.SIEGE if engine != 0 else (ability if ability else CombatEvent.ARROW)


## Bir adım yol alır; eski yerini döndürür.
func fly() -> Vector3:
	var from := position
	velocity.y -= gravity * CombatRules.DT
	if drift_from > 0.0:
		drift_from -= velocity.length() * CombatRules.DT
	else:
		velocity += drift * CombatRules.DT
	position += velocity * CombatRules.DT
	left -= 1
	return from


## [from, to] yolunun savaşçıda ilk değdiği bölge; değmiyorsa null. point değme yeridir.
static func touch(from: Vector3, to: Vector3, thickness: float, target: FighterState, scale: float) -> BladeSweep.Contact:
	var best: BladeSweep.Contact = null
	var nearest := INF
	var way := to - from
	for capsule in BodyShape.zones_of(target):
		var bottom := target.to_world(capsule[1] * scale) + target.perch()
		var top := target.to_world(capsule[2] * scale) + target.perch()
		var pair := Geometry3D.get_closest_points_between_segments(from, to, bottom, top)
		var reach: float = capsule[3] * scale + thickness
		var miss := pair[0].distance_to(pair[1])
		if miss > reach:
			continue
		var along := from.distance_to(pair[0])
		if along >= nearest:
			continue
		nearest = along
		best = BladeSweep.Contact.new()
		best.target = target
		best.zone = capsule[0]
		best.point = pair[0]
		# Eksene ne kadar yakın geçerse yüzeye o kadar dik girer (9.27 açı bandı).
		best.facing_cos = sqrt(1.0 - (miss / reach) ** 2) if not way.is_zero_approx() else 1.0
	return best
