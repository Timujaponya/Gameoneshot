class_name Chart
extends RefCounted
## Bir karakterin keşif hafızası (10.1, 10.18): ölümle silinmez, başkasına geçmez.

enum Cell { UNKNOWN, FAR, WALKED }
## Adlı yerlerin keşif aşamaları (10.20).
enum Stage { UNKNOWN, SEEN, REACHED, RESEARCHED, SECRET }

## Kare sırası (x + z * side) -> Cell.
var cells: PackedByteArray = []
## RegionLayout.places sırası -> Stage.
var stages: PackedByteArray = []
## Keşiften kazanılan genel XP (10.24).
var xp := 0
## Son gönderimden beri değişen kareler.
var news: PackedInt32Array = []


func mark(cell: int, value: Cell) -> bool:
	if cells[cell] >= value:
		return false
	cells[cell] = value
	news.append(cell)
	return true
