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
## Arka planda dizilen yapı: aynı anda bir tane.
var _coming: Enclosure
var _job := -1
var _ready_view: EnclosureView


func _init(layout: RegionLayout, ground: GroundView) -> void:
	_layout = layout
	_ground = ground


## Yaklaşılan yapı arka planda dizilir; ilk çağrıda ve yeni varılan yerde çevrenin tamamı beklenir.
func follow(at: Vector3, is_whole: bool) -> void:
	var flat := Vector2(at.x, at.z)
	var is_lit := false
	if _coming and WorkerThreadPool.is_task_completed(_job):
		_take()
		is_lit = true
	for shell in _layout.arena.enclosures:
		var away := flat.distance_to(flat.clamp(shell.bounds.position, shell.bounds.end))
		if _made.has(shell):
			if away > NEAR + KEEP:
				_made[shell].queue_free()
				_made.erase(shell)
		elif away >= NEAR:
			continue
		elif is_whole or away < AT_HAND or shell.is_cave():
			# Oyuncunun dibindeki yapı beklenmez; mağara ortak ağları kullandığından hep burada kurulur.
			if _coming == shell:
				_take()
			elif is_whole or not is_lit or away < AT_HAND:
				_made[shell] = EnclosureView.new(_layout, shell, _ground)
				add_child(_made[shell])
			is_lit = true
		elif _coming == null:
			_coming = shell
			_job = WorkerThreadPool.add_task(func() -> void: _ready_view = EnclosureView.new(_layout, shell, _ground), false, "house")
	if is_lit:
		lit.emit()


## Çevredeki eksik yapıları until'e (Time.get_ticks_msec) varana dek kurar; hepsi bittiyse true.
func gather(at: Vector3, until: int) -> bool:
	var flat := Vector2(at.x, at.z)
	for shell in _layout.arena.enclosures:
		if _made.has(shell) or flat.distance_to(flat.clamp(shell.bounds.position, shell.bounds.end)) >= NEAR:
			continue
		if Time.get_ticks_msec() >= until:
			return false
		if _coming == shell:
			_take()
			continue
		_made[shell] = EnclosureView.new(_layout, shell, _ground)
		add_child(_made[shell])
	return true


## Dizilen yapıyı yerine koyar; bitmediyse bekler.
func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	_made[_coming] = _ready_view
	add_child(_ready_view)
	_coming = null
	_ready_view = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _coming:
		WorkerThreadPool.wait_for_task_completion(_job)
		_ready_view.free()
		_coming = null


func show_from(camera: Vector3, body: Vector3, is_above: bool, delta: float) -> void:
	for view: EnclosureView in _made.values():
		view.show_from(camera, body, is_above, delta)
