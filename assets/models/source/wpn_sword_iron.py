"""blender --background --factory-startup --python wpn_sword_iron.py -- output.glb"""

import math
from pathlib import Path
import sys

import bpy
import bmesh


output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("wpn_sword_iron")
sword = bpy.data.objects.new("Sword", mesh)
bpy.context.scene.collection.objects.link(sword)


def material(name, color, roughness, metallic):
    mat = bpy.data.materials.new("mat_" + name)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    rgb = [v / 255 for v in bytes.fromhex(color)]
    linear = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in rgb]
    inputs["Base Color"].default_value = (*linear, 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    mat.use_backface_culling = True
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


iron = material("iron", "5A6066", 0.55, 0.7)
steel = material("steel", "9AA3AA", 0.35, 0.7)
leather = material("leather", "2E211A", 0.75, 0)

# One continuous shell. Sections run clockwise in XZ, in millimetres from the hand.
vertices = []
faces = []
slots = []
N = 16


def face(indices, slot):
    faces.append(indices)
    slots.append(slot)


def section(points, slot, groove=False):
    start = len(vertices)
    vertices.extend(tuple(v / 1000 for v in p) for p in points)
    if not start:
        face(tuple(reversed(range(N))), slot)
        return
    for i in range(N):
        a, b = start + i, start + (i + 1) % N
        face((a - N, b - N, b, a), iron if groove and i in (3, 11) else slot)


def oval(y, width, depth, slot=iron, tilt=0):
    angles = [math.pi * (15 - 2 * i) / N for i in range(N)]
    section([(width * math.cos(t), y + tilt * math.cos(t), depth * math.sin(t))
             for t in angles], slot)


# Pommel, grip and the sloping lips of six leather wraps.
for dims in [(-161, 18, 12), (-157, 24, 16), (-146, 30, 20),
             (-128, 29, 19), (-116, 20, 15), (-113, 18, 14)]:
    oval(*dims)
for i in range(6):
    y = -113 + 29 * i
    w = 19 + 1.5 * math.sin(math.pi * i / 5)
    oval(y + 4, w, w - 4, leather, 0 if i == 0 else 4)
    oval(y + 25, w + 0.5, w - 3.5, leather, 0 if i == 5 else 4)
    oval(y + 29, w - 1, w - 5, leather, 0 if i == 5 else 4)
oval(65, 22, 17)
oval(72, 22, 17)


def mirrored(y, top):
    return [(x, y, z) for x, z in top] + [(x, y, -z) for x, z in reversed(top)]


# Straight guard with cropped ends and a narrow bevel on both rims.
for y, radius, depth in [(72, 120, 21), (76, 124, 24),
                         (100, 124, 24), (104, 120, 21)]:
    half = [(7, depth), (31, depth), (radius - 9, depth - 5), (radius, depth - 12)]
    section(mirrored(y, [(-x, z) for x, z in reversed(half)] + half), iron)


def blade(y, radius, depth, recess, chip=0):
    # A positive chip cuts the right edge, a negative one cuts the left.
    half = [(recess * 0.62, depth * 0.55), (recess, depth),
            (radius * 0.64, depth * 0.91), (radius, depth * 0.095)]
    top = [(-x, z) for x, z in reversed(half)] + half
    top[0] = (-radius - min(chip, 0), top[0][1])
    top[-1] = (radius - max(chip, 0), top[-1][1])
    section(mirrored(y, top), iron if y == 104 else steel, groove=y > 155)


blade(104, 34, 9, 10)
blade(155, 34, 9, 10)
blade(174, 34, 9, 10)
for y, chip in [(335, 0), (343, -4), (348, 0), (607, 0), (613, 5),
                (624, 0), (807, 0), (813, -3), (818, 0), (910, 0)]:
    blade(y, 34 - (y - 174) * 0.007, 8.5, 10 - (y - 174) * 0.003, chip)
blade(948, 24, 7, 2)
blade(998, 14, 4.5, 1)
tip = len(vertices)
vertices.append((0, 1.05, 0))
for i in range(N):
    face((tip - N + i, tip - N + (i + 1) % N, tip), steel)

mesh.from_pydata(vertices, [], faces)
for polygon, slot in zip(mesh.polygons, slots):
    polygon.material_index = slot
assert not mesh.validate()
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
assert all(e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0
assert len(bm.faces) <= 1500 and min(f.calc_area() for f in bm.faces) > 0
bm.to_mesh(mesh)
bm.free()
mesh.update()
print("Sword triangles:", len(mesh.polygons))
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False, export_animations=False)
