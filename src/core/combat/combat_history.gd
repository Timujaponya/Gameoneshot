class_name CombatHistory
extends RefCounted
## Savaşçıların son adımlardaki durumu ve iki kayıt arasındaki ara değer.
## Sunucu bununla saldıranın ekranında gördüğü ana döner; istemci rakipleri bununla çizer.
## İkisi aynı hesabı kullandığı için sınanan yer ile görünen yer aynıdır.

## Bundan büyük sıçrama ışınlanmadır (yeniden doğuş); arası doldurulmaz.
const TELEPORT_DISTANCE := 2.0

class Frame:
	var tick := 0
	var states: Dictionary[int, FighterState] = {}


var keep_ticks := 0
var _frames: Array[Frame] = []


func _init(ticks_to_keep: int) -> void:
	keep_ticks = ticks_to_keep


## Kayıtlar artan adım sırasıyla gelir; eski veya yinelenen adım yok sayılır.
func record(tick: int, states: Array[FighterState]) -> void:
	if not _frames.is_empty() and tick <= newest_tick():
		return
	var frame := Frame.new()
	frame.tick = tick
	for s in states:
		frame.states[s.id] = s.shadow()
	_frames.append(frame)
	while _frames[0].tick < tick - keep_ticks:
		_frames.pop_front()


func newest_tick() -> int:
	return -1 if _frames.is_empty() else _frames[-1].tick


func forget(id: int) -> void:
	for frame in _frames:
		frame.states.erase(id)


## sample'ın vereceği yer, durumun geri kalanı çıkarılmadan; kaydı yoksa otherwise.
func place(id: int, at: float, otherwise: Vector3) -> Vector3:
	var next := _first_after(at)
	var i := _known_from(id, next - 1, -1)
	var k := _known_from(id, next, 1)
	if i < 0:
		return _frames[k].states[id].position if k >= 0 else otherwise
	var before: FighterState = _frames[i].states[id]
	if k < 0:
		return before.position
	var after: FighterState = _frames[k].states[id]
	if before.position.distance_to(after.position) <= TELEPORT_DISTANCE:
		return before.position.lerp(after.position, (at - _frames[i].tick) / (_frames[k].tick - _frames[i].tick))
	return after.position if after.action_tick - (_frames[k].tick - at) >= 0.0 else before.position


## at'ten sonraki ilk kaydın sırası; hepsi eskiyse kayıt sayısı.
func _first_after(at: float) -> int:
	var i := _frames.size()
	while i > 0 and _frames[i - 1].tick > at:
		i -= 1
	return i


## from'dan başlayıp way yönünde savaşçının bulunduğu ilk kayıt; yoksa -1. Uzaktaki savaşçı istemciye her yayında gelmez,
## arada onsuz kayıtlar olur.
func _known_from(id: int, from: int, way: int) -> int:
	var i := from
	while i >= 0 and i < _frames.size():
		if _frames[i].states.has(id):
			return i
		i += way
	return -1


## Savaşçının kesirli bir adımdaki durumu; hiç kaydı yoksa null. Son kayıttan sonrası için en çok
## extrapolate_ticks kadar aynı hızla ilerletilir.
func sample(id: int, at: float, extrapolate_ticks: float = 0.0) -> FighterState:
	var next := _first_after(at)
	var i := _known_from(id, next - 1, -1)
	var k := _known_from(id, next, 1)
	var before: FighterState = _frames[i].states[id] if i >= 0 else null
	var after: FighterState = _frames[k].states[id] if k >= 0 else null
	var before_tick := _frames[i].tick if i >= 0 else 0
	var after_tick := _frames[k].tick if k >= 0 else 0
	if before == null:
		return after.shadow() if after else null
	if after == null:
		var ahead := clampf(at - before_tick, 0.0, extrapolate_ticks)
		var held := before.shadow()
		held.position += Vector3(held.velocity.x, 0, held.velocity.z) * ahead * CombatRules.DT
		if held.action != FighterState.Action.FREE:
			held.action_tick += int(ahead)
		return held

	# Eylem sonraki kayıtta başlamışsa başlangıç anı, o kayıttaki adım sayısından bilinir.
	var to_go := after_tick - at
	var after_running := after.action_tick - to_go >= 0.0
	var result := (after if after_running else before).shadow()
	if after_running:
		result.action_tick = floori(after.action_tick - to_go)
	else:
		result.action_tick += int(at - before_tick)
	if before.position.distance_to(after.position) <= TELEPORT_DISTANCE:
		var part := (at - before_tick) / (after_tick - before_tick)
		result.position = before.position.lerp(after.position, part)
		result.velocity = before.velocity.lerp(after.velocity, part)
		result.yaw = lerp_angle(before.yaw, after.yaw, part)
	return result
