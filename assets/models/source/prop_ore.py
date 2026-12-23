"""blender --background --factory-startup --python prop_ore.py -- prop_ore.glb"""
import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector


def material(name, color, roughness, metallic):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    rgb = [v / 255 for v in bytes.fromhex(color)]
    inputs["Base Color"].default_value = [
        c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
        for c in rgb
    ] + [1]
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    return mat


def build():
    # Front foot to rear foot, in mm. Each row crosses both seams.
    rows = [
        [(-68,42,0), (-41,52,0), (-28,55,0), (23,56,0), (30,54,0), (68,36,0)],
        [(-89,48,29), (-49,69,23), (-25,72,31), (14,67,39), (30,65,36), (98,26,25)],
        [(-76,34,66), (-21,56,74), (6,54,69), (27,49,63), (37,46,59), (84,22,53)],
        [(-59,9,85), (-33,29,94), (-9,25,99), (35,14,84), (57,7,75), (77,-3,59)],
        [(-70,-24,73), (-10,-15,106), (9,-19,102), (29,-26,93), (45,-32,84), (62,-41,62)],
        [(-84,-39,42), (2,-62,54), (11,-64,52), (32,-60,49), (37,-58,46), (72,-43,28)],
        [(-68,-30,0), (-9,-56,0), (6,-55,0), (35,-48,0), (45,-44,0), (68,-27,0)],
    ]
    verts = [Vector(p) for row in rows for p in row]
    faces = []
    ores = []

    def face(indices, ore=False):
        if ore:
            ores.append(len(faces))
        faces.append(indices)

    # Replace two patches with tapered, oblique outcrops, sharing their rims.
    tips = {(2, 1): Vector((-6, 12, 22)), (3, 3): Vector((6, -2, 16))}
    for i in range(6):
        for j in range(5):
            a = i * 6 + j
            rim = [a, a + 6, a + 7, a + 1]
            if (i, j) in tips:
                center = sum((verts[k] for k in rim), Vector()) / 4
                cap = []
                for k in rim:
                    cap.append(len(verts))
                    verts.append(center.lerp(verts[k], .59) + tips[i, j])
                for k in range(4):
                    face([rim[k-1], rim[k], cap[k], cap[k-1]], True)
                rim = cap
            face(rim, j in (1, 3))

    for side, point in [(0, (-102, -5, 35)), (5, (97, -15, 29))]:
        center = len(verts)
        verts.append(Vector(point))
        edge = list(range(side, 42, 6))
        if side == 0:
            edge.reverse()
        for k in range(7):
            face([edge[k-1], edge[k], center])
    face([*range(6), *range(41, 35, -1)])

    mesh = bpy.data.meshes.new("prop_ore")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material("mat_stone_dark", "333B42", .95, 0))
    mesh.materials.append(material("mat_ore", "6B3A26", .55, .7))
    for index in ores:
        mesh.polygons[index].material_index = 1
    obj = bpy.data.objects.new("prop_ore", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bevel = obj.modifiers.new("Chamfer", "BEVEL")
    bevel.width = 1.25
    bevel.segments = 1
    bevel.limit_method = 'ANGLE'
    bevel.angle_limit = radians(36)
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    bpy.ops.object.modifier_apply(modifier=obj.modifiers.new("Facets", "TRIANGULATE").name)

    points = [v.co for v in obj.data.vertices]
    low = Vector(map(min, zip(*points)))
    high = Vector(map(max, zip(*points)))
    origin = (low + high) / 2
    origin.z = low.z
    for p in points:
        p[:] = (p - origin) * (.2 / max(high - low))
    obj.data.update()


if __name__ == "__main__":
    output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                              export_yup=True, use_selection=True)
