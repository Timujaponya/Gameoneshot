class_name CombatEvent
extends RefCounted
## Bir adımda olan ve görünüm, ses ya da arayüzün bilmesi gereken olay.

const ARROW := 255
## Kuşatma aracının mermisi (9.59).
const SIEGE := 254
## Yumruk dışındaki silahsız vuruş: tekme, itme, diz, fırlatma (9.40). Eldeki silahı aşındırmaz.
const BRAWL := 253
## Fırlatılan silah (9.49); item, silahın eşya numarasıdır.
const THROW := 252

## DENIED olayında zone: neyin yetmediği.
enum Lack { STAMINA, ESSENCE, COOLDOWN, NOTHING_THERE, NO_BODY, HEALTH, SILENCED, STILL_STRONG }

enum Type {
	ATTACK_STARTED, SWING, HIT, BLOCKED, GUARD_BROKEN, PARRIED, STAGGERED,
	DODGED, JUMPED, HIT_WALL, DOWNED, DENIED,
	DIED, REVIVED, RESPAWNED, PICKED_UP, BAG_FULL, TREATED, BOUND, DRANK, GATHERED,
	CAST_STARTED, CAST, INTERRUPTED, SHOT, HEALED, AFFLICTED, EVADED, BURST, DISPELLED, SWAPPED,
	CRUMBLED,
	## Kaptı (tersine çevirme de böyle görünür); boğuşma çözüldü.
	GRABBED, RELEASED,
	## Silahını fırlattı (item); target silahını düşürdü (9.45, 9.49).
	THROWN, DISARMED,
	## Arbaletin bir kurma aşaması bitti; zone tamamlanan sayıdır (9.36).
	LOADED,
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
## Yetenek olaylarında ve yetenekle vuruşta AbilityDef.id; okla vuruşta ARROW; silahla vuruşta 0.
var ability := 0
var critical := false
## Ağır his veren olaylar için 0..1 kuvvet.
var power := 0.0
## SHOT: okun çıktığı yön. Ağda gitmez.
var yaw := 0.0


static func create(event_type: Type, from: int, at: Vector3, to: int = -1) -> CombatEvent:
	var event := CombatEvent.new()
	event.type = event_type
	event.source = from
	event.position = at
	event.target = to
	return event
