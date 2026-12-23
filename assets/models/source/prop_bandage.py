"""blender --background --factory-startup --python prop_bandage.py -- output.glb"""
import math
import sys
from pathlib import Path

import bmesh
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_bandage"
mesh = bpy.data.meshes.new(name)
obj = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(obj)


def material(label, color, roughness):
    def linear(byte):
        s = byte / 255
        return s / 12.92 if s <= .04045 else ((s + .055) / 1.055) ** 2.4

    rgba = (*map(linear, bytes.fromhex(color)), 1)
    mat = bpy.data.materials.new(label)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = 0
    mat.diffuse_color = rgba
    mesh.materials.append(mat)


material("mat_linen", "BEB6A3", .9)
material("mat_leather", "2E211A", .75)
points, faces, slots = [], [], []


def vertex(x, y, z):
    points.append((x, y, z))
    return len(points) - 1


def face(*indices, leather=False):
    faces.append(indices)
    slots.append(int(leather))


# Millimetres, axle along X. The lower facet rests flat on the ground.
sides = 9
angles = [math.radians(-110 + 40 * i) for i in range(sides)]
height = 56 * math.cos(math.radians(20))


def radial(x, r, i):
    a = angles[i]
    return vertex(x, -r * math.cos(a), max(0, height + r * math.sin(a)))


profile = [(-80, 51), (-75, 56), (-23, 56), (-20, 59),
           (7, 59), (10, 56), (75, 56), (80, 51)]
rings = [[radial(x, r, i) for i in range(sides)] for x, r in profile]
for k, (left, right) in enumerate(zip(rings, rings[1:])):
    for i in range(sides):
        if i == 2 and 1 <= k <= 5:
            continue  # open strip for the loose end
        face(left[i-1], left[i], right[i], right[i-1], leather=2 <= k <= 4)


# Each end has a continuous recessed spiral. Across the angular seam
# the next turn starts two radial samples farther out.
for sign, rim in [(-1, rings[0]), (1, rings[-1])]:
    center = vertex(sign * 76, 0, height)
    rows = []
    for i in range(sides):
        offset = 22 * i / sides
        rows.append([center, radial(sign * min(80, 75 + 2*i), 6 + offset, i),
                     radial(sign * (74 + max(0, i - 6)), 17 + offset, i),
                     radial(sign * 80, 28 + offset, i), rim[i]])
    for a, b in zip(rows, rows[1:]):
        face(center, a[1], b[1])
        for j in range(1, 4):
            face(a[j], a[j+1], b[j+1], b[j])
    a, b = rows[-1], rows[0]
    for j in range(3):
        face(a[1], b[j], b[j+1])
    face(a[1], a[2], b[4], b[3])
    face(a[2], a[3], b[4])
    face(a[3], a[4], b[4])


# Continue the lower front of the roll into a thin, uneven fabric lip.
edge = [r[1] for r in rings[1:-1]] + [r[2] for r in rings[-2:0:-1]]
for step in range(2):
    lower, upper = [], []
    for j, (x, _) in enumerate(profile[1:-1]):
        y = -59 if not step else (-86, -92, -91, -89, -89, -96)[j]
        z = 0 if not step else (6, 1, 1, 0, 0, 3)[j]
        lower.append(vertex(x, y, z))
        upper.append(vertex(x, y + 1, z + (9 if not step else 5)))
    new = lower + upper[::-1]
    for j in range(len(edge)):
        face(edge[j-1], edge[j], new[j], new[j-1])
    edge = new
for j in range(5):
    face(lower[j], upper[j], upper[j+1], lower[j+1])

mid_y = (min(p[1] for p in points) + max(p[1] for p in points)) / 2
mesh.from_pydata([(x / 1000, (y - mid_y) / 1000, z / 1000)
                  for x, y, z in points], [], faces)
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 300
bm.to_mesh(mesh)
bm.free()
mesh.update()
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False)

