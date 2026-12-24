class_name EnclosureViews
extends Node3D
## Çevredeki girilebilen yapıların görünümleri; yaklaşınca kurulur, uzaklaşınca bırakılır.

const NEAR := 150.0
const KEEP := 50.0

## Yeni ışık kondu (RichLook.tune_lamps).
signal lit

var _layout: RegionLayout
var _ground: GroundView
var _made: Dictionary[Enclosure, EnclosureView] = {}


func _init(layout: RegionLayout, ground: GroundView) -> void:
	_layout = layout
	_ground = ground


## Karede en çok bir yapı kurulur; ilk çağrıda ve yeni varılan yerde çevrenin tamamı beklenir.
func follow(at: Vector3, is_whole: bool) -> void:
	var flat := Vector2(at.x, at.z)
	var is_lit := false
	for shell in _layout.arena.enclosures:
		var away := flat.distance_to(flat.clamp(shell.bounds.position, shell.bounds.end))
		if _made.has(shell):
			if away > NEAR + KEEP:
				_made[shell].queue_free()
				_made.erase(shell)
		elif away < NEAR and (is_whole or not is_lit or away < NEAR * 0.5):
			_made[shell] = EnclosureView.new(_layout, shell, _ground)
			add_child(_made[shell])
			is_lit = true
	if is_lit:
		lit.emit()


func show_from(camera: Vector3, body: Vector3, is_above: bool, delta: float) -> void:
	for view: EnclosureView in _made.values():
		view.show_from(camera, body, is_above, delta)
