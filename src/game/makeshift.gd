class_name Makeshift
extends RefCounted
## Modeli henüz üretilmemiş eşyaların kodla kurulan geçici şekli (ASSETS_TODO). Asset gelince satırı ObjectViews.PROPS'a geçer.

## [kutunun boyu, yeri, rengi, dönüşü (derece)] satırları.
const SHAPES: Dictionary[String, Array] = {
	"meat": [[Vector3(0.3, 0.13, 0.22), Vector3(0, 0.08, 0), Color(0.52, 0.17, 0.14), Vector3(0, 20, 0)],
		[Vector3(0.3, 0.03, 0.22), Vector3(0, 0.15, 0), Color(0.74, 0.55, 0.45), Vector3(0, 20, 0)],
		[Vector3(0.24, 0.05, 0.05), Vector3(0.2, 0.08, -0.07), Color(0.83, 0.79, 0.68), Vector3(0, 20, 0)]],
	"grilled_meat": [[Vector3(0.3, 0.13, 0.2), Vector3(0, 0.1, 0), Color(0.3, 0.15, 0.08), Vector3(0, 20, 0)],
		[Vector3(0.31, 0.02, 0.03), Vector3(0, 0.165, 0.04), Color(0.1, 0.07, 0.05), Vector3(0, 20, 0)],
		[Vector3(0.31, 0.02, 0.03), Vector3(0, 0.165, -0.04), Color(0.1, 0.07, 0.05), Vector3(0, 20, 0)],
		[Vector3(0.6, 0.025, 0.025), Vector3(0, 0.1, 0), Color(0.45, 0.33, 0.2), Vector3(0, 20, 0)]],
	"fish": [[Vector3(0.34, 0.14, 0.08), Vector3(0, 0.1, 0), Color(0.42, 0.52, 0.53), Vector3.ZERO],
		[Vector3(0.3, 0.06, 0.085), Vector3(0, 0.05, 0), Color(0.74, 0.76, 0.7), Vector3.ZERO],
		[Vector3(0.12, 0.12, 0.05), Vector3(0.22, 0.1, 0), Color(0.33, 0.42, 0.44), Vector3(0, 0, 45)],
		[Vector3(0.12, 0.06, 0.02), Vector3(-0.02, 0.19, 0), Color(0.33, 0.42, 0.44), Vector3(0, 0, 18)],
		[Vector3(0.03, 0.03, 0.09), Vector3(-0.12, 0.12, 0), Color(0.05, 0.05, 0.05), Vector3.ZERO]],
	"beast_heart": [[Vector3(0.2, 0.2, 0.16), Vector3(0, 0.14, 0), Color(0.45, 0.06, 0.08), Vector3(0, 0, 45)],
		[Vector3(0.14, 0.14, 0.17), Vector3(-0.08, 0.21, 0), Color(0.52, 0.09, 0.1), Vector3(0, 0, 45)],
		[Vector3(0.14, 0.14, 0.17), Vector3(0.08, 0.21, 0), Color(0.52, 0.09, 0.1), Vector3(0, 0, 45)],
		[Vector3(0.06, 0.14, 0.06), Vector3(0.02, 0.33, 0), Color(0.3, 0.12, 0.16), Vector3(0, 0, -14)]],
	"moon_scale": [[Vector3(0.2, 0.2, 0.03), Vector3(0, 0.15, 0), Color(0.72, 0.82, 0.95), Vector3(0, 0, 45)],
		[Vector3(0.12, 0.12, 0.045), Vector3(0, 0.15, 0), Color(0.9, 0.95, 1.0), Vector3(0, 0, 45)]],
	"hunting_knife": [[Vector3(0.05, 0.03, 0.26), Vector3(0, 0.05, -0.13), Color(0.66, 0.69, 0.72), Vector3.ZERO],
		[Vector3(0.035, 0.028, 0.1), Vector3(-0.007, 0.05, -0.27), Color(0.66, 0.69, 0.72), Vector3(0, -18, 0)],
		[Vector3(0.05, 0.045, 0.16), Vector3(0, 0.05, 0.08), Color(0.33, 0.21, 0.12), Vector3.ZERO],
		[Vector3(0.09, 0.05, 0.03), Vector3(0, 0.05, 0), Color(0.5, 0.42, 0.25), Vector3.ZERO]],
	"fishing_rod": [[Vector3(0.04, 0.04, 1.3), Vector3(0, 0.05, 0), Color(0.42, 0.29, 0.16), Vector3.ZERO],
		[Vector3(0.06, 0.06, 0.26), Vector3(0, 0.05, 0.52), Color(0.24, 0.16, 0.1), Vector3.ZERO],
		[Vector3(0.12, 0.06, 0.08), Vector3(0.06, 0.05, 0.34), Color(0.5, 0.5, 0.52), Vector3.ZERO],
		[Vector3(0.012, 0.012, 1.0), Vector3(0.09, 0.05, -0.15), Color(0.85, 0.85, 0.8), Vector3(0, 9, 0)],
		[Vector3(0.05, 0.05, 0.07), Vector3(0.17, 0.05, 0.35), Color(0.75, 0.2, 0.14), Vector3.ZERO]],
}


static func build(key: String) -> Node3D:
	var root := Node3D.new()
	for row: Array in SHAPES[key]:
		add_box(root, row[0], row[1], row[2]).rotation_degrees = row[3]
	return root


static func add_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	mesh.material = material
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position = at
	parent.add_child(view)
	return view
