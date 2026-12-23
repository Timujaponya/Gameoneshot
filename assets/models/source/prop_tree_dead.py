"""Kuru vadi çamı. Blender +Z yukarı, +Y ileri."""
import sys
from math import cos, sin, tau, radians
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

NAME = "prop_tree_dead"
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = True
    channels = [int(rgb[i:i+2], 16) / 255 for i in (0, 2, 4)]
    color = [((c + .055) / 1.055) ** 2.4 if c > .04045 else c / 12.92
             for c in channels] + [1]
    mat.diffuse_color = color
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = color
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = 0
    return mat


materials = [material("mat_bark", "2E211A", .95),
             material("mat_needles", "3E4634", .9)]
parts = bpy.data.collections.new("parts")
bpy.context.scene.collection.children.link(parts)
X, Y, Z = map(Vector, [(1, 0, 0), (0, 1, 0), (0, 0, 1)])


def loft(rings, u, v, sides, slot=0, phase=0, trunk=False):
    verts, faces = [], []
    for center, width, depth in rings:
        start = len(verts)
        for i in range(sides):
            a = phase + tau * i / sides
            point = center + width * cos(a) * u + depth * sin(a) * v
            if slot and i in (0, 2):
                # Yan dişler dal ucuna doğru uzayıp iki yandan sarkar.
                point += width * (.34 * u.cross(v) - .44 * Z)
            verts.append(point)
            if start:
                j = start + i
                k = start + (i + 1) % sides
                faces.append((j-sides, k-sides, k, j))
    faces.extend([tuple(reversed(range(sides))), tuple(range(start, start+sides))])
    mesh = bpy.data.meshes.new(NAME)
    mesh.from_pydata(verts, [], faces)
    if slot:
        # Bükülen iğne yüzlerini birleşimden önce üçgenle.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    for face in mesh.polygons:
        face.material_index = slot
    obj = bpy.data.objects.new(NAME, mesh)
    (bpy.context.scene.collection if trunk else parts).objects.link(obj)
    return obj


# Merkez hattı ve yarıçap. Uçlardaki dar halkalar pah oluşturur.
spine = [
    (-3.25, 0, 0, .224), (-3.22, 0, 0, .25),
    (-2.83, .022, -.014, .206), (-1.65, .063, .025, .163),
    (-.61, -.044, .06, .145), (.48, -.107, -.015, .12),
    (1.35, .018, -.077, .094), (2.15, .106, .013, .069),
    (2.73, .026, .055, .044), (3.23, -.094, .018, .019),
    (3.25, -.1, .018, .011)]
centers = [Vector((x, y, h)) for h, x, y, r in spine]
tree = loft([(p, row[3], row[3]) for p, row in zip(centers, spine)],
            X, Y, 8, trunk=True)


def branch(h, angle, length, rise, bend, radius, fork, needles):
    for a, b in zip(centers, centers[1:]):
        if a.z <= h < b.z:
            base = a.lerp(b, (h-a.z)/(b.z-a.z))
            break
    d = Vector((cos(radians(angle)), sin(radians(angle)), 0))
    t = Z.cross(d)
    elbow = base + .55*length*d + bend*t + (.32*rise-.065)*Z
    end = base + length*d + rise*Z
    tip = radius * (.18 if fork else .39)
    loft([(base, radius, 1.25*radius), (elbow, .64*radius, .76*radius),
          (end-.018*d, tip, tip*1.28), (end, .72*tip, tip)], t, Z, 5, phase=.32)
    if fork:
        p = elbow.lerp(end, .14)
        q = p + length*(.18*d + .29*fork*t) + .27*Z
        loft([(p, radius*.41, radius*.56), (q, .008, .012)],
             t-.6*fork*d, Z, 4)
    if needles:
        # Dalın sırtına oturan yassı kesitler. Dar boğumlar kenarı dişler.
        reach = min(1.58, length*1.19 + .17)
        width = .42*reach
        rings = []
        for f, w, drop in [
                (.22, .10, 0), (.51, .83, 0), (.54, .43, 0),
                (.70, 1, 0), (.73, .50, 0), (.86, .74, .075),
                (.88, .32, .095), (1, .04, .29)]:
            x = f*reach
            if x <= .55*length:
                p = base.lerp(elbow, x/(.55*length))
            else:
                p = elbow.lerp(end, min(1, (x/length-.55)/.45))
                p += max(0, x-length)*d
            p.z = min(p.z, elbow.z + .16) + (.065-drop)*reach
            rings.append((p, w*width, min(.084, .012+.24*w)*reach))
        loft(rings, t, Z, 4, 1)

