"""blender --background --factory-startup --python chr_wanderer.py -- output.glb"""
import bpy
import bmesh
import sys
from math import sin, cos, pi
from pathlib import Path

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
palette = {
    "cloth": ("333B42", .90), "leather": ("2E211A", .75),
    "iron": ("5A6066", .55), "skin": ("8C7361", .85), "rust": ("6B3A26", .90)
}


def material(zone, key):
    name = f"mat_{zone}_{key}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    if not m.use_nodes:
        m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF").inputs
    rgb, rough = palette[key]
    # All palette channels exceed the sRGB linear toe.
    color = [((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(rgb)]
    bs["Base Color"].default_value = (*color, 1)
    bs["Roughness"].default_value = rough
    bs["Metallic"].default_value = .7 if key == "iron" else 0
    return m


def node(name, parent=None, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None if name == "Body" else bpy.data.meshes.new(name))
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


body = node("Body")


class Part:
    def __init__(self, name, zone, parent=body, location=(0, 0, 0), arm=False):
        self.obj = node(name, parent, location)
        self.zone = zone
        self.arm = arm
        self.vertices, self.faces, self.keys = [], [], []

    def surface(self, rings, key, closed=True, caps=True):
        # Shared boundaries between material strips. Bevels are short profile steps.
        n = len(rings[0])
        start = len(self.vertices)
        for row in rings:
            self.vertices.extend(row)
        def face(indices, k):
            self.faces.append(indices)
            self.keys.append(k)
        for j in range(len(rings)-1):
            a = start + j*n
            for i in range(n if closed else n-1):
                b, c = a+i, a+(i+1)%n
                face((b, c, c+n, b+n), key if isinstance(key, str) else key[j])
        if caps:
            end = start + n*len(rings)
            face(tuple(reversed(range(start, start+n))), key if isinstance(key, str) else key[0])
            face(tuple(range(end-n, end)), key if isinstance(key, str) else key[-1])

    def loft(self, key, rows, n=12, shape=None):
        # Millimetres, (height, half width, depth radius, optional forward and side offsets).
        rings = []
        for j, row in enumerate(rows):
            z, w, d, y, x = (*row, 0, 0)[:5]
            ring = []
            for i in range(n):
                t = 2*pi*i/n
                p = (x+w*sin(t), y+d*cos(t), z)
                ring.append(shape(*p, t, j) if shape else p)
            rings.append(ring)
        self.surface(rings, key)

    def finish(self):
        mesh = self.obj.data
        points = [(x, z, -y) if self.arm else (x, y, z) for x, y, z in self.vertices]
        mesh.from_pydata([tuple(v*.001 for v in p) for p in points], [], self.faces)
        slots = list(dict.fromkeys(self.keys))
        for key in slots:
            mesh.materials.append(material(self.zone, key))
        for poly, key in zip(mesh.polygons, self.keys):
            poly.material_index = slots.index(key)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        assert all(f.calc_area() > 1e-10 for f in bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()


cloth, leather, iron, skin, rust = palette
torso = Part("Torso", "torso")
torso.loft([cloth]*4 + [leather]*4 + [cloth]*6, [
    (790,125,87),(826,193,112),(863,217,130),(945,188,121),
    (961,182,119),(965,194,130),(972,196,132),(1032,192,130),(1037,180,119),
    (1110,190,128),(1280,232,158),(1380,248,133),(1440,195,104),
    (1480,99,86),(1555,78,72)], 16)
# Chamfered buckle and inset tongue.
torso.loft(iron, [(971,42,9,134),(976,49,14,134),(1024,49,14,134),(1029,42,9,134)],8)
torso.loft(leather, [(985,31,6,146),(1015,31,6,146)],8)
plate = Part("Armor_Torso","torso",torso.obj)


def breast(x,y,z,t,j):
    front = max(0,cos(t))
    return x, y+front**12*22, z-front**5*(32 if j < 5 else 57)


plate.loft(iron, [(1076,192,137),(1081,204,146),(1096,205,147),
    (1103,199,141),(1175,216,154),(1210,224,162),(1320,246,174),
    (1380,244,157),(1443,192,128),(1448,184,121)],16,breast)
# Folded mantle gathers into a pointed front cowl.
cape = Part("Cape","torso")
cape.loft(rust, [(1400,216,153),(1415,242,168),(1467,211,153),
    (1490,169,142),(1527,154,136),(1534,144,128)],16,
    lambda x,y,z,t,j:(x,y+max(0,cos(t))**6*52,
                       z-max(0,cos(t))**4*(110-15*j)+x*.055))
# Double-sided pleated cloth with a turned hem and an uneven lower edge.
rows = []
for j,(z,w,back) in enumerate([(668,349,338),(679,347,337),(976,313,264),
                              (1260,278,220),(1419,236,182),(1478,154,120)]):
    row = []
    for i in range(17):
        u = (i-8)/8
        fold = (1-abs(i%4-2))*(21-2*j)
        row.append((w*u-12*(5-j), -back+u*u*66+fold,
                    z+((71*u*u+41*u+fold) if j<2 else 0)))
    rows.append(row + [(x,y+9,h) for x,y,h in reversed(row)])
cape.surface(rows,rust)

head = Part("Head","head")
head.loft(skin, [(1540,42,45,54),(1568,70,71,49),(1640,96,91,40),
                 (1693,95,92,39),(1745,87,80,31),(1770,66,54,24)])
# Hood runs from the nape over the crown and turns back inside the opening.
hood = []
for y,w,h,mid in [(-154,41,51,1690),(-121,111,125,1685),(-48,143,164,1686),
                  (35,141,159,1685),(98,124,142,1681),(115,116,135,1681),
                  (116,96,114,1678),(95,90,108,1675),(22,82,99,1670)]:
    ring = []
    for i in range(16):
        a = i*pi/8
        ring.append((w*sin(a),y+(33*cos(a) if y>0 else 0),mid+h*cos(a)))
    hood.append(ring)
head.surface(hood,cloth)
head.loft(skin,[(1619,16,13,133),(1631,19,19,135),(1678,8,7,126)],8)
head.loft(leather,[(1540,31,23,91),(1572,63,30,92),(1597,66,19,102)],10)
for s in (-1,1):
    head.loft(leather,[(1658,26,8,122,s*40),(1666,32,10,121,s*40),
                       (1676,27,7,122,s*40)],8,
              lambda x,y,z,t,j:(x,y-(abs(x)-40)*.42,z+(abs(x)-40)*.19))
helm = Part("Armor_Head","head",head.obj)
# Iron brow guard follows the arch over the exposed face.
arch = []
for i in range(-5,6):
    a = i*pi/14
    arch.append([(w*sin(a),y+33*cos(a),1678+h*cos(a))
                 for w,h,y in [(90,104,95),(89,103,121),(94,108,126),
                               (108,120,126),(111,123,119),(109,122,95)]])
helm.surface(arch,iron)
for p in (head,helm,torso,plate,cape):
    p.finish()

for side, s in (("L",-1),("R",1)):
    shoulder = Part("Shoulder_"+side,"arms")
    def slope(x,y,z,t,j):
        return x,y,z-(s*x-306)*.24
    shoulder.loft(iron,[(1338,123,133,0,s*311),(1344,131,141,0,s*311),
        (1362,131,142,0,s*311),(1368,122,135,0,s*311),
        (1408,122,136,0,s*306),(1414,141,152,0,s*302),
        (1432,140,152,0,s*302),(1493,94,119,0,s*291),
        (1510,61,73,0,s*286)],12,slope)
    upper = Part("UpperArm_"+side,"arms",None,arm=True)
    upper.loft([cloth]*6+[leather]*2+[cloth]*2,[
        (0,52,52),(28,81,80),(94,91,88),(166,79,80),(201,83,84),
        (215,75,77),(247,69,72),(250,74,76),(282,72,74),
        (306,69,68),(340,54,56)])
    fore = Part("Forearm_"+side,"arms",None,arm=True)
    fore.loft([cloth]*4+[leather]*3+[skin]*4,[
        (0,55,56),(28,70,72),(80,72,76),(149,60,64),
        (211,49,52),(215,56,59),(239,55,58),(244,44,47),
        (260,48,54),(283,54,60),(325,52,57),(340,39,45)],10)
    fore.loft(skin,[(261,12,18,-23,-s*38),(277,22,31,-24,-s*41),
                    (310,18,25,-32,-s*38),(317,11,17,-33,-s*36)],8)
    brace = Part("Armor_Arms_"+side,"arms",fore.obj,arm=True)
    brace.loft(iron,[(33,76,78),(39,85,88),(56,85,88),(62,80,84),
                     (177,64,68),(186,68,72),(199,67,71),(204,60,64)],10)
    leg = Part("Leg_"+side,"legs",body,(s*.135,0,.8))
    def hip(x,y,z,t,j):
        return x,y,z-800
    leg.loft([leather]*11+[cloth]*8,[
        (0,67,93,16),(7,74,98,18),(26,74,104,24),(32,72,105,26),
        (74,73,105,28),(97,69,93,18),(141,62,69),(228,76,81,-6),
        (320,86,89,-6),(327,93,96,-6),(357,93,96,-6),(363,81,84,-6),
        (382,84,88),(406,79,82),(459,86,91,5),(522,95,98),
        (627,107,111),(737,112,118),(811,109,110),(852,78,81)],12,hip)
    greave = Part("Armor_Legs_"+side,"legs",leg.obj)
    # Open back, folded edges and a central ridge over the tibia.
    shin = []
    for z,w,d,peak in [(134,69,81,0),(142,75,88,0),(319,98,106,0),
                       (368,98,103,0),(383,105,118,0),(436,102,125,5),
                       (464,91,108,29),(469,85,103,29)]:
        row = []
        for i in range(-4,5):
            a = i*pi/8
            row.append((w*sin(a),d*cos(a)+(10 if i==0 else 0),z-800+peak*cos(a)))
        shin.append(row+[(x*.92,y*.91,h) for x,y,h in reversed(row)])
    greave.surface(shin,iron)
    for p in (shoulder,upper,fore,brace,leg,greave):
        p.finish()

objects = list(bpy.context.scene.objects)
triangles = sum(len(o.data.polygons) for o in objects if o.type == "MESH")
assert len(objects) == 18 and triangles <= 8000, (len(objects),triangles)
bpy.ops.export_scene.gltf(filepath=str(output),export_format="GLB",export_yup=True,
                          export_animations=False,export_cameras=False,export_lights=False)
print("Exported", triangles, "triangles", output)
