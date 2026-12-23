"""Build the unlit campfire in metres, Blender Z up."""
import sys
from math import cos, sin, tau
from pathlib import Path

import bpy
from mathutils import Color, Vector

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, slots = [], [], []


def solid(rings, materials):
    """Join counterclockwise sections, with one material per band and cap."""
    n = len(rings[0])
    start = len(vertices)
    faces.append(tuple(reversed(range(start, start + n))))
    slots.append(materials[0])
    for j, ring in enumerate(rings):
        vertices.extend(ring)
        if j:
            base = start + (j - 1) * n
            for i in range(n):
                a, b = base + i, base + (i + 1) % n
                faces.append((a, b, b + n, a + n))
                slots.append(materials[j])
    faces.append(tuple(range(len(vertices) - n, len(vertices))))
    slots.append(materials[-1])


up = Vector((0, 0, 1))


def radial(angle):
    return Vector((cos(angle), sin(angle), 0))


# The ash slopes under the inner toes of the stones.
solid([[radial(i * tau / 16) * radius + up * z for i in range(16)]
       for radius, z in ((.263, .002), (.222, .026))], [3, 3, 3])
# Ground the centre without sharing a bottom plane with the stone feet.
bottom = faces.pop(0)
slots.pop(0)
centre = len(vertices)
vertices.append(Vector((0, 0, 0)))
for a, b in zip(bottom, bottom[1:] + bottom[:1]):
    faces.append((centre, a, b))
    slots.append(3)

for i, height in enumerate((.125, .103, .142, .116, .108, .137, .114, .129)):
    r = radial(i * tau / 8)
    t = up.cross(r)
    width = (1, .94, 1.04, .98, .95, 1.03, .97, 1.01)[i]
    skew = sin(i * 4 + 1)
    outline = ((.095, 0), (.041, .122), (-.054, .103), (-.103, .014),
               (-.048, -.101), (.052, -.115))
    rings = []
    for scale, z, shift in ((.91, 0, 0), (1, height * .68, 0), (.72, height, .016)):
        rings.append([r * (.330 + x * scale) + t * (y * width * scale + shift * skew)
                      + up * (z + shift * (x * 6 * skew + y * 4 * cos(i)))
                      for x, y in outline])
    solid(rings, [0] * 4)

# Lean the poles past one another, with the charred ends gathered at the top.
for i, height in enumerate((.251, .227, .266, .238, .258)):
    r = radial(i * tau / 5 + .23)
    t = up.cross(r)
    foot = r * (.184 + .009 * sin(i * 3)) + up * .043
    tip = -r * .022 + t * .049 + up * height
    axis = (tip - foot).normalized()
    u = axis.cross(t).normalized()
    v = axis.cross(u)
    rings = []
    for fraction, radius in ((0, .035), (.043, .043), (.58 + .08 * cos(i), .039), (1, .032)):
        ring = []
        for j in range(5):
            angle = j * tau / 5 + i * .7
            f = fraction + (.06 * sin(j * 4 + i) if .1 < fraction < .9 else 0)
            ring.append(foot.lerp(tip, f) + radius * (u * cos(angle) + v * sin(angle)))
        rings.append(ring)
    solid(rings, [2, 2, 2, 1, 1])

mesh = bpy.data.meshes.new("prop_campfire")
mesh.from_pydata(vertices, [], faces)
for name, rgb, roughness in (("stone", "55595A", .95), ("wood_burnt", "1E2124", .96),
                             ("wood", "4A3F33", .86), ("ash", "333B42", .98)):
    mat = bpy.data.materials.new("mat_" + name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    color = Color(tuple(c / 255 for c in bytes.fromhex(rgb))).from_srgb_to_scene_linear()
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = 0
    mesh.materials.append(mat)
for face, slot in zip(mesh.polygons, slots):
    face.material_index = slot
mesh.update()
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
