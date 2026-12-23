"""blender --background --factory-startup --python wpn_pickaxe_iron.py -- output.glb"""
import sys
from pathlib import Path

import bmesh
import bpy


def material(name, color, roughness, metallic=0.0):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Pickaxe")
for mat in (material("wood", "4A3F33", 0.86), material("iron", "5A6066", 0.55, 0.7),
            material("steel", "9AA3AA", 0.35, 0.7), material("leather", "2E211A", 0.75)):
    mesh.materials.append(mat)
WOOD, IRON, STEEL, LEATHER = range(4)
bm = bmesh.new()


def vertex(x, y, z):
    # Game millimetres to Blender metres.
    return bm.verts.new((x / 1000, -z / 1000, y / 1000))


def face(points, metal):
    bm.faces.new(points).material_index = metal


def section(k):
    return [(-k, -1), (k, -1), (1, -k), (1, k),
            (k, 1), (-k, 1), (-1, k), (-1, -k)]


def bridge(a, b, mat, skip=None):
    for i in range(8):
        if i != skip:
            j = (i + 1) % 8
            face([a[i], a[j], b[j], b[i]], mat)


# Inclined ridges suggest overlapping leather turns without hidden geometry.
shaft = None


def handle(z, radius, mat, slope=0):
    global shaft
    ring = [vertex(x * radius, y * radius, z + slope * y) for x, y in section(0.4142)]
    if shaft is None:
        face(ring, mat)
    else:
        bridge(shaft, ring, mat)
    shaft = ring


handle(200, 15, WOOD)
handle(196, 18, WOOD)
handle(107, 17, WOOD)
handle(103, 20, LEATHER)
for seam in (54, 4, -46):
    handle(seam, 18, LEATHER, 6)
    handle(seam - 4, 20, LEATHER, 6)
handle(-100, 19, LEATHER)
handle(-104, 17, LEATHER)
handle(-485, 18, WOOD)
handle(-490, 21, IRON)

# Head sections in XZ. Leave the rear of the eye open for the shaft.
def head(y, z, width, depth, chamfer):
    return [vertex(x * width, y, z + t * depth) for x, t in section(chamfer)]


lower, upper = [head(y, -550, 29, 35, 0.76) for y in (-33, 33)]
bridge(lower, upper, IRON, skip=4)
corners = [lower[5], lower[4], upper[4], upper[5]]
for i, corner in enumerate(corners):
    j = 2 * i
    face([shaft[j - 1], shaft[j], corner], IRON)
    face([shaft[j], shaft[j + 1], corners[(i + 1) % 4], corner], IRON)

for sign, start, length in [(-1, lower, 226), (1, upper, 214)]:
    previous = start
    for distance, z, width, depth, mat in [
        (46, -550, 22, 28, IRON),
        (108, -544, 16, 21, IRON),
        (166, -530, 11, 14, IRON),
        (193, -520, 7, 9, STEEL),
    ]:
        ring = head(sign * distance, z, width, depth, 0.58)
        bridge(previous, ring, mat)
        previous = ring
    tip = vertex(0, sign * length, -520 + (length - 193) * 0.49)
    for i in range(8):
        face([previous[i - 1], previous[i], tip], STEEL)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 400
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new("Pickaxe", mesh)
bpy.context.scene.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
