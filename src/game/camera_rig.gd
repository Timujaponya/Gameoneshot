class_name CameraRig
extends Node3D
## İzometrik ve üçüncü şahıs kamera, her an geçişli (B2 Kamera).
## Kurallara yalnızca aim_yaw çıkar; kameranın yeri veya açısı savaşa girmez (4.1-4).

enum Mode { ISOMETRIC, THIRD_PERSON }

const SHOULDER := Vector3(1.1, 1.9, 0)
const CHEST_HEIGHT := 1.1

var mode := Mode.ISOMETRIC
## Karakterin dönmesi istenen yön.
var aim_yaw := 0.0
var arena: CombatArena
## İnşa kipinde tekerlek parça seçer.
var can_zoom := true

var _camera := Camera3D.new()
var _focus := Vector3.ZERO
var _pitch := deg_to_rad(-17.0)
var _iso_yaw := 0.0
var _iso_pitch := 0.0
var _iso_range := Vector2.ZERO
var _third_range := Vector2.ZERO
var _pitch_range := Vector2.ZERO
var _sensitivity := 0.0
var _iso_distance := 0.0
var _third_distance := 0.0
## Geçişten sonra imleç oynayana dek yön korunur; kamera değiştirmek karakteri döndürmez.
var _cursor_moved := false
var _shake := 0.0
var _shake_time := 0.0
var _shake_offset := 0.0
var _shake_decay := 0.0


func _ready() -> void:
	_iso_yaw = deg_to_rad(Balance.num("camera.iso_yaw_deg"))
	_iso_pitch = deg_to_rad(Balance.num("camera.iso_pitch_deg"))
	_iso_range = Balance.num_range("camera.iso_distance")
	_third_range = Balance.num_range("camera.third_distance")
	_pitch_range = Balance.num_range("camera.third_pitch_deg") * PI / 180.0
	_sensitivity = deg_to_rad(Balance.num("camera.mouse_deg_per_px"))
	_shake_offset = Balance.num("feel.shake_max_offset_m")
	_shake_decay = Balance.num("feel.shake_decay_per_s")
	_iso_distance = lerpf(_iso_range.x, _iso_range.y, 0.2)
	_third_distance = lerpf(_third_range.x, _third_range.y, 0.5)
	_camera.fov = 50.0
	_camera.near = 0.1
	add_child(_camera)
	_camera.make_current()


## Ekranın "yukarı" yönünün dünyadaki açısı.
func screen_yaw() -> float:
	return _iso_yaw if mode == Mode.ISOMETRIC else aim_yaw


func eye() -> Vector3:
	return _camera.global_position


func toggle(body: Vector3) -> void:
	_cursor_moved = false
	mode = Mode.THIRD_PERSON if mode == Mode.ISOMETRIC else Mode.ISOMETRIC
	_focus = body
	_place()
	if mode == Mode.ISOMETRIC:
		var ahead := body + Vector3.UP * CHEST_HEIGHT + Vector3.FORWARD.rotated(Vector3.UP, aim_yaw) * 3.0
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			get_viewport().warp_mouse(_camera.unproject_position(ahead))


func snap_to(body: Vector3, yaw: float) -> void:
	_focus = body
	aim_yaw = yaw
	_cursor_moved = false
	_place()


func handle_mouse(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if mode == Mode.THIRD_PERSON:
			var turn := motion.screen_relative * _sensitivity * Settings.current.mouse_speed
			aim_yaw = wrapf(aim_yaw - turn.x, -PI, PI)
			_pitch = clampf(_pitch - turn.y * (-1.0 if Settings.current.is_look_flipped else 1.0), _pitch_range.x, _pitch_range.y)
		elif motion.relative.length() > 1.5:
			_cursor_moved = true
	elif event.is_action_pressed(&"zoom_in") and can_zoom:
		_zoom(-1.0)
	elif event.is_action_pressed(&"zoom_out") and can_zoom:
		_zoom(1.0)


func add_shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


func follow(body: Vector3, delta: float) -> void:
	_focus = _focus.lerp(body, 1.0 - exp(-14.0 * delta)) if mode == Mode.ISOMETRIC else body
	_place()
	if mode == Mode.ISOMETRIC and _cursor_moved:
		_aim_at_cursor(body)
	_shake = maxf(0.0, _shake - _shake_decay * delta * maxf(_shake, 0.2))
	_shake_time += delta * 34.0
	# Kayma nişan ışınından sonra eklenir; sarsıntı nişanı oynatmaz.
	var strength := _shake * _shake * _shake_offset * Settings.current.shake
	_camera.h_offset = sin(_shake_time) * strength
	_camera.v_offset = sin(_shake_time * 1.37 + 1.0) * strength


func _place() -> void:
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	if mode == Mode.ISOMETRIC:
		var view := Basis(Vector3.UP, _iso_yaw) * Basis(Vector3.RIGHT, -_iso_pitch)
		_camera.global_transform = Transform3D(view, _focus + Vector3.UP + view.z * _iso_distance)
		return
	var view := Basis(Vector3.UP, aim_yaw) * Basis(Vector3.RIGHT, _pitch)
	var pivot := _focus + Vector3.UP * SHOULDER.y
	# Önce omza, oradan geriye: arkada duvar varken kamera kafanın içine değil omzun yanına çekilir.
	var shoulder := _short_of_wall(pivot, pivot + Basis(Vector3.UP, aim_yaw).x * SHOULDER.x)
	var place := shoulder + view.z * _third_distance
	if arena:
		place.y = maxf(place.y, arena.base_height(place.x, place.z) + 0.25)
	_camera.global_transform = Transform3D(view, _short_of_wall(shoulder, place))


func _short_of_wall(from: Vector3, to: Vector3) -> Vector3:
	var wall: Variant = arena.first_hit(from, to, true) if arena else null
	return to if wall == null else from + (wall - from) * 0.9


func _aim_at_cursor(body: Vector3) -> void:
	var cursor := get_viewport().get_mouse_position()
	var plane := Plane(Vector3.UP, body.y + CHEST_HEIGHT)
	var point: Variant = plane.intersects_ray(_camera.project_ray_origin(cursor), _camera.project_ray_normal(cursor))
	if point == null:
		return
	var offset: Vector3 = point - body
	if Vector2(offset.x, offset.z).length() > 0.2:
		aim_yaw = atan2(-offset.x, -offset.z)


func _zoom(direction: float) -> void:
	if mode == Mode.ISOMETRIC:
		_iso_distance = clampf(_iso_distance + direction, _iso_range.x, _iso_range.y)
	else:
		_third_distance = clampf(_third_distance + direction * 0.4, _third_range.x, _third_range.y)
