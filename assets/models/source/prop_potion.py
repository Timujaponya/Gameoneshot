"""Build the potion as one closed shell. Pass the output GLB after --."""

import math
import sys
from pathlib import Path

import bpy


def material(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    # All palette channels used here exceed the linear sRGB threshold.
    rgb = [((c / 255 + 0.055) / 1.055) ** 2.4 for c in bytes.fromhex(color)]
    inputs["Base Color"].default_value = (*rgb, 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = 0
    return mat


output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
glass, liquid, leather, cork = range(4)
materials = [
    material("mat_glass", "333B42", 0.42),
    material("mat_liquid", "B3261E", 0.55),
    material("mat_leather", "2E211A", 0.75),
    material("mat_cork", "8C7361", 0.95),
]

# Height, radius (mm), material leading into this ring from below.
profile = [
    (0, 42, glass),
    (4, 48, glass),
    (12, 50, glass),
    (26, 63, liquid),
    (49, 71, liquid),
    (72, 70, liquid),
    (94, 60, liquid),
    (110, 43, liquid),
    (117, 28, liquid),
    (124, 24, glass),
    (130, 28, leather),
    (138, 28, leather),
    (140, 24, leather),
    (145, 33, glass),
    (155, 33, glass),
    (158, 30, glass),
    (158, 20, glass),
    (177, 23, cork),
    (180, 20, cork),
]

sides = 10
vertices, faces, slots = [], [], []


def face(indices, slot):
    faces.append(indices)
    slots.append(slot)


face(tuple(reversed(range(sides))), glass)
for row, (height, radius, slot) in enumerate(profile):
    for i in range(sides):
        angle = math.tau * i / sides
        vertices.append((radius * math.cos(angle) / 1000,
                         radius * math.sin(angle) / 1000, height / 1000))
        if row:
            a = (row - 1) * sides + i
            b = (row - 1) * sides + (i + 1) % sides
            quad = (a, b, b + sides, a + sides)
            if height == 138 and i == 2:
                knot_base = quad  # +Y in Blender, -Z in game
            else:
                face(quad, slot)

face(tuple(range(len(vertices) - sides, len(vertices))), cork)
# Shape a flared knot with a beveled end, sharing the band edges.
for depth, width, half_height in [(33, 7, 7), (36, 5, 5)]:
    end = tuple(range(len(vertices), len(vertices) + 4))
    for x, z in [(1, -1), (-1, -1), (-1, 1), (1, 1)]:
        vertices.append((x * width / 1000, depth / 1000,
                         (134 + z * half_height) / 1000))
    for i in range(4):
        face((knot_base[i-1], knot_base[i], end[i], end[i-1]), leather)
    knot_base = end
face(end, leather)

mesh = bpy.data.meshes.new("prop_potion")
mesh.from_pydata(vertices, [], faces)
for mat in materials:
    mesh.materials.append(mat)
for polygon, slot in zip(mesh.polygons, slots):
    polygon.material_index = slot
mesh.update()
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.collection.objects.link(obj)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                          export_yup=True, use_selection=True,
                          export_animations=False)
