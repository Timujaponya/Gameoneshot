class_name CommandQueue
extends RefCounted
## Bir oyuncunun sunucuda bekleyen girdileri. Her sunucu adımında en çok biri harcanır; bu yüzden
## hızlandırılmış istemci fazladan hareket edemez. Geç kalan girdi atılmaz, sırada bekler: dalgalı
## bağlantıda kuyruk kendiliğinden biraz uzar, sakinleşince tek tek kısalır.

const MAX_WAITING := 30
## Bu kadar adım boyunca hep fazladan girdi beklediyse biri birleştirilip kuyruk kısaltılır.
const SHRINK_WINDOW := 60
const SPARE := 1

var last_number := 0
## Art arda kaç adımdır girdi gelmediği.
var starved_ticks := 0

var _waiting: Dictionary[int, NetMessages.Command] = {}
var _last: NetMessages.Command
var _lowest_depth := MAX_WAITING
var _window := 0


func add(commands: Array[NetMessages.Command]) -> void:
	for command in commands:
		if command.number > last_number and command.number <= last_number + MAX_WAITING:
			_waiting[command.number] = command
		elif command.number > last_number + MAX_WAITING and _waiting.is_empty():
			# Uzun kesintiden dönen istemci: aradaki girdiler yinelenen paketten düşmüştür.
			last_number = command.number - 1
			_waiting[command.number] = command


## Bu adımda işlenecek girdi. Sıradaki gelmemişse sonuncusu yinelenir; hiç yoksa null.
func take() -> NetMessages.Command:
	var next := _pop()
	if next == null:
		starved_ticks += 1
		_lowest_depth = 0
		return _last
	starved_ticks = 0
	_lowest_depth = mini(_lowest_depth, _waiting.size())
	_window += 1
	if _window >= SHRINK_WINDOW:
		if _lowest_depth > SPARE:
			var skipped := next
			next = _pop()
			next.input.buttons |= skipped.input.buttons
		_window = 0
		_lowest_depth = MAX_WAITING
	_last = next
	return next


func _pop() -> NetMessages.Command:
	if _waiting.is_empty():
		return null
	var number := last_number + 1
	if not _waiting.has(number):
		# Yineleme sayısından uzun kayıp: eldeki en eskiye atlanır.
		number = _waiting.keys().min()
	var command := _waiting[number]
	_waiting.erase(number)
	last_number = number
	return command
