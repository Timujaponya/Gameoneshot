"""Shared shapes for the models Claude builds (docs/ART_GUIDE.md).

Everything is given in game axes: right +X, up +Y, forward -Z, metres.
Run a group script with Blender's Python: python claude_town.py [model ...]
"""
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[1]

# name: (sRGB, roughness, metallic)
PAINT = {
    "charcoal": ("1E2124", .95, 0), "shadow": ("333B42", .9, 0), "stone": ("55595A", .95, 0),
    "stone_light": ("6B7070", .95, 0), "stone_dark": ("3C4042", .95, 0), "moss": ("3E4634", .95, 0),
    "leaf": ("5A6440", .9, 0), "straw": ("9A8450", .9, 0), "earth": ("4A3F33", .95, 0),
    "soil": ("2E241C", .95, 0), "leather": ("2E211A", .75, 0), "hide": ("5C432F", .8, 0),
    "wood": ("6E5038", .9, 0), "wood_dark": ("46332A", .9, 0), "wood_light": ("8F7150", .9, 0),
    "steel": ("9AA3AA", .35, .7), "iron": ("5A6066", .55, .7), "iron_dark": ("383D42", .6, .7),
    "rust": ("6B3A26", .85, 0), "cloth": ("7B7263", .9, 0), "canvas": ("8C7F68", .9, 0),
    "skin": ("8C7361", .8, 0), "bone": ("A69C82", .85, 0), "gold": ("C9A24A", .45, .7),
    "red": ("7A2420", .9, 0), "blue": ("3A4A66", .9, 0), "amber": ("E08A3C", .6, 0),
    "paper": ("B8A98A", .95, 0), "snow": ("D5D9DA", .9, 0), "frost": ("A9AEB0", .85, 0),
    "ice": ("7E93A3", .2, 0), "ash": ("4B4545", .95, 0), "char": ("191513", .95, 0),
    "essence": ("6B4A8C", .4, 0), "glow": ("9F7BD0", .4, 0), "fur": ("6B5C4C", .95, 0),
}


# Set while the far twin of a stamped part is built: no bevels, fewer sides, no trinkets.
FAR = [False]


def spin(rot):
    """Godot's Euler order: Y, then X, then Z."""
    x, y, z = rot
    return Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, "Z")


def noise(*key):
    """Repeatable value in -1..1."""
    value = math.sin(sum(k * f for k, f in zip(key, (12.9898, 78.233, 37.719, 4.581)))) * 43758.5453
    return (value - math.floor(value)) * 2 - 1


