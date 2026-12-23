"""Blender 5.3: --background --factory-startup --python prop_soulstone.py -- output.glb"""
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_soulstone"
mesh = bpy.data.meshes.new(name)
stone = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(stone)


def linear(byte):
    v = byte / 255
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


for label, color in (("stone", "55595A"), ("stone_dark", "333B42"), ("glow", "8CC7E6")):
    mat = bpy.data.materials.new("mat_" + label)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF").inputs
    shader["Base Color"].default_value = [*map(linear, bytes.fromhex(color)), 1]
    shader["Roughness"].default_value = 0.95
    shader["Metallic"].default_value = 0
    mesh.materials.append(mat)

bm = bmesh.new()


def face(points, material):
    bm.faces.new(points).material_index = material


def depth(h):
    return 0.319 - 0.048 * h


# Eight arrises, with staggered breaks at the foot and crown.
def ring(h, left, right, d, cuts, offsets=(0,) * 8):
    a, b, c, e = cuts
    xy = [(a, d), (b, d), (right, d - .115), (right, .14 - d),
          (c, -d), (e, -d), (left, .105 - d), (left, d - .15)]
    return [bm.verts.new((x, y, h + dz)) for (x, y), dz in zip(xy, offsets)]


rings = [
    ring(-1.3, -.365, .366, .366, (-.25, .21, .26, -.22)),
    ring(-1.25, -.4, .4, .4, (-.27, .23, .28, -.24)),
    ring(-.88, -.381, .365, depth(-.88), (-.21, .286, .233, -.27),
         (0, 0, -.19, .08, 0, 0, -.12, .18)),
    ring(.93, -.302, .323, depth(.93), (-.218, .191, .234, -.18),
         (0, 0, -.21, .03, 0, 0, -.16, .06)),
    ring(1.144, -.217, .277, .213, (-.109, .173, .204, -.138),
         (.067, -.04, -.126, -.07, .024, .068, .053, .031)),
    ring(1.26, -.154, .186, .139, (-.079, .098, .119, -.082),
         (.04, -.012, -.057, -.036, -.018, .017, .027, .038)),
]
face(rings[0], 1)
face(rings[-1], 0)
for level, (low, high) in enumerate(zip(rings, rings[1:])):
    for i in range(8):
        if level == 2 and i in (0, 4):
            continue
        j = (i + 1) % 8
        light = i in ((1, 3, 6), (1, 5), (1, 5), (0, 3, 4, 7), (1, 2, 5, 6))[level]
        face([low[i], low[j], high[j], high[i]], int(not light))

# One tapered, curling stroke. The lip and floor share edges with the body.
stroke = [
    (-.061, -.674), (-.042, -.45), (.012, -.246), (.072, -.079),
    (.089, .055), (.065, .151), (.017, .179), (-.021, .136),
    (-.038, .024), (-.018, -.083), (-.096, -.015), (-.142, .11),
    (-.15, .249), (-.119, .384), (-.052, .507), (.023, .604),
    (.079, .781), (.09, .595), (.059, .496), (-.011, .371),
    (-.035, .267), (.027, .302), (.099, .278), (.151, .19),
    (.17, .054), (.149, -.105), (.083, -.261), (-.005, -.446),
]


def fill(loops, side, material):
    coords = [[Vector((side * v.co.x, v.co.z)) for v in loop] for loop in loops]
    vertices = [v for loop in loops for v in loop]
    for triangle in tessellate_polygon(coords):
        face([vertices[i] for i in triangle], material)


for side, index in ((1, 0), (-1, 4)):
    frame = [rings[k][index + j] for k, j in ((2, 0), (2, 1), (3, 1), (3, 0))]
    floor, lip = [], []
    curve = list(map(Vector, stroke))
    for i, p in enumerate(curve):
        a = (p - curve[i - 1]).normalized()
        b = (curve[(i + 1) % len(curve)] - p).normalized()
        tangent = (a + b).normalized()
        x, h = p + Vector((-tangent.y, tangent.x)) * .015
        lip.append(bm.verts.new((side * x, side * depth(h), h)))
        x, h = p
        floor.append(bm.verts.new((side * x, side * (depth(h) - .019), h)))
    fill([frame, lip], side, 1)
    fill([floor], side, 2)
    for i in range(len(lip)):
        face([lip[i-1], lip[i], floor[i], floor[i-1]], 0)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 600
bm.to_mesh(mesh)
bm.free()
mesh.update()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_texcoords=False, export_animations=False)
