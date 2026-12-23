"""Build the wall in Blender coordinates (+Z up, +Y along the wall)."""
import os
import sys

import bpy
import bmesh

NAME = "prop_ruin_wall"
# Bed heights, joint positions and signed offsets of the block faces.
beds = [-1.5, -.88, -.32, .36, .97]
rows = [
    ([-1.46, -.13, 1.52], [0, -.023, .012, -.015]),
    ([-1.96, -.78, .62, 1.84], [.018, 0, -.012, .031, 0]),
    ([-1.26, .03, 1.28], [-.032, .015, 0, -.016]),
    ([-1.83, -.59, .82, 1.96], [0, -.018, .036, -.011, .02]),
    ([-1.41, -.32, .46, 1.38], [.012, -.046, .0, .051, -.018]),
]
# Left and right lip heights for each broken capstone.
lips = [(1.46, 1.5), (1.34, 1.24), None,
        (1.18, 1.25), (1.48, 1.39)]
dark = {(0, 1), (1, 3), (2, 0), (3, 2)}
moss = {(0, 0), (2, 3), (4, 1), (4, 4)}

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new(NAME)
wall = bpy.data.objects.new(NAME, mesh)
bpy.context.collection.objects.link(wall)


def linear(c):
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


for name, rgb in [('mat_stone', '55595A'), ('mat_stone_dark', '333B42'),
                  ('mat_moss', '3E4634')]:
    mat = bpy.data.materials.new(name)
    if not mat.use_nodes:
        mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    color = [linear(v / 255) for v in bytes.fromhex(rgb)] + [1]
    mat.diffuse_color = color
    shader.inputs['Base Color'].default_value = color
    shader.inputs['Roughness'].default_value = .95
    shader.inputs['Metallic'].default_value = 0
    mesh.materials.append(mat)

bm = bmesh.new()
points = {}


def vertex(x, y, z):
    key = (x, y, z)
    if key not in points:
        points[key] = bm.verts.new(key)
    return points[key]


def face(loop, material):
    bm.faces.new(loop).material_index = material


def bed(row, a, b):
    # Include the other course's joints along each long edge to avoid T-junctions.
    cuts = [c for k in (row-1, row) if k >= 0 for c in rows[k][0] if a < c < b]
    return [[vertex(s*.35, y, beds[row]) for y in [a, *sorted(cuts), b]]
            for s in (-1, 1)]


for r, (joints, offsets) in enumerate(rows):
    cap = r == 4
    boundaries = [-2.52, *joints, 2.52]
    for i, shift in enumerate(offsets):
        a, b = boundaries[i:i+2]
        left, right = i == 0, i == len(joints)
        stone = int((r, i) in dark)
        green = (r, i) in moss
        bottom = bed(r, a, b)
        if cap and i == 2:
            # Missing central stone exposes the bed below.
            face(bottom[0] + bottom[1][::-1], 0)
            continue
        if r == 0:
            face(bottom[0] + bottom[1][::-1], stone)
        if cap:
            za, zb = lips[i]
            top = [[vertex(s*.327 + shift, a+.085, za),
                    vertex(s*.327 + shift, b-.085, zb)] for s in (-1, 1)]
            face(top[0] + top[1][::-1], 2 if green else stone)
        else:
            za = zb = beds[r+1]
            top = bed(r+1, a, b)

        # Each side runs from a recessed joint across a broad, flat stone face.
        # At the crown the joints open up into independent chipped ends.
        def shoulder(s, upper):
            chip = .18 if cap and upper and i in (1, 3) else .064
            width = min(.45, .429 + s*shift)
            x = s*width
            end = s*.346 + shift if cap else s*.36
            ya = -2.6 if left else a + (.018 if cap else 0)
            yb = 2.6 if right else b - (.018 if cap else 0)
            h = beds[r] + .052
            l, u = (za-.052, zb-.052) if upper else (h, h)
            return [vertex(end, ya, l), vertex(x, ya+chip, l),
                    vertex(x, yb-chip, u), vertex(end, yb, u)]

        low = [shoulder(s, False) for s in (-1, 1)]
        high = [shoulder(s, True) for s in (-1, 1)]
        for side in range(2):
            p, q = low[side], high[side]
            for j in range(3):
                face([p[j], p[j+1], q[j+1], q[j]], stone)
            for rim, edge in [(p, bottom[side]), (q, top[side])]:
                tint = 2 if green and rim is q else stone
                face([edge[0], rim[0], rim[1]], tint)
                face(edge + [rim[2], rim[1]], tint)
                face([edge[-1], rim[2], rim[3]], tint)
        for j, exposed in [(0, left), (-1, right)]:
            if exposed or cap:
                for lower, upper in [(bottom, low), (low, high), (high, top)]:
                    face([lower[0][j], lower[1][j], upper[1][j], upper[0][j]], stone)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_contiguous for e in bm.edges)
assert all(v.is_manifold for v in bm.verts)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 900
bm.to_mesh(mesh)
bm.free()
mesh.update()
output = os.path.abspath(sys.argv[sys.argv.index('--') + 1])
bpy.ops.export_scene.gltf(filepath=output, export_format='GLB', export_yup=True,
                          export_cameras=False, export_lights=False)

