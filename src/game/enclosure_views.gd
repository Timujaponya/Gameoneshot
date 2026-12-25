class_name EnclosureViews
extends Node3D
## Çevredeki girilebilen yapıların görünümleri; yaklaşınca kurulur, uzaklaşınca bırakılır.

const NEAR := 150.0
const KEEP := 50.0
const AT_HAND := 40.0

## Yeni ışık kondu (RichLook.tune_lamps).
signal lit

var _layout: RegionLayout
var _ground: GroundView
var _made: Dictionary[Enclosure, EnclosureView] = {}
## Arka planda dizilenler; yürürken aynı anda bir tane.
var _coming: Dictionary[Enclosure, Job] = {}


class Job:
	var task := -1
	var view: EnclosureView


func _init(layout: RegionLayout, ground: GroundView) -> void:
	_layout = layout
	_ground = ground


## Yaklaşılan yapı arka planda dizilir; is_whole ise çevrenin tamamı beklenir.
func follow(at: Vector3, is_whole: bool) -> void:
	var is_lit := false
	for shell: Enclosure in _coming.keys():
		if not is_lit and WorkerThreadPool.is_task_completed(_coming[shell].task):
			_take(shell)
			is_lit = true
	for shell in _layout.arena.enclosures:
		var away := _away(shell, at)
		if _made.has(shell):
			if away > NEAR + KEEP:
				_made[shell].queue_free()
				_made.erase(shell)
		elif away >= NEAR:
			continue
		elif is_whole or away < AT_HAND or shell.is_cave():
			# Oyuncunun dibindeki yapı beklenmez; mağara ortak ağları kullandığından hep burada kurulur.
			if _coming.has(shell):
				_take(shell)
			elif is_whole or not is_lit or away < AT_HAND:
				_make(shell)
			is_lit = true
		elif _coming.is_empty():
			_start(shell, false)
	if is_lit:
		lit.emit()


## Varılan yerin eksik yapılarını kurar; hepsi yerindeyse true. Burada kurulanlar until'e (Time.get_ticks_msec) varınca sonraki
## kareye kalır. is_alone: arka plana iş bırakılmaz.
func gather(at: Vector3, until: int, is_alone: bool) -> bool:
	var is_done := true
	for shell in _layout.arena.enclosures:
		if _made.has(shell) or _away(shell, at) >= NEAR:
			continue
		if not is_alone and not shell.is_cave() and not _coming.has(shell):
			_start(shell, true)
		var is_late := Time.get_ticks_msec() >= until
		if is_late or (_coming.has(shell) and not WorkerThreadPool.is_task_completed(_coming[shell].task)):
			is_done = false
		elif _coming.has(shell):
			_take(shell)
		else:
			_make(shell)
	return is_done


## Arka planda dizilenlerin hepsini bekleyip yerine koyar.
func finish() -> void:
	for shell: Enclosure in _coming.keys():
		_take(shell)


## Yapının oyuncuya uzaklığı; içindeyse 0.
static func _away(shell: Enclosure, at: Vector3) -> float:
	var flat := Vector2(at.x, at.z)
	return flat.distance_to(flat.clamp(shell.bounds.position, shell.bounds.end))


func _make(shell: Enclosure) -> void:
	_made[shell] = EnclosureView.new(_layout, shell, _ground)
	add_child(_made[shell])


func _start(shell: Enclosure, is_urgent: bool) -> void:
	var job := Job.new()
	_coming[shell] = job
	job.task = WorkerThreadPool.add_task(func() -> void: job.view = EnclosureView.new(_layout, shell, _ground), is_urgent, "house")


## Dizilen yapıyı yerine koyar; bitmediyse bekler.
func _take(shell: Enclosure) -> void:
	WorkerThreadPool.wait_for_task_completion(_coming[shell].task)
	_made[shell] = _coming[shell].view
	add_child(_made[shell])
	_coming.erase(shell)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for job: Job in _coming.values():
			WorkerThreadPool.wait_for_task_completion(job.task)
			job.view.free()
		_coming.clear()


func show_from(camera: Vector3, body: Vector3, is_above: bool, delta: float) -> void:
	for view: EnclosureView in _made.values():
		view.show_from(camera, body, is_above, delta)
