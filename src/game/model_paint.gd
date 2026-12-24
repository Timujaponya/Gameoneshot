class_name ModelPaint
extends RefCounted
## Hazır modelin adlı malzemesini boyar. Paylaşılan malzemeye dokunmaz, kopyasını o örneğe takar.
## Kopyalar saklanır: aynı boya bir kez üretilir ve düğüm silinirken malzemesi elinden alınmaz.

static var _made: Dictionary[Array, StandardMaterial3D] = {}


## glow 0'dan büyükse malzeme o güçte ışır.
static func paint(root: Node3D, material_name: String, color: Color, glow: float = 0.0) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var shared: StandardMaterial3D = part.mesh.surface_get_material(i)
			if shared.resource_name == material_name:
				part.set_surface_override_material(i, painted(shared, color, glow))


## Malzemenin kendi rengiyle ışıması.
static func light_up(root: Node3D, material_name: String, glow: float) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var shared: StandardMaterial3D = part.mesh.surface_get_material(i)
			if shared.resource_name == material_name:
				part.set_surface_override_material(i, painted(shared, shared.albedo_color, glow))


static func painted(shared: StandardMaterial3D, color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := [shared, color, glow]
	if _made.has(key):
		return _made[key]
	var own: StandardMaterial3D = shared.duplicate()
	_made[key] = own
	own.albedo_color = color
	if glow > 0.0:
		own.emission_enabled = true
		own.emission = color
		own.emission_energy_multiplier = glow
	return own


## Bütün malzemeleri kendi renginden açar (artı) ya da karartır (eksi).
static func shade(root: Node3D, amount: float) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var shared: StandardMaterial3D = part.mesh.surface_get_material(i)
			var color := shared.albedo_color
			part.set_surface_override_material(i, painted(shared, color.lightened(amount) if amount > 0.0 else color.darkened(-amount)))


static func cover(root: Node3D, material: Material) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		part.material_override = material


static func overlay(root: Node3D, material: Material) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = material
