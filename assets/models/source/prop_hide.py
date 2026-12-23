"""blender --background --factory-startup --python prop_hide.py -- output.glb"""
from math import cos, sin, radians
from pathlib import Path
import sys

import bpy

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, slots = [], [], []
HIDE, INNER, LEATHER = range(3)

# Millimetres. The short last facet is the exposed lip on the front.
angles = [radians(i * 36) for i in range(10)] + [radians(354)]
n = len(angles)
profile = [1.10, 1.05, 1.02, 1.01, 1, 1, .99, .98, .98, .95, .93]


def point(x, i, radius):
    a = angles[i]
    vertices.append((x, 83 * radius * cos(a), 76 * radius * sin(a)))
    return len(vertices) - 1


def face(indices, material):
    faces.append(indices)
    slots.append(material)


# Each band replaces the surface under it. Its sloping edges form the bevel.
sections = [(-200, .943, HIDE), (-194, 1.02, HIDE)]
for center in (-112, 112):
    sections.extend([(center - 17, .978, HIDE), (center - 14, 1.047, LEATHER),
                     (center + 14, 1.047, LEATHER), (center + 17, .978, LEATHER)])
    if center < 0:
        sections.append((0, 1.024, HIDE))
sections.extend([(194, 1.02, HIDE), (200, .943, HIDE)])

rings = []
for x, scale, material in sections:
    ring = []
    for i, r in enumerate(profile):
        # The straps bridge the step in the hide.
        radius = 1.10 if scale > 1.04 and i == 10 else r * scale
        shear = (3 if x < 0 else -4) * sin(angles[i]) if 0 < abs(x) < 150 else 0
        ring.append(point(x + shear, i, radius))
    if rings:
        prev = rings[-1]
        for i in range(n):
            j = (i + 1) % n
            face([prev[i], prev[j], ring[j], ring[i]],
                 INNER if j == 0 and material == HIDE else material)
    rings.append(ring)


def cut_end(side, rim):
    # Radial columns follow both edges of a recessed spiral. Connect the
    # last sector to the next winding, then close the two triangular tips.
    center = point(side * 198, 0, 0)
    columns = [[v] for v in rim]
    for k in range(14):
        i = k % n
        radius = .862 - .49 * (k // n + angles[i] / radians(360))
        columns[i].extend([point(side * 196, i, radius),
                           point(side * 199, i, radius - .108)])
    for col in columns:
        col.append(center)

    def patch(ids, mat=INNER):
        face(ids if side > 0 else ids[::-1], mat)

    for i, a in enumerate(columns):
        b = columns[(i + 1) % n]
        if i == n - 1:
            patch([a[0], b[0], b[1]])
            patch([a[0], b[1], b[2]], HIDE)
            b = b[2:]
        for j in range(len(b) - 2):
            patch([a[j], b[j], b[j + 1], a[j + 1]], HIDE if j % 2 else INNER)
        j = len(b) - 2
        patch([a[j], b[j], a[j + 1]])
        if len(a) > len(b):
            patch([a[j + 1], b[j], a[j + 2]], HIDE)
            patch([a[j + 2], b[j], center])


cut_end(-1, rings[0])
cut_end(1, rings[-1])
_, ys, zs = zip(*vertices)
mid = (min(ys) + max(ys)) / 2
base = min(zs)
mesh = bpy.data.meshes.new("prop_hide")
mesh.from_pydata([(x / 1000, (y - mid) / 1000, (z - base) / 1000)
                  for x, y, z in vertices], [], faces)
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)


def linear(c):
    c /= 255
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


for name, color in [("mat_hide", "4A3F33"), ("mat_hide_inner", "8C7361"),
                    ("mat_leather", "2E211A")]:
    mat = bpy.data.materials.new(name)

    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    inputs["Roughness"].default_value = .75
    inputs["Metallic"].default_value = 0
    mesh.materials.append(mat)
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot
mesh.update()
assert len(mesh.loop_triangles) <= 400
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_texcoords=False, export_animations=False)
