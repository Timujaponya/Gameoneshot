"""blender --background --factory-startup --python gear_warden.py -- gear_warden.glb"""
import sys
from math import cos, sin, pi
from pathlib import Path

import bmesh
import bpy


output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)


def node(name, parent=None, position=(0, 0, 0), mesh=None):
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = position
    return ob


def material(zone, finish):
    name = f"mat_{zone}_{finish}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    inputs = m.node_tree.nodes["Principled BSDF"].inputs
    rgb, rough = {"iron": ("5A6066", .55), "rust": ("6B3A26", .9),
                  "leather": ("2E211A", .75)}[finish]
    linear = [((c / 255 + .055) / 1.055) ** 2.4 for c in bytes.fromhex(rgb)]
    inputs["Base Color"].default_value = (*linear, 1)
    inputs["Metallic"].default_value = .7 if finish == "iron" else 0
    inputs["Roughness"].default_value = rough
    return m


def plate(name, zone, parent, rings, bands=None, loop=False, arc=False):
    # Millimetres, X right, Y forward, Z up. Short steps cut the edge bevels.
    n = len(rings[0])
    verts = [(x/1000, y/1000, z/1000) for row in rings for x, y, z in row]
    faces, finishes = [], []
    for j in range(len(rings) if loop else len(rings)-1):
        a, b = j*n, (j+1)*n % len(verts)
        for i in range(n-1 if arc else n):
            k = (i+1) % n
            faces.append((a+i, a+k, b+k, b+i))
            finishes.append(bands(j, i) if bands else "iron")
    if not loop or arc:
        ends = [range(0, len(verts), n), range(n-1, len(verts), n)] if arc else [
            range(n), range(len(verts)-n, len(verts))]
        faces.extend(tuple(end) for end in ends)
        finishes.extend(["iron", "iron"])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    slots = list(dict.fromkeys(finishes))
    for key in slots:
        mesh.materials.append(material(zone, key))
    for poly, key in zip(mesh.polygons, finishes):
        poly.material_index = slots.index(key)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
    assert bm.calc_volume(signed=True) > 0 and min(f.calc_area() for f in bm.faces) > 1e-10
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    node(name, parent, mesh=mesh)


body = node("Body")
head = node("Head", body)
torso = node("Torso", body)

# A pitched face, deep eye channel and a flattened, chamfered crown.
half = [(0, 1), (.52, .89), (.84, .69), (1, .30), (1, -.36),
        (.73, -.82), (.36, -1), (0, -1)]
outline = half + [(-x, y) for x, y in half[-2:0:-1]]
helmet = []
for h, w, front, back, rake in [
        (1504, 105, 161, 99, -24), (1514, 119, 176, 112, -25),
        (1580, 145, 183, 149, -17), (1651, 157, 188, 165, -12),
        (1656, 157, 184, 166, -12), (1659, 157, 163, 167, -12),
        (1676, 157, 163, 167, -16), (1680, 158, 194, 168, -16),
        (1686, 161, 199, 169, -16), (1710, 161, 196, 169, -14),
        (1716, 158, 185, 166, -12), (1775, 147, 174, 161, -6),
        (1826, 120, 166, 132, 0), (1860, 73, 104, 88, 0),
        (1866, 52, 68, 64, 0)]:
    helmet.append([(x*w, y*(front if y > 0 else back), h+rake*max(y, 0)**6)
                   for x, y in outline])
plate("Armor_Head", "head", head, helmet,
      lambda j, i: "leather" if j == 5 and i in (0, 1, 12, 13) else "iron")

# A folded breastplate. The returns end on the flanks clear of the cape.
chest = []
for h, w, d, keel, drop in [
        (1070, 209, 147, 14, 18), (1076, 215, 154, 16, 18),
        (1100, 218, 156, 16, 19), (1106, 211, 147, 15, 19),
        (1165, 224, 160, 18, 26), (1172, 234, 171, 21, 26),
        (1195, 238, 175, 23, 28), (1200, 231, 165, 22, 28),
        (1210, 244, 184, 25, 32), (1320, 264, 194, 30, 49),
        (1384, 271, 178, 23, 40), (1436, 230, 136, 14, 35),
        (1442, 223, 139, 12, 35), (1442, 215, 131, 0, 35),
        (1380, 259, 164, 0, 40), (1290, 245, 174, 0, 36),
        (1160, 214, 149, 0, 22), (1070, 199, 136, 0, 18)]:
    chest.append([(w*sin(i*pi/8), d*cos(i*pi/8)+(keel if i == 0 else 0),
                   h-drop*max(0, cos(i*pi/8))**4) for i in range(-5, 6)])
