"""Build prop_forge in Blender coordinates (+Y front, +Z up), in metres."""
import math
import os
import sys

import bpy
import bmesh


def material(name, rgb, roughness, metallic=0):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(rgb)), 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
palette = [material("stone", "55595A", .95), material("iron", "5A6066", .55, .7),
           material("wood", "4A3F33", .95), material("glow", "E08A3C", .95)]
stone, iron, wood, glow = range(4)
root = None


def loft(rings, color, bands=None):
    """Join successive contours, then union the solid into the existing body."""
    global root
    n = len(rings[0])
    points = [p for ring in rings for p in ring]
    faces = [tuple(reversed(range(n)))]
    colors = [color]
    for k in range(len(rings) - 1):
        for i in range(n):
            a, b = k*n + i, k*n + (i+1) % n
            faces.append((a, b, b+n, a+n))
            colors.append(bands.get(k, color) if bands else color)
    faces.append(tuple(range(len(points)-n, len(points))))
    colors.append(color)
    mesh = bpy.data.meshes.new("prop_forge")
    mesh.from_pydata(points, [], faces)
    for mat in palette:
        mesh.materials.append(mat)
    for face, index in zip(mesh.polygons, colors):
        face.material_index = index
    mesh.update()
    obj = bpy.data.objects.new("prop_forge", mesh)
    bpy.context.scene.collection.objects.link(obj)
    if root is None:
        root = obj
        bpy.context.view_layer.objects.active = obj
        return
    mod = root.modifiers.new("join", 'BOOLEAN')
    mod.operation = 'UNION'
    mod.solver = 'EXACT'
    mod.object = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(obj, do_unlink=True)


def rect(x, y, z, w, d, c):
    a, b = w/2, d/2
    return [(x+u, y+v, z) for u, v in (
        (-a+c,-b), (a-c,-b), (a,-b+c), (a,b-c),
        (a-c,b), (-a+c,b), (-a,b-c), (-a,-b+c))]


def block(x, y, low, high, width, depth, corner, bevel, color=stone):
    base = [(low, bevel), (low+bevel, 0)] if root is None else [(low, 0)]
    loft([rect(x, y, z, width-2*t, depth-2*t, corner-t*.5)
          for z, t in base + [(high-bevel, 0), (high, bevel)]], color)


# Plinth and stepped hearth.
block(0, 0, -.7, -.56, 1.5, 1, .105, .022)
block(-.345, 0, -.59, -.275, .718, .878, .083, .024)
block(-.345, .008, -.304, -.19, .754, .9, .078, .015)

# Tapered flue with an overhanging crown and a recessed throat.
loft([rect(-.345, -.258, *row) for row in [
    (-.23,.65,.346,.048), (.035,.65,.346,.048), (.198,.424,.3,.034),
    (.55,.386,.286,.032), (.565,.46,.35,.042), (.682,.46,.35,.042),
    (.7,.424,.314,.034), (.7,.294,.198,.022), (.685,.268,.172,.02),
    (.31,.268,.172,.02)]], stone)

# Paired cheek stones leave a wide opening towards +Y.
for x in (-.65, -.04):
    block(x, .155, -.212, .012, .14, .548, .031, .014)
    block(x, .083, -.004, .115, .134, .38, .026, .012)
block(-.345, .395, -.211, -.129, .49, .098, .018, .01)


def circle(x, y, z, r, count, phase=0, depth=1):
    return [(x+r*math.cos(t), y+r*depth*math.sin(t), z)
            for t in (phase+i*math.tau/count for i in range(count))]


# A continuous ember bed with chunky, uneven coals.
block(-.345, .135, -.208, -.112, .485, .457, .046, .017, glow)
for i, (x, y, r, h) in enumerate([
    (-.48,.043,.092,.008), (-.302,.032,.102,.044), (-.16,.086,.063,-.022),
    (-.395,.186,.089,.018), (-.222,.225,.084,-.009),
    (-.504,.281,.067,-.042), (-.328,.305,.062,-.053)]):
    loft([circle(x,y,z,r*s,5,i*.7,.85) for z,s in
          [(-.14,.78),(-.09+i*.002,1),(h,.58)]], glow)

# Stump with two raised forged hoops.
cx, cy = .365, .045
profile = [(-.58,.29),(-.53,.306),(-.46,.283),
           (-.452,.298),(-.394,.298),(-.386,.28),
           (-.084,.264),(-.076,.28),(-.018,.28),(-.01,.265),
           (.04,.268),(.056,.252)]
loft([circle(cx,cy,z,r,10,.11) for z,r in profile], wood,
     {i:iron for i in (2,3,4,6,7,8)})

# Broad foot, pinched waist and square heel.
loft([rect(.33, cy, *row) for row in [
    (.033,.422,.34,.039),(.102,.422,.34,.039),(.118,.394,.314,.035),
    (.175,.246,.196,.028),(.238,.22,.176,.026),(.293,.29,.225,.025),
    (.353,.397,.258,.023)]], iron)
block(.29, cy, .325, .451, .492, .272, .023, .012, iron)

# Horizontal horn, its upper ridge just below the striking face.
loft([[(x, cy+v, z+u) for v,u,_ in rect(0,0,0,w,h,c)]
      for x,z,w,h,c in [(.51,.382,.241,.113,.029),
                        (.572,.383,.209,.11,.035),
                        (.728,.412,.055,.044,.014),
                        (.75,.417,.022,.019,.006)]], iron)

bm = bmesh.new()
bm.from_mesh(root.data)
bmesh.ops.dissolve_limit(bm, angle_limit=.0001, verts=list(bm.verts),
                         edges=list(bm.edges), delimit={'MATERIAL'})
bmesh.ops.triangulate(bm, faces=list(bm.faces))
assert all(e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 1500
print("Triangles", len(bm.faces))
bm.to_mesh(root.data)
bm.free()
root.data.update()
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--")+1]),
                          export_format='GLB', export_yup=True, export_apply=True)
