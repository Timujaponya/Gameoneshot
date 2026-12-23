"""Craft bench. Construction coordinates in millimetres, +Y faces the player."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
materials = []


def paint(name, rgb, roughness, metallic=0):
    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"].inputs
    color = tuple(((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(rgb))
    shader["Base Color"].default_value = (*color, 1)
    shader["Roughness"].default_value = roughness
    shader["Metallic"].default_value = metallic
    materials.append(mat)
    return len(materials) - 1


wood = paint("wood", "8C7361", .9)
dark = paint("wood_dark", "4A3F33", .9)
iron = paint("iron", "5A6066", .55, .7)
leather = paint("leather", "2E211A", .75)
bench = None


def part(bm, mat, center, bevel=0, rotation=None):
    global bench
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=.5)
    for v in bm.verts:
        if rotation:
            v.co = rotation @ v.co
        v.co = (v.co + Vector(center)) * .001
    for f in bm.faces:
        f.material_index = mat
    mesh = bpy.data.meshes.new("prop_bench")
    for m in materials:
        mesh.materials.append(m)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("prop_bench", mesh)
    bpy.context.scene.collection.objects.link(obj)
    if bench is None:
        bench = obj
        bpy.context.view_layer.objects.active = bench
        return
    mod = bench.modifiers.new("join", 'BOOLEAN')
    mod.operation = 'UNION'
    mod.solver = 'EXACT'
    mod.object = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)


def block(mat, center, size, bevel=0, rotation=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=Vector(size), verts=list(bm.verts))
    part(bm, mat, center, bevel, rotation)


def rod(center, radius, length, axis='Z'):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=radius,
                          radius2=radius, depth=length)
    part(bm, iron, center, rotation=axis if isinstance(axis, Matrix) else Matrix.Rotation(math.pi / 2, 3, 'X' if axis == 'Y' else 'Z'))


# Slab, aprons, trestles and a low stretcher.
for y, width in [(-300, 1790), (0, 1800), (300, 1784)]:
    block(wood, (0, y, 135 - (3 if y else 0)), (width, 300, 140), 13)
for y in (-290, 290):
    block(dark, (0, y, 5), (1500, 108, 142))
for x in (-704, 704):
    for y in (-284, 284):
        block(wood, (x, y, -301), (186, 180, 748), 14)
        block(iron, (x, y, -560), (198, 192, 72))
    block(dark, (x, 0, -405), (126, 490, 124))
    rod((x, 375, -38), 30, 24, 'Y')
block(wood, (0, 0, -406), (1350, 112, 100), 9)

# Slatted back with two hanging chisels.
for x in (-728, 728):
    block(dark, (x, -381, 433), (104, 112, 484), 10)
for z in (392, 556):
    block(wood, (0, -376 + (4 if z == 556 else 0), z), (1500, 80, 164), 9)
for x, h in ((410, 150), (542, 110)):
    block(iron, (x, -324, 388), (46, 38, 196))
    block(dark, (x, -319, 477 + h/2), (76, 58, h), 9)
block(iron, (476, -306, 453), (312, 70, 39))

# Screw vise with separated jaws and sliding tommy bar.
x = -580
block(iron, (x, 154, 223), (318, 332, 48), 10)
block(iron, (x, 162, 282), (180, 300, 105), 13)
for y in (85, 256):
    block(iron, (x, y, 361), (254, 88, 120), 10)
rod((x, 333, 290), 51, 88, 'Y')
bar = Matrix.Rotation(1.14, 3, 'Y')
hub = Vector((x, 352, 290))
rod(hub, 14, 282, bar)
for end in (-137, 137):
    rod(hub + bar @ Vector((0, 0, end)), 24, 29, bar)

# Uneven hide, cut in one piece.
outline = [(-251,-132),(-119,-210),(37,-174),(223,-222),(307,-118),
           (279,-30),(380,95),(286,174),(118,146),(29,207),
           (-172,179),(-209,83),(-312,32),(-268,-42)]
bm = bmesh.new()
face = bm.faces.new([bm.verts.new((x,y,0)) for x,y in outline])
extruded = bmesh.ops.extrude_face_region(bm, geom=[face])
for v in extruded["geom"]:
    if isinstance(v, bmesh.types.BMVert):
        v.co.z += 16
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
part(bm, leather, (266, 74, 201), 3)

# Hammer laid diagonally across the hide.
rot = Matrix.Rotation(.51, 3, 'Z')
head = Vector((112, 2, 255))
block(iron, head, (104, 222, 82), 9, rot)
block(wood, head + rot @ Vector((218, 0, -13)), (444, 53, 55), 7, rot)

bm = bmesh.new()
bm.from_mesh(bench.data)
bmesh.ops.dissolve_limit(bm, angle_limit=.0001, verts=list(bm.verts),
                         edges=list(bm.edges), delimit={'MATERIAL'})
bmesh.ops.triangulate(bm, faces=list(bm.faces))
print("Triangles", len(bm.faces), "bad edges", sum(not e.is_contiguous for e in bm.edges))
assert len(bm.faces) <= 1500 and all(e.is_contiguous for e in bm.edges)
# Round the outer planes inward to the nearest in-box float32.
for v in bm.verts:
    for i, limit in enumerate((.899999976, .449999988, .674999952)):
        v.co[i] = max(-limit, min(limit, v.co[i]))
bm.to_mesh(bench.data)
bm.free()
bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', export_yup=True)
