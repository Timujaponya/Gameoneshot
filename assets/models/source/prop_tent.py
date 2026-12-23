"""Blender --background --factory-startup --python prop_tent.py -- output.glb"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("prop_tent")
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)


def linear(c):
    c /= 255
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


def material(name, rgb, roughness):
    mat = bpy.data.materials.new("mat_" + name)
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = 0
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


canvas = material("canvas", "4A3F33", .9)
fur = material("fur", "756050", .9)
wood = material("wood", "2E211A", .82)
rope = material("rope", "8C7361", .9)
bm = bmesh.new()


def loft(mat, rings):
    # Closed solids. Work in game coordinates until vertex creation.
    rows = [[bm.verts.new((x, -z, y)) for x, y, z in ring] for ring in rings]
    polygons = [rows[0], rows[-1][::-1]]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a)):
            polygons.append([a[i-1], b[i-1], b[i], a[i]])
    for polygon in polygons:
        bm.faces.new(polygon).material_index = mat


def panel(mat, outline, back, front):
    loft(mat, [[(x, y, z) for x, y in outline] for z in (back, front)])


def rod(mat, start, end, radius, sides=6, bevel=0, grounded=False):
    a, b = Vector(start), Vector(end)
    axis = (b - a).normalized()
    u = Vector((axis.y, -axis.x, 0)).normalized() if axis.y else Vector((1, 0, 0))
    v = axis.cross(u)
    circle = [math.cos(t) * u + math.sin(t) * v
              for t in (i * math.tau / sides for i in range(sides))]
    profile = [(a, radius), (b, radius)]
    if bevel:
        profile = [(a, radius-bevel), (a+axis*bevel, radius),
                   (b-axis*bevel, radius), (b, radius-bevel)]
    rings = [[p + r * d for d in circle] for p, r in profile]
    if grounded:
        for point in rings[0]:
            point.y = 0
    loft(mat, rings)


# One continuous folded sheet. The horizontal hem width gives 34 mm
# normal thickness on the slopes. The ridge wraps around the beam.
outer = [(.93, 0), (.93, .018), (.09, 1.37), (.044, 1.405)]
inner = [(.036, 1.364), (.061, 1.341), (.883, .018), (.889, 0)]
panel(canvas, outer[::-1] + inner[::-1] +
      [(-x, y) for x, y in inner + outer], -.858, .858)
panel(canvas, [(-.902, .006), (.902, .006), (.064, 1.374),
               (-.064, 1.374)], -.848, -.812)

rod(wood, (0, 1.32, -1), (0, 1.32, 1), .059, 6, .009)
rod(wood, (0, 0, -.765), (0, 1.32, -.765), .05, 6, .007)
rod(wood, (-.535, .018, .785), (0, 1.32, .785), .046, 6, grounded=True)
for z in (-.911, .911):
    rod(rope, (0, 1.32, z-.032), (0, 1.32, z+.032), .069, 6)

# A scalloped pelt over the ridge, with staggered edges on the two sides.
rings = []
widths = [.15, .19, .164, .218, .174, .196, .157, .206, .149]
for i, width in enumerate(widths):
    left = widths[(i+3) % len(widths)]
    h = 1.45 - (i % 3) * .009
    section = [(-left, 1.55-1.61*left), (-.07, h-.023), (0, h),
               (.07, h-.023), (width, 1.55-1.61*width),
               (width-.035, 1.535-1.61*width), (0, 1.389),
               (-left+.035, 1.535-1.61*left)]
    rings.append([(x, y, -.87+i*.2175) for x, y in section])
loft(fur, rings)

flap = [(.022, 1.111), (.32, .49), (.49, .004), (.9, .004), (.052, 1.354)]
panel(canvas, flap + [(-x, y) for x, y in reversed(flap)], .81, .85)
for s in (-1, 1):
    trim = []
    for x, y, w in [(.49,.012,.047), (.377,.34,.049),
                    (.32,.49,.08), (.229,.68,.051), (.16,.81,.069),
                    (.091,.97,.047), (.042,1.116,.045), (.032,1.26,.032)]:
        trim.append([(s*(x+w*k), y, z) for k, z in
                     [(-.7,.827), (-.9,.87), (.05,.903), (1,.875), (.85,.832)]])
    loft(fur, trim)

    for sign in (-1, 1):
        z = sign * .69
        rod(wood, (s*1.0107455,.009,z), (s*1.0667455,.272,z), .034, 6, grounded=True)
        rod(rope, (s*.604,.516,sign*.62), (s*1.053,.211,z), .014, 4)
        rod(rope, (s*1.049,.19,z), (s*1.058,.231,z), .043, 5)

    # Leather repairs follow the slope. Two coarse stitches cross each seam.
    normal = Vector((s*1.352,.84,0)).normalized()
    down = Vector((s*.84,-1.352,0)).normalized()
    for t, z, size in [(.52, s*.28, .18), (1.12, -s*.29, .146)]:
        center = Vector((s*.09,1.37,z)) + t*down
        def point(u, v, height):
            return center + size*(u*down + Vector((0,0,v))) + normal*height
        shape = [(-1,-.71),(-.76,.94),(.65,1.16),(1,.68),(.86,-.83),(-.41,-1)]
        loft(wood, [[point(u,v,h) for u,v in shape] for h in (-.005,.009)])
        for v in (-.38,.28):
            rod(rope, point(.74,v,.011), point(1.15,v+.1,.003), .009, 4)

bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert len(bm.faces) <= 1200, len(bm.faces)
bm.to_mesh(mesh)
bm.free()
mesh.update()
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--")+1]),
                          export_format="GLB", export_yup=True)
