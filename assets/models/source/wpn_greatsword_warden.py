"""blender --background --factory-startup --python wpn_greatsword_warden.py -- sword.glb"""

import os
import sys

import bpy
from mathutils import Color


bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, slots = [], [], []
IRON, STEEL, LEATHER = range(3)


def material(name, rgb, roughness, metallic):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    color = Color([v / 255 for v in bytes.fromhex(rgb)]).from_srgb_to_scene_linear()
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def face(indices, slot):
    faces.append(indices)
    slots.append(slot)


# Kesitler mm, +Y boyunca topuzdan uca. Ortak halkalar iç kapak gerektirmez.
def ring(y, profile, slot=IRON, slope=0, steel_edges=False):
    start = len(vertices)
    for x, z in profile:
        vertices.append((x / 1000, (y + slope * x) / 1000, z / 1000))
    if not start:
        face(tuple(range(10)), IRON)
        return
    for i in range(10):
        a, b = start + i, start + (i + 1) % 10
        edge = steel_edges and i in (0, 3, 4, 5, 8, 9)
        face((a - 10, a, b, b - 10), STEEL if edge else slot)


def section(y, w, h, dx, dz, slot=IRON, slope=0):
    q = [(w, h - dz), (w - dx, h), (0, h), (dx - w, h), (-w, h - dz)]
    ring(y, q + [(-x, -z) for x, z in q], slot, slope)


# Basık, çok yüzlü topuz ve kabza bileziği.
for dims in [(-298, 29, 23, 10, 9), (-290, 40, 32, 13, 12),
             (-279, 44, 35, 14, 13), (-244, 44, 35, 14, 13),
             (-222, 30, 25, 10, 9), (-218, 25, 22, 9, 8),
             (-206, 25, 22, 9, 8), (-203, 21, 18, 8, 7)]:
    section(*dims)

# Eğik sargı sırtlarının arasında da deri yüzey devam eder.
for y in range(-189, 50, 30):
    for offset, radius in [(-4, 22), (0, 20), (3, 22.5)]:
        section(y + offset, radius, radius - 3, 9, 8, LEATHER, -0.22)
section(52, 21, 18, 8, 7, LEATHER)
section(55, 27, 23, 9, 8)
section(68, 27, 23, 9, 8)

# Düz balçak. Aynı Y üzerindeki halkalar ön ve arka düzlemleri kaplar.
section(68, 163, 26, 6, 6)
section(75, 170, 33, 10, 10)
section(116, 170, 33, 10, 10)
section(123, 163, 26, 6, 6)
section(123, 61, 21, 8, 7)
section(132, 57, 18, 7, 6)


def blade(y, width, thickness, left=0, right=0, ridge=0, grind=13):
    l, r = -width + left, width - right
    h = thickness
    top = [(r, 1), (r - grind + right * .55, h), (ridge, h + 2),
           (l + grind - left * .55, h), (l, 1)]
    ring(y, top + [(x, -z) for x, z in reversed(top)], steel_edges=y > 155)


blade(140, 55, 13)
blade(155, 55, 13)
blade(210, 55, 12, ridge=-2)
# İki ağızda farklı boylarda kırıklar.
for y, left, right, ridge in [
        (338, 0, 0, 3), (353, 10, 0, 3), (359, 0, 0, 3),
        (554, 0, 0, -3), (563, 0, 14, -3), (581, 0, 4, -3),
        (587, 0, 8, -3), (601, 0, 0, -3),
        (807, 0, 0, 2), (825, 15, 0, 2), (836, 5, 0, 2),
        (852, 0, 0, 2), (1017, 0, 0, -2), (1031, 0, 11, -2),
        (1039, 0, 0, -2), (1178, 0, 0, 1), (1186, 8, 0, 1),
        (1201, 0, 0, 1), (1275, 0, 0, 0)]:
    blade(y, 55 - (y - 210) * .005, 12 - (y - 210) * .003, left, right, ridge)
blade(1334, 23, 6, grind=12)
blade(1350, 14, 2, grind=6)
face(tuple(reversed(range(len(vertices) - 10, len(vertices)))), STEEL)

mesh = bpy.data.meshes.new("Sword")
mesh.from_pydata(vertices, [], faces)
mesh.materials.append(material("mat_iron", "5A6066", .55, .7))
mesh.materials.append(material("mat_steel", "9AA3AA", .35, .7))
mesh.materials.append(material("mat_leather", "2E211A", .75, 0))
for polygon, slot in zip(mesh.polygons, slots):
    polygon.material_index = slot
mesh.update()
obj = bpy.data.objects.new("Sword", mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]),
                          export_format="GLB", export_yup=True, export_cameras=False,
                          export_lights=False, export_animations=False)
