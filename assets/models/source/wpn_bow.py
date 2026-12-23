"""Blender 5.3: blender --background --factory-startup --python wpn_bow.py -- output.glb"""

import sys
from pathlib import Path

import bpy


def material(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    rgb = [v / 255 for v in bytes.fromhex(color)]
    linear = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in rgb]
    shader.inputs["Base Color"].default_value = (*linear, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = 0
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Bow")
bow = bpy.data.objects.new("Bow", mesh)
bpy.context.scene.collection.objects.link(bow)
wood, dark, leather, bone = range(4)
for spec in [
    ("mat_wood", "6B3A26", 0.85),
    ("mat_wood_dark", "2E211A", 0.85),
    ("mat_leather", "4A3F33", 0.75),
    ("mat_bone", "D5D9DA", 0.8),
]:
    mesh.materials.append(material(*spec))

# Game-space millimetres: |Z|, Y min/max, half-width, material up to this
# section, slope of the binding across the broad face.
profile = [
    (0, -22, 22, 21, leather, 0),
    (13, -24, 24, 23, leather, 5),
    (17, -21, 21, 21, dark, 5),
    (42, -24, 24, 23, leather, 5),
    (46, -21, 21, 21, dark, 5),
    (71, -24, 24, 23, leather, 0),
    (75, -22, 22, 21, leather, 0),
    (80, -27, 27, 25, dark, 0),
    (104, -27, 28, 25, dark, 0),
    (110, -24, 26, 22, dark, 0),
    (163, -16, 28, 20, dark, 0),
    (240, -3, 37, 18, wood, 0),
    (325, 19, 56, 16, wood, 0),
    (410, 52, 86, 14, wood, 0),
    (490, 94, 125, 12, wood, 0),
    (558, 141, 169, 10, wood, 0),
    (588, 164, 190, 10, leather, 0),
    (602, 175, 197, 11, bone, 0),
    (614, 185, 196, 8, bone, 0),
    (620, 190, 200, 8, bone, 0),
    (623, 193, 206, 9, bone, 0),
    (625, 196, 204, 7, bone, 0),
]

# Chamfered perimeter, counterclockwise about game +Z.
section = [(1, .68), (.65, 1), (-.65, 1), (-1, .68),
           (-1, -.68), (-.65, -1), (.65, -1), (1, -.68)]
vertices, faces, slots = [], [], []
for side in (-1, 1):
    previous = list(range(8))
    for z, low, high, width, slot, slope in profile:
        if side == 1 and z == 0:
            continue
        ring = []
        for u, v in section:
            y = (low + high + v * (high - low)) / 2
            ring.append(len(vertices))
            # Blender (X, Y, Z) = game (X, -Z, Y).
            vertices.append((u * width / 1000, -side * (z + slope * v) / 1000, y / 1000))
        if z:
            for i in range(8):
                quad = [previous[i-1], previous[i], ring[i], ring[i-1]]
                faces.append(quad[::side])
                slots.append(slot)
        previous = ring
    faces.append(previous[::side])
    slots.append(bone)

mesh.from_pydata(vertices, [], faces)
mesh.polygons.foreach_set("material_index", slots)
mesh.update()
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
