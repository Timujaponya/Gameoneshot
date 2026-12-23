"""blender --background --factory-startup --python prop_palisade.py -- output.glb"""
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Color


def material(name, rgb, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    color = Color([v / 255 for v in bytes.fromhex(rgb)]).from_srgb_to_scene_linear()
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = 0
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_palisade"
mesh = bpy.data.meshes.new(name)
mesh.materials.append(material("mat_wood", "4A3F33", .88))
mesh.materials.append(material("mat_wood_dark", "2E211A", .91))
mesh.materials.append(material("mat_rope", "8C7361", .9))
bm = bmesh.new()


def face(vertices, slot):
    bm.faces.new(vertices).material_index = slot


def bridge(a, b, slot, skip=()):
    for i in range(len(a)):
        if i not in skip:
            face((a[i-1], a[i], b[i], b[i-1]), slot)


# Blender Y runs along the wall. Neighbours share the two edges at each
# seam, including the ridge between their carved tips and the base seam.
heights = (1.10, 1.16, 1.04, 1.13, 1.08, 1.20, 1.12, 1.06, 1.15,
           1.09, 1.18, 1.03, 1.11, 1.16, 1.07, 1.12, 1.19, 1.05)
cuts = (0, 9, -7, 5, -13, 4, 15, -8, 3, -11, 8, -4, 12, -6, 7, -12, 5, -5, 0)
edges = [i / 3 - 3 + offset / 1000 for i, offset in enumerate(cuts)]
seams = []
for i, y in enumerate(edges):
    shoulder = min(heights[i-1], heights[i % 18]) - .25
    # A slight rake on the end planes prevents coincident caps when tiled.
    inset = .003 if i == 0 else (-.003 if i == 18 else 0)
    seams.append([(bm.verts.new((-.12, y, z)), bm.verts.new((.015, y + inset, z)))
                  for z in (-1.2, shoulder)])

for i, height in enumerate(heights):
    left, right = edges[i:i+2]
    back = (-.19, -.2, -.183, -.197, -.192)[i % 5]
    front = (.097, .088, .1, .092)[i % 4]
    rings = []
    for level in range(2):
        a, b = seams[i][level]
        d, c = seams[i+1][level]
        def corner(x, y, cut):
            return bm.verts.new((x, y, height - cut if level else -1.2))
        rings.append([a, b, corner(front, left+.068, .29),
                      corner(front-.009, right-.077, .24), c, d,
                      corner(back, right-.08, .31), corner(back+.012, left+.07, .26)])
    base, rim = rings
    face(base[::-1], 0)
    bridge(base, rim, 0, ([1] if i else []) + ([5] if i < 17 else []))
    tip = bm.verts.new((-.05 + (.021, -.024, .008)[i % 3],
                        (left+right)/2 + (-.026, .017, -.012, .031)[i % 4], height))
    for j in range(8):
        face((rim[j-1], rim[j], tip), 0)


def prism(profile, ends, slot):
    rings = [[bm.verts.new((x, end(x, z), z)) for x, z in profile] for end in ends]
    face(rings[0], slot)
    face(rings[1][::-1], slot)
    bridge(*rings, slot)


for h in (-.63, .42):
    rail = [(.055, -.077), (.074, -.1), (.145, -.1), (.17, -.076),
            (.17, .076), (.145, .1), (.074, .1), (.055, .077)]
    prism([(x, h+z) for x, z in rail], (lambda x,z: -2.995, lambda x,z: 2.995), 1)
    wrap = [(-.01, -.09), (.066, -.132), (.154, -.132), (.2, -.085),
            (.2, .085), (.154, .132), (.066, .132), (-.01, .09)]
    for k, i in enumerate((1, 6, 11, 16)):
        center = (edges[i] + edges[i+1]) / 2
        for side in (-1, 1):
            def band(x, z):
                return center + side*.04 + (z-h)*(.18*(-1)**k + side*.055)
            prism([(x, h+z) for x, z in wrap],
                  (lambda x,z: band(x,z)-.029, lambda x,z: band(x,z)+.029), 2)

assert all(e.is_manifold for e in bm.edges)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
assert len(bm.faces) <= 1000
bm.to_mesh(mesh)
bm.free()
mesh.update()
obj = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(obj)
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True,
                          export_cameras=False, export_lights=False)
