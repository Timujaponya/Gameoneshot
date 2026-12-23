"""Build the open trap in millimetres, with Blender +Y facing forward."""
import sys
from math import cos, sin, pi
from pathlib import Path

import bpy
import bmesh


output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("prop_snare")
vertices = []
faces = []
slots = []
IRON, DARK, STEEL = range(3)


def material(name, rgb, roughness):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    inputs["Metallic"].default_value = .7
    inputs["Roughness"].default_value = roughness
    mesh.materials.append(mat)


def point(x, y, z):
    vertices.append((x / 1000, y / 1000, z / 1000))
    return len(vertices) - 1


def face(loop, slot=DARK):
    faces.append(loop)
    slots.append(slot)


def join(a, b, slot=DARK, skip=()):
    for i in range(len(a)):
        if i not in skip:
            face([a[i-1], a[i], b[i], b[i-1]], slot)


material("mat_iron", "5A6066", .55)
material("mat_iron_dark", "333B42", .55)
material("mat_steel", "9AA3AA", .35)

# Jaw sections, with chamfers along both upper edges.
profile = [(248, 0), (300, 0), (300, 35), (292, 43), (254, 43), (248, 37)]
rim = [[point(r*cos(i*pi/10), r*sin(i*pi/10), z) for r, z in profile]
       for i in range(20)]
for i, a in enumerate(rim):
    b = rim[(i+1) % 20]
    hinge = i % 10 in (0, 9)
    join(a, b, DARK if hinge else IRON, (0, 4) if hinge else (4,))
    base = [a[3], b[3], b[4], a[4]]
    if hinge:
        face(base)
        continue
    # The last half of each inward-raked tooth is exposed steel.
    angle = (i + .5)*pi/10
    tip = (224*cos(angle), 224*sin(angle), 133)
    shoulder = [point(*(500*v + t*.5 for v, t in zip(vertices[k], tip)))
                for k in base]
    join(base, shoulder, IRON)
    apex = point(*tip)
    for j in range(4):
        face([shoulder[j-1], shoulder[j], apex], STEEL)


# Crossbar shares its ends with the two hinge openings.
def section(x, width):
    return [point(x, y, z) for z, y in
            [(0, -width), (0, 0), (0, width), (37, width), (37, 0), (37, -width)]]


ends = []
for sign, index in [(-1, 10), (1, 0)]:
    end = [rim[(index + sign*j) % 20][k]
           for k, j in [(0,-1), (0,0), (0,1), (5,1), (5,0), (5,-1)]]
    core = section(sign*42, 34)
    if sign == 1:
        join(end, core, skip=(3, 4, 5))
        outer = point(124, 52, 37)
        inner = point(124, 0, 37)
        face([end[2], end[3], outer, core[3], core[2]])
        face([end[5], end[4], inner, core[4], core[5]])
        face([inner, outer, core[3], core[4]])
    else:
        join(end, core)
    ends.append(core)

# Folded leaf spring rising from the right side of the bar.
leaf = [end[4], end[3], outer, inner]
for x, y, z, length, width in [(160, 62, 63, 44, 24), (121, 156, 81, 44, 24)]:
    row = [point(x+dx, y, z-dz) for dx, dz in
           [(length/2, -width/2), (length/2, width/2),
            (-length/2, width/2), (-length/2, -width/2)]]
    join(leaf, row, IRON)
    leaf = row
face(leaf, IRON)

left, right = ends
join(left, right, skip=(0, 3, 4, 5))
front, back = point(0, 34, 37), point(0, -34, 37)
face([left[2], right[2], right[3], front, left[3]])
face([left[0], right[0], right[5], back, left[5]])
pan = [right[4], right[3], front, left[3], left[4], left[5], back, right[5]]
for radius, height, slot in [(97, 53, DARK), (97, 69, DARK), (89, 77, IRON)]:
    row = [point(radius*cos(i*pi/4), radius*sin(i*pi/4), height) for i in range(8)]
    join(pan, row, slot)
    pan = row
face(pan, IRON)

mesh.from_pydata(vertices, [], faces)
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold for e in bm.edges) and bm.calc_volume(signed=True) > 0
bm.to_mesh(mesh)
bm.free()
mesh.update()
assert len(mesh.loop_triangles) <= 500
obj = bpy.data.objects.new("prop_snare", mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
