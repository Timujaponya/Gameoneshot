"""Rigid ghoul. Sculpt profiles in millimetres, Blender +Y forward."""
import os
import sys
from math import cos, sin, tau

import bmesh
import bpy
from mathutils import Vector


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
body = bpy.data.objects.new("Body", None)
scene.collection.objects.link(body)
skin = "939C89"
colors = dict(skin=skin, hollow="1E2124", cloth="333B42", sash="4A3F33")


def material(zone, kind):
    name = f"mat_{zone}_{kind}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    shader = mat.node_tree.nodes.get("Principled BSDF")
    rgb = [v / 255 for v in bytes.fromhex(colors[kind])]
    shader.inputs["Base Color"].default_value = [
        v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in rgb
    ] + [1]
    shader.inputs["Roughness"].default_value = .9 if kind in ("cloth", "sash") else .78
    return mat


class Part:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.kinds = []
        self.last = []

    def face(self, indices, kind="skin"):
        self.faces.append(indices)
        self.kinds.append(kind)

    def loop(self, points, kind="skin", skip=None):
        start = len(self.vertices)
        self.vertices.extend(points)
        ids = list(range(start, len(self.vertices)))
        if self.last:
            assert len(ids) == len(self.last)
            for i in range(len(ids)):
                if i == skip:
                    continue
                j = (i + 1) % len(ids)
                self.face([self.last[i], self.last[j], ids[j], ids[i]],
                          kind(i) if callable(kind) else kind)
        else:
            self.face(ids[::-1], kind(0) if callable(kind) else kind)
        self.last = ids
        return ids

    def finish(self, name, zone, pivot=(0, 0, 0), cap=True):
        if cap:
            self.face(self.last)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([Vector(p) * .001 for p in self.vertices], [], self.faces)
        slots = list(dict.fromkeys(self.kinds))
        for kind in slots:
            mesh.materials.append(material(zone, kind))
        for poly, kind in zip(mesh.polygons, self.kinds):
            poly.material_index = slots.index(kind)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        assert all(e.is_manifold and e.is_contiguous for e in bm.edges)
        assert bm.calc_volume(signed=True) > 0
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        obj.location = pivot
        if zone in ("head", "torso", "legs"):
            obj.parent = body


def circle(n):
    return [(sin(tau*i/n), cos(tau*i/n)) for i in range(n)]


def skull():
    p = Part()
    # Chin to crown. The brow overhangs two recessed orbital bowls.
    profiles = [
        (1527, 29, 82, 36), (1541, 48, 82, 55), (1584, 69, 68, 89),
        (1594, 71, 65, 78), (1600, 72, 66, 96), (1624, 85, 57, 98),
        (1637, 105, 48, 103), (1647, 101, 44, 99), (1671, 102, 42, 96),
        (1694, 111, 41, 115), (1708, 114, 39, 116), (1758, 111, 26, 113),
        (1795, 88, 20, 92), (1815, 54, 17, 58), (1821, 25, 15, 27)]
    for row, (z, w, f, d) in enumerate(profiles):
        pts = []
        for i, (s, c) in enumerate(circle(32)):
            k = min(i, 32-i)
            x, y, h = w*s, f+d*c, z
            if k <= 5:
                if row in (2, 3, 4):
                    h -= min(k, 4)**2*.38
                if row in (5, 6, 7, 8, 9):
                    y += [19, 26, 27, 25, 7][row-5] * max(0, 1-k*.85)
                if row in (7, 8) and 1 <= k <= 5:
                    y -= (9, 35, 40, 30, 5)[k-1]
                    h += (k-2)*3
                if row == 6:
                    h += (0, 1, -5, -7, 1, 13)[k]
                if row in (9, 10):
                    h += (-10, -11, -4, 4, 8, 5)[k]
                    y += 9
            pts.append((x, y, h))

        def tone(i):
            k = min(i, 31-i)
            socket = 7 <= row <= 9 and 1 <= k < 5
            mouth = row in (3, 4) and k < (4 if row == 3 else 3)
            return "hollow" if socket or mouth else "skin"
        p.loop(pts, tone)
    p.finish("Head", "head")


def trunk():
    p = Part()
    # Fold the hem back underneath the skirt into the pelvis.
    for row, (z, w, d) in enumerate([(821, 141, 82), (814, 178, 115),
                                     (796, 220, 135), (800, 227, 141),
                                     (904, 190, 114), (925, 172, 113),
                                     (931, 178, 119), (964, 165, 109),
                                     (970, 152, 99)]):
        pts = []
        for i, (s, c) in enumerate(circle(24)):
            cut = [9, 0, 81, 29, 55, 0, 17, 31, 3, 64, 19, 4,
                   12, 0, 72, 13, 44, 21, 0, 40, 12, 75, 3, 7][i]
            h = z - (cut if row in (2, 3) else 0) + (s*14 if row >= 4 else 0)
            fold = (1 if row < 5 else .25)*cos(i*tau/3)*7
            pts.append(((w+fold)*s, (d+fold)*c, h))
        p.loop(pts, "cloth" if row < 6 else "sash")
    for z, w, f, d in [(979, 135, -9, 89), (1038, 105, -24, 71),
                       (1080, 112, -25, 79), (1100, 123, -21, 87)]:
        p.loop([(w*s, f+d*c, z) for s, c in circle(24)])
    # Oblique costal ridges flow into a narrow sternum and smooth back.
    for j in range(11):
        pts = []
        for s, c in circle(24):
            crest = (j % 2)*11*max(0, c+.32)*min(1, abs(s)*2.8)
            w = 133 + 6*j + crest
            y = -17 + (95 + 3*j + crest)*c
            h = 1116 + 18*j + max(0, c)**3*(85-6*j) - max(0, 1-abs(s)*4)*13
            pts.append((s*w, y, h))
        p.loop(pts)
    for z, w, f, d, slope in [(1345, 220, -12, 135, 0), (1376, 275, -6, 120, -2),
                                (1396, 298, 1, 106, -14), (1434, 276, 0, 99, -24),
                                (1473, 192, -7, 97, -25), (1510, 103, 4, 85, -17),
                                (1555, 74, 25, 71, 0), (1610, 70, 41, 65, 0)]:
        p.loop([(w*s, f+d*c, z+slope*s*s) for s, c in circle(24)])
    p.finish("Torso", "torso")


