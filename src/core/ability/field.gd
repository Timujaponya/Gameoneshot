class_name Field
extends RefCounted
## Yere kurulan ve kendi başına çalışan alan: kapan, mayın, kutsal alan, duman (B3 Cast tipleri, Kurulumlu).

var id := 0
var source := 0
var ability: AbilityDef
var position := Vector3.ZERO
var left := 0
## Kurulan tuzak bu süre bitince çalışır.
var arm_left := 0
var power := 1.0


func covers(s: FighterState) -> bool:
	var near := BodyShape.nearest(s, position)
	return Vector2(near.x - position.x, near.z - position.z).length() <= ability.radius \
			and absf(s.position.y - position.y) < BodyZones.HEIGHT
