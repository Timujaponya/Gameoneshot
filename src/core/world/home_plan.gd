class_name HomePlan
extends RefCounted
## Inner Domain odasının basamakları (B7, V-117): ilk giriş, avlu, saray. Büyüyen yalnızca yer ve görünüştür. Avlu ve sarayın
## yerleşimi atlasın kat planlarından gelir (docs/WORLD.md); sunucu ve istemci aynı planı kurar.

const TIERS := 3
const PLANS: Array[String] = ["", "domain_2", "domain_3"]
## Atlas planında iş yerlerinin sırası.
const WORKPLACES: Array[String] = ["vault", "bench", "cauldron", "forge", "garden"]
## Yankı odanın ortasında asılı durur; çarpılmaz.
const ECHO := Vector3.ZERO
## Bulunmayan iş yerinin durduğu, kimsenin uzanamayacağı derinlik.
const NOWHERE := Vector3(0, -1000, 0)
const DOOR_GAP := 1.4

class Fitting:
	## İş yeri: ortaya göre yeri, baktığı yön ve kutusu. Kutusuz olanın size'ı sıfırdır.
	var kind := ""
	var name := ""
	var spot := Vector3.ZERO
	var yaw := 0.0
	var size := Vector3.ZERO


class Wall:
	var look := ""
	var spot := Vector3.ZERO
	var yaw := 0.0
	var size := Vector3.ZERO


## Karenin yarı kenarı; dışına çıkılmaz.
var half := 8.0
## Her basamakta aynı sırayla: istasyon numarası değişmez.
var fittings: Array[Fitting] = []
var walls: Array[Wall] = []
## Gelenin ve konukların durduğu yer.
var entry := Vector3(0, 0, 4.0)
var guests := Vector3(0, 0, 4.0)
## Yalnızca görünüş: ada, konuk çemberi ve seyir terası.
var rim: PackedVector2Array = []
var circle: PackedVector2Array = []
var deck: PackedVector2Array = []
var statue := Vector3.INF

static var _all: Array[HomePlan] = []


static func of(tier: int) -> HomePlan:
	if _all.is_empty():
		var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AtlasLayout.PATH))
		for name in PLANS:
			var found: Array = atlas.plans.filter(func(plan: Dictionary) -> bool: return plan.id == name)
			_all.append(_first() if found.is_empty() else _read(found[0]))
	return _all[clampi(tier, 0, TIERS - 1)]


static func _first() -> HomePlan:
	var plan := HomePlan.new()
	for entry: Array in [
		["door", "Çıkış", Vector3(0, 0, 6.6), Vector3(1.8, 3.2, 0.5)],
		["vault", "Kişisel depo", Vector3(-5.2, 0, -4.6), Vector3(1.6, 1.5, 1.0)],
		["bench", "Tezgâh", Vector3(-1.2, 0, -5.8), Vector3(1.8, 1.35, 0.9)],
		["cauldron", "Kazan", Vector3(2.8, 0, -5.4), Vector3(1.0, 1.3, 1.0)],
		["forge", "Örs ve ocak", Vector3(6.0, 0, -2.6), Vector3(1.5, 1.4, 1.0)],
		["garden", "Ekim yatağı", Vector3(-6.0, 0, 1.4), Vector3(3.4, 0.5, 1.4)],
		["echo", "Yankı", ECHO, Vector3.ZERO],
		["memory", "Anı Duvarı", NOWHERE, Vector3.ZERO],
	]:
		var one := Fitting.new()
		one.kind = entry[0]
		one.name = entry[1]
		one.spot = entry[2]
		one.yaw = atan2(-one.spot.x, -one.spot.z)
		one.size = entry[3]
		plan.fittings.append(one)
	return plan


static func _read(data: Dictionary) -> HomePlan:
	var plan := _first()
	for area: Dictionary in data.areas:
		match area.kind:
			"domain_floor":
				plan.half = area.w * 0.5
				plan.rim = _ring(area.points)
			"plaza":
				plan.circle = _ring(area.points)
				plan.guests = Vector3(area.x, 0, area.z)
			"deck":
				plan.deck = _ring(area.points)
	var workplaces: Array = data.boxes.filter(func(box: Dictionary) -> bool: return box.kind == "station")
	for i in WORKPLACES.size():
		var one := plan.fitting(WORKPLACES[i])
		one.spot = Vector3(workplaces[i].x, 0, workplaces[i].z)
		one.yaw = atan2(-one.spot.x, -one.spot.z)
	for box: Dictionary in data.boxes:
		if box.kind == "station":
			continue
		var wall := Wall.new()
		wall.look = {"wall": "memory", "altar": "statue"}.get(box.kind, "colonnade")
		wall.spot = Vector3(box.x, 0, box.z)
		wall.yaw = deg_to_rad(box.rot)
		wall.size = Vector3(box.w, box.h, box.d)
		plan.walls.append(wall)
		if wall.look == "statue":
			plan.statue = wall.spot
	for mark: Dictionary in data.marks:
		if mark.kind == "entry":
			plan.fitting("door").spot = Vector3(mark.x, 0, plan.half - DOOR_GAP)
			plan.fitting("door").yaw = PI
			plan.entry = Vector3(mark.x, 0, plan.half - DOOR_GAP - 2.6)
		elif mark.kind == "memory" and plan.fitting("memory").spot == NOWHERE:
			plan.fitting("memory").spot = Vector3(mark.x, 0, mark.z)
			plan.fitting("memory").yaw = 0.0
	return plan


func fitting(kind: String) -> Fitting:
	return fittings[fittings.find_custom(func(one: Fitting) -> bool: return one.kind == kind)]


static func _ring(points: Array) -> PackedVector2Array:
	var ring: PackedVector2Array = []
	for point: Array in points:
		ring.append(Vector2(point[0], point[1]))
	return ring
