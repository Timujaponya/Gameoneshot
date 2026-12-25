"""City and house parts (docs/WORLD.md D.3, D.4). The game stamps them side by side along walls of any curve.

Facade parts: x along the wall, y up from their foot, the wall's face at z = 0 and looking +Z; nothing is behind, a plain
core fills the wall. Roof parts: x along the ridge, +Z down the slope, y out of the roof. Whole props: pivot on the ground.
Paint names and tones are MeshKit.COLORS; the game takes the tone from there.
Every prop_city part carries a second mesh, Far: the same shape with a fifth of the faces, which MeshKit shows at a distance."""
from math import atan2, cos, hypot, pi, sin, tau

import sys

from kit import BUILDERS, FAR, PAINT, Model, model, noise

# Same tones as MeshKit.COLORS.
PAINT.update({
    "wood": ("33251A", .9, 0), "wood_dark": ("1D1610", .9, 0), "wood_light": ("4F3D2B", .9, 0),
    "stone": ("454645", .95, 0), "stone_dark": ("2B2C2C", .95, 0), "stone_light": ("575854", .95, 0),
    "plaster": ("73695A", .95, 0), "shingle": ("29221F", .9, 0), "shingle_dark": ("1D1610", .9, 0), "straw": ("453720", .95, 0),
    "cloth": ("4D1F1A", .95, 0), "cloth_pale": ("6B6354", .95, 0), "iron": ("212124", .6, .7),
    "rope": ("5A4A33", .95, 0), "bark": ("241C16", .95, 0),
    "glow": ("FF9E47", .6, 0), "pane": ("BF7833", .6, 0), "ember": ("571305", .9, 0),
})
STONES = ("stone", "stone_light", "stone")


# Directions whose faces nobody sees once the part is in place (Node.hidden).
BACK = (0, 0, -1)


def pick(options, *key):
    return options[int((noise(*key) + 1) * .4999 * len(options))]


