class_name WorldSigns
extends RefCounted
## Dünyadaki ad yazıları (iş yeri, kişi) ekranın kendi yazılarına binmez (B19): altına düşeni o an gizler.

const GROUP := &"world_signs"
## Yazılar arasında kalması gereken boşluk, birim.
const MARGIN := 4.0


static func add(sign: Label3D) -> void:
	sign.add_to_group(GROUP)


## covered: ekranın dolu yerleri (Hud.covered).
static func tidy(camera: Camera3D, covered: Array[Rect2]) -> void:
	for sign: Label3D in camera.get_tree().get_nodes_in_group(GROUP):
		if sign.text.is_empty() or camera.is_position_behind(sign.global_position):
			continue
		var spot := place_of(sign, camera).grow(MARGIN)
		sign.visible = not covered.any(func(one: Rect2) -> bool: return one.intersects(spot))


## Kameraya dönük yazının ekranda kapladığı yer.
static func place_of(sign: Label3D, camera: Camera3D) -> Rect2:
	# Kameraya dönen yazının AABB'si küptür; eni ve boyu yazı tipinden gelir.
	var font := sign.font if sign.font else ThemeDB.get_project_theme().default_font
	var size := font.get_multiline_string_size(sign.text, sign.horizontal_alignment, -1, sign.font_size) * sign.pixel_size * sign.global_basis.get_scale().x
	var middle := camera.unproject_position(sign.global_position)
	var unit := camera.unproject_position(sign.global_position + camera.global_basis.y).distance_to(middle)
	return Rect2(middle - size * unit * 0.5, size * unit)
