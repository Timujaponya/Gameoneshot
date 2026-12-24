class_name LegendMark
extends RefCounted
## Eşyadaki efsanevi özün izi (B10 Efsanevi öz). Öz gidince iz kalır: eşya kendi tarihini taşıyan bir kalıntı olur.

enum Deed { FOUND, BOUND, TAKEN, IDLE, BROKEN, FAILED }

## Dünya kaydı okunurken aynı özün bütün izleri tek nesne olsun diye; başka zaman null.
static var pool: Variant = null

## Imbuement.legend numarası; 0 olmaz.
var kind := 0
## Özün kaçıncı dönüşü. Legends'taki sayıdan farklıysa bu iz artık boştur; öz böylece hiç kopyalanamaz.
var serial := 0
## Çalışan güç basamağı, 1-3; 0 kalıntı.
var stage := 0
## [gün, Deed, kişinin adı], en yeni önce.
var lines: Array[Array] = []


func is_alive() -> bool:
	return stage > 0


func note(day: int, deed: Deed, who: String, most: int) -> void:
	lines.push_front([day, deed, who])
	lines.resize(mini(lines.size(), most))


func write() -> Array:
	return [kind, serial, stage, lines]


static func read(row: Array) -> LegendMark:
	var key := Vector2i(int(row[0]), int(row[1]))
	if pool != null and pool.has(key):
		return pool[key]
	var mark := LegendMark.new()
	if pool != null:
		pool[key] = mark
	mark.kind = int(row[0])
	mark.serial = int(row[1])
	mark.stage = int(row[2])
	for line: Array in row[3]:
		mark.lines.append([int(line[0]), int(line[1]), str(line[2])])
	return mark
