"""Kanotu. Blender --background --factory-startup --python prop_herb.py -- output.glb"""

import sys
from math import cos, sin, pi
from pathlib import Path

import bpy


def material(name, rgb):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    inputs["Metallic"].default_value = 0
    inputs["Roughness"].default_value = 0.9
    return mat


verts, faces, tips = [], [], set()


def point(angle, radius, side, height):
    # Design dimensions in mm, Blender coordinates in metres.
    x = cos(angle) * radius - sin(angle) * side
    y = sin(angle) * radius + cos(angle) * side
    verts.append((x / 1000, y / 1000, height / 1000))
    return len(verts) - 1


def ring(n, radius, height):
    return [point((i - .5) * 2 * pi / n, radius, 0, height) for i in range(n)]


def strip(lower, upper):
    for i in range(len(lower)):
        faces.append((lower[i-1], lower[i], upper[i], upper[i-1]))


def blade(base, angle, sections, end):
    # Six-sided sections form a central ridge and narrow bevels on both edges.
    for radius, side, height, width, depth, slope in sections:
        profile = [(1, 0), (.24, 1), (-.24, 1), (-1, 0), (-.24, -1), (.24, -1)]
        section = [point(angle, radius + d * depth, side + w * width,
                         height - d * depth * slope) for d, w in profile]
        if len(base) == 6:
            strip(base, section)
        else:
            # Bridge the shared root cells to the first leaf cross section.
            a, b, c, d = base[0], base[-3], base[-2], base[-1]
            p, q, r, s, t, u = section
            faces.extend([(b, c, r, q), (c, d, s), (c, s, r),
                          (d, a, u, t), (d, t, s)])
            if len(base) == 5:
                faces.extend([(a, base[1], p, u), (base[1], b, q, p)])
            else:
                faces.extend([(a, b, p), (b, q, p), (a, p, u)])
        base = section
    apex = point(angle, *end)
    for i in range(6):
        tips.add(len(faces))
        faces.append((base[i-1], base[i], apex))


bpy.ops.wm.read_factory_settings(use_empty=True)
foot = ring(8, 52, 0)
outer = ring(8, 64, 18)
middle = ring(8, 35, 32)
heart = ring(4, 17, 46)
faces.append(tuple(reversed(foot)))
strip(foot, outer)

# Low, arching leaves. The four cardinal tips define a centred footprint.
for i, (reach, h, bend) in enumerate([
        (240, 202, 0), (219, 253, 19), (240, 175, 0), (226, 230, -23),
        (240, 220, 0), (212, 184, 24), (240, 245, 0), (229, 162, -16)]):
    j = (i + 1) % 8
    blade([outer[i], outer[j], middle[j], middle[i]], i * pi / 4, [
        (84, 0, h * .44, 30, 19, .45),
        (reach * .61, bend * .25, h * .78, 48, 18, .85),
        (reach * .79, bend * .7, h * .97, 34, 10, 1.4),
    ], (reach, bend, h))

for i, (h, reach, bend) in enumerate([(365, 173, 28), (321, 198, -16),
                                      (392, 165, 22), (342, 192, -31)]):
    k = 2 * i
    cell = [middle[k], middle[k+1], middle[(k+2) % 8], heart[(i+1) % 4], heart[i]]
    blade(cell, pi / 8 + i * pi / 2, [
        (78, bend * .3, h * .62, 43, 18, .4),
        (reach * .67, bend * .65, h * .81, 36, 14, .65),
    ], (reach, bend, h))

blade([heart[0], heart[1], heart[2], heart[3]], 0, [
    (0, 0, 150, 27, 21, 0),
    (-4, 6, 300, 45, 25, 0),
    (-9, 20, 392, 32, 17, .12),
], (-18, 61, 500))

mesh = bpy.data.meshes.new("prop_herb")
mesh.from_pydata(verts, [], faces)
mesh.materials.append(material("mat_leaf", "3E4634"))
mesh.materials.append(material("mat_leaf_tip", "6B3A26"))
for index in tips:
    mesh.polygons[index].material_index = 1
mesh.update()
assert len(mesh.loop_triangles) <= 500
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--") + 1]).resolve()),
                          export_format="GLB", export_yup=True)
