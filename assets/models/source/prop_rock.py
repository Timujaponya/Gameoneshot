"""blender --background --factory-startup --python prop_rock.py -- prop_rock.glb"""

import os
import sys

import bmesh
import bpy
from mathutils import Color


# Blender XYZ in centimetres, counterclockwise from the front left.
foot = [
    (-27,-37,-50), (6,-43,-50), (33,-34,-50), (45,-13,-50),
    (38,26,-50), (16,41,-50), (-11,44,-50), (-37,33,-50),
    (-42,19,-50), (-40,-23,-50),
]
base = [
    (-32,-45,-37), (7,-50,-41), (38,-40,-29), (50,-17,-31),
    (45,32,-40), (21,47,-35), (-14,50,-27), (-40,39,-32),
    (-50,20,-39), (-47,-27,-33),
]
ridge = [
    (-27,-48,-9), (10,-49,6), (34,-43,14), (47,-23,9),
    (49,23,-6), (31,42,-16), (3,49,-7), (-34,45,8),
    (-48,23,17), (-50,-16,4),
]
shoulder = [
    (-19,-44,31), (6,-39,26), (24,-34,22), (39,-17,30),
    (46,18,39), (28,39,33), (6,42,28), (-31,36,37),
    (-42,18,32), (-46,-21,24),
]
crown = [
    (-17,-32,48), (-4,-32,49), (18,-25,40), (27,-12,41),
    (32,19,42), (22,30,43), (3,35,50), (-26,29,49),
    (-35,13,48), (-32,-12,48),
]

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("prop_rock")
bm = bmesh.new()


def vertex(point):
    return bm.verts.new(tuple(value / 100 for value in point))


def join(lower, upper):
    for i in range(len(lower)):
        loop = (lower[i-1], lower[i], upper[i], upper[i-1])
        if len(set(loop)) >= 3:
            bm.faces.new(list(dict.fromkeys(loop)))


bottom, skirt, lip, neck, top = [
    list(map(vertex, row)) for row in (foot, base, ridge, shoulder, crown)
]
bm.faces.new(bottom[::-1])
join(bottom, skirt)
join(skirt, lip)

# Two shelves taper to a point at either end.
inset = lip.copy()
inset[0:3] = map(vertex, [(-24,-39,-5), (9,-41,9), (27,-35,17)])
inset[5:8] = map(vertex, [(27,35,-12), (1,39,-2), (-29,38,11)])
join(lip, inset)
join(inset, neck)
join(neck, top)

# Diagonal scarp between the two slabs of the crown.
a, b = vertex((2,-30,40)), vertex((15,32,50))
bm.faces.new([top[0], top[1], b, *top[6:]])
bm.faces.new([a, *top[2:6]])
bm.faces.new([top[1], a, top[5], b])
bm.faces.new([top[1], top[2], a])
bm.faces.new([b, top[5], top[6]])

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
sharp = [e for e in bm.edges if e.calc_face_angle() > 0.78]
bmesh.ops.bevel(bm, geom=sharp, offset=0.008, segments=1, affect="EDGES")
bmesh.ops.triangulate(bm, faces=list(bm.faces))

# Restore exact contact with all six planes after beveling.
for axis in range(3):
    coords = [v.co[axis] for v in bm.verts]
    low, high = min(coords), max(coords)
    for v in bm.verts:
        v.co[axis] = (v.co[axis] - low) / (high - low) - 0.5
print(len(bm.faces))

bm.to_mesh(mesh)
bm.free()
rock = bpy.data.objects.new("prop_rock", mesh)
bpy.context.scene.collection.objects.link(rock)

stone = bpy.data.materials.new("mat_stone")
stone.use_nodes = True
inputs = stone.node_tree.nodes.get("Principled BSDF").inputs
rgb = Color(tuple(c / 255 for c in bytes.fromhex("55595A"))).from_srgb_to_scene_linear()
inputs["Base Color"].default_value = (*rgb, 1)
inputs["Roughness"].default_value = 0.95
inputs["Metallic"].default_value = 0
mesh.materials.append(stone)

bpy.ops.export_scene.gltf(
    filepath=os.path.abspath(sys.argv[sys.argv.index("--") + 1]),
    export_format="GLB",
    export_yup=True,
    export_animations=False,
)
