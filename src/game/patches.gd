class_name Patches
extends Node3D
## Oyuncunun çevresindeki kareler: yaklaşınca kurulur, uzaklaşınca bırakılır. Dünya büyüdükçe düğüm sayısı artmaz.

const PER_FRAME := 2

var _size := 0.0
var _reach := 0.0
## (Vector2i) -> Node3D; o karede bir şey yoksa null.
var _make: Callable
## Kurulmuş kareler; boş olanın düğümü null.
var _made: Dictionary[Vector2i, Node3D] = {}
var _queue: Array[Vector2i] = []
var _middle := Vector2i(1 << 20, 0)


## reach: karenin en yakın kenarı bu uzaklıktayken kurulmuş olmalıdır; görüş uzaklığından büyük verilir.
func _init(size: float, reach: float, make: Callable) -> void:
	_size = size
	_reach = reach
	_make = make


## is_whole ya da yeni varılmış bir yer: eksiklerin hepsi hemen kurulur.
## Yeni bir şey kurulduysa true.
func follow(at: Vector3, is_whole: bool = false) -> bool:
	var middle := cell_of(at, _size)
	if middle != _middle:
		_middle = middle
		_look_around()
	var count := _queue.size() if is_whole or not _made.has(middle) else mini(PER_FRAME, _queue.size())
	var is_built := false
	for i in count:
		is_built = _build_next() or is_built
	return is_built


## Çevredeki eksikleri, saat until'e (Time.get_ticks_msec) varana dek kurar; hepsi bittiyse true. Ağır yeri tek karede kurmamak içindir.
func gather(at: Vector3, until: int) -> bool:
	var middle := cell_of(at, _size)
	if middle != _middle:
		_middle = middle
		_look_around()
	while not _queue.is_empty() and Time.get_ticks_msec() < until:
		_build_next()
	return _queue.is_empty()


func _build_next() -> bool:
	var cell: Vector2i = _queue.pop_front()
	var one: Node3D = _make.call(cell)
	_made[cell] = one
	if one:
		add_child(one)
	return one != null


static func cell_of(at: Vector3, size: float) -> Vector2i:
	return Vector2i(floori(at.x / size), floori(at.z / size))


func _look_around() -> void:
	# Oyuncu ortadaki karenin her yerinde olabilir: karenin ona en yakın olabileceği uzaklık.
	var away := func(cell: Vector2i) -> float:
		return Vector2(maxi(absi(cell.x - _middle.x) - 1, 0), maxi(absi(cell.y - _middle.y) - 1, 0)).length() * _size
	for cell: Vector2i in _made.keys():
		if away.call(cell) > _reach + _size:
			if _made[cell]:
				_made[cell].queue_free()
			_made.erase(cell)
	_queue.clear()
	var span := ceili(_reach / _size) + 1
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			var cell := _middle + Vector2i(x, z)
			if not _made.has(cell) and away.call(cell) <= _reach:
				_queue.append(cell)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - _middle).length_squared() < (b - _middle).length_squared())
