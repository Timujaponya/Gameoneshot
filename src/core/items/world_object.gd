class_name WorldObject
extends RefCounted
## Yerde duran nesne: tek eşya ya da içinde eşya olan ceset (4.1-2, B9 Ceset).

enum Kind { ITEM, CORPSE }

var id := 0
var kind := Kind.ITEM
var position := Vector3.ZERO
var yaw := 0.0
var items: Array[Item] = []
## Cesedin sahibi; yerdeki eşyanın sahibi yoktur (B10).
var owner_id := 0
var born_tick := 0
var expires_tick := 0