class Node:
    def __init__(self, name, parent, pivot):
        self.name, self.parent, self.pivot = name, parent, pivot
        self.verts, self.faces, self.paints, self.mats = [], [], [], []
        # Faces looking this way are dropped on save; with hide_until, only among the first so many.
        self.hidden, self.hide_until = [], 0

    def add(self, verts, faces, mat, at=(0, 0, 0), rot=(0, 0, 0), rough=0.0):
        """rough moves every corner a little; equal corners move together."""
        turn, at, first = spin(rot), Vector(at), len(self.verts)
        for v in verts:
            p = turn @ Vector(v) + at
            if rough:
                k = [round(c, 3) for c in p]
                p += Vector((noise(*k, 1), noise(*k, 2), noise(*k, 3))) * rough
            self.verts.append(p)
        if mat not in self.mats:
            self.mats.append(mat)
        for f in faces:
            self.faces.append([first + i for i in f])
            self.paints.append(self.mats.index(mat))
        return self

    def _solid(self, bm, mat, at, rot, rough, bevel):
        if bevel and not FAR[0]:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=.5)
        bm.verts.index_update()
        self.add([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], mat, at, rot, rough)
        bm.free()
        return self

    def box(self, size, at, mat, rot=(0, 0, 0), bevel=0.0, top=(1, 1), rough=0.0, shift=(0, 0)):
        """top scales the upper face, shift slides it."""
        if FAR[0] and sorted(size)[1] < .1:
            return self
        bm = bmesh.new()
        x, y, z = (s / 2 for s in size)
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        low = [bm.verts.new((a * x, -y, b * z)) for a, b in ring]
        high = [bm.verts.new((a * x * top[0] + shift[0], y, b * z * top[1] + shift[1])) for a, b in ring]
        bm.faces.new(low)
        bm.faces.new(high[::-1])
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((low[j], low[i], high[i], high[j]))
        return self._solid(bm, mat, at, rot, rough, bevel)

    def lathe(self, profile, at, mat, sides=8, rot=(0, 0, 0), squash=1.0, rough=0.0, phase=.5):
        """profile: (radius, y) from bottom to top. Zero radius closes to a point."""
        if FAR[0]:
            sides = min(sides, 6)
            if max(r for r, _ in profile) < .08:
                return self
        verts, faces, rings = [], [], []
        for r, y in profile:
            if r <= 1e-5:
                rings.append([len(verts)])
                verts.append((0, y, 0))
            else:
                rings.append(list(range(len(verts), len(verts) + sides)))
                verts += [(r * math.sin((i + phase) * math.tau / sides), y,
                           r * squash * math.cos((i + phase) * math.tau / sides)) for i in range(sides)]
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                face = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
                face = list(dict.fromkeys(face))
                if len(face) > 2:
                    faces.append(face)
        if len(rings[0]) > 1:
            faces.append(rings[0][::-1])
        if len(rings[-1]) > 1:
            faces.append(rings[-1])
        return self.add(verts, faces, mat, at, rot, rough)

    def cyl(self, r0, r1, height, at, mat, rot=(0, 0, 0), sides=8, rough=0.0, chamfer=0.0):
        h = height / 2
        if chamfer:
            line = [(r0 - chamfer, -h), (r0, -h + chamfer), (r1, h - chamfer), (r1 - chamfer, h)]
        else:
            line = [(r0, -h), (r1, h)]
        return self.lathe(line, at, mat, sides, rot, 1.0, rough)

    def tube(self, points, radii, mat, sides=6, rough=0.0, flat=1.0):
        """Closed tube through points. A zero radius closes to a point. flat squashes it along its side axis."""
        points = [Vector(p) for p in points]
        if FAR[0]:
            sides = 3
        if not hasattr(radii, "__len__"):
            radii = [radii] * len(points)
        verts, faces, rings, side = [], [], [], None
        for i, p in enumerate(points):
            along = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            if side is None:
                side = along.cross(Vector((0, 1, 0) if abs(along.y) < .9 else (0, 0, 1))).normalized()
            side = (side - along * side.dot(along)).normalized()
            up = side.cross(along)
            if radii[i] <= 1e-5:
                rings.append([len(verts)])
                verts.append(p)
                continue
            rings.append(list(range(len(verts), len(verts) + sides)))
            for k in range(sides):
                a = (k + .5) * math.tau / sides
                verts.append(p + (side * math.cos(a) * flat + up * math.sin(a)) * radii[i])
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                face = list(dict.fromkeys([a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]))
                if len(face) > 2:
                    faces.append(face)
        if len(rings[0]) > 1:
            faces.append(rings[0][::-1])
        if len(rings[-1]) > 1:
            faces.append(rings[-1])
        return self.add(verts, faces, mat, rough=rough)

    def rod(self, a, b, r0, mat, r1=None, sides=6):
        return self.tube([a, b], [r0, r0 if r1 is None else r1], mat, sides)

    def ball(self, size, at, mat, rot=(0, 0, 0), detail=1, rough=0.0):
        bm = bmesh.new()
        detail = 1 if FAR[0] else detail
        bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=.5)
        for v in bm.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        return self._solid(bm, mat, at, rot, rough, 0)

    def slab(self, outline, depth, at, mat, rot=(0, 0, 0), bevel=0.0, rough=0.0):
        """Outline in the XY plane, extruded along Z."""
        bm = bmesh.new()
        front = [bm.verts.new((x, y, -depth / 2)) for x, y in outline]
        back = [bm.verts.new((x, y, depth / 2)) for x, y in outline]
        bm.faces.new(front)
        bm.faces.new(back[::-1])
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            bm.faces.new((front[j], front[i], back[i], back[j]))
        return self._solid(bm, mat, at, rot, rough, bevel)

    def shard(self, height, radius, at, mat, rot=(0, 0, 0), sides=5, tip=.3):
        """Crystal: standing prism with an off-centre point."""
        return self.lathe([(radius * .75, 0), (radius, height * (1 - tip) * .5), (radius * .9, height * (1 - tip)),
                           (0, height)], at, mat, sides, rot, .85)

    def sheet(self, rows, mat, thick=.02):
        """Cloth through a grid of points, closed with a back side."""
        rows = [[Vector(p) for p in row] for row in rows]
        n, m = len(rows), len(rows[0])
        normal = lambda i, k: (rows[min(i + 1, n - 1)][k] - rows[max(i - 1, 0)][k]).cross(
            rows[i][min(k + 1, m - 1)] - rows[i][max(k - 1, 0)]).normalized()
        verts = [p for row in rows for p in row] + [rows[i][k] - normal(i, k) * thick for i in range(n) for k in range(m)]
        at, faces = lambda i, k, s: s * n * m + i * m + k, []
        for i in range(n - 1):
            for k in range(m - 1):
                faces.append([at(i, k, 0), at(i, k + 1, 0), at(i + 1, k + 1, 0), at(i + 1, k, 0)])
                faces.append([at(i, k, 1), at(i + 1, k, 1), at(i + 1, k + 1, 1), at(i, k + 1, 1)])
        edge = [(0, k) for k in range(m)] + [(i, m - 1) for i in range(1, n)] + \
               [(n - 1, k) for k in range(m - 2, -1, -1)] + [(i, 0) for i in range(n - 2, 0, -1)]
        for a, b in zip(edge, edge[1:] + edge[:1]):
            faces.append([at(*b, 0), at(*a, 0), at(*a, 1), at(*b, 1)])
        return self.add(verts, faces, mat)


