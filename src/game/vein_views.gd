class_name VeinViews
extends Node3D
## Açık kaynak damarları (B12 Toplama). Modeller geçici şekildir (ASSETS_TODO.md); iyi damar parlak görünür.

var _views: Dictionary[int, Node3D] = {}
var _is_rich: Dictionary[int, bool] = {}


func show_veins(veins: Dictionary[int, ResourceNodes.Vein], sites: Array[RegionLayout.Site]) -> void:
	for site: int in _views.keys():
		if not veins.has(site) or veins[site].is_rich != _is_rich[site]:
			_views[site].queue_free()
			_views.erase(site)
	for site in veins:
		if not _views.has(site):
			_views[site] = _build(sites[site].kind, veins[site].is_rich, site)
			_is_rich[site] = veins[site].is_rich
			add_child(_views[site])
			_views[site].position = sites[site].position


func _build(kind: String, is_rich: bool, variant: int) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = variant * 1.7
	match kind:
		"iron":
			for i in 5:
				var lump := SphereMesh.new()
				lump.radius = 0.24 - i * 0.02
				lump.height = 0.4
				lump.radial_segments = 6
				lump.rings = 3
				var at := Vector3(cos(i * 1.3) * 0.32, 0.1 + 0.08 * (i % 2), sin(i * 1.3) * 0.32)
				_add(root, lump, at, Color(0.42, 0.24, 0.16) if i % 2 == 0 else Color(0.3, 0.3, 0.31), is_rich and i % 2 == 0)
		"timber":
			for i in 3:
				var log := CylinderMesh.new()
				log.top_radius = 0.13
				log.bottom_radius = 0.15
				log.height = 1.3
				log.radial_segments = 7
				_add(root, log, Vector3((i - 1) * 0.3 if i < 2 else -0.15, 0.13 if i < 2 else 0.36, 0), Color(0.36, 0.25, 0.15),
						is_rich).rotation.x = PI / 2
		"herb":
			for i in 7:
				var leaf := PrismMesh.new()
				leaf.size = Vector3(0.09, 0.42, 0.03)
				var blade := _add(root, leaf, Vector3(cos(i * 0.9) * 0.12, 0.2, sin(i * 0.9) * 0.12), Color(0.45, 0.16, 0.15), is_rich)
				blade.rotation = Vector3(0.35 * sin(i * 0.9), i * 0.9, -0.35 * cos(i * 0.9))
		"essence":
			for i in 5:
				var shard := PrismMesh.new()
				shard.size = Vector3(0.16, 0.75 - i * 0.09, 0.14)
				var crystal := _add(root, shard, Vector3(cos(i * 1.26) * 0.2, 0.3 - i * 0.04, sin(i * 1.26) * 0.2),
						Color(0.42, 0.24, 0.52) if i % 2 == 0 else Color(0.2, 0.17, 0.23), is_rich or i == 0)
				crystal.rotation = Vector3(0.3 * sin(i * 1.26), i * 1.26, -0.3 * cos(i * 1.26))
	return root


func _add(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glows: bool) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if glows:
		material.emission_enabled = true
		material.emission = color.lightened(0.3)
		material.emission_energy_multiplier = 0.7
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