# Yükseklik, azimut, erişim, yükseliş, sapma, kalınlık, çatal yönü, iğne varlığı
for spec in [
    (-1.11, 193, .63, .08, .04, .077, 0, 0),
    (-.91, 12, 1.48, .24, -.11, .09, 1, 0),
    (-.72, 114, 1.14, .41, .08, .08, -1, 1),
    (-.44, 224, 1.19, .16, -.13, .076, 1, 1),
    (-.25, 305, .69, .33, .06, .063, 0, 0),
    (.09, 58, 1.26, .28, .1, .069, 1, 1),
    (.25, 169, 1.31, .34, -.08, .077, -1, 0),
    (.52, 284, 1.07, .26, .09, .067, -1, 1),
    (.82, 18, 1.03, .42, -.08, .067, 1, 1),
    (.99, 131, .65, .31, .07, .054, 0, 0),
    (1.28, 212, .98, .45, -.04, .062, 1, 1),
    (1.57, 325, .72, .36, .04, .048, -1, 0),
    (1.76, 77, .67, .36, -.05, .046, 0, 1),
    (2.04, 188, .55, .39, .03, .041, 0, 1),
    (2.28, 347, .39, .41, -.04, .034, 0, 1),
    (2.61, 242, .24, .28, .015, .027, 0, 0),
]:
    branch(*spec)

# Birleşim iç yüzleri kaldırır.
bpy.context.view_layer.objects.active = tree
tree.select_set(True)
mod = tree.modifiers.new("union", "BOOLEAN")
mod.operation = 'UNION'
mod.solver = 'MANIFOLD'
mod.operand_type = 'COLLECTION'
mod.collection = parts
bpy.ops.object.modifier_apply(modifier=mod.name)
bm = bmesh.new()
bm.from_mesh(tree.data)
bmesh.ops.dissolve_limit(bm, angle_limit=.001, verts=list(bm.verts),
                         edges=list(bm.edges), delimit={'MATERIAL'})
bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.00001)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bm.to_mesh(tree.data)
bm.free()
tree.data.update()
mod = tree.modifiers.new("simplify", "DECIMATE")
mod.ratio = min(1, 1180 / len(tree.data.polygons))
mod.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=mod.name)
bm = bmesh.new()
bm.from_mesh(tree.data)
seen = set()
todo = [min(bm.verts, key=lambda v: v.co.z)]
while todo:
    v = todo.pop()
    if v not in seen:
        seen.add(v)
        todo.extend(e.other_vert(v) for e in v.link_edges)
assert len(seen) == len(bm.verts)
# Sadeleştirme sırasında kayan taban ve tepeyi sabitle.
for v in bm.verts:
    if v.co.z < -3.23:
        v.co.z = -3.25
max(bm.verts, key=lambda v: v.co.z).co.z = 3.25
bm.normal_update()
assert min(v.co.z for v in bm.verts) == -3.25
assert max(v.co.xy.length for v in bm.verts) <= 1.7
assert all(max(abs(v.co.x), abs(v.co.y)) <= .25 for v in bm.verts if v.co.z < -1.25)
print("Triangles", len(bm.faces), "bad edges", sum(not e.is_contiguous for e in bm.edges),
      "radius", max(v.co.xy.length for v in bm.verts))
assert all(e.is_contiguous for e in bm.edges)
assert len(bm.faces) <= 1200
bm.to_mesh(tree.data)
bm.free()
tree.data.update()
assert not tree.data.validate(verbose=True)
bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--")+1]).resolve()),
                          export_format='GLB', export_yup=True, use_selection=True)