class Model:
    def __init__(self, name):
        self.name, self.nodes, self.paint = name, [], {}

    def node(self, name=None, parent=None, pivot=(0, 0, 0)):
        """pivot is in the model's axes, not the parent's; so are the shapes added to the node."""
        made = Node(name or self.name, parent, pivot)
        self.nodes.append(made)
        return made

    def color(self, mat, srgb, rough=.9, metal=0):
        """A material only this model uses."""
        self.paint[mat] = (srgb, rough, metal)
        return mat

    def _material(self, name):
        srgb, rough, metal = self.paint.get(name) or PAINT[name]
        made = bpy.data.materials.new("mat_" + name)
        made.use_nodes = True
        made.use_backface_culling = True
        slots = made.node_tree.nodes["Principled BSDF"].inputs
        parts = [c / 255 for c in bytes.fromhex(srgb)]
        slots["Base Color"].default_value = (*[c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4 for c in parts], 1)
        slots["Roughness"].default_value = rough
        slots["Metallic"].default_value = metal
        return made

    def save(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        made, mats, count = {}, {}, 0
        low, high = Vector((1e9,) * 3), Vector((-1e9,) * 3)
        for node in self.nodes:
            mesh = None
            if node.faces:
                mesh = bpy.data.meshes.new(node.name)
                pivot = Vector(node.pivot)
                local = [v - pivot for v in node.verts]
                mesh.from_pydata([(v.x, -v.z, v.y) for v in local], [], node.faces)
                for mat in node.mats:
                    mats.setdefault(mat, None)
                    mats[mat] = mats[mat] or self._material(mat)
                    mesh.materials.append(mats[mat])
                mesh.polygons.foreach_set("material_index", node.paints)
                bm = bmesh.new()
                bm.from_mesh(mesh)
                # A lone face has no inside to turn away from; it keeps the order it was given.
                bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if any(len(e.link_faces) > 1 for e in f.edges)])
                # Hidden faces go only now: on an open sheet the call above could turn the rest inside out.
                bm.faces.ensure_lookup_table()
                hidden = [f for f in bm.faces if f.index < (node.hide_until or 1e9) and any(
                    f.normal.x * x - f.normal.y * z + f.normal.z * y > .3 for x, y, z in node.hidden)]
                bmesh.ops.delete(bm, geom=hidden, context="FACES")
                bmesh.ops.triangulate(bm, faces=list(bm.faces))
                count += len(bm.faces)
                bm.to_mesh(mesh)
                bm.free()
                for v in node.verts:
                    low, high = (Vector(map(pick, zip(end, v))) for pick, end in ((min, low), (max, high)))
            made[node.name] = bpy.data.objects.new(node.name, mesh)
            bpy.context.collection.objects.link(made[node.name])
        for node in self.nodes:
            at = Vector(node.pivot)
            if node.parent:
                made[node.name].parent = made[node.parent.name]
                at = at - Vector(node.parent.pivot)
            made[node.name].location = (at.x, -at.z, at.y)
        path = OUT / (self.name + ".glb")
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_texcoords=False)
        size = high - low
        print(f"MODEL {self.name}: {count} tris, {size.x:.2f} x {size.y:.2f} x {size.z:.2f}, "
              f"y {low.y:.2f}..{high.y:.2f}, z {low.z:.2f}..{high.z:.2f}")


BUILDERS = {}


def model(build):
    """Registers a function that fills the Model it is given; the function's name is the asset's name."""
    BUILDERS[build.__name__] = build
    return build


def main():
    for name in sys.argv[1:] or BUILDERS:
        made = Model(name)
        BUILDERS[name](made)
        made.save()