def block(n, x0, x1, y0, y1, z0, z1, mat, inset=.03, skew=0.0, key=0):
    """A facing stone or board: five sides, its back left open. skew nudges the front corners."""
    if FAR[0]:
        n.add([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y1, z0), (x1, y1, z0)], [(0, 1, 2, 3), (3, 2, 5, 4)], mat)
        return
    back = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    ix, iy = min(inset, (x1 - x0) * .3), min(inset, (y1 - y0) * .3)
    front = [(x0 + ix, y0 + iy), (x1 - ix, y0 + iy), (x1 - ix, y1 - iy), (x0 + ix, y1 - iy)]
    if skew:
        front = [(x + noise(key, i, 1) * skew, y + noise(key, i, 2) * skew) for i, (x, y) in enumerate(front)]
    verts = [(x, y, z0) for x, y in back] + [(x, y, z1) for x, y in front]
    n.add(verts, [(4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], mat)


def masonry(n, wide, tall, rows, each, key, depth=.1, tooth=0.0, joint=.012, mats=STONES, inset=.03):
    """Staggered rough courses on a dark bed. With tooth, every second course reaches into the next panel."""
    block(n, -wide / 2, wide / 2, 0, tall, -.12, 0, "stone_dark", 0)
    y = 0
    weights = [1 + .22 * noise(key, r, 7) for r in range(rows)]
    for r in range(rows):
        high = tall * weights[r] / sum(weights)
        push = tooth if r % 2 else 0
        a, b = -wide / 2 + push, wide / 2 + push
        count = max(1, round(wide / each) + (1 if noise(key, r, 3) > .55 else 0))
        sizes = [1 + .38 * noise(key, r, i, 5) for i in range(count)]
        x = a
        for i, size in enumerate(sizes):
            to = x + (b - a) * size / sum(sizes)
            block(n, x + joint, to - joint, y + joint, y + high - joint, -.02, depth * (.72 + .28 * noise(key, r, i, 9)),
                  pick(mats, key, r, i, 11), inset, inset * .5, key * 97 + r * 13 + i)
            x = to
        y += high


def beam(n, x0, x1, y0, y1, z0, z1, mat, key=0, wear=.012):
    """Hewn timber: bevelled box whose faces are a little off square."""
    n.box((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat, bevel=.02, rough=wear)


# --- house walls ---

def footing(m, key):
    masonry(m.node(), 2, 1, 3, .52, key, .1, 0)


@model
def prop_city_footing_a(m):
    footing(m, 1)


@model
def prop_city_footing_b(m):
    footing(m, 2)


def plaster(n, key, holes=(), skin="plaster", bricks=("stone", "stone_dark", "stone"), swell=.022, sunk=.014):
    """2 x 2 m of hand-laid plaster in a few swollen fields. holes: (x, y, radius) where it fell off the bricks beneath."""
    block(n, -1, 1, 0, 2, -.1, -.045, bricks[1], 0)
    if FAR[0]:
        block(n, -1, 1, 0, 2, -.05, 0, skin, 0)
        return
    nx = ny = 9 if holes else 5
    away = lambda x, y: min([hypot(x - hx, y - hy) / (r * (1 + .22 * noise(key, round(atan2(y - hy, x - hx) * 2), 6))) for hx, hy, r in holes] or [9])

    def at(i, k):
        x, y = -1 + 2 * i / nx, 2 * k / ny
        if 0 < i < nx:
            x += noise(key, i, k) * .3 / nx
        if 0 < k < ny:
            y += noise(key, k, i, 3) * .3 / ny
        edge = i in (0, nx) or k in (0, ny)
        return x, y, 0 if edge else swell * (.55 + noise(key, i, k, 8))

    gone = {(i, k) for i in range(nx) for k in range(ny) if away(*at(i + .5, k + .5)[:2]) < 1} if holes else set()
    verts = [at(i, k) for k in range(ny + 1) for i in range(nx + 1)]
    back = len(verts)
    verts += [(x, y, -.05) for x, y, _ in verts]
    v = lambda i, k: k * (nx + 1) + i
    faces = []
    for k in range(ny):
        for i in range(nx):
            if (i, k) in gone:
                continue
            faces.append((v(i, k), v(i + 1, k), v(i + 1, k + 1), v(i, k + 1)))
            for (di, dk), (a, b) in {(0, -1): (v(i, k), v(i + 1, k)), (1, 0): (v(i + 1, k), v(i + 1, k + 1)),
                                     (0, 1): (v(i + 1, k + 1), v(i, k + 1)), (-1, 0): (v(i, k + 1), v(i, k))}.items():
                if (i + di, k + dk) in gone or not (0 <= i + di < nx and 0 <= k + dk < ny):
                    faces.append((b, a, a + back, b + back))
    n.add(verts, faces, skin)
    for hx, hy, r in holes:
        r *= 1.35
        row = int((hy - r) / .17)
        while row * .17 < min(2, hy + r):
            x = hx - r + (.17 if row % 2 else 0)
            while x < hx + r:
                a, b = max(-.99, x), min(.99, x + .33 + .05 * noise(row, x, key))
                if row >= 0 and row * .17 + .16 < 2 and b - a > .08:
                    block(n, a, b - .015, row * .17 + .008, row * .17 + .162, -.05, -sunk + .01 * noise(row, x, 4), pick(bricks, row, x), .018)
                x = b if b > x else x + .3
            row += 1


@model
def prop_city_wall_plaster_a(m):
    plaster(m.node(), 1)


@model
def prop_city_wall_plaster_b(m):
    plaster(m.node(), 2, [(-.55, .3, .62)])


@model
def prop_city_wall_plaster_c(m):
    plaster(m.node(), 3, [(.62, 1.62, .42)])


@model
def prop_city_wall_plank(m):
    n = m.node()
    block(n, -1, 1, 0, 2, -.1, -.01, "wood_dark", 0)
    x = -1.0
    for i in range(8):
        to = 1.0 if i == 7 else -1 + 2 * (i + 1) / 8 + .035 * noise(i, 4)
        low, high = .05 * max(0, noise(i, 5)), 2 - .05 * max(0, noise(i, 6))
        block(n, x + .006, to - .006, low, high, -.02, .035 + .015 * noise(i, 7), "wood_light" if noise(i, 9) > .72 else "wood", .014, .008, i)
        x = to


def brace(m, way):
    n, tilt = m.node(), way * atan2(1.7, 1.62)
    n.hidden = [BACK]
    n.box((2.3, .16, .1), (0, 1, .035), "wood", (0, 0, tilt), bevel=.018, rough=.01)
    for x, y in ((-.62, -.68), (.62, .68)):
        n.box((.05, .05, .03), (x * way, 1 + y, .09), "wood_dark", (0, 0, .5))


@model
def prop_city_brace_a(m):
    brace(m, 1)


@model
def prop_city_brace_b(m):
    brace(m, -1)


@model
def prop_city_brace_c(m):
    """Two short curved arms rising from the middle to the corners."""
    n = m.node()
    for s in (-1, 1):
        n.slab([(s * .04, .1), (s * .2, .1), (s * .42, .62), (s * .92, 1.42), (s * .92, 1.68), (s * .3, .92)], .09, (0, 0, .035), "wood")


@model
def prop_city_post(m):
    """Standing timber, 2 m, 0.22 wide."""
    n = m.node()
    n.box((.22, 2, .2), (0, 1, .0), "wood", bevel=.022, rough=.014)
    for y in (.16, 1.84):
        n.box((.05, .05, .04), (0, y, .105), "wood_dark", (0, 0, .7))


@model
def prop_city_stud(m):
    """The same timber set in a wall: no back, no ends."""
    prop_city_post(m)
    m.nodes[0].hidden = [BACK, (0, 1, 0), (0, -1, 0)]


@model
def prop_city_beam(m):
    """Lying timber, 2 m, 0.2 tall; its middle is at y = 0."""
    n = m.node()
    n.box((2.02, .2, .22), (0, 0, 0), "wood_dark", bevel=.022, rough=.016)


@model
def prop_city_joist(m):
    """The end of a floor beam carrying the storey above."""
    n = m.node()
    n.box((.17, .19, .34), (0, 0, .12), "wood", bevel=.02, rough=.01, shift=(0, .03))


def casement(n, pane):
    """0.7 x 0.84 opening around the pivot."""
    n.hidden = [BACK]
    n.box((.72, .84, .05), (0, 0, .02), pane)
    for s in (-1, 1):
        beam(n, s * .4 - .06, s * .4 + .06, -.46, .46, -.02, .1, "wood", s)
    beam(n, -.52, .52, .42, .56, -.02, .13, "wood_dark")
    n.box((1.1, .09, .24), (0, -.47, .08), "wood", bevel=.02, top=(1, .9))
    n.box((.05, .84, .05), (0, 0, .05), "wood_dark")
    for y in (-.16, .16):
        n.box((.7, .035, .04), (0, y, .05), "wood_dark")
    # Shutters are seen from behind too.
    n.hide_until = len(n.faces)


def shutter(n, side, open_by):
    """A leaf hinged at the frame."""
    c, s, w = cos(open_by), sin(open_by), .28
    for i in range(3):
        along = (i + .5) * w / 3
        n.box((w / 3 - .008, .84 - .03 * (i % 2), .035), (side * (.42 - along * c), 0, .1 + along * s), "wood_light" if i == 1 else "wood", (0, side * open_by, 0))
    for y in (-.26, .26):
        n.box((w * .95, .07, .02), (side * (.42 - w / 2 * c + .03 * s), y, .125 + w / 2 * s), "wood_dark", (0, side * open_by, 0))


@model
def prop_city_window_lit(m):
    n = m.node()
    casement(n, "pane")
    shutter(n, -1, 2.75)
    shutter(n, 1, 2.5)


@model
def prop_city_window_dark(m):
    n = m.node()
    casement(n, "iron")
    shutter(n, -1, .06)
    shutter(n, 1, .5)


@model
def prop_city_window_plain(m):
    """Seen from inside: no shutters."""
    casement(m.node(), "pane")


@model
def prop_city_door(m):
    """Closed door with its frame and step, 1.2 x 2.1."""
    n = m.node()
    n.hidden = [BACK]
    x = -.44
    for i in range(5):
        block(n, x + .005, x + .171, 0, 1.92 - .012 * (i % 2), -.02, .05 + .012 * noise(i, 3), "wood_light" if i == 3 else "wood", .012)
        x += .176
    for s in (-1, 1):
        beam(n, s * .53 - .09, s * .53 + .09, 0, 2.0, -.04, .14, "wood_dark", s)
    n.slab([(-.74, 1.92), (.74, 1.92), (.7, 2.1), (.3, 2.2), (-.3, 2.2), (-.7, 2.1)], .22, (0, 0, .06), "wood_dark", bevel=.015)
    for y in (.42, 1.5):
        n.box((.72, .08, .02), (-.08, y, .072), "iron")
        n.box((.1, .16, .02), (.28, y, .072), "iron", (0, 0, pi / 4))
    n.lathe([(.05, -.02), (.05, .02)], (.3, .98, .085), "iron", 8, (pi / 2, 0, 0))
    n.box((1.34, .2, .62), (0, -.06, .34), "stone", bevel=.03, rough=.02)
    n.box((1.0, .16, .3), (.06, -.13, .74), "stone_light", (0, .05, 0), bevel=.03, rough=.02)


@model
def prop_city_door_side(m):
    """One jamb of an open doorway, 2 m tall; the way in is on +X."""
    n = m.node()
    n.box((.26, 2, .42), (-.13, 1, 0), "wood_dark", bevel=.03, rough=.014)
    for z in (-.17, .17):
        n.slab([(0, 1.45), (0, 2), (.5, 2), (.42, 1.88), (.16, 1.76)], .1, (-.02, 0, z), "wood")
    n.box((.36, .34, .52), (-.12, .15, 0), "stone", bevel=.03, rough=.015)


@model
def prop_city_vent(m):
    """Small attic opening for a gable."""
    n = m.node()
    n.hidden = [BACK]
    n.box((.42, .5, .04), (0, 0, .0), "iron")
    for s in (-1, 1):
        beam(n, s * .24 - .05, s * .24 + .05, -.3, .3, -.02, .08, "wood_dark")
    for y in (-.28, .28):
        beam(n, -.34, .34, y - .05, y + .05, -.02, .1, "wood_dark")
    for y in (-.1, .06):
        n.box((.44, .09, .03), (0, y, .04), "wood", (.5, 0, 0))


# --- roofs ---

def tiles(n, wide, rows, each, tall, mats, key, lift):
    """Courses overlap: each starts under the one above and its lower lip stands proud."""
    step = tall / rows
    for r in range(rows):
        count = round(wide / each)
        x = -wide / 2
        for i in range(count):
            to = wide / 2 if i == count - 1 else -wide / 2 + wide * (i + 1 + (.22 * noise(key, r, i))) / count
            top, low = r * step - .05, (r + 1) * step + .03 * noise(key, r, i, 2)
            up, mat = lift * (1 + .35 * noise(key, r, i, 4)), pick(mats, key, r, i, 6)
            a, b = x + .008, to - .008
            verts = [(a, 0, top), (b, 0, top), (b, up, low), (a, up, low), (a + .01, up - .05, low - .02), (b - .01, up - .05, low - .02)]
            n.add(verts, [(0, 1, 2, 3), (3, 2, 5, 4)] + ([] if FAR[0] else [(1, 5, 2), (0, 3, 4), (0, 4, 5, 1)]), mat)
            x = to


@model
def prop_city_roof_shingle_a(m):
    """2 m along the ridge, 1 m down the slope."""
    tiles(m.node(), 2, 2, .42, 1, ("shingle", "shingle", "wood_dark", "shingle"), 1, .075)


@model
def prop_city_roof_shingle_b(m):
    tiles(m.node(), 2, 2, .46, 1, ("shingle", "wood_dark", "shingle"), 5, .08)


def thatch(m, key):
    n, wide, count = m.node(), 2, 7
    x = -wide / 2
    for i in range(count):
        to = wide / 2 if i == count - 1 else -wide / 2 + wide * (i + 1 + .3 * noise(key, i)) / count
        up, low, mid = .13 + .035 * noise(key, i, 2), 1.02 + .05 * noise(key, i, 3), (x + to) / 2
        if FAR[0]:
            n.add([(x, 0, -.06), (to, 0, -.06), (to, up, low), (x, up, low), (x, -.02, low - .05), (to, -.02, low - .05)], [(0, 1, 2, 3), (3, 2, 5, 4)], "straw")
            x = to
            continue
        ring = lambda z, h: [(x + .004, 0, z), (x + .03, h * .8, z), (mid, h, z), (to - .03, h * .8, z), (to - .004, 0, z)]
        verts = ring(-.14, .02) + ring(.55, up * .8) + ring(low, up) + [(mid, -.02, low - .06)]
        faces = [(r * 5 + k, r * 5 + k + 1, r * 5 + k + 6, r * 5 + k + 5) for r in range(2) for k in range(4)]
        n.add(verts, faces + [(10 + k, 11 + k, 15) for k in range(4)], "straw")
        x = to


@model
def prop_city_roof_straw_a(m):
    thatch(m, 1)


@model
def prop_city_roof_straw_b(m):
    thatch(m, 4)


@model
def prop_city_ridge_shingle(m):
    """1 m of ridge cap; the ridge line is at y = 0."""
    n = m.node()
    for i in range(2):
        for s in (-1, 1):
            n.box((.52, .05, .3), (-.25 + i * .5, .015 + .02 * i, s * .11), "wood_dark" if i else "shingle", (s * .62, 0, .03), bevel=.012)


@model
def prop_city_ridge_straw(m):
    n = m.node()
    n.lathe([(.17, -.52), (.2, 0), (.17, .52)], (0, .02, 0), "straw", 7, (0, 0, pi / 2), 1.25, .015)
    for x in (-.28, .22):
        for s in (-1, 1):
            n.rod((x, .24, -s * .06), (x + .06, -.14, s * .36), .025, "wood_dark", sides=4)


@model
def prop_city_chimney(m):
    """0.8 m square stack, 2 m tall, pot on top; scaled in height."""
    n = m.node()
    for k in range(4):
        turn = k * pi / 2
        c, s = round(cos(turn)), round(sin(turn))
        for r in range(0 if FAR[0] else 5):
            split = .1 * noise(k, r)
            for a, b in ((-.36, split), (split, .36)):
                at, z = (a + b) / 2, .33 + .02 * noise(k, r, a)
                n.box((b - a - .015, .345, .12), (c * at + s * z, .18 + r * .355, -s * at + c * z), pick(STONES, k, r, b), (0, turn, 0), top=(.95, .8))
    n.box((.74, 1.86, .74) if FAR[0] else (.66, 1.86, .66), (0, .9, 0), "stone" if FAR[0] else "stone_dark")
    n.box((.94, .16, .94), (0, 1.86, 0), "stone_light", bevel=.035, rough=.02)
    for x, z in ((-.24, -.24), (.24, -.24), (.24, .24), (-.24, .24)):
        n.box((.16, .24, .16), (x, 2.04, z), "stone")
    n.box((.8, .08, .8), (0, 2.2, 0), "stone_dark", (0, .06, 0), bevel=.02, rough=.015)


# --- town walls ---

def big_wall(m, key, tooth=.26):
    masonry(m.node(), 3, 2.5, 5, .98, key, .13, tooth, .014, STONES, .045)


@model
def prop_city_rampart_a(m):
    """3 x 2.5 m of town wall. Courses interlock with the next panel."""
    big_wall(m, 21)


@model
def prop_city_rampart_b(m):
    big_wall(m, 22)


@model
def prop_city_rampart_foot(m):
    """Battered base, 3 m long, 1.1 tall, standing 0.3 proud of the wall."""
    n, x = m.node(), -1.5
    for i in range(3):
        to = 1.5 if i == 2 else -1.5 + (i + 1 + .2 * noise(i, 3))
        n.add([(x + .012, -.4, .34), (to - .012, -.4, .34), (to - .012, .55, .27 + .03 * noise(i, 1)), (x + .012, .55, .27 + .03 * noise(i, 2)),
               (to - .03, 1.05 + .06 * noise(i, 5), .04), (x + .03, 1.05 + .06 * noise(i, 6), .04), (x + .012, -.4, -.05), (to - .012, -.4, -.05)],
              [(0, 1, 2, 3), (3, 2, 4, 5), (0, 3, 5, 6), (1, 7, 4, 2), (6, 5, 4, 7)], pick(STONES, i, 40))
        x = to


@model
def prop_city_coping(m):
    """Overhanging edge stones of the wall walk, 3 m; their top is at y = 0."""
    n, x = m.node(), -1.5
    for i in range(4):
        to = 1.5 if i == 3 else -1.5 + .75 * (i + 1 + .2 * noise(i, 8))
        n.box((to - x - .014, .24, .52), ((x + to) / 2, -.12 + .012 * noise(i, 2), -.06), pick(STONES, i, 51), bevel=.03, rough=.012)
        x = to


def merlon(m, key, broken):
    n = m.node()
    for i, (a, b) in enumerate(((-.5, .02), (.02, .5))):
        n.box((b - a - .012, .4, .36), ((a + b) / 2, .2, 0), pick(STONES, key, i), bevel=.03, rough=.012)
    if broken:
        n.box((.44, .3, .34), (-.24, .54, 0), "stone", (0, 0, .06), bevel=.04, rough=.03)
        n.box((.24, .16, .26), (.22, .46, .03), "stone_light", (.1, .4, .1), bevel=.04, rough=.03)
    else:
        n.box((.98, .36, .35), (0, .58, 0), pick(STONES, key, 5), bevel=.03, rough=.012)
        n.box((1.1, .12, .46), (0, .82, 0), "stone_light", bevel=.03, rough=.012, top=(.92, .7))


@model
def prop_city_merlon_a(m):
    merlon(m, 1, False)


@model
def prop_city_merlon_b(m):
    merlon(m, 2, True)


@model
def prop_city_buttress(m):
    """Pier of a yard wall, 0.8 wide, 5 m tall, 0.4 proud."""
    n = m.node()
    n.hidden = [BACK]
    y = -.4
    for i, high in enumerate((.9, .75, .85, .8, .75, .8)):
        proud = .46 - .05 * i
        n.box((.84 - .03 * i + .04 * noise(i, 1), high - .015, proud + .1), (0, y + high / 2, proud / 2 - .05), pick(STONES, i, 61), bevel=.035, rough=.015)
        y += high
    n.box((.72, .3, .36), (0, y + .1, .08), "stone_light", bevel=.04, rough=.015, top=(.9, .3), shift=(0, -.08))


@model
def prop_city_bastion(m):
    """Round tower of the town wall: 3.4 m wide, the walk at 6 m, spire above. Lit under the roof."""
    n, sides, low = m.node(), 12, -.6
    n.lathe([(1.62, low), (1.62, 6)], (0, 0, 0), "stone_dark", sides)
    y, rows = low, 14
    for r in range(rows):
        high = 6.1 / rows * (1 + .15 * noise(r, 71)) if r < rows - 1 else 5.9 - y
        out = 1.72 + max(0, .34 * (1 - (y - low) / 2.0))
        count = 10 if r % 2 else 11
        for i in range(count):
            a0, a1 = (i + .5 * (r % 2)) * tau / count + .008, (i + 1 + .5 * (r % 2)) * tau / count - .008
            far, up = out + .035 * noise(r, i, 72), y + high - .014
            verts = []
            for rr, yy, pad in ((1.55, y, 0), (1.55, up, 0), (far, up - .035, .02), (far, y + .035, .02)):
                verts += [(rr * sin(a0 + pad), yy, rr * cos(a0 + pad)), (rr * sin(a1 - pad), yy, rr * cos(a1 - pad))]
            faces = [(6, 7, 5, 4)] if FAR[0] else [(2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0), (0, 2, 4, 6), (1, 7, 5, 3)]
            n.add(verts, faces, pick(STONES, r, i, 73))
        y += high
    # Arrow slits.
    for k in range(4):
        a = k * tau / 4 + .4
        for up in (2.6, 4.6):
            n.box((.17, .85, .14), (1.74 * sin(a), up, 1.74 * cos(a)), "iron", (0, a, 0))
            n.box((.62, .16, .2), (1.75 * sin(a), up + .52, 1.75 * cos(a)), "stone_light", (0, a, 0), bevel=.03)
    # Timber gallery on brackets.
    for k in range(sides):
        a = (k + .5) * tau / sides
        s, c = sin(a), cos(a)
        n.box((.16, .16, .75), (1.95 * s, 5.78, 1.95 * c), "wood", (0, a, 0))
        n.rod((1.68 * s, 5.1, 1.68 * c), (2.2 * s, 5.72, 2.2 * c), .08, "wood", sides=4)
    n.lathe([(2.36, 5.84), (2.4, 6.0)], (0, 0, 0), "wood_dark", sides)
    for k in range(sides):
        a = k * tau / sides
        s, c = sin(a), cos(a)
        for i in range(3):
            along, high = (i - 1) * .4, .78 + .05 * noise(k, i, 75)
            n.box((.38, high, .06), (2.24 * s + along * c, 6 + high / 2, 2.24 * c - along * s), "wood_light" if noise(k, i, 76) > .6 else "wood", (0, a, 0))
        n.box((1.26, .1, .12), (2.27 * s, 6.84, 2.27 * c), "wood_dark", (0, a, 0))
        if k % 2:
            b = (k + .5) * tau / sides
            n.box((.17, 1.75, .17), (2.2 * sin(b), 6.85, 2.2 * cos(b)), "wood_dark", (0, b, 0))
    n.lathe([(.12, 6.0), (.17, 6.15), (.17, 6.5), (.05, 6.6)], (0, 0, 0), "glow", 6)
    # Spire of overlapping courses, open below.
    if FAR[0]:
        # Backs the single-faced shingles of the light twin.
        n.lathe([(2.55, 7.6), (.05, 10.8)], (0, 0, 0), "shingle", 6)
    rows = 7
    for r in range(rows):
        r0, r1 = 2.72 * (1 - r / rows), 2.72 * (1 - (r + 1) / rows)
        y0, y1 = 7.62 + 3.3 * r / rows, 7.62 + 3.3 * (r + 1) / rows
        count = max(6, 22 - r * 3)
        for i in range(count):
            a0, a1 = (i + .5 * (r % 2)) * tau / count + .01, (i + 1 + .5 * (r % 2)) * tau / count - .01
            out, drop = r0 + .05 + .03 * noise(r, i, 77), y0 - .06 + .03 * noise(r, i, 78)
            top = max(r1 - .02, .02)
            n.add([(out * sin(a0), drop, out * cos(a0)), (out * sin(a1), drop, out * cos(a1)), (top * sin(a1), y1, top * cos(a1)), (top * sin(a0), y1, top * cos(a0)),
                   ((out - .12) * sin(a1), drop - .05, (out - .12) * cos(a1)), ((out - .12) * sin(a0), drop - .05, (out - .12) * cos(a0))],
                  [(0, 1, 2, 3)] if FAR[0] else [(0, 1, 2, 3), (5, 4, 1, 0), (5, 0, 3), (1, 4, 2), (3, 2, 4, 5)], "shingle_dark" if noise(r, i, 79) > .55 else "shingle")
    n.lathe([(2.5, 7.58), (2.5, 7.62)], (0, 0, 0), "wood_dark", sides)
    n.lathe([(.09, 10.7), (.06, 11.4), (.13, 11.46), (0, 11.75)], (0, 0, 0), "iron", 6)


@model
def prop_city_gate_bay(m):
    """2 m of the gallery over a gate: 1.6 m deep, its underside at y = 0. Goes high over the road, between two towers."""
    n = m.node()
    for z in (-.7, .7):
        n.box((2.02, .3, .26), (0, .15, z), "wood_dark", bevel=.03, rough=.015)
    for i in range(5):
        n.box((.385, .09, 1.7), (-.8 + i * .4, .34, 0), "wood_light" if i == 2 else "wood")
    for z in (-.82, .82):
        for i in range(5):
            high = .82 + .06 * noise(i, z, 81)
            n.box((.38, high, .07), (-.8 + i * .4, .36 + high / 2, z), "wood_light" if noise(i, z, 82) > .5 else "wood")
        n.box((2.02, .12, .13), (0, 1.2, z), "wood_dark")
        for x in (-.92,):
            n.box((.16, 1.9, .16), (x, 1.3, z), "wood_dark")
    for s in (-1, 1):
        for r in range(2):
            for i in range(4):
                n.box((.49, .06, .66), (-.75 + i * .5, 2.62 - r * .36, s * (.27 + r * .52)), "shingle" if noise(i, r, s) > -.4 else "shingle_dark", (s * .6, 0, .02), bevel=.012)
    n.box((2.04, .1, .2), (0, 2.84, 0), "wood_dark")
    # The raised portcullis hangs in its slot.
    for x in (-.75, -.25, .25, .75):
        n.box((.09, .62, .09), (x, -.2, .1), "iron")
        n.lathe([(.064, 0), (0, -.2)][::-1], (x, -.5, .1), "iron", 4)
    n.box((2.0, .08, .07), (0, -.14, .1), "iron")


# --- props that stand whole ---

def awning(n, wide, y0, y1, z0, z1, strips, mats, sag=.09):
    """Striped cloth over a stall, a scalloped hem in front."""
    for i in range(strips):
        a, b = -wide / 2 + wide * i / strips, -wide / 2 + wide * (i + 1) / strips
        rows = []
        for k in range(5):
            t = k / 4
            dip = lambda x: sag * sin(pi * t) * (.6 + .4 * cos(x * 2.1))
            rows.append([(x, y0 + (y1 - y0) * t - dip(x), z0 + (z1 - z0) * t) for x in (a, b)])
        drop = .26 + .05 * (i % 2)
        rows.append([(a, y1 - drop * .8, z1 + .03), (b, y1 - drop * .8, z1 + .03)])
        n.sheet(rows, mats[i % len(mats)], .02)


def stall_frame(n, cloth):
    for x in (-1.42, 1.42):
        beam(n, x - .06, x + .06, 0, 2.24, -.75, -.63, "wood", x)
        beam(n, x - .06, x + .06, 0, 2.48, .6, .72, "wood", x + 1)
        n.rod((x, 1.75, .64), (x * .72, 2.4, .66), .035, "wood_dark", sides=4)
        n.box((.07, .07, 1.5), (x, 2.3, 0), "wood_dark", (.17, 0, 0))
    for i in range(4):
        n.box((2.96, .07, .36), (0, .84 + .008 * noise(i, 91), -.52 + i * .37), "wood_light" if i == 1 else "wood", bevel=.012)
    for i in range(7):
        n.box((.4, .72 - .03 * (i % 2), .05), (-1.23 + i * .41, .43, .56), "wood_dark" if i % 3 else "wood")
    n.box((2.8, .06, .7), (0, .3, 0), "wood_dark")
    awning(n, 3.3, 2.3, 2.56, -.95, 1.05, 7, cloth)


def crate(n, at, size, fill=None, yaw=0.0, key=0):
    x, y, z = at
    w, h, d = size
    n.box((w - .04, h - .02, d - .04), (x, y + h / 2, z), "wood_dark", (0, yaw, 0))
    c, s = cos(yaw), sin(yaw)
    for k in range(2):
        for side in (-1, 1):
            n.box((w, h * .38, .03), (x + s * side * d / 2, y + h * (.24 + k * .5), z + c * side * d / 2), "wood_light" if (k + key) % 2 else "wood", (0, yaw, 0))
            n.box((d, h * .38, .03), (x + c * side * w / 2, y + h * (.24 + k * .5), z - s * side * w / 2), "wood", (0, yaw + pi / 2, 0))
    if fill:
        for i in range(6):
            px, pz = ((i % 3) - 1) * w * .28, ((i // 3) - .5) * d * .42
            r = min(w, d) * .3
            n.ball((r, r * .85, r), (x + px * c + pz * s, y + h + r * .12, z - px * s + pz * c), pick(fill, i, key), (i, i * 2, 0))


def sack(n, at, size, mat="cloth_pale", key=0):
    r = size * .5
    n.lathe([(r * .8, 0), (r * 1.05, size * .3), (r * .95, size * .7), (r * .42, size * 1.0), (r * .3, size * 1.08), (r * .5, size * 1.24)],
            at, mat, 8, (0, key, .06 * noise(key, 3)), .85, .025)
    n.lathe([(r * .36, size * 1.0), (r * .36, size * 1.08)], at, "rope", 8, (0, key, 0), .85)


def barrel(n, at, r=.32, h=.9):
    x, y, z = at
    n.lathe([(r * .82, 0), (r, h * .3), (r, h * .7), (r * .82, h)], at, "wood", 10)
    for up, wide in ((.12, .92), (.36, 1.03), (.64, 1.03), (.88, .92)):
        n.lathe([(r * wide, h * up - .025), (r * wide, h * up + .025)], at, "iron", 10)
    n.lathe([(r * .7, h), (r * .7, h + .015)], at, "wood_dark", 10)


def jug(n, at, h, mat):
    n.lathe([(h * .22, 0), (h * .36, h * .35), (h * .3, h * .62), (h * .13, h * .8), (h * .17, h)], at, mat, 7)


@model
def prop_city_stall_food(m):
    """Market stall, 3 x 1.6 m, front +Z: roots, bread and jugs."""
    n = m.node()
    stall_frame(n, ("cloth", "cloth_pale"))
    crate(n, (-1.0, .87, .22), (.62, .2, .5), ("straw", "cloth", "straw"), .05, 1)
    crate(n, (-.25, .87, .26), (.58, .18, .46), ("moss", "straw", "moss"), -.08, 2)
    for i in range(5):
        n.ball((.27, .15, .18), (.35 + .17 * (i % 3), .93 + .12 * (i // 3), .3 - .1 * (i // 3)), "straw", (0, .5 * i, 0))
    for i, h in enumerate((.36, .28, .32)):
        jug(n, (.82 + i * .24, .88, -.1 + .22 * (i % 2)), h, ("cloth", "wood", "stone_light")[i])
    sack(n, (-.72, .87, -.42), .4, key=1)
    crate(n, (.9, 0, .92), (.55, .36, .44), ("cloth", "straw"), .2, 3)
    for x in (-.6, .1, .7):
        n.rod((x, 2.36, .3), (x, 2.02, .3), .012, "rope", sides=3)
        n.lathe([(0, -.3), (.08, -.2), (.06, 0)], (x, 2.04, .3), "cloth", 5)


@model
def prop_city_stall_goods(m):
    """Market stall, 3 x 1.6 m, front +Z: cloth, pots and tools."""
    n = m.node()
    stall_frame(n, ("straw", "cloth_pale"))
    for i in range(6):
        row = i // 4
        n.lathe([(.1, -.34), (.1, .34)], (-1.15 + .23 * (i % 4) + .115 * row, .98 + .18 * row, .12), pick(("cloth", "cloth_pale", "straw", "cloth"), i, 5), 7, (pi / 2, 0, 0))
    for i, (r, h) in enumerate(((.17, .24), (.14, .2), (.2, .16))):
        n.lathe([(r * .7, 0), (r, h * .4), (r * .92, h), (r * .75, h), (0, h * .55)], (.1 + i * .38, .88, .3 - .2 * (i % 2)), "iron", 8)
    for i in range(3):
        n.box((.05, .03, .6), (.95 + i * .13, .9, .1), "wood_light", (0, .1 * i, 0))
        n.box((.18, .05, .08), (.95 + i * .13, .92, .38), "iron", (0, .1 * i, 0))
    n.box((2.7, .05, .05), (0, 2.2, -.55), "wood_dark")
    for i in range(4):
        x = -1.0 + i * .66
        n.sheet([[(x + dx * .42, 2.2 - .28 * k, -.55 + .04 * sin(k * 2 + dx * 5)) for dx in (0, .5, 1)] for k in range(4)], pick(("cloth", "cloth_pale", "straw"), i, 8), .02)
    barrel(n, (-1.05, 0, .95), .24, .62)


@model
def prop_city_tent(m):
    """Great tent, 5.4 x 4.6 m, 2.9 m to the crown; the way in is on +Z."""
    n, sides = m.node(), 12
    half = (2.72, 2.32)
    ring = lambda k, r: (half[0] * r * sin(k * tau / sides), half[1] * r * cos(k * tau / sides))
    for k in range(sides):
        stripe = ("cloth_pale", "cloth")[k % 2]
        if k == 0 or k == sides - 1:
            # Two flaps tied back from the doorway.
            s = 1 if k == 0 else -1
            x1, z1 = ring(1, 1)
            n.sheet([[(s * a, y, z) for a, z in ((x1, z1), (x1 * w, z1 + .26 * (1 - w) + .1), (x1 * (w - .2), z1 + .3))]
                     for y, w in ((-.1, .72), (.55, .62), (.9, .7), (1.45, .3))][::s], "cloth_pale", .03)
        else:
            a, b = ring(k, 1), ring(k + 1, 1)
            mid = ring(k + .5, .955)
            n.sheet([[(p[0] * f, y, p[1] * f) for p in (a, mid, b)] for y, f in ((-.25, 1.02), (.7, .985), (1.5, .96))], "straw" if k % 2 else "cloth_pale", .03)
        rows = []
        for f, y in ((1.06, 1.3), (1.05, 1.52), (.72, 1.88), (.42, 2.3), (.2, 2.72), (.03, 3.2)):
            a, b, mid = ring(k, f), ring(k + 1, f), ring(k + .5, f * (.965 if f < 1 else .985))
            rows.append([(a[0], y, a[1]), (mid[0], y - .05 * (f < 1 and f > .1) - (.1 if f == 1.06 else 0), mid[1]), (b[0], y, b[1])])
        n.sheet(rows, stripe, .03)
        if k % 2 == 0:
            a, b = ring(k, 1.04), ring(k, 1.0)
            out = hypot(*b)
            peg = (b[0] * (1 + .85 / out), b[1] * (1 + .85 / out))
            n.rod((a[0], 1.5, a[1]), (peg[0], .08, peg[1]), .018, "rope", sides=4)
            n.rod((peg[0] * .985, .3, peg[1] * .985), (peg[0] * 1.03, -.2, peg[1] * 1.03), .045, "wood_dark", sides=5)
            n.rod((b[0] * .97, -.2, b[1] * .97), (b[0] * .97, 1.5, b[1] * .97), .05, "wood_dark", sides=5)
    n.rod((0, 0, 0), (0, 3.9, 0), .07, "wood_dark", sides=6)
    n.lathe([(.16, 3.12), (.13, 3.22), (.0, 3.4)], (0, 0, 0), "rope", 8)
    n.sheet([[(.02 + .24 * k, 3.84 - .05 * k - dy * (1 - .22 * k), .05 * sin(k * 1.9)) for dy in (0, .17, .34)] for k in range(5)], "cloth", .02)
    n.box((1.5, .03, 1.7), (0, .02, 1.9), "cloth", (0, .04, 0))


@model
def prop_city_shed_bay(m):
    """3 m of an open-fronted shelter, 3 m deep, 2.6 m tall; open to +Z."""
    n = m.node()
    for i in range(8):
        n.box((.37, 2.15 + .05 * noise(i, 101), .05), (-1.31 + i * .375, 1.05, -1.42), "wood_light" if noise(i, 102) > .6 else "wood")
    for y in (.5, 1.6):
        n.box((3, .12, .07), (0, y, -1.36), "wood_dark")
    beam(n, -1.5, -1.32, -.2, 2.5, 1.2, 1.38, "wood_dark")
    n.rod((-1.41, 1.8, 1.29), (-.8, 2.45, 1.29), .06, "wood", sides=4)
    beam(n, -1.5, 1.5, 2.44, 2.62, 1.2, 1.38, "wood_dark", 2)
    slope = atan2(.5, 3)
    for x in (-1.1, 0, 1.1):
        n.box((.11, .13, 3.3), (x, 2.34, 0), "wood_dark", (-slope, 0, 0))
    for r in range(6):
        t = r / 6
        for i in range(6):
            n.box((.5, .05, .68), (-1.25 + i * .5 + .02 * noise(r, i), 2.18 + .55 * t + .035 + .01 * noise(i, r), -1.42 + 3.1 * t), "shingle" if noise(i, r, 103) > -.5 else "shingle_dark",
                  (-slope + .05, .03 * noise(i, r, 5), 0))


@model
def prop_city_goods_a(m):
    """Stacked goods, about 0.9 x 0.8 m."""
    n = m.node()
    barrel(n, (-.2, 0, -.05))
    sack(n, (.32, 0, .12), .5, key=2)
    sack(n, (.26, 0, -.26), .44, "straw", key=4)


@model
def prop_city_goods_b(m):
    n = m.node()
    crate(n, (0, 0, 0), (.74, .5, .6), None, .08, 1)
    crate(n, (-.06, .5, -.02), (.5, .36, .46), ("straw", "cloth"), -.25, 2)


@model
def prop_city_goods_c(m):
    """Split firewood."""
    n = m.node()
    for r in range(4):
        for i in range(5 - r):
            n.lathe([(.095, -.36), (.095, .36)], (-.38 + i * .19 + r * .095, .09 + r * .165, .02 * noise(i, r)), "bark" if noise(i, r, 7) > 0 else "wood_light", 6, (pi / 2, 0, 0), .9)


@model
def prop_city_well(m):
    """Well, 1.7 m across."""
    n = m.node()
    for r in range(3):
        for i in range(9):
            a0, a1 = (i + .5 * (r % 2)) * tau / 9 + .02, (i + 1 + .5 * (r % 2)) * tau / 9 - .02
            lo, hi = -.1 + r * .3, .185 + r * .3
            o, q = .82 + .025 * noise(r, i) - r * .02, .58
            ring = [(o, a0), (o, a1), (q, a1), (q, a0)]
            verts = [(p * sin(a), y, p * cos(a)) for y in (lo, hi) for p, a in ring]
            n.add(verts, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], pick(STONES, r, i, 111))
    for i in range(7):
        a = (i + .5) * tau / 7
        n.box((.66, .11, .36), (.71 * sin(a), .84, .71 * cos(a)), "stone_light" if i % 3 else "stone", (0, a, 0), bevel=.025, rough=.012)
    n.lathe([(.57, .3), (.57, .32)], (0, 0, 0), "iron", 10)
    for s in (-1, 1):
        beam(n, s * .84 - .075, s * .84 + .075, -.1, 2.15, -.075, .075, "wood", s)
        for z in (-1, 1):
            n.rod((s * .84, 1.75, 0), (s * .84, 2.15, z * .42), .04, "wood_dark", sides=4)
    n.lathe([(.075, -.95), (.075, .95)], (0, 1.62, 0), "wood_dark", 8, (0, 0, pi / 2))
    n.lathe([(.12, -.28), (.12, .28)], (0, 1.62, 0), "rope", 8, (0, 0, pi / 2))
    n.box((.04, .34, .04), (.98, 1.5, 0), "iron")
    n.box((.18, .04, .04), (1.07, 1.35, 0), "iron")
    n.rod((.1, 1.56, .11), (.1, 1.12, .11), .015, "rope", sides=4)
    n.lathe([(.12, 0), (.16, .26), (.13, .26), (.0, .1)], (.1, .84, .11), "wood", 8)
    for s in (-1, 1):
        for r in range(2):
            for i in range(5):
                n.box((.46, .05, .42), (-.92 + i * .46, 2.62 - r * .24, s * (.17 + r * .34)), "shingle" if noise(i, r, s, 9) > -.3 else "shingle_dark", (s * .62, 0, .02 * noise(i, r)), bevel=.01)
    n.box((2.36, .09, .16), (0, 2.76, 0), "wood_dark")


@model
def prop_city_grave_a(m):
    """Leaning headstone, 0.8 wide, 1.2 tall, and its slab in front (+Z)."""
    n = m.node()
    n.slab([(-.36, -.35), (.36, -.35), (.38, .72), (.27, .96), (0, 1.08), (-.27, .96), (-.38, .72)], .2, (0, 0, 0), "stone", (-.09, 0, .06), .03, .012)
    n.box((.09, .5, .03), (-.02, .62, .1), "stone_dark", (-.09, 0, .06))
    n.box((.32, .09, .03), (-.03, .7, .1), "stone_dark", (-.09, 0, .06))
    n.box((.84, .2, 1.4), (.03, .0, .85), "stone_dark", (0, .06, .03), bevel=.04, rough=.025)


@model
def prop_city_grave_b(m):
    """Broken cross over a low mound of stones."""
    n = m.node()
    n.box((.5, .3, .4), (0, .1, 0), "stone_dark", bevel=.04, rough=.02)
    n.box((.2, 1.0, .18), (0, .68, 0), "stone", (.05, 0, -.08), bevel=.03, rough=.012)
    n.box((.74, .19, .17), (.03, .86, .0), "stone", (.05, 0, -.08), bevel=.03, rough=.012)
    for i in range(9):
        n.ball((.34, .2, .3), ((i % 3 - 1) * .26 + .05 * noise(i, 1), .06, .42 + (i // 3) * .32), pick(STONES, i, 3), (0, i, 0), rough=.02)


@model
def prop_city_altar(m):
    """Defiled altar, 2 x 2.4 m, 1.6 m tall, ember bowl in the middle."""
    n = m.node()
    for i, (w, d) in enumerate(((2.0, 2.4), (1.62, 2.0), (1.24, 1.6))):
        for k in range(4):
            x, z = (-1 if k % 2 else 1), (-1 if k // 2 else 1)
            n.box((w / 2 - .012, .28, d / 2 - .012), (x * w / 4, .09 + i * .27, z * d / 4), pick(STONES, i, k, 121), (0, .02 * noise(i, k), 0), bevel=.03, rough=.018)
    n.box((.72, .5, .9), (0, .98, 0), "stone_dark", bevel=.05, rough=.02, top=(.84, .84))
    n.box((1.1, .16, 1.36), (0, 1.29, 0), "stone_light", (0, .03, 0), bevel=.04, rough=.02)
    n.lathe([(.24, 1.37), (.38, 1.52), (.34, 1.55), (.27, 1.47)], (0, 0, 0), "iron", 10)
    n.lathe([(.29, 1.47), (.29, 1.5)], (0, 0, 0), "ember", 10)
    for k in range(4):
        a = (k + .5) * tau / 4
        x, z = .82 * (1 if sin(a) > 0 else -1), 1.02 * (1 if cos(a) > 0 else -1)
        n.tube([(x, .2, z), (x * 1.03, .85, z * 1.03), (x * .93, 1.32, z * .93), (x * .72, 1.62, z * .76)], [.1, .085, .055, 0], "stone_dark", 5)


@model
def prop_city_wreck(m):
    """Plundered cart on its side, 3.6 m around."""
    n, lean = m.node(), .42
    c, s = cos(lean), sin(lean)
    at = lambda x, y, z: (x * c - y * s, .78 + x * s + y * c, z)
    for i in range(6):
        if i != 3:
            n.box((.29, .06, 3.1 - .3 * (i == 4)), at(-.8 + i * .32, 0, .1 * (i == 4)), "wood_light" if i == 1 else "wood", (0, 0, lean))
    for z in (-1.2, 0, 1.2):
        n.box((1.95, .12, .14), at(0, -.1, z), "wood_dark", (0, 0, lean))
    for side in (-1, 1):
        for y in (.18, .44):
            n.box((.05, .2, 3.1 if side < 0 or y < .3 else 1.7), at(side * .95, y, 0 if side < 0 or y < .3 else -.7), "wood", (0, 0, lean))
        for z in (-1.4, -.45, .5, 1.4):
            n.box((.09, .62, .09), at(side * 1.0, .26, z), "wood_dark", (0, 0, lean))

    def wheel(at, rot):
        n.lathe([(.52, -.05), (.62, -.05), (.62, .05), (.52, .05), (.52, -.05)], at, "wood_dark", 12, rot)
        n.lathe([(.11, -.1), (.11, .1)], at, "iron", 8, rot)
        from kit import spin
        from mathutils import Vector
        for k in range(6):
            a = k * tau / 6
            d = spin(rot) @ Vector((cos(a), 0, sin(a)))
            n.rod([p + q * .1 for p, q in zip(at, d)], [p + q * .54 for p, q in zip(at, d)], .035, "wood", sides=4)

    wheel((-1.12, .56, .95), (0, 0, pi / 2 - .12))
    wheel((1.5, .1, -1.15), (.1, .3, .06))
    n.rod((0, .7, 1.5), (.35, .1, 1.78), .06, "wood_dark", sides=5)
    sack(n, (-1.35, -.02, -.6), .42, key=3)
    n.lathe([(.2, 0), (.26, .2), (.26, .45), (.2, .65)], (.9, .22, 1.2), "wood", 8, (0, .6, pi / 2))
    n.sheet([[(-.6 + .5 * i, .05 + .05 * noise(i, k), 1.0 + .3 * k) for k in range(3)] for i in range(4)], "cloth", .03)
    for i in range(4):
        n.box((.5 + .3 * noise(i, 4), .05, .13), (.4 + .9 * noise(i, 5), .04, -.4 + 1.2 * noise(i, 6)), "wood", (0, i * 1.1, 0))


# --- furniture ---

@model
def prop_city_bar(m):
    """1 m of a counter, 1.2 tall, 1 deep; the guests stand on +Z."""
    n = m.node()
    n.box((1.0, .09, 1.1), (0, 1.155, 0), "wood_light", bevel=.022)
    n.box((1.0, 1.02, .72), (0, .56, -.05), "wood_dark")
    for i in range(3):
        for s in (-1, 1):
            block_at = -.335 + i * .333
            n.box((.31, .8, .04), (block_at, .62, -.05 + s * .37), "wood", bevel=.01)
    for s in (-1, 1):
        n.box((1.0, .12, .08), (0, 1.05, -.05 + s * .38), "wood_dark")
        n.box((1.0, .16, .1), (0, .1, -.05 + s * .38), "wood_dark")


@model
def prop_city_table(m):
    """Table with stools pushed under it, 1.8 x 1.8, 0.9 tall."""
    n = m.node()
    for i in range(5):
        n.box((.352, .07, 1.78 - .03 * (i % 2)), (-.72 + i * .36, .86, 0), "wood_light" if i in (1, 4) else "wood", bevel=.014)
    for z in (-.62, .62):
        n.box((1.6, .1, .12), (0, .78, z), "wood_dark")
        for x in (-.66, .66):
            n.rod((x, .76, z), (x * 1.12, 0, z * 1.1), .065, "wood_dark", .05, 6)
    n.box((.1, .08, 1.2), (0, .3, 0), "wood_dark")
    for k in range(4):
        a = k * tau / 4 + .25
        x, z = .84 * sin(a), .84 * cos(a)
        n.lathe([(.18, .44), (.2, .46), (.2, .5), (.17, .52)], (x, 0, z), "wood", 8)
        for j in range(3):
            b = j * tau / 3 + k
            n.rod((x + .1 * sin(b), .45, z + .1 * cos(b)), (x + .18 * sin(b), 0, z + .18 * cos(b)), .025, "wood_dark", sides=4)
    n.lathe([(.05, .9), (.06, .92), (.02, .94), (.02, 1.08)], (.1, 0, .05), "iron", 6)
    n.lathe([(.022, 1.06), (.022, 1.16)], (.1, 0, .05), "cloth_pale", 6)


@model
def prop_city_wares(m):
    """Mugs, a jug, a bowl and a loaf for 1 m of counter; stands at y = 0."""
    n = m.node()
    jug(n, (-.3, 0, -.1), .34, "cloth")
    for x, z in ((-.05, .18), (.12, .02)):
        n.lathe([(.05, 0), (.055, .13), (.042, .13), (0, .04)], (x, 0, z), "wood_dark", 7)
        n.box((.02, .08, .05), (x + .065, .065, z), "iron")
    n.lathe([(.07, 0), (.16, .08), (.14, .08), (0, .03)], (.33, 0, .12), "wood", 9)
    n.ball((.24, .12, .16), (.3, .06, -.2), "straw", (0, .6, 0))


@model
def prop_city_bed(m):
    """1.2 x 2.2 m; the head is at -Z."""
    n = m.node()
    for x in (-.54, .54):
        for z, high in ((-1.04, 1.05), (1.04, .66)):
            beam(n, x - .055, x + .055, 0, high, z - .055, z + .055, "wood_dark", x + z)
        beam(n, x - .035, x + .035, .24, .42, -1, 1, "wood", x)
    for y, h in ((.62, .24), (.88, .2)):
        n.box((1.0, h, .05), (0, y, -1.04), "wood", bevel=.012)
    n.box((1.0, .24, .05), (0, .46, 1.04), "wood", bevel=.012)
    n.box((1.02, .22, 1.96), (0, .42, 0), "straw", bevel=.05, rough=.02)
    n.box((.74, .16, .4), (.02, .59, -.74), "cloth_pale", (.14, .05, 0), bevel=.05, rough=.02)
    rows = []
    for k in range(7):
        z = -.36 + k * .22
        rows.append([(x, y + .018 * noise(k, i, 131), z) for i, (x, y) in enumerate(((-.62, .3), (-.57, .56), (-.2, .6), (.2, .59), (.57, .56), (.62, .26)))])
    n.sheet(rows[::-1], "cloth", .03)
    n.box((1.1, .05, .24), (0, .6, -.4), "cloth_pale", (0, .03, 0), bevel=.02, rough=.012)


@model
def prop_city_shelf(m):
    """2 m of store shelves, 2 tall, 0.9 deep, filled; open to +Z and -Z."""
    n = m.node()
    for x in (-.95, .95):
        for z in (-.38, .38):
            beam(n, x - .045, x + .045, 0, 2, z - .045, z + .045, "wood_dark", x + z)
    for y in (.16, .78, 1.38, 1.94):
        n.box((1.96, .06, .86), (0, y, 0), "wood", bevel=.012)
    sack(n, (-.62, .19, 0), .42, key=1)
    sack(n, (-.2, .19, .08), .38, "straw", key=2)
    crate(n, (.45, .19, 0), (.7, .36, .6), ("straw", "cloth"), .04)
    for i in range(4):
        jug(n, (-.72 + i * .24, .81, .12 - .2 * (i % 2)), .34 + .06 * noise(i, 1), ("cloth", "stone_light", "wood", "cloth")[i])
    for i in range(3):
        n.lathe([(.11, -.3), (.11, .3)], (.3 + i * .23, .92, 0), ("cloth_pale", "cloth", "straw")[i], 7, (pi / 2, 0, 0))
    crate(n, (-.5, 1.41, 0), (.66, .3, .56), None, -.05, 1)
    for i in range(3):
        n.lathe([(.12 - .01 * i, 0), (.14, .06), (.12, .06), (0, .02)], (.2, 1.41 + i * .055, .05), "iron", 8)
    barrel(n, (.62, 1.41, 0), .19, .46)


@model
def prop_city_hearth(m):
    """Open fireplace, 1 deep (x), 0.9 tall, 2 wide (z); the mouth looks +X. Logs lie inside; the game adds the flame."""
    n = m.node()
    n.box((1.06, .2, 2.06), (0, .06, 0), "stone_dark", bevel=.03, rough=.015)
    n.box((.3, .14, 1.7), (.56, .05, 0), "stone_light", bevel=.03, rough=.015)
    for s in (-1, 1):
        for i, (y, h) in enumerate(((.16, .24), (.4, .22), (.62, .2))):
            n.box((.96 - .05 * i, h - .012, .32 - .02 * i), (-.02, y + h / 2, s * .84), pick(STONES, i, s, 141), bevel=.028, rough=.014)
    for i in range(3):
        n.box((.2, .66, .52), (-.4, .48, -.52 + i * .52), pick(STONES, i, 142), bevel=.02, rough=.012)
    for i in range(5):
        z = -.74 + i * .37
        n.box((.8, .2, .34), (.06, .84 + .035 * (1 - abs(i - 2) / 2), z), "stone_light" if i == 2 else pick(STONES, i, 143), ((i - 2) * .06, 0, 0), bevel=.028, rough=.012)
    n.box((.98, .1, 2.14), (.02, .99, 0), "wood_dark", bevel=.025, rough=.012)
    for i in range(4):
        n.lathe([(.075, -.36), (.075, .36)], (.04 + .06 * (i % 2), .26 + .13 * (i // 2), -.26 + .4 * (i % 2) + .1 * (i // 2)), "bark", 6, (pi / 2, .7 * (1 if i % 2 else -1), 0))
    n.lathe([(.44, .17), (.36, .2)], (.02, 0, 0), "ember", 9)


@model
def prop_city_lantern(m):
    """Hanging lantern; the flame is at y = 0, the hook at 0.75."""
    n = m.node()
    n.rod((0, .3, 0), (0, .76, 0), .014, "iron", sides=4)
    n.lathe([(.17, .15), (.12, .22), (.03, .31)], (0, 0, 0), "iron", 6)
    n.lathe([(.14, -.19), (.16, -.15), (.14, -.13)], (0, 0, 0), "iron", 6)
    n.lathe([(.07, -.13), (.09, -.04), (.03, .12)], (0, 0, 0), "glow", 6)
    for k in range(6):
        a = (k + .5) * tau / 6
        n.rod((.135 * sin(a), -.14, .135 * cos(a)), (.135 * sin(a), .17, .135 * cos(a)), .011, "iron", sides=3)


@model
def prop_lease_chest(m):
    """The strongbox of a rented guild hall: 1.6 x 1.0, 1.5 tall with its raised lid; front -Z. Holds the lease deed."""
    n = m.node()
    n.box((1.6, .16, 1.0), (0, .08, 0), "stone", bevel=.03, rough=.012)
    for y in (.3, .52, .74):
        n.box((1.44, .205, .8), (0, y, 0), "wood" if y != .52 else "wood_light", bevel=.018, rough=.008)
    for x in (-.62, 0, .62):
        n.box((.13, .74, .86), (x, .52, 0), "iron", bevel=.014)
    n.box((1.5, .07, .87), (0, .87, 0), "iron", bevel=.014)
    # Half-raised lid.
    lid, c, s = 1.05, cos(1.05), sin(1.05)
    for k in range(5):
        a = pi * (k + .5) / 5
        z, y = .4 * cos(a) - .4, .24 * sin(a)
        n.box((1.44, .07, .27), (0, .92 + y * c - z * s * .8, .42 + z * c + y * s * .8), "wood" if k % 2 else "wood_light", (lid + (pi / 2 - a) * .8, 0, 0))
    n.box((.3, .34, .06), (0, .6, -.44), "gold", bevel=.02)
    n.box((.06, .13, .03), (0, .58, -.475), "iron")
    n.box((.62, .03, .4), (.1, .915, -.04), "cloth_pale", (.05, .2, 0))
    n.lathe([(.05, 0), (.05, .02)], (.26, .94, -.14), "cloth", 8)
    for i in range(4):
        n.lathe([(.07, 0), (.07, .03)], (-.42 + .1 * (i % 2), .905 + .032 * (i // 2), -.12 + .13 * (i % 2)), "gold", 8)


# --- caves ---

def cave_rock(m, key, lean):
    """Broken strata filling a 1 x 1 x 1 box around the pivot: each bed is a craggy hull, stepping back upwards."""
    import bmesh
    n, y, beds = m.node(), -.5, 5
    weights = [1 + .45 * noise(key, r, 1) for r in range(beds)]
    for r in range(beds):
        high = weights[r] / sum(weights)
        wide = .5 - (.035 + .03 * lean) * r - .05 * (noise(key, r, 2) > .2)
        dx, dz = .05 * noise(key, r, 3), .05 * noise(key, r, 4)
        bm = bmesh.new()
        for level, pull in ((0, .93), (.3, 1), (.82, .97), (1, .84)):
            for i in range(9):
                a = (i + .3 * noise(key, r, i) + .4 * r) * tau / 9
                # Squarer than a circle, so that neighbours in a wall meet.
                far = wide * pull * min(1.22, 1 / max(abs(sin(a)), abs(cos(a)))) * (1 + .11 * noise(key, r, i, 5))
                bm.verts.new((max(-.5, min(.5, far * sin(a) + dx)), y + high * 1.04 * level + .012 * noise(key, i, level), max(-.5, min(.5, far * cos(a) + dz))))
        bmesh.ops.convex_hull(bm, input=list(bm.verts))
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=.2, verts=list(bm.verts), edges=list(bm.edges))
        n._solid(bm, ("stone", "stone", "stone_light", "stone", "stone_dark")[(r + key) % 5], (0, 0, 0), (0, 0, 0), 0, 0)
        y += high
    for i in range(3):
        a = tau * (i + noise(key, i, 31)) / 3
        n.ball((.3, .2, .28), (.38 * sin(a), -.44, .38 * cos(a)), "stone", (i, key, 0), rough=.03)


@model
def prop_cave_rock_a(m):
    cave_rock(m, 3, 0)


@model
def prop_cave_rock_b(m):
    cave_rock(m, 8, 1)


@model
def prop_cave_rock_c(m):
    cave_rock(m, 15, .5)


def main(names=()):
    for name in sys.argv[1:] or names or [k for k in BUILDERS]:
        made = Model(name)
        BUILDERS[name](made)
        if name.startswith("prop_city_"):
            FAR[0] = True
            twin = Model(name)
            BUILDERS[name](twin)
            FAR[0] = False
            twin.nodes[0].name = "Far"
            made.nodes += twin.nodes
        made.save()


if __name__ == "__main__":
    main()
