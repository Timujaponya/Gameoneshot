"""Blender --background --factory-startup --python prop_bedroll.py -- output.glb"""
import sys
import bpy
import bmesh


def material(name, rgb, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    color = [v / 255 for v in bytes.fromhex(rgb)]
    inputs["Base Color"].default_value = [
        c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in color
    ] + [1]
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = 0
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_bedroll"
mesh = bpy.data.meshes.new(name)
mesh.materials.append(material("mat_fur", "4A3F33", .9))
mesh.materials.append(material("mat_blanket", "6B3A26", .9))
mesh.materials.append(material("mat_leather", "2E211A", .75))
bm = bmesh.new()


def point(x, y, z):
    # Pattern dimensions in mm, head towards Blender +Y.
    return bm.verts.new((x / 1000, y / 1000, z / 1000))


def face(vertices, mat=0):
    bm.faces.new(vertices).material_index = mat


def strip(a, b, mat=0, closed=False):
    for i in range(0 if closed else 1, len(a)):
        face([a[i-1], a[i], b[i], b[i-1]], mat)


# Uneven loft, a lifted right toe and a turned hem across the chest.
rows = [
    (-633, -236, 205, [61, 72, 74, 69, 85, 119]),
    (-544, -259, 253, [70, 83, 79, 83, 77, 89]),
    (-352, -252, 262, [68, 79, 91, 80, 88, 65]),
    (-122, -267, 246, [76, 93, 81, 88, 74, 66]),
    (227, -256, 265, [66, 81, 78, 84, 77, 68]),
    (246, -266, 269, [90, 105, 99, 104, 97, 88]),
    (372, -264, 256, [92, 99, 105, 96, 102, 85]),
    (395, -249, 240, [71, 80, 84, 79, 84, 70]),
]
top = []
for j, (y, left, right, heights) in enumerate(rows):
    line = []
    for i, h in enumerate(heights):
        x = left + (right-left) * (0, .16, .39, .64, .85, 1)[i]
        dy = ([0, -19, -21, -15, 10, 68] if j == 0 else
              [-14, -10, 0, 13, 19, 24] if j >= 4 else
              [0, 12, 24, 7, -18, 0])
        line.append(point(x, y + dy[i], h))
    if top:
        strip(top[-1], line, 1)
    top.append(line)

edge = top[0] + [r[-1] for r in top[1:-1]] + top[-1][::-1] + [r[0] for r in top[-2:0:-1]]
seam, base = [], []
for v in edge:
    x, y, z = v.co * 1000
    dx = 13 if x > 200 else -13 if x < -200 else 0
    dy = -12 if y < -550 else 12 if y > 350 else 0
    seam.append(point(x+dx, y+dy, z-14))
    base.append(point(x+dx*.5, y+dy*.5, 39))
strip(edge, seam, 1, True)
strip(seam, base, 1, True)

# The bottom of the roll shares its outline with the hide.
profile = [(502,39), (474,68), (476,119), (507,160), (569,177),
           (631,162), (665,118), (661,69), (631,39)]
sections = []
for x, scale in [(-271,.73), (-244,1), (-192,.91), (-157,.91),
                 (0,1), (155,.91), (190,.91), (241,1), (266,.73)]:
    section = [point(x, 568+(y-568)*scale, 39+(z-39)*scale) for y,z in profile]
    if sections:
        strip(sections[-1], section, 2 if x in (-157,190) else 1)
    sections.append(section)
for side in (sections[0], sections[-1]):
    center = point(side[0].co.x*1000, 568, 89)
    for i in range(len(side)):
        face([center, side[i-1], side[i]], 1)

front = [s[0] for s in sections]
back = [s[-1] for s in sections]
neck = base[12:18][::-1]
face([neck[0], front[0], front[1]])
strip(neck[:3], front[1:4])
face([neck[2], front[3], front[4]])
face([neck[2], front[4], neck[3]])
face([neck[3], front[4], front[5]])
strip(neck[3:], front[5:8])
face([neck[-1], front[-2], front[-1]])

# Shaped pelt perimeter, with a sloping shoulder and a flat sole.
border = base[:13] + [front[-1]] + back[::-1] + [front[0]] + base[17:]
outline = [
    (-291,-702), (-212,-750), (-82,-719), (69,-739), (205,-708), (310,-721),
    (331,-548), (311,-369), (350,-147), (347,187), (325,245),
    (342,344), (311,413), (342,508), (324,672), (271,726), (206,705),
    (143,739), (12,713), (-121,750), (-196,718), (-243,738), (-322,672), (-339,526),
    (-314,398), (-346,365), (-324,254), (-341,201), (-350,-97),
    (-309,-339), (-345,-562)
]
assert len(outline) == len(border)
rim = [point(x, y, (16, 23, 13, 26, 19)[i%5]) for i,(x,y) in enumerate(outline)]
sole = [point(x*.976, y*.986, 0) for x,y in outline]
strip(border, rim, closed=True)
strip(rim, sole, closed=True)
face(sole)

bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method='BEAUTY')
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0 and len(bm.faces) <= 500
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=sys.argv[sys.argv.index("--")+1],
                          export_format='GLB', export_yup=True)
