"""Blender --background --factory-startup --python prop_house_vale.py -- output.glb"""
import sys
from pathlib import Path

import bmesh
import bpy


NAME = "prop_house_vale"
WOOD, DARK, STONE, ROOF = range(4)
bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new(NAME)
obj = bpy.data.objects.new(NAME, mesh)
bpy.context.scene.collection.objects.link(obj)
bm = bmesh.new()


def linear(byte):
    c = byte / 255
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


for name, color, rough in [
    ("wood", "4A3F33", .88), ("wood_dark", "2E211A", .9),
    ("stone", "55595A", .95), ("roof", "333B42", .92),
]:
    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    inputs["Roughness"].default_value = rough
    inputs["Metallic"].default_value = 0
    mesh.materials.append(mat)


def loft(material, rings):
    # Game coordinates throughout. Convert only at the mesh boundary.
    rows = [[bm.verts.new((x, -z, y)) for x, y, z in ring] for ring in rings]

    def face(loop):
        bm.faces.new(loop).material_index = material

    face(rows[0][::-1])
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a)):
            face([a[i-1], a[i], b[i], b[i-1]])
    face(rows[-1])


def bevel(l, r, b, t, d):
    return [(l+d, b), (r-d, b), (r, b+d), (r, t-d),
            (r-d, t), (l+d, t), (l, t-d), (l, b+d)]


def panel(mat, l, r, b, t, depth, front, tilt=0, side=False, d=.014):
    # Bevel the exposed rim. The narrower rear ring sits inside its support.
    def point(u, v, w):
        y = v + tilt * (u - (l+r)/2)
        return (w, y, u) if side else (u, y, w)

    sign = 1 if front > depth else -1
    loft(mat, [[point(u, v, w) for u, v in
                [(l+k, b+k), (r-k, b+k), (r-k, t-k), (l+k, t-k)]]
               for w, k in [(depth, .003), (front-sign*d, 0), (front, d)]])


# A continuous shell from the buried footing to the gable ridge.
levels = [(-1.7, 0), (-1.32, 0), (-1.29, .085), (-.55, .085)]
for i in range(7):
    y = -.55 + .32*i
    levels.extend([(y+.018, 0), (y+.294, 0), (y+.32, .032)])
levels.extend([(1.7, 0), (3.24, 2.47)])
rings = []
for y, inset in levels:
    x, z = 2.5-inset, 2-min(.085, inset)
    rings.append([(x, y, z), (-x, y, z), (-x, y, -z), (x, y, -z)])
loft(WOOD, rings)
for f in list(bm.faces)[:13]:
    f.material_index = STONE

# Staggered foundation blocks, with an opening for the threshold.
for side in (False, True):
    for s in (-1, 1):
        for row in range(2):
            if side:
                cuts = [-1.93, -.81, .24, 1.12, 1.93] if row else [-1.93, -1.2, -.23, .72, 1.93]
            elif s == 1:
                a = 1.36 if row else 1.76
                cuts = [-2.5, -a, -.59, .59, a, 2.5]
            else:
                cuts = [-2.5, -1.66, -.72, .39, 1.4, 2.5] if row else [-2.5, -1.12, -.15, .86, 1.78, 2.5]
            limit = 2.5 if side else 2
            for i, (l, r) in enumerate(zip(cuts, cuts[1:])):
                if not side and s == 1 and l == -.59:
                    continue
                b = -.926 if row else -1.312
                t = -.535 if row else -.932
                panel(STONE, l+.003, r-.003, b, t, s*(limit-.14),
                      s*(limit-.008*((i+row)%3)), side=side, d=.035+.006*(i%3))

# Timber framing and the gable tie.
for s in (-1, 1):
    for x in (-2.39, 2.39):
        panel(DARK, x-.115, x+.115, -.57, 1.68, s*1.94, s*2.041)
    for z in (-1.86, 0, 1.86):
        panel(DARK, z-.117, z+.117, -.56, 1.69, s*2.45, s*2.54, side=True)
    panel(DARK, -.099, .099, 1.59, 3.19, s*1.96, s*2.033)
    for x in (-1.22, 1.22):
        panel(DARK, x-.073, x+.073, 1.61, 2.43, s*1.96, s*2.027)
    panel(DARK, -2.51, 2.51, 1.49, 1.72, s*1.95, s*2.055)
    panel(DARK, -2.48, 2.48, -.588, -.447, s*1.91, s*2.024)
    panel(DARK, -1.99, 1.99, -.584, -.45, s*2.4, s*2.525, side=True)

# Closed door, inset dark seams and diagonal brace.
panel(DARK, -.62, .62, -1.3, .99, 1.88, 2.013, d=.01)
for i in range(5):
    x = -.48 + i*.192
    panel(WOOD, x+.004, x+.188, -1.282, .83, 2.005, 2.035, d=.009)
for s in (-1, 1):
    panel(DARK, s*.56-.077, s*.56+.077, -1.299, .91, 1.89, 2.049)
panel(DARK, -.69, .69, .84, 1.045, 1.96, 2.059)
for y in (-1.09, .57):
    panel(DARK, -.473, .473, y, y+.125, 2.026, 2.053, d=.009)
panel(DARK, -.445, .445, -.288, -.074, 2.028, 2.058, 1.57, d=.009)

for s in (-1, 1):
    x = s*1.46
    panel(DARK, x-.507, x+.507, -.19, .835, 1.94, 2.026)
    panel(WOOD, x-.56, x+.56, -.218, -.12, 2.01, 2.056)
    for y, slope, w, offset in [(.02, -.091, .55, 0), (.32, .14, .574, .009),
                                (.612, .052, .53, .003)]:
        panel(WOOD, x-w, x+w, y-.099, y+.099, 2.008+offset, 2.05+offset, slope*s)

# Solid folded roof deck, long planks with slightly uneven eaves and a ridge cap.
profile = [(-2.88, 1.39), (0, 3.19), (2.88, 1.39),
           (2.88, 1.56), (0, 3.36), (-2.88, 1.56)]
loft(DARK, [[(x, y, z) for x, y in profile] for z in (-2.38, 2.38)])
for s in (-1, 1):
    for i in range(12):
        z = -2.4 + i*.4
        end = 2.9 - (0, .041, .018, .029, .006)[i%5]
        height = 3.451 - (.013, 0, .022)[i%3]
        section = bevel(z+.002, z+.398, 3.32, height, .022)
        loft(ROOF, [[(s*x, h-.625*x, v) for v, h in section] for x in (.053, end)])
loft(DARK, [[(x, y, z) for x, y in bevel(-.14, .14, 3.28, 3.5, .035)]
            for z in (-2.4, 2.4)])

bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
bm.to_mesh(mesh)
bm.free()
assert len(mesh.loop_triangles) <= 2500
output = Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
