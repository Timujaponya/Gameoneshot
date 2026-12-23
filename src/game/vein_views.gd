class_name VeinViews
extends Node3D
## Açık kaynak damarları (B12 Toplama). İyi damar parlak görünür. Öz yatağı geçici şekildir (ASSETS_TODO.md).

## Model ve iyi damarda ışıyan malzemesi.
const MODELS: Dictionary[String, Array] = {
	"iron": [preload("res://assets/models/prop_vein_iron.glb"), "mat_ore"],
	"timber": [preload("res://assets/models/prop_timber.glb"), "mat_wood_cut"],
	"herb": [preload("res://assets/models/prop_herb.glb"), "mat_leaf_tip"],
}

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
	if MODELS.has(kind):
		var model: Node3D = (MODELS[kind][0] as PackedScene).instantiate()
		if is_rich:
			ModelPaint.light_up(model, MODELS[kind][1], 0.9)
		root.add_child(model)
		return root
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
