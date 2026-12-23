"""blender --background --factory-startup --python prop_tent_ruined.py -- output.glb"""
import sys
from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_tent_ruined"
verts, faces, slots = [], [], []
CANVAS, FUR, WOOD, ROPE = range(4)


def point(p):
    verts.append(Vector(p) * .001)
    return len(verts) - 1


def face(loop, slot):
    faces.append(loop)
    slots.append(slot)


def bridge(a, b, slot):
    for i in range(len(a)):
        face((a[i-1], a[i], b[i], b[i-1]), slot)


# Millimetres in Blender space. Heights describe the underside of the cloth.
# The ridge runs down and sideways into broad pleats around the broken post.
xs = [-1100, -960, -735, -520, -300, -215, -125, 90, 315, 515, 720, 910, 1100]
ys = [-950, -790, -560, -310, -105, 120, 375, 670, 950]
heights = [
    [0, 72, 306, 530, 802, 836, 803, 501, 245, 78, 0, 91, 0],
    [0, 93, 334, 496, 765, 798, 760, 473, 192, 44, 0, 65, 0],
    [0, 48, 237, 435, 598, 664, 605, 273, 179, 0, 69, 128, 0],
    [0, 99, 221, 310, 493, 511, 431, 230, 12, 74, 140, 24, 0],
    [0, 55, 135, 211, 309, 368, 335, 104, 40, 122, 62, 0, 0],
    [0, 30, 165, 86, 192, 242, 239, 65, 75, 172, 0, 56, 0],
    [0, 105, 53, 0, 92, 134, 124, 0, 143, 61, 0, 102, 0],
    [0, 46, 0, 71, 131, 150, 102, 0, 56, 0, 89, 43, 0],
    [0, 0, 59, 0, 42, 64, 0, 88, 0, 47, 0, 39, 0],
]
front = [-935, -973, -912, -937, -969, -980, -961, -875, -960, -935, -899, -1000, -846]
back = [863, 976, 940, 871, 912, 995, 930, 825, 957, 1000, 893, 972, 905]
# Taper the holes to irregular slits and draw the loose corners inwards.
cuts = {(7, 2): 162, (8, 2): 210, (7, 3): 49, (8, 3): 247,
        (7, 4): 112, (8, 4): 150, (2, 3): -676, (3, 3): -627,
        (2, 4): -752, (3, 4): -551, (2, 5): -779, (3, 5): -722}
missing = {(7, 2), (7, 3), (2, 3), (2, 4), (9, 0), (3, 7), (11, 5)}
grid = {}
for j, row in enumerate(heights):
    for i, h in enumerate(row):
        x = cuts.get((i, j), xs[i])
        if i in (0, 12):
            x += (1 if i == 0 else -1) * ((j * 37) % 83)
        y = front[i] if j == 0 else back[i] if j == 8 else ys[j]
        if j == 5:
            x += 55 if 4 <= i <= 6 else 0
        grid[i, j] = (x, y, h)


def blanket(points, cells, thickness, slot):
    # Shared top and bottom triangulation keeps the thickness through folds.
    pairs, border = {}, {}
    for cell in cells:
        for key in cell:
            if key not in pairs:
                x, y, z = points[key]
                pairs[key] = (point((x, y, z)), point((x, y, z + thickness)))
        for k, b in enumerate(cell):
            a = cell[k-1]
            if (b, a) in border:
                del border[b, a]
            else:
                border[a, b] = True
        for layer in (0, 1):
            a, b, c, d = [pairs[key][layer] for key in cell]
            face((a, b, c), slot)
            face((a, c, d), slot)
    for a, b in border:
        face((*pairs[a], *reversed(pairs[b])), slot)


blanket(grid, [((i,j), (i+1,j), (i+1,j+1), (i,j+1))
               for j in range(8) for i in range(12) if (i,j) not in missing], 60, CANVAS)

# Remnants of the hide edging, with uneven teeth and bare gaps.
def trim(start, lengths):
    points, cells = {}, []
    for n, length in enumerate(lengths):
        i, t = divmod(n, 3)
        i += start
        p = Vector(grid[i, 0]).lerp(Vector(grid[i+1, 0]), t / 3)
        q = Vector(grid[i, 1]).lerp(Vector(grid[i+1, 1]), t / 3)
        points[n, 0] = p + Vector((0, -18, max(-p.z, 50 - length * .84)))
        points[n, 1] = p.lerp(q, length / 175) + Vector((0, 0, 45))
        if n:
            cells.append(((n-1,0), (n,0), (n,1), (n-1,1)))
    blanket(points, cells, 49, FUR)


trim(1, [35, 129, 70, 153, 102, 52, 112, 38])
trim(4, [66, 135, 95, 150, 82, 119, 55, 110, 40])


def shaft(path, sides, slot, split=False):
    axis = (Vector(path[-1][0]) - Vector(path[0][0])).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    rings = []
    for center, radius in path:
        ring = []
        for k in range(sides):
            a = tau * k / sides
            p = Vector(center) + radius * (u * cos(a) + v * sin(a))
            if center[2] == 0:
                p.z = 0
            if split and len(rings) == len(path)-1:
                p += axis * [22, -27, 49, -16, 10, -34, 29][k]
            ring.append(point(p))
        if rings:
            bridge(rings[-1], ring, slot)
        rings.append(ring)
    face(rings[0], slot)
    face(rings[-1], slot)


shaft([((-162,-889,0), 41), ((-162,-889,10), 49), ((-214,-902,981), 38),
       ((-215,-902,992), 29)], 7, WOOD)
shaft([((-197,645,0), 45), ((-197,645,12), 51), ((-234,650,328), 42)], 7, WOOD, True)
for z in (729, 758, 787):
    shaft([((-202,-899,z-16), 49), ((-202,-899,z), 59),
           ((-202,-899,z+16), 51)], 8, ROPE)
shaft([((558,-954,0), 27), ((571,-959,178), 30), ((572,-959,186), 23)], 6, WOOD)
shaft([((-205,-925,752), 17), ((-52,-961,494), 16),
       ((165,-982,271), 15), ((569,-973,146), 17)], 6, ROPE)

mesh = bpy.data.meshes.new(name)
mesh.from_pydata(verts, [], faces)
obj = bpy.data.objects.new(name, mesh)
bpy.context.collection.objects.link(obj)


def linear(c):
    return ((c / 255 + .055) / 1.055) ** 2.4


for label, color, rough in [('canvas_old', '3e3d3b', .9), ('fur_old', '55595a', .95),
                            ('wood_old', '2e211a', .78), ('rope', '8c7361', .9)]:
    mat = bpy.data.materials.new('mat_' + label)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*map(linear, bytes.fromhex(color)), 1)
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = 0
    mesh.materials.append(mat)
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert len(bm.faces) <= 1200
bm.to_mesh(mesh)
bm.free()
mesh.update()
bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', export_yup=True)


