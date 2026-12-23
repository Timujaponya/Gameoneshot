"""Blender --background --factory-startup --python wpn_axe_iron.py -- output.glb"""
import sys
from pathlib import Path

import bmesh
import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Axe")
axe = bpy.data.objects.new("Axe", mesh)
bpy.context.scene.collection.objects.link(axe)


def linear(byte):
    c = byte / 255
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


def material(name, color, roughness, metallic=0):
    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


wood = material("wood", "4A3F33", .85)
leather = material("leather", "2E211A", .75)
iron = material("iron", "5A6066", .55, .7)
steel = material("steel", "9AA3AA", .35, .7)
bm = bmesh.new()


def ring(points):
    # Millimetres in Blender axes, forward along +Y.
    return [bm.verts.new(tuple(v / 1000 for v in p)) for p in points]


def face(vertices, mat):
    bm.faces.new(vertices).material_index = mat


def join(a, b, mat, skip=None):
    for i in range(len(a)):
        if i != skip:
            j = (i + 1) % len(a)
            face([a[i], a[j], b[j], b[i]], mat)


# Oval haft. Slanted ridges form the binding without a second shell.
haft = None
for y, z, w, h, skew, mat in [
    (-200, -9, 15, 17, 0, wood),
    (-197, -9, 18, 20, 0, wood),
    (-174, -5, 16, 18, 0, wood),
    (-153, -2, 15, 17, 0, wood),
    (-150, -2, 18, 20, 0, leather),
    (-98, 0, 16, 18, 8, leather),
    (-94, 0, 18, 20, 8, leather),
    (-40, 0, 16, 18, 8, leather),
    (-36, 0, 18, 20, 8, leather),
    (25, 0, 17, 19, 0, leather),
    (28, 0, 15, 17, 0, leather),
    (160, 7, 15, 17, 0, wood),
    (315, 10, 15, 17, 0, wood),
    (445, 2, 16, 18, 0, wood),
    (506, 0, 17, 20, 0, wood),
]:
    section = ring((x*w, y + skew*t, z + h*t) for x, t in [
        (-.55, -1), (.55, -1), (1, -.55), (1, .55),
        (.55, 1), (-.55, 1), (-1, .55), (-1, -.55)])
    if haft is None:
        face(section, wood)
    else:
        join(haft, section, mat)
    haft = section

# Poll to cutting edge. Bow the last two sections to crown the bit.
head = None
for z, back, front, w, bevel, bow, mat in [
    (58, 518, 582, 18, 4, 0, iron),
    (54, 514, 586, 22, 5, 0, iron),
    (23, 511, 589, 24, 5, 0, iron),
    (-23, 511, 589, 24, 5, 0, iron),
    (-46, 518, 586, 16, 4, 0, iron),
    (-88, 506, 594, 10, 3, 0, iron),
    (-125, 487, 613, 6, 2, 7, iron),
    (-140, 482, 618, 1, .5, 9, steel),
]:
    mid = (back + front) / 2
    b = bevel
    section = ring([
        (-w, back+b, z), (-w, mid, z-bow), (-w, front-b, z),
        (-w+b, front, z), (w-b, front, z),
        (w, front-b, z), (w, mid, z-bow), (w, back+b, z),
        (w-b, back, z), (-w+b, back, z)])
    if head is None:
        face(section, iron)
    elif z == -23:
        join(head, section, iron, skip=8)
        # Bridge the rectangular eye directly to the eight haft vertices.
        corners = [section[9], section[8], head[8], head[9]]
        for i, corner in enumerate(corners):
            j = (i + 1) % 4
            face([corner, haft[2*i-1], haft[2*i]], iron)
            face([corner, haft[2*i], haft[2*i+1], corners[j]], iron)
    else:
        join(head, section, mat)
    head = section
# Split end caps at the middle so the curved edge stays closed.
face(head[:2] + head[6:], steel)
face(head[1:7], steel)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 400
bm.to_mesh(mesh)
bm.free()
mesh.update()
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
