"""Generate prop_vein_iron in Blender 5.3, with the GLB path after --."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

NAME = "prop_vein_iron"


def material(name, color, roughness, metallic):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    # All three swatches are above the linear toe of the sRGB curve.
    rgb = [((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(color)]
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    mat.use_backface_culling = True
    return mat


def rock(center, radii, angle, lean, slope, phase):
    # Uneven six-sided footprint, broad shoulder and clipped crown.
    bm = bmesh.new()
    outline = [(1, .18), (.42, .94), (-.68, .76), (-1, -.13),
               (-.31, -.97), (.72, -.67)]
    rings = []
    for height, radius, twist in [(0, .87, 0), (.34, 1, .08),
                                  (.89, .73, -.09), (1, .58, -.09)]:
        ring = []
        for i, (x, y) in enumerate(outline):
            z = height * (1 + slope * x + .09 * y)
            if height == .34:
                z += .1 * math.sin(i * 2 + phase)
            ring.append(bm.verts.new((radius * (x - twist*y) + lean*z,
                                      radius * (y + twist*x), z)))
        rings.append(ring)
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    for level, (lower, upper) in enumerate(zip(rings, rings[1:])):
        for i in range(6):
            f = bm.faces.new((lower[i-1], lower[i], upper[i], upper[i-1]))
            f.material_index = int(level == 0 or (level == 1 and i == 4))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))

    # Cut the seam through both flanks and over the crown. Offset its
    # boundaries together at each elevation to give the vein a broken course.
    normal = Vector((1, .22, -lean - .46))
    for cut in (-.50, -.035):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(cut, 0, 0), plane_no=normal, dist=1e-6)
    for face in bm.faces:
        if -.50 < face.calc_center_median().dot(normal) < -.035:
            face.material_index = 2
    c, s = math.cos(angle), math.sin(angle)
    for v in bm.verts:
        x, y, z = v.co
        x += .082 * math.sin(7*z + phase + .8*y) + .065*y*z
        x *= radii[0]
        y *= radii[1]
        v.co = (center[0] + c*x - s*y, center[1] + s*x + c*y,
                center[2] + z*radii[2])
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    mesh = bpy.data.meshes.new(NAME)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(NAME, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


bpy.ops.wm.read_factory_settings(use_empty=True)
materials = [material("mat_stone", "55595A", .95, 0),
             material("mat_stone_dark", "333B42", .95, 0),
             material("mat_ore", "6B3A26", .55, .7)]
body = rock((-.065, -.115, 0), (.303, .297, .743), .18, -.23, -.17, .4)
bpy.context.view_layer.objects.active = body
for spec in [
    ((.21, -.025, .012), (.226, .272, .506), -.47, .38, .23, 2),
    ((-.22, .146, .009), (.244, .208, .364), .68, -.19, .22, 4),
    ((.063, .26, .006), (.226, .19, .299), -.24, .14, -.22, 1),
    ((.29, -.245, .004), (.166, .186, .205), 1.12, -.15, .18, 3),
]:
    other = rock(*spec)
    union = body.modifiers.new("Union", "BOOLEAN")
    union.operation = "UNION"
    union.solver = "EXACT"
    union.object = other
    bpy.ops.object.modifier_apply(modifier=union.name)
    bpy.data.objects.remove(other, do_unlink=True)

bm = bmesh.new()
# Collapse the short edges left by the intersections.
simplify = body.modifiers.new("Simplify", "DECIMATE")
simplify.ratio = .61
bpy.ops.object.modifier_apply(modifier=simplify.name)
bm.from_mesh(body.data)
bmesh.ops.dissolve_limit(bm, angle_limit=.001, verts=list(bm.verts),
                         edges=list(bm.edges), delimit={"MATERIAL"})
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
print("Triangles", len(bm.faces), "bad edges", sum(not e.is_contiguous for e in bm.edges))
assert len(bm.faces) <= 500 and all(e.is_contiguous for e in bm.edges)
for axis in range(3):
    values = [v.co[axis] for v in bm.verts]
    offset = (min(values) + max(values))/2 if axis < 2 else min(values)
    scale = .9/(max(values)-min(values)) if axis < 2 else 1
    for v in bm.verts:
        v.co[axis] = (v.co[axis] - offset)*scale
bm.to_mesh(body.data)
bm.free()
body.data.update()
bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--")+1]).resolve()),
                          export_format="GLB", export_yup=True, export_animations=False)
