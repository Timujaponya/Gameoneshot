"""blender --background --factory-startup --python prop_timber.py -- prop_timber.glb"""
import sys
from math import cos, radians, sin
from pathlib import Path

import bpy


def material(name, color, roughness):
    def linear(value):
        c = value / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    shader = mat.node_tree.nodes["Principled BSDF"].inputs
    shader["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    shader["Roughness"].default_value = roughness
    shader["Metallic"].default_value = 0
    return mat


vertices = []
faces = []
materials = []
radius = 0.158
apothem = radius * cos(radians(15))


def log(left, right, y, z, offset):
    # The lower logs stand on flats and meet along a single longitudinal edge.
    angles = list(range(15, 360, 30)) if y else list(range(0, 360, 30))
    if y < 0:
        angles[0] = 0
    elif y > 0:
        angles[5] = 180
    profile = [(radius * cos(radians(a)), radius * sin(radians(a))) for a in angles]

    def loop(x, scale, shift=0, points=profile):
        start = len(vertices)
        vertices.extend((x, y + scale * u + shift, z + scale * v) for u, v in points)
        return list(range(start, len(vertices)))

    def bridge(a, b, slot):
        for i in range(len(a)):
            faces.append((a[i-1], a[i], b[i], b[i-1]))
            materials.append(slot)

    ends = [loop(left + 0.018, 1), loop(right - 0.018, 1)]
    bridge(*ends, 0)
    # Four rim segments meet three ring segments in each third of the cut.
    ring = [(radius * cos(radians(a)), radius * sin(radians(a)))
            for a in range(angles[0], angles[0] + 360, 40)]
    for x, outer in zip((left, right), ends):
        first = len(faces)
        rim = loop(x, 0.89)
        band = loop(x, 0.52, offset, ring)
        core = loop(x, 0.435, offset, ring)
        bridge(outer, rim, 0)
        for i in range(12):
            j = round(i * 0.75) % 9
            k = round((i + 1) * 0.75) % 9
            face = [rim[i], rim[(i + 1) % 12], band[k]]
            if j != k:
                face.append(band[j])
            faces.append(face)
            materials.append(1)
        bridge(band, core, 0)
        faces.append(core)
        materials.append(1)
        if x == left:
            faces[first:] = [face[::-1] for face in faces[first:]]


bpy.ops.wm.read_factory_settings(use_empty=True)
log(-0.60, 0.60, -radius, apothem, 0.009)
log(-0.52, 0.565, radius, apothem, -0.007)
# Each lower support plane has a normal 60 degrees above horizontal.
height = (apothem + radius / 2) / sin(radians(60))
log(-0.565, 0.505, 0, apothem + height, 0.004)

mesh = bpy.data.meshes.new("prop_timber")
mesh.from_pydata(vertices, [], faces)
mesh.materials.append(material("mat_bark", "2E211A", 0.95))
mesh.materials.append(material("mat_wood_cut", "8C7361", 0.9))
mesh.polygons.foreach_set("material_index", materials)
mesh.update()
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
