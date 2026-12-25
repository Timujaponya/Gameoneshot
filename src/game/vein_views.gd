class_name VeinViews
extends Node3D
## Açık kaynak damarları (B12 Toplama). İyi damar parlak görünür.

## Model ve iyi damarda ışıyan malzemesi.
const MODELS: Dictionary[String, Array] = {
	"iron": [preload("res://assets/models/prop_vein_iron.glb"), "mat_ore"],
	"timber": [preload("res://assets/models/prop_timber.glb"), "mat_wood_cut"],
	"herb": [preload("res://assets/models/prop_herb.glb"), "mat_leaf_tip"],
	"essence": [preload("res://assets/models/prop_vein_essence.glb"), "mat_glow"],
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


## Oltanın atıldığı balık yeri: en yakın açık olan; yoksa INF.
func fish_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for site in _views:
		if _views[site].has_meta(&"fish") and at.distance_squared_to(_views[site].position) < at.distance_squared_to(best):
			best = _views[site].position
	return best


func _build(kind: String, is_rich: bool, variant: int) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = variant * 1.7
	if kind == ResourceNodes.FISH:
		root.add_child(WaterViews.ripple(is_rich))
		root.set_meta(&"fish", true)
		return root
	var model: Node3D = (MODELS[kind][0] as PackedScene).instantiate()
	if is_rich or kind == "essence":
		ModelPaint.light_up(model, MODELS[kind][1], 0.9 if is_rich else 0.3)
	root.add_child(model)
	LookPaint.dress(root)
	return root
