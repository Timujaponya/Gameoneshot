class_name SiegeEngine
extends Mendable
## Yere kurulmuş kuşatma aracı (9.59–9.64). Kurulduğu yönün çevresinde dar bir yaya döner; daha fazlası için sökülüp
## yeniden kurulur.

enum Kind { BALLISTA, CATAPULT }

const KEYS: Array[String] = ["ballista", "catapult"]
const NAMES: Array[String] = ["Balista", "Mancınık"]
## Kare taban: namlu dönse de engel dönmez.
const SIZES: Array[Vector3] = [Vector3(1.3, 1.1, 1.3), Vector3(2.0, 1.5, 2.0)]

var id := 0
var kind := Kind.BALLISTA
## Sahibi; loncası varsa bütün lonca kullanır.
var account := ""
var guild := 0
var position := Vector3.ZERO
## Kurulduğu yön ve namlunun şimdiki yönü ile yükselişi.
var base_yaw := 0.0
var yaw := 0.0
var pitch := 0.0
## Mancınık parça parça kurulur (9.61).
var parts := 1
## Mekanizması bozuk; onarılana dek atmaz (9.64).
var is_sabotaged := false
var reload_ticks := 0
## Başındaki savaşçı; 0 boş.
var crew := 0
var held_buttons := 0
var box: CombatArena.Box
## Yalnızca istemcide.
var is_mine := false


func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


func post() -> Vector3:
	return position - Vector3.FORWARD.rotated(Vector3.UP, base_yaw) * (SIZES[kind].z * 0.5 + 0.7)