plate("Armor_Torso", "torso", torso, chest,
      lambda j, i: "rust" if j == 6 else "iron", loop=True, arc=True)

for side, sign in (("L", -1), ("R", 1)):
    leg = node("Leg_"+side, body, (.135*sign, 0, .8))
    fore = node("Forearm_"+side)
    # Three overlapping steps in one continuous bell, with a hollow underside.
    bell = []
    for h, center, w, d in [
            (1290, 330, 155, 157), (1296, 330, 162, 165),
            (1320, 330, 161, 165), (1364, 325, 149, 153),
            (1367, 336, 163, 169), (1375, 341, 164, 175),
            (1394, 338, 164, 175), (1440, 323, 148, 153),
            (1445, 325, 166, 181), (1454, 325, 171, 187),
            (1482, 322, 171, 187), (1547, 303, 130, 145),
            (1575, 298, 90, 108), (1581, 298, 80, 97)]:
        bell.append([(sign*(center+w*sin(i*pi/6)), d*cos(i*pi/6)+9,
                      h-(center+w*sin(i*pi/6)-310)*.32) for i in range(12)])
    for h, center, w, d in [(1290, 321, 128, 140), (1420, 312, 119, 132),
                            (1490, 306, 84, 97)]:
        bell.insert(0, [(sign*(center+w*sin(i*pi/6)), d*cos(i*pi/6)+16,
                         h-(center+w*sin(i*pi/6)-310)*.32) for i in range(12)])
    # Lift the medial lip over the trapezius without raising the outer skirts.
    def arch(x, y, z):
        lift = min(1, max(0, (305-abs(x))/80)) * max(0, (1540-z)/215)
        return x, y, z+lift*146
    bell = [[arch(*p) for p in row] for row in bell]
    plate("Shoulder_"+side, "arms", body, bell,
          lambda j, i: "rust" if j in (6, 10) else "iron")

    cuff = []
    for h, w, d in [(24, 94, 97), (30, 101, 104), (51, 101, 104),
                    (58, 94, 97), (64, 92, 95), (94, 91, 94),
                    (183, 73, 77), (190, 78, 82), (211, 77, 81),
                    (217, 71, 75), (217, 64, 67), (150, 69, 73),
                    (80, 81, 85), (24, 79, 81)]:
        cuff.append([(w*sin(i*pi/5), h, -d*cos(i*pi/5)) for i in range(10)])
    plate("Armor_Arms_"+side, "arms", fore, cuff,
          lambda j, i: "rust" if j == 3 else "iron", loop=True)

    shin = []
    for h, w, d, ridge, peak in [
            (145, 80, 88, 8, 0), (151, 86, 94, 9, 0), (176, 87, 94, 10, 0),
            (182, 83, 91, 11, 0), (305, 110, 113, 14, 0),
            (351, 112, 117, 14, -13), (360, 118, 122, 18, -13),
            (376, 119, 123, 18, -13), (383, 112, 114, 12, -13),
            (394, 119, 127, 15, -12), (430, 121, 135, 13, 0),
            (466, 111, 118, 10, 33), (471, 106, 111, 7, 34),
            (471, 99, 104, 0, 34), (409, 94, 98, 0, 0),
            (357, 102, 105, 0, 0), (325, 102, 105, 0, 0),
            (225, 85, 91, 0, 0), (145, 73, 84, 0, 0)]:
        offset = -6 if h < 380 else 2
        shin.append([(w*sin(i*pi/6), offset+d*cos(i*pi/6)+(ridge if i == 0 else 0),
                      h-800+peak*max(0, cos(i*pi/6))**4) for i in range(12)])
    plate("Armor_Legs_"+side, "legs", leg, shin,
          lambda j, i: "rust" if j == 7 else "iron", loop=True)


count = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
assert count <= 5000, count
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_animations=False, export_lights=False, export_cameras=False)
print(count, "triangles")
