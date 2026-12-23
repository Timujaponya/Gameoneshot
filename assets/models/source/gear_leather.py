"""blender --background --factory-startup --python gear_leather.py -- gear_leather.glb"""
import sys
from math import sin, cos, pi
from pathlib import Path

import bpy
import bmesh


bpy.ops.wm.read_factory_settings(use_empty=True)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()


def linear(hex_color):
    return [((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(hex_color)]


materials = {}


def material(zone, kind):
    name = f"mat_{zone}_{kind}"
    if name not in materials:
        m = bpy.data.materials.new(name)
        inputs = m.node_tree.nodes["Principled BSDF"].inputs
        rgb, rough = {"leather": (linear("2E211A"), .75),
                      "leather_worn": (linear("4A3F33"), .75),
                      "cloth": (linear("55595A"), .9),
                      "iron": (linear("5A6066"), .55)}[kind]
        inputs["Base Color"].default_value = (*rgb, 1)
        inputs["Roughness"].default_value = rough
        inputs["Metallic"].default_value = .7 if kind == "iron" else 0
        materials[name] = m
    return materials[name]


def link(name, parent=None, mesh=None):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


body = link("Body")
points, faces, finishes = [], [], []


def sweep(rows, worn=(), loop=False, kind="leather"):
    """Join closed sections in mm. Loop profiles have a continuous lining."""
    start = len(points)
    n = len(rows[0])
    for row in rows:
        points.extend(row)
    for j in range(len(rows) if loop else len(rows)-1):
        a = start + j*n
        b = start + ((j+1) % len(rows))*n
        for i in range(n):
            k = (i+1) % n
            faces.append((a+i, a+k, b+k, b+i))
            finishes.append("leather_worn" if j in worn else kind)
    if not loop:
        faces.extend([tuple(range(start, start+n)), tuple(range(len(points)-n, len(points)))])
        finishes.extend([kind]*2)


def finish(name, parent, zone):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(c/1000 for c in p) for p in points], [], faces)
    kinds = list(dict.fromkeys(finishes))
    for k in kinds:
        mesh.materials.append(material(zone, k))
    for poly, kind in zip(mesh.polygons, finishes):
        poly.material_index = kinds.index(kind)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    assert all(f.calc_area() > 1e-10 for f in bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    link(name, parent, mesh)
    points.clear()
    faces.clear()
    finishes.clear()


def rings(profile, count, position, worn=(), loop=True, kind="leather"):
    sweep([[position(h, w*sin(i*2*pi/count), d*cos(i*2*pi/count))
            for i in range(count)] for h, w, d in profile], worn, loop, kind)


# Open coif. A rolled brow frames the face and the lower ends cover the ears.
coif = []
for i in range(-6, 10):
    a = i*pi/8
    coif.append([(w*sin(a), y + tilt*cos(a), mid + h*cos(a))
                 for y, tilt, w, h, mid in [
        (-186,0,5,6,1690),(-139,0,116,133,1686),(-126,0,134,151,1686),(-51,0,162,183,1686),
        (35,33,160,178,1685),(98,33,144,163,1681),
        (100,33,149,168,1681),(123,27,137,154,1681),(130,27,130,145,1681),
        (129,30,103,119,1678),(123,33,100,116,1678),(124,32,124,142,1681),
        (112,33,129,149,1681),(98,33,135,154,1681),(35,33,151,170,1685),
        (-48,0,154,175,1686),(-121,0,124,140,1685),(-139,0,108,126,1686),
        (-177,0,4,5,1690)]])
sweep(coif[:13], (1, 6, 7, 9))
# Remove the strip between the back rings before capping each ring.
del faces[18:12*19:19]
del finishes[18:12*19:19]
# Continue only the rear shell and lining around the nape. The lower
# edge flares away from the neck, leaving the cheek sections capped.
for cap in (-2, -1):
    faces[cap] = faces[cap][3:16]
rear = [0, 1, 2, 3, 15, 16, 17, 18]
sections = [[12*19+j for j in rear]]
for row, y in zip(coif[13:], (-82, -102, -82)):
    sections.append(list(range(len(points), len(points)+len(rear))))
    for j in rear:
        x, depth, z = row[j]
        points.append((x, y if j == 3 else y+8 if j == 15 else depth, z))
sections.append(rear)
for a, b in zip(sections, sections[1:]):
    for j in range(1, len(rear)):
        faces.append((a[j-1], a[j], b[j], b[j-1]))
        finishes.append("leather_worn" if j == 2 else "leather")
# Close the two small rings separately so the cloth cannot show through.
for j in (0, -1):
    faces.append(tuple(i*19+rear[j] for i in range(13)) +
                 tuple(section[j] for section in sections[1:-1]))
    finishes.append("leather")
finish("Armor_Head", link("Head", body), "head")

# Waistcoat, with a raised hem and a little extra room at the sternum.
rings([(1053,204,141),(1059,211,148),(1084,216,151),(1090,210,145),
       (1110,209,146),(1280,252,176),(1376,265,152),(1385,259,146),
       (1385,256,143),(1380,258,143),(1280,242,168),(1110,200,138),
       (1053,193,131)], 16, lambda h,x,y: (x,y,h), (4,5))


def tab(x, y, z, w, d, h, kind, slope=0):
    rings([(-h,w-2,d-2),(2-h,w,d),(h-2,w,d),(h,w-2,d-2)], 8 if kind == "iron" else 4,
          lambda t,u,v: (x+u,y+v+t*slope,z+t+u*.22), (), False, kind)


# Overlapping placket with paired, slanting saddle stitches.
rings([(1090,37,8),(1100,42,12),(1280,42,12),(1320,35,9)], 8,
      lambda h,x,y: (x,y+min(179,149+(h-1100)/6),h), (), False)
for z in range(1108, 1300, 35):
    if z in (1178, 1213):
        continue
    for side in (-1,1):
        tab(side*22, 158+min(30,(z-1100)/6), z, 9, 5, 6, "cloth", .16)
tab(0, 174, 1196, 31, 9, 17, "iron", .16)
finish("Armor_Torso", link("Torso", body), "torso")

for side, s in (("L",-1), ("R",1)):
    rings([(1449,41,51),(1426,70,75),(1400,89,92),(1350,97,100),
           (1350,105,105),(1355,112,112),(1372,111,112),(1377,108,109),
           (1412,99,102),(1442,76,83),(1465,44,55)], 10,
          lambda h,x,y: (s*310+x,y+4,h+max(0,-s*x)*.72-s*x*.12), (7,8,9), False)
    finish("Shoulder_"+side, body, "arms")

    rings([(15,80,82),(20,88,90),(49,91,94),(54,87,91),(80,89,93),
           (149,77,81),(182,72,75),(187,76,79),(222,74,77),(228,69,72),
           (228,65,68),(205,65,68),(149,69,73),(80,81,85),(25,79,81),
           (15,75,77)], 10, lambda h,x,y: (x,h,-y), (3,4,5))
    finish("Armor_Arms_"+side, link("Forearm_"+side), "arms")

    leg = link("Leg_"+side, body)
    leg.location = (s*.135,0,.8)
    # Sloped overlapping wraps lead into a flared knee cup.
    rows = []
    for h,w,d,tilt,bulge in [
            (151,80,87,0,0),(156,85,92,0,0),(195,90,96,13,0),
            (200,86,92,13,0),(244,97,102,-14,0),(250,93,98,-14,0),
            (293,109,112,12,0),(299,105,108,12,0),(347,113,116,0,0),
            (354,109,112,0,0),(370,108,112,0,8),(380,113,117,0,13),
            (424,107,112,0,21),(462,107,113,0,16),(471,102,109,0,10),
            (471,97,103,0,0),(459,96,101,0,0),(407,92,96,0,0),
            (380,96,100,0,0),(358,103,106,0,0),(323,103,106,0,0),
            (228,86,91,0,0),(151,75,85,0,0)]:
        offset = max(-6,min(5,(h-360)*.15-6))
        rows.append([(w*sin(a),offset+d*cos(a)+bulge*max(0,cos(a))**3,
                      h-800+s*tilt*sin(a)) for a in [i*pi/6 for i in range(12)]])
    sweep(rows, (0,2,3,4,6,7,8,10,13), True)
    finish("Armor_Legs_"+side, leg, "legs")

triangles = sum(len(m.polygons) for m in bpy.data.meshes)
assert triangles <= 3500, triangles
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_vertex_color="NONE", export_animations=False)
print(triangles, "triangles")
