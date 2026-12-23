"""blender --background --factory-startup --python prop_essence_shard.py -- output.glb"""
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt


NAME = "prop_essence_shard"
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness):
    def linear(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*[linear(c / 255) for c in bytes.fromhex(color)], 1)
    inputs["Metallic"].default_value = 0
    inputs["Roughness"].default_value = roughness
    inputs["Emission Strength"].default_value = 0
    return mat


# Construction in millimetres, counterclockwise rings viewed from above.
points, faces, slots = [], [], []


def vertex(x, y, z):
    points.append(Vector((x, y, z)))
    return len(points) - 1


def face(indices, slot=0):
    faces.append(indices)
    slots.append(slot)


def bridge(low, high, slot=0):
    for i in range(len(low)):
        face((low[i-1], low[i], high[i], high[i-1]), slot)


outline = [(-60, -17), (-31, -42), (21, -43), (55, -25),
           (61, 11), (35, 37), (-14, 43), (-52, 29)]
bottom = [vertex(x * .84, y * .84, 0) for x, y in outline]
rim = [vertex(x, y, h) for (x, y), h in zip(outline, (11, 9, 14, 8, 12, 15, 9, 13))]
top = [vertex(x * .91, y * .91, 21) for x, y in outline]
face(bottom[::-1])
bridge(bottom, rim)
bridge(rim, top)
sockets = []


def crystal(cx, cy, profile, drift, scale, tip):
    # Cut a narrow flat along each ridge. The shoulder heights vary by facet.
    base, shoulder = [], []
    for i, (x, y, h) in enumerate(profile):
        for neighbor in (profile[i-1], profile[(i+1) % len(profile)]):
            u, v, w = Vector((x, y, h)).lerp(Vector(neighbor), .055)
            base.append(vertex(cx + u, cy + v, 21))
            shoulder.append(vertex(cx + drift[0] + scale*u, cy + drift[1] + scale*v, w))
    sockets.append(base)
    bridge(base, shoulder, 1)
    apex = vertex(*tip)
    for i in range(len(shoulder)):
        face((shoulder[i-1], shoulder[i], apex), 1)


crystal(-3, 6, [(-22, -4, 120), (-9, -21, 104), (14, -16, 129),
                (23, 3, 141), (7, 21, 116), (-15, 16, 110)],
        (13, 7), 1.26, (23, 19, 180))
crystal(-36, -5, [(-11, -3, 65), (1, -13, 56), (11, 1, 72), (-2, 13, 63)],
        (-14, -5), 1.2, (-63, -12, 94))
crystal(26, -17, [(-12, -3, 47), (1, -12, 39), (13, 0, 52), (2, 12, 45)],
        (12, -9), 1.14, (49, -32, 69))

# Fill only the exposed stone between the three shared socket boundaries.
boundary = top + sum(sockets, [])
loops = [[boundary.index(i) for i in loop] for loop in [top, *sockets]]
_, _, triangles, origins, _, regions = delaunay_2d_cdt(
    [points[i].xy for i in boundary], [], loops, 0, 1e-6)
for tri, region in zip(triangles, regions):
    if region == [0]:
        face([boundary[origins[i][0]] for i in tri])

center = Vector([(min(axis) + max(axis)) / 2 for axis in zip(*points)])
center.z = 0
mesh = bpy.data.meshes.new(NAME)
mesh.from_pydata([(p - center) * .001 for p in points], [], faces)
mesh.materials.append(material("mat_stone_dark", "333B42", .95))
mesh.materials.append(material("mat_glow", "8CC7E6", .55))
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot
mesh.update()
obj = bpy.data.objects.new(NAME, mesh)
bpy.context.scene.collection.objects.link(obj)
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          use_selection=True, export_cameras=False, export_lights=False)
