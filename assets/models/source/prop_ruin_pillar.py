"""Blender 5.3 --background --factory-startup --python this.py -- output.glb"""
import sys
from pathlib import Path

import bpy
from mathutils import Vector

NAME = "prop_ruin_pillar"
STONE, DARK, MOSS = range(3)
vertices, faces, colors = [], [], []


def material(name, rgb):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    shader.inputs["Roughness"].default_value = .95
    shader.inputs["Metallic"].default_value = 0
    return mat


def point(x, y, z):
    vertices.append(Vector((x, y, z)))
    return len(vertices) - 1


def face(indices, color=STONE):
    faces.append(indices)
    colors.append(color)


def ring(r, a, z, chips=None):
    # Counterclockwise, starting on the south face. Cut corners in pairs.
    xy = [(-a, -r), (a, -r), (r, -a), (r, a),
          (a, r), (-a, r), (-r, a), (-r, -a)]
    if chips:
        for i, cut in chips.items():
            for j in (i, (i + 1) % 8):
                xy[j] = tuple(c * cut / a if abs(c) == a else c for c in xy[j])
    return [point(x, y, z[i] if isinstance(z, list) else z)
            for i, (x, y) in enumerate(xy)]


def bridge(low, high, color=STONE, moss=()):
    for i in range(8):
        j = (i + 1) % 8
        face([low[i], low[j], high[j], high[i]], MOSS if i in moss else color)


bpy.ops.wm.read_factory_settings(use_empty=True)
base = ring(.61, .53, -2.25)
face(base[::-1], DARK)
for radius, corner, height, chips, color, moss in [
    (.65, .56, -2.20, {1: .46}, DARK, ()),
    (.65, .56, -1.96, {1: .30, 5: .43}, STONE, (5,)),
    (.60, .51, -1.90, {1: .29, 5: .40}, STONE, (4, 5, 7)),
    (.535, .39, -1.90, {1: .30}, DARK, (4, 5, 7)),
    (.515, .36, -1.86, None, DARK, ()),
    (.515, .36, -1.73, None, DARK, (6,)),
    (.60, .32, -1.64, {7: .24}, STONE, ()),
    (.60, .32, -1.55, {7: .18}, STONE, (7,)),
    (.55, .228, -1.49, None, STONE, (6, 7)),
    (.514, .213, -1.45, None, DARK, ()),
]:
    row = ring(radius, corner, height, chips)
    bridge(base, row, color, moss)
    base = row

# Fissure paths along individual facets, from foot to crown.
# Each knot sets the lateral position and half-width of a V-shaped recess.
paths = {
    0: [None, (.29, 0), (.74, .04), (.46, .055), (.66, .09), (.24, .08), (.38, .15)],
    2: [None, (.78, 0), (.31, .09), (.48, .06), (.12, 0), None, None],
    4: [None, None, None, (.73, 0), (.21, .065), (.49, .09), (.29, .13)],
    7: [None, None, (.15, 0), (.62, .05), (.37, .085), (.73, .10), (.58, .16)],
}
heights = [2.25, 1.87, 1.93, 1.32, 1.39, 1.68, 1.61, 2.13]
rows = [base]
for z in [-1.14, -.62, -.34, .37, 1.12]:
    rows.append(ring(.514, .213, z))
rows.append(ring(.514, .213, [h - .065 for h in heights]))


def section(k, i):
    a, b = rows[k][i], rows[k][(i + 1) % 8]
    knot = paths[i][k] if i in paths else None
    if knot is None:
        return [a, b]
    t, width = knot
    left, right = vertices[a], vertices[b]
    if not width:
        return [a, point(*left.lerp(right, t)), b]
    mid = left.lerp(right, t)
    mid.xy = mid.xy * (1 - width * .85)
    if k == len(rows) - 1:
        mid.z -= .16
    return [a, point(*left.lerp(right, t - width)), point(*mid),
            point(*left.lerp(right, t + width)), b]


rim = []
for i in range(8):
    strips = [section(k, i) for k in range(len(rows))]
    for k, (lo, hi) in enumerate(zip(strips, strips[1:])):
        if min(len(lo), len(hi)) == 2:
            face(lo + hi[::-1], MOSS if k == 0 and i == 6 else STONE)
            continue
        face([lo[0], lo[1], hi[1], hi[0]])
        face([lo[-2], lo[-1], hi[-1], hi[-2]])
        for n in (1, 2):
            lower = lo[n:n+2] if len(lo) == 5 else lo[1:2]
            upper = hi[n:n+2] if len(hi) == 5 else hi[1:2]
            face(lower + upper[::-1], DARK)
    rim.extend(strips[-1][:-1])

# Chipped bevel and a faceted, sloping fracture surface.
lip = []
for p in rim:
    x, y, z = vertices[p]
    scale = .82 if p in (rows[-1][2], rows[-1][5]) else .935
    lip.append(point(x * scale, y * scale, z + .065))
heart = point(-.06, .04, 1.69)
for i in range(len(rim)):
    face([rim[i-1], rim[i], lip[i], lip[i-1]])
    face([lip[i-1], lip[i], heart])

mesh = bpy.data.meshes.new(NAME)
mesh.from_pydata(vertices, [], faces)
for name, rgb in [("mat_stone", "55595A"), ("mat_stone_dark", "333B42"),
                  ("mat_moss", "3E4634")]:
    mesh.materials.append(material(name, rgb))
for polygon, color in zip(mesh.polygons, colors):
    polygon.material_index = color
mesh.update()
obj = bpy.data.objects.new(NAME, mesh)
bpy.context.scene.collection.objects.link(obj)
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--") + 1]).resolve()),
                          export_format="GLB", export_yup=True, use_selection=True)
