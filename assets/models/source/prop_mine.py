"""Run with blender --background --factory-startup --python prop_mine.py -- out.glb"""
import sys
from math import cos, sin, radians
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector
from mathutils.geometry import tessellate_polygon


def material(name, rgb):
    def linear(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    rgba = (*[linear(c / 255) for c in bytes.fromhex(rgb)], 1.0)
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = rgba
    inputs["Roughness"].default_value = 0.95
    inputs["Metallic"].default_value = 0
    inputs["Emission Strength"].default_value = 0
    mat.diffuse_color = rgba
    mat.roughness = 0.95
    return mat


vertices, faces, slots = [], [], []


def point(angle, radius, lateral, height):
    # Work in millimetres, with Blender +Y pointing forward.
    a = radians(angle)
    x = radius * cos(a) - lateral * sin(a)
    y = radius * sin(a) + lateral * cos(a)
    vertices.append((x / 1000, y / 1000, height / 1000))
    return len(vertices) - 1


def face(indices, slot):
    faces.append(indices)
    slots.append(slot)


def band(lower, upper, slot):
    for i in range(len(lower)):
        face((lower[i-1], lower[i], upper[i], upper[i-1]), slot)


def cap(loop, slot):
    outline = [Vector(vertices[i]) for i in loop]
    for tri in tessellate_polygon([outline]):
        face(tuple(loop[i] for i in tri), slot)


bpy.ops.wm.read_factory_settings(use_empty=True)
stone, dark, glow = range(3)
chips = [0, 4, 1, 6, 3, 0, 5, 2, 7, 1, 0, 3, 6, 1, 4, 0, 2, 6, 3, 5]
profile = [(253, 0, dark), (270, 12, dark), (275, 44, dark),
           (300, 60, dark), (298, 86, stone), (270, 114, stone),
           (251, 122, stone)]
rim = None
for radius, height, slot in profile:
    ring = [point(i * 18, radius - chip, 0, height) for i, chip in enumerate(chips)]
    if rim is None:
        face(ring[::-1], dark)
    else:
        band(rim, ring, slot)
    rim = ring

# Each arm runs from the valley clockwise of it to a sharp tip and back.
# Two matching contours give the recess a sloped, dark stone lip.
arms = [(12, 227, 18, -9), (90, 208, -19, 7), (155, 216, 10, -16),
        (225, 213, 23, 1), (298, 228, -12, 17)]


def fissure(pad, height):
    loop = []
    for angle, length, bend, kink in arms:
        loop.append(point(angle - 36, 43 + 2 * pad, 0, height))
        path = [(76, bend, 18), (124, kink, 12), (166, kink + bend, 10)]
        for r, offset, width in path:
            loop.append(point(angle, r, offset - width - pad, height))
        # Extend the bevel along the final segment, keeping both flanks visible.
        tip = kink - 2 * pad * bend / (length - path[-1][0])
        loop.append(point(angle, length + 2 * pad, tip, height))
        for r, offset, width in reversed(path):
            loop.append(point(angle, r, offset + width + pad, height))
    return loop


floor = fissure(0, 118)
lip = fissure(5, 122)
cap(floor, glow)
band(lip, floor, dark)
# Partition the stone annulus at the tips so each cap is a simple polygon.
for j in range(5):
    outer = [rim[i % 20] for i in range(4*j + 1, 4*j + 6)]
    inner = [lip[i % 40] for i in range(8*j + 12, 8*j + 3, -1)]
    cap(outer + inner, stone)

mesh = bpy.data.meshes.new("prop_mine")
mesh.from_pydata(vertices, [], faces)
for name, color in [("mat_stone", "55595A"), ("mat_stone_dark", "333B42"),
                    ("mat_glow", "E08A3C")]:
    mesh.materials.append(material(name, color))
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot

bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert len(bm.faces) <= 500 and bm.calc_volume(signed=True) > 0
bm.to_mesh(mesh)
bm.free()
mesh.update()
obj = bpy.data.objects.new("prop_mine", mesh)
bpy.context.scene.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False)
