"""blender --background --factory-startup --python prop_stall.py -- output.glb"""
import sys
from math import cos, sin, tau
from pathlib import Path

import bpy
import bmesh


def material(name, color, roughness):
    def linear(c):
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get("Principled BSDF").inputs
    rgba = tuple(linear(c / 255) for c in bytes.fromhex(color)) + (1,)
    inputs["Base Color"].default_value = rgba
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = 0
    mat.diffuse_color = rgba
    return mat


WOOD, DARK, RUST, SACK = range(4)
vertices, faces, colors = [], [], []


def face(indices, color):
    faces.append(indices)
    colors.append(color)


def loft(rings, sides, caps):
    """Join corresponding profile edges and close both ends."""
    previous = None
    for i, ring in enumerate(rings):
        current = list(range(len(vertices), len(vertices) + len(ring)))
        vertices.extend(ring)
        if previous is None:
            face(current[::-1], caps[0])
        else:
            for j in range(len(current)):
                face([previous[j-1], previous[j], current[j], current[j-1]], sides[i-1])
        previous = current
    face(previous, caps[1])


def timber(x, y, layers, angle=0):
    rings = []
    for z, a, b, bevel, color in layers:
        u, v = a - bevel, b - bevel
        outline = [(-u,-b), (u,-b), (a,-v), (a,v), (u,b), (-u,b), (-a,v), (-a,-v)]
        rings.append([(x + p*cos(angle) - q*sin(angle), y + p*sin(angle) + q*cos(angle), z)
                      for p, q in outline])
    loft(rings, [row[-1] for row in layers[1:]], (layers[0][-1], layers[-1][-1]))


def band(x, y, bottom, top, a, b, color, bevel, angle):

    timber(x, y, [(bottom, a, b, bevel, color), (top, a, b, bevel, color)], angle)


def slab(x, y, bottom, top, a, b, color, bevel):
    timber(x, y, [(bottom, a-bevel, b-bevel, bevel, color),
                  (bottom+bevel, a, b, bevel, color),
                  (top-bevel, a, b, bevel, color),
                  (top, a-bevel, b-bevel, bevel, color)])


def counter():
    # Continuous plank profile with recessed joints and a projecting sill.
    layers = [(-.7, 1.14, .382, .026, DARK), (-.68, 1.16, .402, .026, DARK),
              (-.585, 1.16, .402, .026, DARK), (-.57, 1.12, .366, .02, DARK)]
    for i in range(4):
        z = -.57 + i * .164
        layers.extend([(z+.012, 1.134, .38, .02, WOOD),
                       (z+.152, 1.134, .38, .02, WOOD),
                       (z+.164, 1.12, .366, .02, WOOD)])
    layers.extend([(.096, 1.18, .425, .02, DARK), (.115, 1.18, .425, .02, DARK),
                   (.126, 1.1999999, .432, .02, WOOD), (.179, 1.1999999, .432, .02, WOOD),
                   (.19, 1.189, .421, .02, WOOD)])
    timber(0, -.018, layers)
    for x in (-1.064, 1.064):
        slab(x, -.018, -.584, .099, .082, .419, DARK, .014)


def cloth():
    # Cross sections follow the lip and turn down against the front boards.
    sections = []
    for x, hem, depth in [(-.62,-.112,.004), (-.19,-.098,.006),
                          (.08,-.122,.002), (.34,-.153,0), (.59,-.128,.005)]:
        path = [(-.417,.187), (-.417,.198), (-.406,.209), (.409,.209),
                (.438,.197), (.45-depth,.174), (.45-depth,.106),
                (.396-depth,.073), (.394-depth,hem+.01), (.384-depth,hem),
                (.358,hem), (.357,.082), (.411,.118), (.412,.186)]
        sections.append([(x, y, z) for y, z in path])
    loft(sections, [RUST]*(len(sections)-1), (RUST, RUST))


def chest(x, y, base, a, b, h, angle):
    timber(x, y, [(base+z, a-d, b-d, .014, c) for z, d, c in [
        (-.004,.012,DARK), (.009,0,DARK), (.05,.01,DARK),
        (h*.63,.01,WOOD), (h*.66,.004,DARK), 
        (h*.74,0,WOOD), (h-.02,0,WOOD), (h,.02,WOOD)]], angle)
    for offset in (-a*.62, a*.62):
        band(x+offset*cos(angle), y+offset*sin(angle), base+.024, base+h+.012,
             .025, b+.01, DARK, .006, angle)
    band(x-b*sin(angle), y+b*cos(angle), base+h*.46, base+h*.8,
         .033, .021, SACK, .006, angle)


def vessel(x, y, count, profile, bag=False):
    rings = []
    for z, r, c in profile:
        ring = []
        for i in range(count):
            t = tau*i/count
            radius = r
            if bag:
                radius *= 1 + .055*sin(3*t+z*5) + (.13 if z > .59 else .025)*cos(5*t)
            ring.append((x + radius*cos(t) + (.12*(z-.3) if bag else 0),
                         y + radius*sin(t)*(.87 if bag else 1), z))
        rings.append(ring)
    loft(rings, [c for z,r,c in profile[1:]], (profile[0][-1], profile[-1][-1]))


def goods():
    chest(-.906, -.041, .19, .231, .222, .335, -.11)
    chest(-.325, -.128, .209, .207, .165, .248, .13)
    vessel(.864, -.058, 8, [(.186,.16,SACK), (.222,.221,SACK), (.342,.25,SACK),
        (.48,.198,SACK), (.565,.096,SACK), (.586,.062,SACK), (.596,.068,DARK),
        (.618,.064,DARK), (.625,.052,DARK), (.687,.111,SACK), (.7,.088,SACK),
        (.668,.046,SACK), (.659,.025,DARK)], True)
    for x, y, r, h in [(.152,-.143,.088,.373), (.37,-.079,.081,.302),
                       (.208,.108,.098,.228)]:
        vessel(x, y, 6, [(.206 + h*z, r*s, c) for z,s,c in [
            (0,.83,DARK), (.06,1,DARK), (.48,1,DARK), 
            (.69,.39,DARK),  (.85,.51,WOOD), (.93,.51,WOOD),
            (.94,.33,SACK), (1,.34,SACK)]])


bpy.ops.wm.read_factory_settings(use_empty=True)
counter()
cloth()
goods()
mesh = bpy.data.meshes.new("prop_stall")
mesh.from_pydata(vertices, [], faces)
for mat in [material("wood", "4A3F33", .86), material("wood_dark", "2E211A", .86),
            material("cloth_rust", "6B3A26", .9), material("sack", "8C7361", .9)]:
    mesh.materials.append(mat)
for polygon, color in zip(mesh.polygons, colors):
    polygon.material_index = color
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
bm.to_mesh(mesh)
bm.free()
mesh.update()
print("Triangles", len(mesh.loop_triangles))
assert len(mesh.loop_triangles) <= 1500
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
