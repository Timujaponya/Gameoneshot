"""blender --background --factory-startup --python wpn_ghoul_claws.py -- output.glb"""

import sys
from pathlib import Path

import bmesh
import bpy


def bone_material(name, rgb):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    inputs["Roughness"].default_value = 0.86
    inputs["Metallic"].default_value = 0
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
points = {}


def point(x, forward, height):
    # Keep shared seams exact in millimetres, then convert to metres.
    key = tuple(round(v, 5) for v in (x, forward, height))
    if key not in points:
        points[key] = bm.verts.new(tuple(v / 1000 for v in key))
    return points[key]


def bridge(a, b, material, skip=()):
    for i in range(8):
        if i not in skip:
            j = (i + 1) % 8
            bm.faces.new((a[i], a[j], b[j], b[i])).material_index = material


# Bevelled sections in the X/Z plane. The narrower crown forms a dorsal ridge.
profile = [(1, .4), (.42, 1), (-.42, 1), (-1, .4),
           (-1, -.4), (-.58, -.86), (.58, -.86), (1, -.4)]

for side in (-1, 0, 1):
    outer = abs(side)
    prev = None
    # Shared vertical edges between neighbouring knuckles, open inside.
    skip = ([3] if side > -1 else []) + ([7] if side < 1 else [])
    for f, w, h, r in [(-55, 17, 43, 10), (-44, 21, 44, 16),
                       (14, 26, 50, 21), (49, 27, 52, 24)]:
        ring = []
        for u, v in profile:
            x = (2 * side + u) * w
            drop = 25 * (x / (3 * w)) ** 2
            ring.append(point(x, f, h + v * r - drop))
        if prev is None:
            bm.faces.new(ring).material_index = 1
        else:
            bridge(prev, ring, 1, skip)
        prev = ring

    # Forward distance, lateral offset, height, half-width, vertical radius.
    for f, spread, h, w, r in [
        (70, 56, 58, 26, 31), (91, 58, 59, 25, 29),
        (108, 59, 60, 21, 24), (137, 62, 65, 21, 25),
        (235, 73, 81, 18, 22), (352, 86, 89, 14, 18),
        (461, 99, 78, 10, 13), (548, 109, 43, 5, 7),
    ]:
        y = f - outer * max(0, f - 110) * .105
        ring = [point(side * spread + u * w, y,
                      h - outer * 13 + v * r - side * u * w * .29)
                for u, v in profile]
        bridge(prev, ring, int(f <= 108))
        prev = ring
    tip = point(side * 115, 600 - outer * 52, -13 * outer)
    for i in range(8):
        bm.faces.new((prev[i - 1], prev[i], tip))

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert len(bm.faces) <= 600 and all(e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0
mesh = bpy.data.meshes.new("wpn_ghoul_claws")
mesh.materials.append(bone_material("mat_bone", "C6B999"))
mesh.materials.append(bone_material("mat_bone_root", "8C7361"))
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new("Claws", mesh)
bpy.context.scene.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
