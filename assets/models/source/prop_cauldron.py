"""Generate prop_cauldron.glb with Blender 5.3 in background mode."""
import sys
from math import cos, sin, pi, tau, sqrt
from pathlib import Path

import bpy


output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, slots = [], [], []
IRON, DARK, WOOD, LIQUID = range(4)


def shell(rows, bands, bottom, top):
    """Connect counterclockwise sections along a part's local axis."""
    n = len(rows[0])
    start = len(vertices)
    for row in rows:
        vertices.extend(row)
    faces.append(tuple(reversed(range(start, start + n))))
    slots.append(bottom)
    for material in bands:
        for i in range(n):
            a, b = start + i, start + (i + 1) % n
            faces.append((a, b, b + n, a + n))
            slots.append(material)
        start += n
    faces.append(tuple(range(start, start + n)))
    slots.append(top)


# Radius, height, material of the strip leading to this ring.
# Return down the inner lip to a shallow meniscus and a shared liquid cap.
profile = [
    (.20, -.225, DARK), (.315, -.18, DARK), (.418, -.085, DARK),
    (.481, .045, DARK), (.50, .19, DARK), (.482, .315, DARK),
    (.438, .414, DARK), (.381, .493, DARK), (.38, .536, DARK),
    (.431, .55, IRON), (.452, .572, IRON), (.452, .625, IRON),
    (.429, .65, IRON), (.358, .65, IRON), (.34, .631, IRON),
    (.34, .581, DARK), (.321, .575, LIQUID),
]
angles = [tau * i / 16 for i in range(16)]
shell([[(r*cos(a), r*sin(a), z) for a in angles] for r, z, _ in profile],
      [m for _, _, m in profile[1:]], DARK, LIQUID)

# Two feet frame the firewood on the +Y side. Flare the toes outwards.
legs = [
    (.412, -.65, .071), (.412, -.631, .083), (.405, -.58, .078),
    (.39, -.551, .053), (.354, -.312, .049), (.343, -.213, .076),
    (.328, -.09, .077),
]
for a in (pi/6, 5*pi/6, 3*pi/2):
    rows = []
    for d, z, r in legs:
        rows.append([(d*cos(a) + r*cos(a+i*tau/6),
                      d*sin(a) + r*sin(a+i*tau/6), z) for i in range(6)])
    shell(rows, [IRON, IRON, IRON, DARK, DARK, IRON], DARK, IRON)

# Octagonal logs rest on flats. Seat the upper log on both sloping sides.
def log(x, z, back, front, h, phase=pi/8):
    rows = []
    for y, size in ((back, h-.014), (back+.014, h),
                    (front-.014, h), (front, h-.014)):
        radius = size / cos(pi/8)
        rows.append([(x + radius*cos(phase+i*pi/4), y,
                      z - radius*sin(phase+i*pi/4)) for i in range(8)])
    shell(rows, [WOOD]*3, WOOD, WOOD)


log(-.105, -.56, -.27, .427, .09)
log(.105, -.56, -.285, .369, .09)
log(0, -.56 + (.09 + .08/cos(pi/8))*sqrt(2) - .105, -.251, .455, .08, 0)

mesh = bpy.data.meshes.new("prop_cauldron")
mesh.from_pydata(vertices, [], faces)
mesh.update()
obj = bpy.data.objects.new(mesh.name, mesh)
bpy.context.scene.collection.objects.link(obj)


def linear(c):
    c /= 255
    return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


for name, color, metal, rough in [
    ("mat_iron", "5A6066", .7, .55),
    ("mat_iron_dark", "1E2124", .7, .55),
    ("mat_wood", "4A3F33", 0, .9),
    ("mat_liquid", "3E4634", 0, .58),
]:
    mat = bpy.data.materials.new(name)
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    inputs["Base Color"].default_value = (*map(linear, bytes.fromhex(color)), 1)
    inputs["Metallic"].default_value = metal
    inputs["Roughness"].default_value = rough
    mesh.materials.append(mat)
for face, slot in zip(mesh.polygons, slots, strict=True):
    face.material_index = slot

bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_yup=True)
