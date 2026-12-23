"""Build the arrow in game coordinates, in metres."""
import sys
from math import cos, sin, radians, sqrt
import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, slots = [], [], []
WOOD, FEATHER, TIP = range(3)


def point(x, y, z):
    vertices.append((x, -z, y))  # Blender +Y forward
    return len(vertices) - 1


def face(indices, slot):
    faces.append(indices)
    slots.append(slot)


def bridge(a, b, slot, skip=()):
    for i in range(9):
        if i not in skip:
            j = (i + 1) % 9
            face([a[i], a[j], b[j], b[i]], slot)


def shaft(z, radius=.007):
    return [point(radius*cos(t), radius*sin(t), z)
            for t in map(radians, (75, 105, 150, 195, 225, 270, 315, 345, 390))]


# Raised central ridge and narrow bevels along the cutting edges.
apex = point(0, 0, -.36)
blade = [point(x*.001, y*.001, -.295) for x, y in
         ((3, 8), (-3, 8), (-23, 1), (-23, -1), (-4, -7),
          (0, -8), (4, -7), (23, -1), (23, 1))]
for i in range(9):
    face([apex, blade[(i+1) % 9], blade[i]], TIP)
socket = shaft(-.281, .009)
front = shaft(-.269)
bridge(blade, socket, TIP)
bridge(socket, front, TIP)
start, end = shaft(.186), shaft(.307)
bridge(front, start, WOOD)
bridge(start, end, WOOD, skip=(0, 3, 6))

# Replace three shaft panels with swept prisms, spaced 120 degrees apart.
half = .007*sin(radians(15))
reach = (.06 - half)/sqrt(3)
for i, angle in zip((0, 3, 6), (90, 210, 330)):
    c, s = cos(radians(angle)), sin(radians(angle))
    sides = []
    for j, offset in enumerate((-half, half)):
        side = [start[i+j]]
        for r, z in ((reach, .252), (reach, .321)):
            side.append(point(r*c-offset*s, r*s+offset*c, z))
        side.append(end[i+j])
        sides.append(side)
        face(side, FEATHER)
    left, right = sides
    for k in range(3):
        face([left[k], right[k], right[k+1], left[k+1]], FEATHER)

# Chamfer the butt and cut a V across the end for the string.
rim = shaft(.35)
back = shaft(.36, .006)
bridge(end, rim, WOOD)
bridge(rim, back, WOOD, skip=(0,))
top = point(0, .006*cos(radians(15)), .353)
face([rim[0], rim[1], top], WOOD)
for i in (0, 1):
    face([rim[i], top, back[i]], WOOD)
# The bottom vertex lies on the groove, so recess it instead of capping it.
vertices[back[5]] = (0, -.353, -.006)

for arc in ([1, 2, 3, 4, 5], [5, 6, 7, 8, 0]):
    for a, b in zip(arc, arc[1:]):
        face([top, back[a], back[b]], WOOD)

mesh = bpy.data.meshes.new("Arrow")
mesh.from_pydata(vertices, [], faces)
for poly, slot in zip(mesh.polygons, slots):
    poly.material_index = slot

bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 150
bm.to_mesh(mesh)
bm.free()


def linear(v):
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4


for name, rgb, rough, metal in (
    ("mat_wood", "8C7361", .8, 0),
    ("mat_feather", "333B42", .9, 0),
    ("mat_tip", "9AA3AA", .35, .7),
):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*[linear(v/255) for v in bytes.fromhex(rgb)], 1)
    inputs["Roughness"].default_value = rough
    inputs["Metallic"].default_value = metal
    mesh.materials.append(mat)

arrow = bpy.data.objects.new("Arrow", mesh)
bpy.context.scene.collection.objects.link(arrow)
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--")+1],
                          export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False)

