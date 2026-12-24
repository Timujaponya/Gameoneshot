class_name WaterViews
extends Node3D
## Göletlerin su yüzü (B12 balıkçılık). Yatağı arazinin çukurudur; su onun üstünde düz bir disktir.

const DEEP := Color(0.07, 0.13, 0.14, 0.86)


func build(ponds: Array[RegionLayout.Pond]) -> void:
	for pond in ponds:
		var disc := CylinderMesh.new()
		disc.top_radius = pond.radius
		disc.bottom_radius = pond.radius
		disc.height = 0.02
		disc.radial_segments = 40
		disc.rings = 1
		disc.material = _surface()
		var view := MeshInstance3D.new()
		view.mesh = disc
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.position = pond.position
		add_child(view)


static func _surface() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var waves := NoiseTexture2D.new()
	waves.noise = noise
	waves.as_normal_map = true
	waves.seamless = true
	waves.bump_strength = 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = DEEP
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.12
	material.metallic_specular = 0.7
	material.normal_enabled = true
	material.normal_texture = waves
	material.normal_scale = 0.35
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.25
	return material


## Balığın olduğu yer: suda açılan halkalar.
static func ripple(is_rich: bool) -> Node3D:
	var root := Node3D.new()
	for i in 3 if is_rich else 2:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.22 + 0.24 * i
		ring.outer_radius = ring.inner_radius + 0.035
		ring.rings = 28
		ring.ring_segments = 4
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.72, 0.82, 0.8, 0.5 - 0.12 * i)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material = material
		var view := MeshInstance3D.new()
		view.mesh = ring
		view.position.y = 0.02
		view.scale.y = 0.2
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(view)
	return root
