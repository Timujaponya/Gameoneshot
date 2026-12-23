"""Camp chest. Cross sections use game depth and height in millimetres."""
import sys
from pathlib import Path

import bpy
import bmesh

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
name = "prop_camp_chest"
mesh = bpy.data.meshes.new(name)
obj = bpy.data.objects.new(name, mesh)
bpy.context.collection.objects.link(obj)
bm = bmesh.new()


def paint(label, rgb, roughness, metallic=0):
    mat = bpy.data.materials.new("mat_" + label)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes["Principled BSDF"].inputs
    linear = tuple(((c / 255 + .055) / 1.055) ** 2.4 for c in bytes.fromhex(rgb))
    inputs["Base Color"].default_value = (*linear, 1)
    inputs["Roughness"].default_value = roughness
    inputs["Metallic"].default_value = metallic
    mesh.materials.append(mat)
    return len(mesh.materials) - 1


wood = paint("wood", "8C7361", .9)
dark = paint("wood_dark", "4A3F33", .9)
iron = paint("iron", "5A6066", .55, .7)
leather = paint("leather", "2E211A", .75)


def vertex(x, depth, height):
    return bm.verts.new((x / 1000, -depth / 1000, height / 1000))


def face(points, material):
    bm.faces.new(points).material_index = material


# Each row runs from the sole up the front to the crown. The straps
# bridge the lid groove and stand proud of the wooden panels.
body = [(212, 0), (220, 9), (220, 67), (220, 274), (216, 282),
        (220, 294), (220, 355), (194, 401), (70, 450)]
strap = [(215, 0), (240, 18), (240, 67), (240, 274), (240, 282),
         (240, 294), (240, 359), (202, 409), (72, 460)]
end = [(204, 8), (212, 16), (212, 67), (212, 274), (208, 282),
       (212, 294), (212, 352), (187, 394), (68, 442)]
panels = [dark, dark, wood, dark, dark, dark, wood, wood, wood, wood,
          wood, wood, dark, dark, dark, wood, dark, dark]
corners = [iron, iron, wood, dark, dark, iron, iron, dark, dark, dark,
           iron, iron, dark, dark, wood, iron, iron, dark]
brackets = [iron, iron, wood, dark, dark, iron, wood, wood, wood, wood,
            wood, iron, dark, dark, wood, iron, iron, dark]


def join(a, b, colors, skip=()):
    for i, color in enumerate(colors):
        if i not in skip:
            j = (i + 1) % len(a)
            face([a[i], a[j], b[j], b[i]], color)


def side(sign):
    previous = None
    for x, section, colors in [(330, end, None), (320, body, corners),
                               (211, body, brackets), (201, strap, [leather]*18),
                               (151, strap, [leather]*18), (141, body, [leather]*18)]:
        ring = [vertex(sign*x, d, h) for d, h in section + [(-d, h) for d, h in reversed(section)]]
        if previous is None:
            for i, color in enumerate([iron, dark, wood, dark, dark, dark, wood, wood]):
                face([ring[i], ring[i+1], ring[-2-i], ring[-1-i]], color)
        else:
            join(previous, ring, colors)
        previous = ring
    return previous


left, right = side(-1), side(1)
join(left, right, panels, skip=range(2, 6))

# Replace the central front panel with a bevelled escutcheon and keyhole.
border = left[2:7] + right[2:7][::-1]
plate = [(-36, 188), (-61, 212), (-61, 281), (-38, 305), (-38, 335),
         (38, 335), (38, 305), (61, 281), (61, 212), (36, 188)]
hole = [(-14, 218), (-7, 243), (-17, 253), (-17, 266), (-8, 275),
        (8, 275), (17, 266), (17, 253), (7, 243), (14, 218)]
rim = [vertex(x, 223, h) for x, h in plate]
front = [vertex(x*.89, 236, 260 + (h-260)*.91) for x, h in plate]
key = [vertex(x, 236, h) for x, h in hole]
join(border, rim, [wood, wood, dark, dark, dark, dark, dark, wood, wood, wood],
     skip=(1, 7))
join(rim, front, [iron]*10, skip=(1, 7))
for i, j in [(1, 2), (8, 7)]:
    seam = vertex(61 if i == 8 else -61, 223, 274)
    face([border[i], rim[i], seam], wood)
    face([border[i], seam, rim[j], border[j]], dark)
    face([rim[i], seam, rim[j], front[j], front[i]], iron)
join(front, key, [iron]*10)
face(key, leather)

bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
bmesh.ops.triangulate(bm, faces=list(bm.faces))
assert len(bm.faces) <= 500 and all(e.is_contiguous for e in bm.edges)
assert bm.calc_volume(signed=True) > 0
bm.to_mesh(mesh)
bm.free()
mesh.update()
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                          export_yup=True, export_texcoords=False)
