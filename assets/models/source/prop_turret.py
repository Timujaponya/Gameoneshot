"""Blender 5.3 --background --factory-startup --python prop_turret.py -- output.glb"""
import math
import sys
from pathlib import Path

import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_turret"
materials = []


def linear(c):
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


def material(label, color, roughness, metallic=0):
    mat = bpy.data.materials.new("mat_" + label)

    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(lambda v: linear(v / 255), bytes.fromhex(color)), 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    materials.append(mat)


material("wood", "6B3A26", .85)
material("wood_dark", "4A3F33", .88)
material("iron", "5A6066", .55, .7)
material("leather", "2E211A", .75)
WOOD, DARK, IRON, HIDE = range(4)
parts = []


def chamfer(a, b, c):
    return [(-a+c,-b), (a-c,-b), (a,-b+c), (a,b-c),
            (a-c,b), (-a+c,b), (-a,b-c), (-a,-b+c)]


def loft(rings, colors):
    # Coordinates below are in game space. Each band takes its own material.
    n = len(rings[0])
    verts = [(x, -z, y) for ring in rings for x, y, z in ring]
    faces = [list(range(n)), list(range(len(verts)-n, len(verts)))]
    slots = [colors[0], colors[-1]]
    for k, color in enumerate(colors):
        for i in range(n):
            a, b = k*n+i, k*n+(i+1)%n
            faces.append((a, b, b+n, a+n))
            slots.append(color)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    for mat in materials:
        mesh.materials.append(mat)
    for face, slot in zip(mesh.polygons, slots):
        face.material_index = slot
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    parts.append(obj)


# Tapered mounting block and forged rims.
loft([[(x, y, z) for x,z in chamfer(w,d,c)] for y,w,d,c in [
    (.805,.165,.191,.049), (.825,.19,.22,.054), (.897,.19,.22,.054),
    (.91,.174,.204,.048), (1.105,.155,.182,.043), (1.12,.17,.195,.044),
    (1.18,.17,.195,.044), (1.202,.147,.175,.04)]],
    [IRON,IRON,IRON,WOOD,IRON,IRON,IRON])

# Splayed legs with level soles, iron shoes and leather lashings.
for i in range(3):
    s, c = math.sin(i*math.tau/3), math.cos(i*math.tau/3)
    rings = []
    for y,w,d in [(0,.068,.062),(.017,.084,.077),(.103,.084,.077),
                  (.116,.074,.067),(.61,.086,.073),(.62,.096,.082),
                  (.701,.097,.083),(.71,.088,.075),(.864,.09,.076)]:
        r = .496 - .432*y
        rings.append([(s*(r+v)+c*u, y, -c*(r+v)+s*u)
                      for u,v in chamfer(w,d,.019)])
    loft(rings, [IRON,IRON,IRON,WOOD,HIDE,HIDE,HIDE,WOOD])

# Crossbow tiller, nose cap, wrapped butt.
loft([[(x,h+y,z) for x,h in chamfer(w,d,.022)] for z,w,d,y in [
    (-.627,.092,.069,1.285),(-.608,.117,.092,1.285),(-.457,.117,.092,1.285),
    (-.443,.105,.08,1.285),(-.208,.125,.097,1.263),(.203,.125,.097,1.263),
    (.242,.1,.08,1.28),(.253,.109,.089,1.28),(.356,.109,.089,1.28),
    (.368,.101,.081,1.28),(.416,.104,.084,1.28),(.438,.084,.064,1.28)]],
    [IRON,IRON,IRON,DARK,DARK,DARK,HIDE,HIDE,HIDE,DARK,IRON])

for side in (-1,1):
    # Swept limbs with bound tips. Rotate each section toward the rear.
    rings = []
    for x,z,a,h,d in [(.08,-.522,0,.065,.052),(.205,-.518,6,.06,.048),
                      (.246,-.512,10,.056,.045),(.37,-.482,19,.05,.039),
                      (.477,-.431,33,.043,.033),(.55,-.367,47,.035,.028),
                      (.557,-.359,48,.041,.034),(.596,-.305,57,.038,.03),
                      (.6,-.3,57,.03,.022)]:
        t = math.radians(a)
        rings.append([(side*(x-v*math.sin(t)),1.3+u,z+v*math.cos(t))
                      for u,v in chamfer(h,d,.009)])
    loft(rings,[WOOD,HIDE,WOOD,WOOD,WOOD,HIDE,HIDE,IRON])

    # Paired guide rails leave the center channel clear.
    loft([[(side*.065+x,1.378+y,z) for x,y in chamfer(w,h,.006)]
          for z,w,h in [(-.568,.014,.013),(-.54,.021,.022),
                        (.239,.021,.022),(.254,.014,.015)]] , [IRON,IRON,IRON])

    # Pivot boss and axle head.
    loft([[(side*x,1.005+r*math.cos(j*math.tau/8),r*math.sin(j*math.tau/8))
           for j in range(8)] for x,r in [(.14,.087),(.19,.087),(.201,.075),
                                            (.201,.043),(.222,.043),(.23,.035)]],
         [IRON,IRON,IRON,DARK,DARK])

# Fuse the closed pieces to remove buried faces.
root = parts[0]
bpy.context.view_layer.objects.active = root
root.select_set(True)
for part in parts[1:]:
    mod = root.modifiers.new("join", "BOOLEAN")
    mod.operation = "UNION"
    mod.solver = "EXACT"
    mod.object = part
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(part, do_unlink=True)

mesh = root.data
mesh.calc_loop_triangles()
print("Triangles", len(mesh.loop_triangles))
assert len(mesh.loop_triangles) <= 1500
output = Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                          use_selection=True, export_yup=True, export_animations=False)
