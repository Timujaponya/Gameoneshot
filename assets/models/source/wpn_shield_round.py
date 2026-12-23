"""Round guard shield. Blender coordinates in metres, front along +Y."""
import sys
from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector
from mathutils.geometry import tessellate_polygon


bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("Shield")
shield = bpy.data.objects.new("Shield", mesh)
bpy.context.scene.collection.objects.link(shield)


def material(name, color, roughness, metallic=0):
    def linear(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    mat = bpy.data.materials.new("mat_" + name)
    if not mat.use_nodes:
        mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = [linear(c / 255) for c in bytes.fromhex(color)] + [1]
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


wood = material("wood", "4A3F33", 0.95)
dark = material("wood_dark", "2E211A", 0.95)
iron = material("iron", "5A6066", 0.55, 0.7)
leather = material("leather", "6B3A26", 0.75)
bm = bmesh.new()


def face(points, mat=iron):
    bm.faces.new(points).material_index = mat


def ring(n, radius, depth, x=0, z=0):
    return [bm.verts.new((x + radius * cos(tau * i / n), depth,
                          z + radius * sin(tau * i / n))) for i in range(n)]


def join(a, b, mat=iron):
    for i in range(len(a)):
        face([a[i - 1], a[i], b[i], b[i - 1]], mat)


def cap(n, profile, x=0, z=0):
    loops = [ring(n, r, y, x, z) for r, y in profile]
    for a, b in zip(loops, loops[1:]):
        join(a, b)
    face(loops[-1])
    return loops[0]


def bridge(x, width, path, mat):
    # Each cross section runs from the inside to the outside of the arch.
    loops = []
    for inner, outer in path:
        loops.append([bm.verts.new((x + dx, -depth, z))
                      for (z, depth), dx in [(inner, -width/2), (inner, width/2),
                                             (outer, width/2), (outer, -width/2)]])
    for a, b in zip(loops, loops[1:]):
        join(a, b, mat)
    return [loops[0], loops[-1]]


def plank(outline, holes, mat):
    # Cut openings for the hardware so all parts share edges without buried caps.
    loops = [outline] + holes
    vertices = [v for loop in loops for v in loop]
    projected = [[Vector((v.co.x, v.co.z, 0)) for v in loop] for loop in loops]
    for tri in tessellate_polygon(projected):
        face([vertices[i] for i in tri], mat)


rim = [ring(20, r, y) for r, y in [(.355, .030), (.391, .030), (.400, .021),
                                  (.400, -.021), (.391, -.030), (.355, -.030)]]
for a, b in zip(rim, rim[1:]):
    join(a, b)

boss = cap(10, [(.085, .018), (.082, .029), (.069, .031), (.042, .060)])
studs = [cap(6, [(.018, .018), (.012, .031)], x, z)
         for x in (-.171, .171) for z in (-.215, .215)]
strap = bridge(-.164, .056, [
    ((-.105, .018), (-.123, .018)), ((-.091, .055), (-.104, .065)),
    ((-.046, .084), (-.050, .096)), ((.046, .084), (.050, .096)),
    ((.091, .055), (.104, .065)), ((.105, .018), (.123, .018))], leather)
grip = bridge(0, .032, [
    ((-.085, .018), (-.113, .018)), ((-.085, .052), (-.113, .065)),
    ((-.071, .066), (-.084, .094)), ((.071, .066), (.084, .094)),
    ((.085, .052), (.113, .065)), ((.085, .018), (.113, .018))], dark)

for sign, lip in [(1, rim[0]), (-1, rim[-1])]:
    edge = ring(20, .345, sign * .018)
    # Split the eight seam endpoints into V grooves on both sides.
    top = [8, 6, 4, 2]
    seams = {}
    for i in top:
        for j in (i, 20 - i):
            v = edge[j]
            left, right = [bm.verts.new(v.co + Vector((dx, 0, 0))) for dx in (-.005, .005)]
            v.co.y *= .72
            seams[j] = [left, v, right]
            face([lip[j], left, v])
            face([lip[j], v, right])
        join_top, bottom = seams[i], seams[20 - i]
        for k in (0, 1):
            face([join_top[k], join_top[k+1], bottom[k+1], bottom[k]], dark)

    for i in range(20):
        j = (i + 1) % 20
        direction = 0 if i < 10 else 2
        a = seams[i][direction] if i in seams else edge[i]
        b = seams[j][2 - direction] if j in seams else edge[j]
        face([lip[i], lip[j], b, a])

    def side(i, k):
        return [seams[i][k], seams[20 - i][k]]

    plank(side(8, 0) + edge[11:8:-1], [], wood)
    plank(side(2, 2) + edge[19:] + edge[:2], [], wood)
    holes = [studs[:2], [boss], studs[2:]] if sign == 1 else [strap, grip, []]
    for i, openings in zip(top, holes):
        outline = side(i, 2) + [edge[21-i]] + side(i-2, 0)[::-1] + [edge[i-1]]
        plank(outline, openings, wood if i == 6 else dark)

assert all(e.is_manifold for e in bm.edges)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert bm.calc_volume(signed=True) > 0
bm.to_mesh(mesh)
bm.free()
mesh.update()
assert len(mesh.loop_triangles) <= 700
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False)

