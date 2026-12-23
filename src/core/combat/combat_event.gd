class_name CombatEvent
extends RefCounted
## Bir adımda olan ve görünüm, ses ya da arayüzün bilmesi gereken olay.

enum Type {
	ATTACK_STARTED, SWING, HIT, BLOCKED, GUARD_BROKEN, PARRIED, STAGGERED,
	DODGED, JUMPED, HIT_WALL, DOWNED, DENIED,
	DIED, REVIVED, RESPAWNED, PICKED_UP, BAG_FULL, TREATED, BOUND, DRANK, GATHERED,
}

var type: Type
## Olayı yapan (vuran, parry eden, kaçan).
var source := 0
## Etkilenen savaşçı; yoksa -1.
var target := -1
var position := Vector3.ZERO
var damage := 0.0
var zone := -1
var band := -1
## Alınan veya kullanılan eşyanın numarası; yoksa 0.
var item := 0
var critical := false
## Ağır his veren olaylar için 0..1 kuvvet.
var power := 0.0


static func create(event_type: Type, from: int, at: Vector3, to: int = -1) -> CombatEvent:
	var event := CombatEvent.new()
	event.type = event_type
	event.source = from
	event.position = at
	event.target = to
	return event
