"""Blender 5.3 --background --factory-startup --python chr_wraith.py -- output.glb"""
import sys
from math import sin, cos, tau
from pathlib import Path

import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
body = bpy.data.objects.new("Body", None)
scene.collection.objects.link(body)
palette = dict(cloth="333B42", coal="1E2124", hem="7E93A3", skin="A9AEB0", eyes="D5D9DA")


def material(zone, key):
    name = f"mat_{zone}_{key}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    rgb = [v / 255 for v in bytes.fromhex(palette[key])]
    shader.inputs["Base Color"].default_value = [
        ((v + .055) / 1.055) ** 2.4 if v > .04045 else v / 12.92 for v in rgb
    ] + [1]
    shader.inputs["Roughness"].default_value = .75 if key == "skin" else .9
    return mat


# Closed lofts. Keep the same diagonal on both sides of each torn edge.
verts, faces, colors = [], [], []


def loft(n, rows):
    first = len(verts)
    for j, (color, point) in enumerate(rows):
        start = len(verts)
        verts.extend(point(tau*i/n, i) for i in range(n))
        if j:
            for i in range(n):
                a, b = start+i, start+(i+1)%n
                faces.extend([(a-n, b-n, b), (a-n, b, a)])
                colors.extend([color]*2)
    faces.extend([tuple(range(first, first+n)), tuple(range(start, start+n))])
    colors.extend([rows[0][0], rows[-1][0]])


