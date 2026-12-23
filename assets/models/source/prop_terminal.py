"""Blender 5.3: blender -b --factory-startup -P prop_terminal.py -- output.glb"""
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

NAME = "prop_terminal"
STONE, DARK, GOLD = range(3)


def material(name, code):
    def linear(v):
        return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4

    color = (*[linear(c / 255) for c in bytes.fromhex(code)], 1)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = color
    inputs["Roughness"].default_value = .95
    inputs["Metallic"].default_value = 0
    mat.diffuse_color = color
    return mat


bm = bmesh.new()


def loop(coords):
    return [bm.verts.new(p) for p in coords]


def face(points, slot=STONE):
    bm.faces.new(points).material_index = slot


def bridge(a, b, slot=STONE, skip=()):
    assert len(a) == len(b)
    for i in range(len(a)):
        if i not in skip:
            j = (i + 1) % len(a)
            face([a[i], a[j], b[j], b[i]], slot)


def flat(border, holes, slot):
    # Project the vertical face into XZ. Preserve shared edges at each cut.
    rings = [border] + holes
    verts = sum(rings, [])
    paths = [[Vector((v.co.x, v.co.z, 0)) for v in ring] for ring in rings]
    for tri in tessellate_polygon(paths):
        face([verts[i] for i in tri], slot)


def carving(border, side):
    def plane(points, depth):
        return loop((x, side * (.15 - depth), z) for x, z in points)

    panel = [(-.207, .056), (.207, .056), (.259, .118), (.211, .922),
             (.126, 1.024), (-.126, 1.024), (-.211, .922), (-.259, .118)]
    rim = plane(panel, 0)
    flat(border, [rim[::-1]], STONE)
    bed = plane([(x * .925, .54 + (z - .54) * .95) for x, z in panel], .019)
    bridge(rim, bed)
    cuts = []
    for outline in [
        [(-.167, .566), (.061, .735), (.042, .918), (-.137, .797)],
        [(-.153, .304), (.158, .533), (.142, .743), (-.174, .509)],
        [(-.104, .208), (.086, .148), (.172, .484), (-.112, .273)],
    ]:
        edge = plane(outline, .019)
        cuts.append(edge[::-1])
        cx, cz = (sum(axis) / len(outline) for axis in zip(*outline))
        inlay = plane([(x * .9 + cx * .1, z * .9 + cz * .1)
                       for x, z in outline], .031)
        bridge(edge, inlay, STONE)
        face(inlay, GOLD)
    flat(bed, cuts, DARK)


def shelf(border):
    # Each station runs from lower left to upper left around the shelf.
    def station(y, width, bottom, top):
        return loop([(-width, y, bottom), (width, y, bottom),
                     (width, y, top), (-width, y, top)])

    root = station(.15, .277, -.489, -.079)
    flat(border, [root[::-1]], STONE)
    brace = station(.206, .309, -.337, -.103)
    lip = station(.282, .365, -.245, -.136)
    tip = station(.3, .347, -.227, -.158)
    bridge(root, brace)
    bridge(brace, lip)
    bridge(lip, tip)
    face(tip, DARK)


# Height, half width, half depth, corner cut, material of the course below.
profile = [
    (-1.4, .474, .274, .077, DARK),
    (-1.374, .5, .3, .092, DARK),
    (-1.227, .5, .3, .092, DARK),
    (-1.193, .467, .267, .081, STONE),
    (-1.193, .44, .24, .075, STONE),
    (-1.147, .44, .24, .075, DARK),
    (-1.126, .457, .257, .081, STONE),
    (-1.054, .457, .257, .081, STONE),
    (-.91, .397, .184, .066, STONE),
    (-.866, .378, .15, .057, DARK),
    (-.54, .366, .15, .057, STONE),
    (-.03, .347, .15, .057, STONE),
    (1.079, .292, .15, .057, STONE),
    (1.105, .275, .133, .05, STONE),
    (1.144, .275, .133, .05, DARK),
    (1.166, .301, .159, .062, DARK),
    (1.219, .301, .159, .062, STONE),
    (1.38, .178, .109, .045, STONE),
    (1.4, .145, .089, .034, STONE),
]
previous = None
for z, w, d, c, slot in profile:
    ring = loop((x, y, z) for x, y in [
        (-w+c, d), (w-c, d), (w, d-c), (w, -d+c),
        (w-c, -d), (-w+c, -d), (-w, -d+c), (-w, d-c)])
    if previous is None:
        face(ring, DARK)
    else:
        special = {-.03: (0,), 1.079: (0, 4)}.get(z, ())
        bridge(previous, ring, slot, special)
        for i in special:
            left, right = (0, 1) if i == 0 else (5, 4)
            border = [previous[left], previous[right], ring[right], ring[left]]
            if z == -.03:
                shelf(border)
            else:
                carving(border, 1 if i == 0 else -1)
    previous = ring
face(previous)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 1500

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new(NAME)
for name, code in [("mat_stone", "55595A"), ("mat_stone_dark", "333B42"),
                   ("mat_glow", "C9A24A")]:
    mesh.materials.append(material(name, code))
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new(NAME, mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--") + 1]).resolve()),
                          export_format="GLB", export_yup=True, export_cameras=False,
                          export_lights=False)
