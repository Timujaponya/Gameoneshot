"""Blender --background --factory-startup --python prop_ingot.py -- output.glb"""

import sys
from pathlib import Path

import bpy


def iron(name, color):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    inputs = material.node_tree.nodes["Principled BSDF"].inputs
    srgb = bytes.fromhex(color)
    # Both palette colors are above the linear segment of the sRGB curve.
    linear = [((c / 255 + 0.055) / 1.055) ** 2.4 for c in srgb]
    inputs["Base Color"].default_value = (*linear, 1.0)
    inputs["Metallic"].default_value = 0.7
    inputs["Roughness"].default_value = 0.55
    return material


def build():
    # Half lengths, half widths, heights and corner cuts in millimetres.
    # Trace the exterior from the foot over the rim to the recessed floor.
    profile = [
        (122, 47, 0, 5),
        (125, 50, 3, 7),
        (113, 38, 51, 6),
        (108, 33, 55, 4),
        (84, 19, 55, 3),
        (80, 15, 52, 2),
    ]
    vertices = []
    faces = [tuple(reversed(range(8)))]
    for x, y, z, cut in profile:
        start = len(vertices)
        ring = [
            (-x + cut, -y), (x - cut, -y), (x, -y + cut), (x, y - cut),
            (x - cut, y), (-x + cut, y), (-x, y - cut), (-x, -y + cut),
        ]
        vertices.extend((a / 1000, b / 1000, z / 1000) for a, b in ring)
        if start:
            for i in range(8):
                a, b = start + i, start + (i + 1) % 8
                faces.append((a - 8, b - 8, b, a))
    faces.append(tuple(range(start, start + 8)))

    mesh = bpy.data.meshes.new("prop_ingot")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(iron("mat_iron", "5A6066"))
    mesh.materials.append(iron("mat_iron_dark", "333B42"))
    mesh.polygons[-1].material_index = 1
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.scene.collection.objects.link(obj)


if __name__ == "__main__":
    output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
