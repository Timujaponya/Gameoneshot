class_name WorldObject
extends RefCounted
## Yerde duran nesne: tek eşya ya da içinde eşya olan ceset (4.1-2, B9 Ceset).

## PROP: çevrenin parçası olan doğaçlama silah; alınınca eşya olur (9.50).
enum Kind { ITEM, CORPSE, PROP }
enum Manner { BLED, FINISHED, GAVE_UP }

var id := 0
var kind := Kind.ITEM
var position := Vector3.ZERO
var yaw := 0.0
var items: Array[Item] = []
## Cesedin sahibi; yerdeki eşyanın sahibi yoktur (B10).
var owner_id := 0
## İnceleyenin öğrendikleri (B9 delil): sahibin kalıcı numarası, en ağır yaranın bölgesi (-1 yok) ve ölüm biçimi.
## Yalnızca sunucuda; kayda girmez.
var number := 0
var wound_zone := -1
var manner := Manner.BLED
var born_tick := 0
var expires_tick := 0
