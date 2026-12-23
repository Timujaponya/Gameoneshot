class_name CombatArena
extends RefCounted
## Savaşın geçtiği alan: zemin ve dönebilen kutu engeller. Fizik motoru yerine saf hesap
## kullanılır; sunucu, istemci tahmini ve testler aynı sonucu alır (TECH.md).

const STEP_HEIGHT := 0.3

class Box:
	var center: Vector3
	var size: Vector3
	var yaw: float

	func to_local(point: Vector3) -> Vector3:
		return (point - center).rotated(Vector3.UP, -yaw)

	func top() -> float:
		return center.y + size.y * 0.5

	func bottom() -> float:
		return center.y - size.y * 0.5


var boxes: Array[Box] = []
## Alanın yarı kenarı; dışına çıkılamaz.
var half_extent := 30.0


func add_box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var box := Box.new()
	box.center = center
	box.size = size
	box.yaw = yaw
	boxes.append(box)


## Verilen noktada, ayakların basabileceği en yüksek zemin.
func ground_height(point: Vector3) -> float:
	var height := 0.0
	for box in boxes:
		var local := box.to_local(point)
		if absf(local.x) <= box.size.x * 0.5 and absf(local.z) <= box.size.z * 0.5 \
				and box.top() <= point.y + STEP_HEIGHT:
			height = maxf(height, box.top())
	return height


## Dikey silindiri engellerin ve sınırın dışına iter.
func push_out(point: Vector3, radius: float, height: float) -> Vector3:
	for box in boxes:
		if box.top() <= point.y + STEP_HEIGHT or box.bottom() >= point.y + height:
			continue
		var local := box.to_local(point)
		var half := Vector2(box.size.x, box.size.z) * 0.5
		var flat := Vector2(local.x, local.z)
		var nearest := flat.clamp(-half, half)
		var offset := flat - nearest
		if offset.length_squared() >= radius * radius:
			continue
		if offset.is_zero_approx():
			# Merkez kutunun içinde: en yakın kenardan çıkar.
			var depth := half - flat.abs()
			if depth.x < depth.y:
				flat.x = (half.x + radius) * (1.0 if flat.x >= 0.0 else -1.0)
			else:
				flat.y = (half.y + radius) * (1.0 if flat.y >= 0.0 else -1.0)
		else:
			flat = nearest + offset.normalized() * radius
		var moved := Vector3(flat.x, local.y, flat.y).rotated(Vector3.UP, box.yaw) + box.center
		point = Vector3(moved.x, point.y, moved.z)
	var limit := half_extent - radius
	return Vector3(clampf(point.x, -limit, limit), point.y, clampf(point.z, -limit, limit))


## Doğru parçasının engellere ilk değdiği nokta; değmiyorsa null.
func first_hit(from: Vector3, to: Vector3) -> Variant:
	var best: Variant = null
	for box in boxes:
		var bounds := AABB(-box.size * 0.5, box.size)
		var local_from := box.to_local(from)
		var hit: Variant = local_from if bounds.has_point(local_from) \
				else bounds.intersects_segment(local_from, box.to_local(to))
		if hit == null:
			continue
		var point: Vector3 = (hit as Vector3).rotated(Vector3.UP, box.yaw) + box.center
		if best == null or from.distance_squared_to(point) < from.distance_squared_to(best):
			best = point
	return best
