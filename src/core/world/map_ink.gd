class_name MapInk
extends RefCounted
## Haritanın üstüne elle konanlar (10.4, 10.5, 10.6): işaret, not, çizgi, rota ve tarihli gözlemler. Karakterin defteri ve
## çizilmiş haritalar aynı biçimi kullanır. Yerler dünya düzlemindedir (x, z).

enum Icon { FLAG, DANGER, LOOT, WATER, HOME, FOE, CAVE, CROSS }
enum Sort { BUILDING, CAMP, NEST }

const ICON_NAMES: Array[String] = ["işaret", "tehlike", "ganimet", "su", "barınak", "düşman", "geçit", "çarpı"]
const MAX_MARKS := 40
const MAX_LINES := 24
const MAX_POINTS := 40
const MAX_ROUTE := 16
const MAX_SIGHTS := 60
const TEXT_LENGTH := 48


class Mark:
	var id := 0
	var icon := Icon.FLAG
	var at := Vector2.ZERO
	var text := ""
	var day := 0
	## Açık işaret çizilen haritalara geçer; kapalı olan yalnızca sahibinindir (10.5).
	var is_open := false


class Sight:
	## Dünyanın değişebilen bir parçası, son görüldüğü günkü hâliyle (10.6).
	var sort := Sort.BUILDING
	var at := Vector2.ZERO
	var day := 0
	## Yuvada yaratık var mı, yapı ya da kamp terk edilmiş mi.
	var is_quiet := false
	## Görülmedi, duyuldu (10.6 haber).
	var is_hearsay := false


var marks: Array[Mark] = []
var lines: Array[PackedVector2Array] = []
var route: PackedVector2Array = []
## Yerinden türeyen anahtar -> gözlem.
var sights: Dictionary[String, Sight] = {}


func mark_by_id(id: int) -> Mark:
	for mark in marks:
		if mark.id == id:
			return mark
	return null


func add_mark(icon: Icon, at: Vector2, text: String, day: int, is_open: bool) -> Mark:
	if marks.size() >= MAX_MARKS:
		return null
	var mark := Mark.new()
	mark.id = 1
	while mark_by_id(mark.id):
		mark.id += 1
	mark.icon = icon
	mark.at = at
	mark.text = text
	mark.day = day
	mark.is_open = is_open
	marks.append(mark)
	return mark


static func key_of(sort: Sort, at: Vector3) -> String:
	return "%d:%d:%d" % [sort, roundi(at.x), roundi(at.z)]


## Gözlemi işler; görünen bir şey değiştiyse true. Sınır dolunca en eskisi silinir.
func note(sort: Sort, at: Vector3, day: int, is_quiet: bool, is_hearsay: bool = false) -> bool:
	var key := key_of(sort, at)
	var old: Sight = sights.get(key)
	if old and (old.day > day or (is_hearsay and not old.is_hearsay and old.day == day)):
		return false
	if old and old.day == day and old.is_quiet == is_quiet and old.is_hearsay == is_hearsay:
		return false
	var sight := Sight.new()
	sight.sort = sort
	sight.at = Vector2(at.x, at.z)
	sight.day = day
	sight.is_quiet = is_quiet
	sight.is_hearsay = is_hearsay
	sights[key] = sight
	if sights.size() > MAX_SIGHTS:
		var oldest := ""
		for one in sights:
			if oldest.is_empty() or sights[one].day < sights[oldest].day:
				oldest = one
		sights.erase(oldest)
	return true


## "x,z;x,z" biçimindeki metre cinsinden noktalar; bozuk, uzun ya da haritanın dışındaysa boş.
static func points_of(text: String, limit: int, half_extent: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for part in text.split(";", false):
		var numbers := part.split(",")
		if numbers.size() != 2 or not numbers[0].is_valid_int() or not numbers[1].is_valid_int() or points.size() == limit:
			return []
		var point := Vector2(numbers[0].to_int(), numbers[1].to_int())
		if maxf(absf(point.x), absf(point.y)) > half_extent:
			return []
		points.append(point)
	return points


static func text_of(points: PackedVector2Array) -> String:
	var parts: PackedStringArray = []
	for point in points:
		parts.append("%d,%d" % [roundi(point.x), roundi(point.y)])
	return ";".join(parts)


## Bir yeri istekteki tek sayıya sığdırır.
static func pack(at: Vector2) -> int:
	return (roundi(at.x) + 32768) & 0xffff | ((roundi(at.y) + 32768) & 0xffff) << 16


static func unpack(code: int) -> Vector2:
	return Vector2((code & 0xffff) - 32768, (code >> 16 & 0xffff) - 32768)


func to_data() -> Dictionary:
	return {
		"marks": marks.map(func(m: Mark) -> Array: return [m.id, m.icon, m.at.x, m.at.y, m.text, m.day, m.is_open]),
		"lines": lines.map(text_of), "route": text_of(route),
		"sights": sights.values().map(func(s: Sight) -> Array: return [s.sort, s.at.x, s.at.y, s.day, s.is_quiet, s.is_hearsay]),
	}


static func from_data(data: Dictionary) -> MapInk:
	var ink := MapInk.new()
	for row: Array in data.get("marks", []):
		var mark := Mark.new()
		mark.id = int(row[0])
		mark.icon = clampi(int(row[1]), 0, Icon.size() - 1) as Icon
		mark.at = Vector2(row[2], row[3])
		mark.text = row[4]
		mark.day = int(row[5])
		mark.is_open = row[6]
		ink.marks.append(mark)
	for line: String in data.get("lines", []):
		ink.lines.append(points_of(line, MAX_POINTS, INF))
	ink.route = points_of(data.get("route", ""), MAX_ROUTE, INF)
	for row: Array in data.get("sights", []):
		ink.note(clampi(int(row[0]), 0, Sort.size() - 1) as Sort, Vector3(row[1], 0, row[2]), int(row[3]), row[4], row[5])
	return ink