def leg(side, suffix):
    p = Part()
    for z, x, w, back, front in [
        (0, 4, 51, -50, 69), (8, 4, 58, -58, 76), (35, 5, 58, -59, 78),
        (49, 5, 54, -56, 69), (69, 3, 41, -52, 57), (99, 2, 38, -51, 29),
        (139, 3, 33, -46, 23), (233, 11, 45, -72, 29), (303, 12, 60, -86, 38),
        (345, 13, 57, -65, 56), (391, 15, 47, -25, 78), (421, 16, 55, -18, 99),
        (449, 14, 53, -18, 94), (484, 10, 49, -26, 78), (599, -1, 65, -63, 73),
        (713, -13, 81, -91, 80), (795, -21, 89, -95, 85), (852, -25, 73, -78, 68)]:
        pts = []
        for i, (s, c) in enumerate(circle(20)):
            y = (front+back + (front-back)*c)/2
            if z <= 49 and i in (17, 18, 19, 0, 1, 2):
                k = (i+3) % 20
                s = (-.96, -.49, -.10, .26, .59, .88)[k]
                y = front - (3, 0, 0, 3, 8, 15)[k]
            pts.append((side*(x+w*s), y, z-800))
        p.loop(pts)
        if z == 35:
            ankle = p.last
            for k, length in enumerate([32, 31, 27, 23, 18]):
                idx = 21 + (k+17) % 20
                p.last = p.faces[idx]
                corners = [Vector(p.vertices[j]) for j in p.last]
                center = sum(corners, Vector()) / 4
                for t, scale in [(.28, .91), (.83, .83), (1, .55)]:
                    offset = Vector((0, length*t, -5*t))
                    p.loop([center + offset + (v-center)*scale for v in corners])
                p.faces[idx] = p.last
            p.last = ankle
    p.finish("Leg_"+suffix, "legs", (.135*side, 0, .8))


def arm(side, suffix):
    p = Part()
    for y, r, x in [(-44, 23, 0), (-26, 52, 0), (15, 69, 0), (62, 65, 3),
                     (115, 49, 2), (191, 52, 0), (268, 38, 1), (314, 40, 0),
                     (341, 43, 0), (363, 26, 0)]:
        p.loop([(side*(x+r*s), y, r*c) for s, c in circle(12)])
    p.finish("UpperArm_"+suffix, "arms")
    p = Part()
    for y, w, d in [(-24, 25, 26), (1, 43, 42), (52, 53, 51), (96, 49, 45),
                    (183, 33, 32), (252, 26, 25), (278, 31, 24)]:
        ring = circle(10)
        p.loop([(side*w*s, y, d*c) for s, c in ring[-2:] + ring[:-2]])
    # Palm perimeter has four knuckles along each broad edge.
    def palm(y, w, d):
        return [(side*w*x, y, d*z) for x, z in
                [(-1, 1), (-.5, 1), (0, 1), (.5, 1), (1, 1),
                 (1, -1), (.5, -1), (0, -1), (-.5, -1), (-1, -1)]]
    base = p.loop(palm(292, 40, 19))
    mid = p.loop(palm(319, 47, 18), skip=9)
    end = p.loop(palm(353, 46, 14))
    p.last = [base[9], base[0], mid[0], mid[9]]
    for x, y, r in [(-56, 314, 13), (-76, 337, 11), (-79, 349, 7)]:
        p.loop([(side*(x+a*r*.6), y+a*r, b*r-8) for a, b in
                [(-1, -1), (-1, 1), (1, 1), (1, -1)]])
    p.face(p.last)
    for i, length in enumerate([52, 60, 54, 41]):
        p.last = [end[i], end[i+1], end[8-i], end[9-i]]
        for t, r, drop in [(.19, 10, 0), (.63, 9, -4), (.91, 8, -12), (1, 5, -16)]:
            x = (i-1.5)*(23+10*t)
            p.loop([(side*(x+a*r), 353+t*length, drop+b*r) for a, b in
                    [(-1, 1), (1, 1), (1, -1), (-1, -1)]])
        p.face(p.last)
    p.finish("Forearm_"+suffix, "arms", cap=False)


skull()
trunk()
for sign, label in [(-1, "L"), (1, "R")]:
    leg(sign, label)
    arm(sign, label)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(sys.argv[sys.argv.index("--")+1]),
                          export_format="GLB", export_yup=True, export_cameras=False,
                          export_lights=False)
