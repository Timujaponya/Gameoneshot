class_name Chronicle
extends RefCounted
## Dünyanın kalıcı tarihi (B18 Dünya olayları): büyük olayların sonucu ve adı bilinen ölümler. Panoda okunur.

class Line:
	var day := 0
	var tale := 0
	var who := ""
	var place := ""


## En yeni önce.
var lines: Array[Line] = []
var _most := 0


func _init(most: int) -> void:
	_most = most


func append_line(day: int, tale: int, who: String, place: String) -> void:
	var line := Line.new()
	line.day = day
	line.tale = tale
	line.who = who
	line.place = place
	lines.push_front(line)
	lines.resize(mini(lines.size(), _most))


func to_data() -> Array:
	return lines.map(func(line: Line) -> Array: return [line.day, line.tale, line.who, line.place])


func apply_data(rows: Array) -> void:
	lines.clear()
	for i in range(rows.size() - 1, -1, -1):
		append_line(int(rows[i][0]), int(rows[i][1]), rows[i][2], rows[i][3])