def finish(name, zone, pivot=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    keys = list(dict.fromkeys(colors))
    for key in keys:
        mesh.materials.append(material(zone, key))
    for poly, color in zip(mesh.polygons, colors):
        poly.material_index = keys.index(color)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    if zone != "arms":
        obj.parent = body
    obj.location = pivot
    verts.clear()
    faces.clear()
    colors.clear()


# Front-facing cross sections in Blender +Y. The last rings turn back
# through the hood lip to form a recessed, featureless charcoal mask.
def hood(color, y, w, h, z, peak=0):
    def point(t, i):
        crown = max(0, sin(t))**8
        return (w*cos(t)*(1-.15*sin(t)), y+peak*crown,
                z+h*sin(t)+.012*crown)
    return color, point


loft(20, [
    hood("cloth", -.167, .034, .04, 1.704),
    hood("cloth", -.126, .117, .112, 1.684),
    hood("cloth", -.042, .161, .16, 1.676),
    hood("cloth", .076, .169, .17, 1.66, .032),
    hood("cloth", .157, .144, .151, 1.655, .053),
    hood("hem", .162, .135, .143, 1.655, .052),
    hood("coal", .132, .119, .127, 1.655, .032),
    hood("coal", .092, .105, .112, 1.655),
])
for side in (-1, 1):
    loft(10, [("eyes", lambda t, i, y=y, r=r:
              (side*.048+r*cos(t), y, 1.664+r*1.24*sin(t)))
              for y, r in [(.087, .008), (.097, .012), (.103, .007)]])
finish("Head", "head")


def robe(color, z, w, d, drop=0, fold=.025):
    def point(t, i):
        f = 1+fold*cos(8*t+.6)
        return w*cos(t)*f, d*sin(t)*f, z-drop*abs(sin(t))**5
    return color, point


loft(32, [
    robe("coal", .758, .198, .127), robe("cloth", .792, .249, .16),
    robe("cloth", .922, .221, .151), robe("coal", .935, .218, .15),
    robe("coal", 1.031, .19, .143), robe("cloth", 1.25, .243, .18),
    robe("cloth", 1.377, .302, .164), robe("cloth", 1.442, .24, .138),
    robe("coal", 1.532, .105, .104)])
# Folded shoulder mantle with two descending points.
loft(32, [
    robe("coal", 1.337, .289, .184),
    robe("coal", 1.309, .332, .206, .153),
    robe("hem", 1.321, .336, .21, .153),
    robe("cloth", 1.407, .321, .215, .104),
    robe("cloth", 1.469, .253, .197, .079),
    robe("coal", 1.479, .258, .206, .073),
    robe("cloth", 1.512, .19, .171, .045),
    robe("cloth", 1.515, .127, .098)])
finish("Torso", "torso")


def skirt(s):
    # Inner edges overlap across the centre. Return the hem up inside
    # each pleat, keeping a solid core above the deepest cut.
    cuts = [.05,.14,.095,.24,.155,.19,.015,.114,.073,.23,.13,.18,.04,.11,.07,.205]
    def ring(color, z, w, d, offset, torn=False):
        def point(t, i):
            f = 1+.066*cos(8*t+.3)
            h = cuts[(i+(3 if s < 0 else 0))%len(cuts)] if torn else 0
            return (s*(offset+w*f*cos(t)), d*f*sin(t)-.007*(1-z),
                    z+h-.8)
        return color, point
    loft(32, [
        ring("cloth", .847+s*.004, .103, .104, -.033),
        ring("cloth", .77+s*.004, .146, .145, -.023),
        ring("cloth", .478, .152, .16, -.022),
        ring("cloth", .292, .164, .177, -.022),
        ring("cloth", .014, .176, .175, -.016, True),
        ring("hem", .001, .177, .176, -.016, True),
        ring("coal", .003, .16, .155, -.016, True),
        ring("coal", .28+s*.004, .142, .15, -.022)])


def sleeve(color, y, w, d, tear=0):
    def point(t, i):
        f = 1+.052*cos(6*t)
        return (w*f*cos(t), y+tear*(.46+.34*cos(7*t+.5)+.16*sin(3*t)),
                d*f*sin(t)-.21*max(0, d-.08))
    return color, point


def bone(rows):
    loft(8, [("skin", lambda t, i, x=x, y=y, z=z, w=w, h=h:
              (x+w*cos(t), y, z+h*sin(t))) for x,y,z,w,h in rows])


for s, suffix in [(-1, "_L"), (1, "_R")]:
    skirt(s)
    finish("Leg"+suffix, "legs", (.135*s, 0, .8))
    loft(28, [
        sleeve("cloth", -.059, .049, .047), sleeve("cloth", -.016, .103, .09),
        sleeve("cloth", .057, .115, .106), sleeve("cloth", .196, .093, .089),
        sleeve("cloth", .254, .116, .122), sleeve("cloth", .278, .132, .146, .095),
        sleeve("hem", .289, .133, .147, .095), sleeve("coal", .284, .116, .128, .095),
        sleeve("coal", .25, .09, .092)])
    # Elbow inside the hanging upper sleeve.
    loft(12, [sleeve("coal", .228, .068, .067), sleeve("coal", .34, .074, .074),
              sleeve("coal", .382, .046, .045)])
    finish("UpperArm"+suffix, "arms")
    loft(28, [
        sleeve("coal", -.036, .058, .056), sleeve("cloth", .035, .083, .084),
        sleeve("cloth", .108, .078, .079), sleeve("cloth", .136, .099, .111),
        sleeve("cloth", .151, .112, .122, .065),
        sleeve("hem", .162, .113, .123, .065), sleeve("coal", .158, .098, .106, .065),
        sleeve("coal", .14, .082, .091)])
    bone([(0,.126,0,.038,.04),(0,.245,0,.023,.024),(0,.278,0,.026,.023),
          (0,.316,0,.046,.022),(0,.34,-.004,.043,.018),(0,.349,-.007,.036,.013)])
    for k, length in enumerate([.064,.084,.092,.078]):
        x = s*(k-1.5)*.021
        bone([(x,.334,-.005,.009,.011),(x*1.24,.349+length*.45,-.012,.008,.009),
              (x*1.31,.349+length*.81,-.032,.007,.008),
              (x*1.26,.349+length*.85,-.057,.003,.003)])
    bone([(s*.023,.298,0,.014,.013),(s*.056,.319,-.016,.011,.012),
          (s*.069,.345,-.034,.009,.009),(s*.064,.364,-.048,.004,.004)])
    finish("Forearm"+suffix, "arms")

bpy.ops.export_scene.gltf(filepath=str(Path(sys.argv[sys.argv.index("--")+1]).resolve()),
                          export_format="GLB", export_yup=True, export_animations=False)
