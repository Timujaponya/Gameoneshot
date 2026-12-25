"""Inner Domain parts (B7, V-117): the floating isle, its paving, the memory wall, the colonnade, the terrace, the Echo and
the statue of each class.

Stamped parts (MeshKit) follow the city rule: x along the edge or wall, y up, the face looking +Z; each carries a second,
sparse mesh, Far. The statues and prop_echo are placed whole and look -Z like every character.
Paint names and tones are MeshKit.COLORS; mat_essence_accent takes the colour of the owner's class."""
import sys
from math import atan2, cos, hypot, pi, sin, tau

from kit import BUILDERS, FAR, PAINT, Model, model, noise, spin  # first: it loads bpy, which brings the two below
import bmesh
from mathutils import Vector

# Same tones as MeshKit.COLORS.
PAINT.update({
    "slab": ("3B3A45", .92, 0), "slab_dark": ("302F3A", .95, 0), "slab_light": ("545362", .9, 0),
    "wood": ("33251A", .9, 0), "wood_dark": ("1D1610", .9, 0), "iron": ("212124", .6, .7),
    "essence_line": ("806BD9", .5, 0), "essence_accent": ("806BD9", .5, 0),
})
STONES = ("slab", "slab_light", "slab", "slab_dark")
WHOLE = ("prop_essence_statue", "prop_echo_light")


def pick(options, *key):
    return options[int((noise(*key) + 1) * .4999 * len(options))]


def flag(n, outline, top, mat, deep=.08, inset=.025):
    """A paving stone: outline (x, z), its sides leaning in. Its unseen bottom is dropped through Node.hidden."""
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1])) > 0:
        outline = outline[::-1]
    if FAR[0]:
        n.add([(x, top, z) for x, z in outline], [tuple(range(len(outline)))], mat)
        return
    cx, cz = (sum(p[i] for p in outline) / len(outline) for i in (0, 1))
    pulled = [(x + (cx - x) * inset / max(.05, hypot(cx - x, cz - z)), z + (cz - z) * inset / max(.05, hypot(cx - x, cz - z)))
              for x, z in outline]
    count = len(outline)
    verts = [(x, top - deep, z) for x, z in outline] + [(x, top, z) for x, z in pulled]
    faces = [tuple(range(count))[::-1], tuple(range(count, 2 * count))]
    faces += [(i, (i + 1) % count, count + (i + 1) % count, count + i) for i in range(count)]
    n.add(verts, faces, mat)


def crag(n, at, size, mat, key, around=8, taper=.8, flat=False):
    """A broken block of bedrock: the hull of a few uneven rings. taper narrows its foot."""
    bm = bmesh.new()
    rings = ((-.5, taper * .85), (.5, .92)) if FAR[0] else ((-.5, taper * .8), (-.15, taper + (1 - taper) * .6), (.3, 1), (.5, .86))
    around = 5 if FAR[0] else around
    for level, wide in rings:
        for i in range(around):
            a = (i + .35 * noise(key, i, 1)) * tau / around
            far = .5 * wide * min(1.2, 1 / max(abs(sin(a)), abs(cos(a)))) * (1 + .13 * noise(key, i, level, 2))
            lift = 0 if flat and level > .4 else .07 * noise(key, i, level, 3)
            bm.verts.new((far * sin(a) * size[0], (level + lift) * size[1], far * cos(a) * size[2]))
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    if not FAR[0]:
        bmesh.ops.dissolve_limit(bm, angle_limit=.24, verts=list(bm.verts), edges=list(bm.edges))
    n._solid(bm, mat, at, (0, 0, 0), 0, 0)


# --- the isle ---

def isle_edge(m, key):
    """2 m of shore; the shore line is z = 0. Ledges step outwards below it, so that the rock shows from above."""
    n = m.node()
    n.hidden = [(0, 0, -1)]
    beds = [(-.52, .6, .28, .85, 3, "slab"), (-1.05, .85, .42, 1.35, 2, "slab_light"), (-1.75, 1.05, .5, 1.6, 2, "slab"),
            (-2.75, 1.3, .22, 1.7, 2, "slab_dark"), (-3.9, 1.5, -.35, 1.6, 1, "slab_dark")]
    for r, (y, tall, out, deep, count, mat) in enumerate(beds):
        for i in range(count):
            wide = 2.35 / count
            x = -1.17 + (i + .5) * wide + .12 * noise(key, r, i)
            crag(n, (x, y + .1 * noise(key, r, i, 2), out - .2 + .3 * noise(key, r, i, 3)),
                 (wide * 1.22, tall * (1.12 + .2 * noise(key, r, i, 4)), deep), mat, key * 31 + r * 7 + i)
    n.hide_until = len(n.faces)
    x = -1.02
    for i in range(3):
        wide = .68 + .16 * noise(key, i, 6)
        tall = .19 + .21 * noise(key, i, 7)
        if noise(key, i, 9) < .3:
            n.box((wide - .05, .3 + tall, .42 + .1 * noise(key, i, 8)), (x + wide / 2, tall / 2 - .15, .13 + .05 * noise(key, i, 5)),
                  pick(("slab_light", "slab"), key, i), (0, .06 * noise(key, i, 3), .03 * noise(key, i, 4)), .04, (.95, .9), .02)
        x += wide


@model
def prop_isle_edge_a(m):
    isle_edge(m, 1)


@model
def prop_isle_edge_b(m):
    isle_edge(m, 5)


@model
def prop_isle_edge_c(m):
    isle_edge(m, 11)


@model
def prop_isle_core(m):
    """The hanging root, 10 m in radius: it starts inside the shore pieces and ends in a few splinters."""
    n = m.node()
    crag(n, (0, -3.2, 0), (17, 5, 17), "slab_dark", 3, 12, .75)
    for i in range(7):
        a = i * tau / 7 + .3 * noise(i, 1)
        r = 4.6 + 1.4 * noise(i, 2)
        crag(n, (r * sin(a), -6.2 + noise(i, 3), r * cos(a)), (5, 5 + noise(i, 4), 4.6), pick(("slab_dark", "slab"), i), 20 + i, 7, .3)
    crag(n, (.6, -8.2, -.4), (6.5, 7, 6), "slab_dark", 41, 8, .15)


@model
def prop_isle_rock(m):
    """A crumb of the isle adrift in the void, about 2 m; its top is flat and split by a vein of essence."""
    n = m.node()
    crag(n, (0, -.3, 0), (2, .7, 1.7), "slab_light", 61, 9, .85, True)
    crag(n, (.1, -.95, -.05), (1.6, 1.1, 1.3), "slab", 62, 8, .5)
    crag(n, (-.05, -1.8, .1), (.95, 1.4, .8), "slab_dark", 63, 7, .2)
    crag(n, (.72, -.85, .4), (.6, .9, .6), "slab", 64, 6, .3)
    n.shard(.55, .1, (-.34, -.04, .12), "essence_line", (.12, 0, .22))
    n.shard(.26, .06, (-.42, -.03, .26), "essence_line", (.55, 1, .5))


# --- paving ---

def paver(m, cuts, key):
    """1.6 m square of flags whose top is y = 0. cuts: outlines in 0..1."""
    n = m.node()
    n.hidden = [(0, -1, 0)]
    for i, outline in enumerate(cuts):
        cx, cz = (sum(p[k] for p in outline) / len(outline) for k in (0, 1))
        placed = []
        for x, z in outline:
            gap = .022
            placed.append(((x - .5) * 1.6 + (gap if x < cx else -gap), (z - .5) * 1.6 + (gap if z < cz else -gap)))
        flag(n, placed, -.004 - .014 * abs(noise(key, i)), STONES[(i + key) % 4])


@model
def prop_domain_paver_a(m):
    paver(m, [[(0, 0), (.62, 0), (.62, .6), (0, .6)], [(.62, 0), (1, 0), (1, .38), (.62, .38)],
              [(.62, .38), (1, .38), (1, 1), (.62, 1)], [(0, .6), (.62, .6), (.62, 1), (0, 1)]], 0)


@model
def prop_domain_paver_b(m):
    paver(m, [[(0, 0), (.44, 0), (.52, .3), (.4, .55), (0, .55)], [(.44, 0), (1, 0), (1, .5), (.52, .3)],
              [(.52, .3), (1, .5), (1, 1), (.55, 1), (.4, .55)], [(0, .55), (.4, .55), (.55, 1), (0, 1)]], 2)


@model
def prop_domain_paver_c(m):
    paver(m, [[(0, 0), (1, 0), (1, .68), (.45, .68), (0, .68)], [(0, .68), (.45, .68), (.45, 1), (0, 1)],
              [(.45, .68), (1, .68), (1, 1), (.45, 1)]], 1)


def arc(r, a0, a1, steps):
    return [(r * sin(a0 + (a1 - a0) * i / steps), r * cos(a0 + (a1 - a0) * i / steps)) for i in range(steps + 1)]


def stone_ring(n, r0, r1, count, top, key, mats, joint=.03, steps=2, turn=0.0):
    for i in range(count):
        a0, a1 = turn + i * tau / count + joint / r1 * .5, turn + (i + 1) * tau / count - joint / r1 * .5
        flag(n, arc(r1, a0, a1, steps) + arc(r0, a1, a0, 1), top - .008 * abs(noise(key, i)), mats[(i * 7 + key) % len(mats)])


def light_ring(n, r0, r1, count, top, breaks=1):
    for i in range(count):
        if breaks and i % (count // 4) == 0:
            continue
        flag(n, arc(r1, i * tau / count, (i + .9) * tau / count, 1) + arc(r0, (i + .9) * tau / count, i * tau / count, 1), top, "essence_line", .03, .008)


@model
def prop_guest_circle(m):
    """Where guests appear: 6.2 m across, a couple of centimetres above the paving."""
    n = m.node()
    n.hidden = [(0, -1, 0)]
    flag(n, arc(3.1, 0, tau * 27 / 28, 27), .008, "slab_dark", .05)
    stone_ring(n, 2.5, 3.05, 20, .03, 1, ("slab_light", "slab", "slab_light"))
    light_ring(n, 2.3, 2.4, 32, .026)
    stone_ring(n, 1.42, 2.22, 12, .03, 2, ("slab", "slab_light", "slab_dark"), turn=.19)
    light_ring(n, 1.26, 1.32, 20, .026, 0)
    stone_ring(n, .42, 1.18, 8, .034, 3, ("slab_light", "slab"), turn=.33)
    light_ring(n, .26, .32, 12, .036, 0)
    flag(n, arc(.2, 0, tau * 7 / 8, 7), .036, "slab_light", .03, .01)
    for i in range(4):
        a = i * tau / 4 + .45 * tau / 32
        spot = lambda r, s: (r * sin(a) + s * cos(a), r * cos(a) - s * sin(a))
        # A thorn of light runs through each break in the ring.
        flag(n, [spot(2.0, 0), spot(2.45, .13), spot(3.0, 0), spot(2.45, -.13)], .04, "essence_line", .03, .01)


@model
def prop_echo_circle(m):
    """The Echo hangs over it: 3.6 m across."""
    n = m.node()
    n.hidden = [(0, -1, 0)]
    flag(n, arc(1.8, 0, tau * 23 / 24, 23), .008, "slab_dark", .05)
    stone_ring(n, 1.32, 1.76, 14, .028, 4, ("slab_light", "slab"))
    light_ring(n, 1.16, 1.23, 24, .024)
    stone_ring(n, .5, 1.08, 8, .03, 5, ("slab", "slab_light", "slab_dark"), turn=.2)
    for i in range(8):
        a = i * tau / 8 + .45 * tau / 24
        long = .46 if i % 2 else .98
        flag(n, [(.09 * sin(a - pi / 2), .09 * cos(a - pi / 2)), (long * sin(a), long * cos(a)), (.09 * sin(a + pi / 2), .09 * cos(a + pi / 2))],
             .036, "essence_line", .03, .008)


# --- memory wall and colonnade ---

def memory_wall(m, key, tall):
    """1.5 m of wall, 3 m high and 0.6 m thick around the pivot; what it remembers is cut into the +Z face."""
    n = m.node()
    n.box((1.5, .22, .82), (0, .11, 0), "slab_dark", bevel=.03)
    n.box((1.5, .2, .7), (0, .32, 0), "slab", bevel=.03)
    n.box((1.36, tall - .67, .4), (0, .42 + (tall - .67) / 2, 0), "slab_dark")
    for s in (-1, 1):
        # Half of the pilaster that the neighbour completes.
        n.box((.13, tall - .7, .56), (s * .685, .4 + (tall - .7) / 2, 0), "slab_light", bevel=.02)
    # The written face: three worn plates, a step behind the pilasters.
    y = .46
    for i, share in enumerate((.3, .42, .28)):
        high = (tall - .72) * share
        n.box((1.2, high - .02, .1), (0, y + high / 2, .2 + .012 * noise(key, i)), ("slab", "slab_light", "slab")[i], bevel=.015)
        n.box((1.2, high - .02, .1), (0, y + high / 2, -.2), "slab", bevel=.015)
        y += high
    wide = .5
    for k in range(3):
        a, b = -.75 + k * wide, -.75 + (k + 1) * wide
        rise = .1 * noise(key, k, 3)
        n.box((b - a - .015, .26 + rise, .7), ((a + b) / 2, tall - .24 + rise / 2, 0), pick(("slab_light", "slab"), key, k), (0, 0, .02 * noise(key, k, 5)), .03, (.96, .9), .012)
    face = .262
    # Its sign, then lines of a script nobody reads.
    top = tall - .66
    if key % 3 == 0:
        n.lathe([(.1, 0), (.1, .03)], (0, top, face - .02), "essence_line", 4, (pi / 2, 0, 0), phase=0)
    elif key % 3 == 1:
        for s in (-1, 1):
            n.box((.04, .26, .025), (s * .07, top, face), "essence_line", (0, 0, s * .5))
    else:
        n.lathe([(.12, 0), (.12, .03)], (0, top, face - .02), "essence_line", 6, (pi / 2, 0, 0))
    row = top - .3
    line = 0
    while row > .62:
        x = -.5
        # Some lines are worn away.
        if noise(key, line, 4) > .6:
            row -= .23
            line += 1
            continue
        end = .5 * (.35 + .65 * abs(noise(key, line, 8))) if line % 3 == 2 else .5
        word = 0
        if FAR[0]:
            n.box((end - x, .1, .025), ((x + end) / 2, row, face), "essence_line")
            x = end
        while x < end - .06:
            long = min(end - x, .1 + .13 * abs(noise(key, line, word)))
            n.box((long, .05, .025), (x + long / 2, row, face), "essence_line")
            if noise(key, line, word, 2) > .25:
                n.box((.03, .1 + .05 * noise(key, line, word, 6), .025), (x + long * (.5 + .4 * noise(key, word, line)), row + .03 * noise(word, line, key), face), "essence_line")
            x += long + .05
            word += 1
        row -= .23
        line += 1


@model
def prop_memory_wall_a(m):
    memory_wall(m, 3, 3.0)


@model
def prop_memory_wall_b(m):
    memory_wall(m, 7, 2.86)


@model
def prop_memory_wall_c(m):
    memory_wall(m, 11, 2.94)


@model
def prop_memory_wall_d(m):
    memory_wall(m, 16, 2.8)


@model
def prop_memory_wall_e(m):
    memory_wall(m, 21, 2.97)


@model
def prop_domain_pillar(m):
    """0.8 x 3.6 x 0.8."""
    n = m.node()
    n.box((.8, .2, .8), (0, .1, 0), "slab_dark", bevel=.03)
    n.lathe([(.38, .2), (.4, .27), (.38, .34), (.3, .4), (.33, .46), (.28, .52)], (0, 0, 0), "slab_light", 12)
    # Fluted: every second corner is drawn in.
    count = 16
    verts, faces = [], []
    rows = [(.28, .5), (.275, 1.4), (.262, 2.2), (.235, 2.86)] if not FAR[0] else [(.26, .5), (.225, 2.86)]
    count = 6 if FAR[0] else count
    for r, y in rows:
        for i in range(count):
            a = i * tau / count
            deep = r * (1 if i % 2 or FAR[0] else .84)
            verts.append((deep * sin(a), y, deep * cos(a)))
    for k in range(len(rows) - 1):
        faces += [(k * count + i, k * count + (i + 1) % count, (k + 1) * count + (i + 1) % count, (k + 1) * count + i) for i in range(count)]
    n.add(verts, faces, "slab")
    n.lathe([(.25, 2.84), (.29, 2.88), (.29, 2.95), (.25, 2.99)], (0, 0, 0), "slab_light", 12)
    n.lathe([(.262, 2.99), (.262, 3.07)], (0, 0, 0), "essence_line", 12)
    n.lathe([(.25, 3.07), (.3, 3.12), (.36, 3.26), (.44, 3.36)], (0, 0, 0), "slab", 8)
    for i in range(4):
        a = (i + .5) * tau / 4
        n.shard(.34, .09, (.33 * sin(a), 3.03, .33 * cos(a)), "slab_light", (.35 * cos(a), 0, -.35 * sin(a)), 4)
    n.box((.8, .24, .8), (0, 3.48, 0), "slab_light", bevel=.035)


@model
def prop_domain_lintel(m):
    """Beam between two pillars: 4 m along x, its foot at y = 0, 0.62 m high."""
    n = m.node()
    x = -2
    for i, wide in enumerate((1.25, 1.5, 1.25)):
        n.box((wide - .012, .34, .56), (x + wide / 2, .17, 0), ("slab", "slab_light", "slab")[i], bevel=.025, rough=.008)
        x += wide
    for s in (-1, 1):
        n.box((3.7, .1 if FAR[0] else .035, .02), (0, .2, s * .29), "essence_line")
    n.box((4, .1, .66), (0, .39, 0), "slab_dark", bevel=.02)
    for i in range(5):
        n.box((.79, .18 + .05 * noise(i, 2), .74), (-1.6 + i * .8, .53, 0), pick(("slab_light", "slab"), i), (0, 0, .012 * noise(i, 1)), .03, (.98, .84))


@model
def prop_domain_lintel_broken(m):
    """The stub of a fallen beam: from the pillar's middle 1.5 m along +x, torn at its end."""
    n = m.node()
    n.box((1.2, .34, .56), (.3, .17, 0), "slab", bevel=.025, rough=.008)
    n.box((.5, .31, .52), (1.03, .165, .01), "slab", (.03, .05, -.04), .03, (.7, .85), .03, (-.07, 0))
    for s in (-1, 1):
        n.box((.9, .1 if FAR[0] else .035, .02), (.4, .2, s * .29), "essence_line")
    n.box((1.35, .1, .66), (.38, .39, 0), "slab_dark", bevel=.02)
    for i in range(2):
        n.box((.72, .18, .74), (.06 + i * .72, .53, 0), ("slab_light", "slab")[i], (0, 0, -.02 * i), .03, (.9, .84), .012)


# --- terrace ---

@model
def prop_domain_deck(m):
    """One board of the terrace: 2 m along x, 0.42 m of floor, its top at y = 0.03."""
    n = m.node()
    n.hidden = [(0, -1, 0)]
    n.box((1.985, .09, .385), (0, -.015, 0), "wood", bevel=.014, rough=.006)
    if not FAR[0]:
        for s in (-1, 1):
            for z in (-.1, .1):
                n.box((.035, .012, .035), (s * .9, .034, z), "iron", (0, .5, 0), top=(.6, .6))


@model
def prop_domain_deck_edge(m):
    """Kerb of the terrace: 1 m along x, a squared beam wide enough to hide the board ends."""
    n = m.node()
    n.box((1.02, .16, .46), (0, 0, 0), "wood_dark", bevel=.025, rough=.008)
    n.box((.08, .18, .49), (.42, 0, 0), "iron", bevel=.01)


# --- the Echo ---

@model
def prop_echo_light(m):
    """The old keeper's light: a flame held by the ribs of a lantern that is no longer there. Pivot in the flame's middle.
    Flame, Ribs and Crumbs turn at different speeds in the game."""
    flame = m.node("Flame")
    flame.lathe([(0, -.2), (.075, -.12), (.1, -.02), (.075, .1), (.035, .22), (0, .36)], (0, 0, 0), "essence_accent", 7)
    ribs = m.node("Ribs")
    for i in range(6):
        a = i * tau / 6
        high = (1, .72, .9, 1, .5, .84)[i]
        spots = [(.05, -.42), (.22, -.36), (.31, -.16), (.31, .1), (.23, .34), (.08, .48)]
        spots = spots[:max(3, round(len(spots) * high))]
        wide = [.012] + [.026] * (len(spots) - 2) + [0 if high < 1 else .014]
        ribs.tube([(r * sin(a), y, r * cos(a)) for r, y in spots], wide, "slab_light", 5)
    ribs.lathe([(0, -.52), (.09, -.45), (.05, -.38)], (0, 0, 0), "slab_light", 6)
    ribs.lathe([(.04, .45), (.1, .5), (.05, .58), (0, .66)], (0, 0, 0), "slab_light", 6)
    crumbs = m.node("Crumbs")
    for i in range(9):
        a = i * tau / 9 + .3 * noise(i, 1)
        r = .52 + .07 * noise(i, 2)
        size = .05 + .025 * noise(i, 3)
        crumbs.lathe([(0, -size), (size * .5, 0), (0, size * 1.5)], (r * sin(a), .12 * noise(i, 4), r * cos(a)), "essence_accent", 4, (noise(i, 5), 0, noise(i, 6)))


# --- statues ---



def facing(up, out):
    """The turn that sends +Y to up and -Z as near to out as it can."""
    y = Vector(up).normalized()
    x = y.cross(-Vector(out)).normalized()
    z = x.cross(y)
    return atan2(-z.y, hypot(z.x, z.z)), atan2(z.x, z.z), atan2(x.y, y.y)


class Figure:
    """A stone person 1.85 m tall, written in human measure and carved GROW times larger on the plinth."""
    GROW = 1.42
    FOOT = .8

    def __init__(self, m):
        n = self.n = m.node()
        n.box((2, .2, 2), (0, .1, 0), "slab_dark", bevel=.04)
        n.box((1.78, .12, 1.78), (0, .26, 0), "slab", bevel=.04)
        n.box((1.5, .34, 1.5), (0, .47, 0), "slab_dark", bevel=.02)
        for i in range(4):
            a = i * tau / 4
            n.box((1.1, .05, .03), (.752 * sin(a), .47, .752 * cos(a)), "essence_accent", (0, a, 0))
        n.box((1.66, .16, 1.66), (0, .72, 0), "slab_light", bevel=.045)

    def at(self, p):
        return tuple(c * self.GROW + (self.FOOT if i == 1 else 0) for i, c in enumerate(p))

    def box(self, size, at, mat="slab_light", rot=(0, 0, 0), bevel=.012, top=(1, 1), shift=(0, 0)):
        self.n.box([s * self.GROW for s in size], self.at(at), mat, rot, bevel * self.GROW, top, 0, [s * self.GROW for s in shift])

    def ball(self, size, at, mat="slab_light", rot=(0, 0, 0), detail=2):
        self.n.ball([s * self.GROW for s in size], self.at(at), mat, rot, detail)

    def tube(self, points, radii, mat="slab_light", sides=7, flat=1.0):
        radii = [r * self.GROW for r in radii] if hasattr(radii, "__len__") else radii * self.GROW
        self.n.tube([self.at(p) for p in points], radii, mat, sides, 0, flat)

    def lathe(self, line, at=(0, 0, 0), mat="slab_light", sides=10, rot=(0, 0, 0), squash=1.0):
        self.n.lathe([(r * self.GROW, y * self.GROW) for r, y in line], self.at(at), mat, sides, rot, squash)

    def slab(self, outline, depth, at, mat="slab_light", rot=(0, 0, 0), bevel=.006):
        self.n.slab([(x * self.GROW, y * self.GROW) for x, y in outline], depth * self.GROW, self.at(at), mat, rot, bevel * self.GROW)

    def shard(self, height, radius, at, mat="essence_accent", rot=(0, 0, 0), sides=5):
        self.n.shard(height * self.GROW, radius * self.GROW, self.at(at), mat, rot, sides)

    def cloth(self, rows, mat="slab", thick=.03):
        self.n.sheet([[self.at(p) for p in row] for row in rows], mat, thick * self.GROW)

    def loft(self, rows, mat="slab", sides=12, square=1.0, keel=1.0, fold=0.0):
        """Rings from the bottom up: (y, half width, front depth, back depth[, x, z]). keel draws out the front corner."""
        verts, faces = [], []
        for k, (y, wide, front, back, *off) in enumerate(rows):
            x, z = off or (0, 0)
            for i in range(sides):
                s, c = (v * max(abs(v), .01) ** (square - 1) for v in (sin(i * tau / sides), cos(i * tau / sides)))
                r = 1 + fold * (1 - k / (len(rows) - 1)) * (1 if i % 2 else -1)
                verts.append(self.at((x + wide * s * r, y + (0 if k else fold * .45 * noise(i, y)), z + c * r * (back if c > 0 else front) * (keel if i * 2 == sides else 1))))
        for k in range(len(rows) - 1):
            faces += [(k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i) for i in range(sides)]
        self.n.add(verts, faces + [tuple(range(sides)), tuple(range(len(verts) - sides, len(verts)))], mat)

    def turn(self, first, pivot, rot):
        """Turns every corner added since the first one."""
        r, p = spin(rot), Vector(self.at(pivot))
        for i in range(first, len(self.n.verts)):
            self.n.verts[i] = r @ (self.n.verts[i] - p) + p

    def mark(self):
        return len(self.n.verts)

    # Body

    def torso(self, mat="slab", wide=1.0, keel=1.0):
        self.loft([(.86, .15, .1, .125), (.97, .165, .115, .13), (1.1, .143, .105, .095), (1.22, .165 * wide, .125, .11), (1.36, .2 * wide, .145, .125),
                   (1.45, .19 * wide, .115, .11), (1.52, .105, .07, .085), (1.57, .062, .056, .062)], mat, keel=keel)

    def head(self, mat="slab_light", beard=False):
        """Bare face, chin at 1.61, crown at 1.9."""
        self.loft([(1.5, .062, .05, .07), (1.63, .056, .045, .07)], mat, 8)
        self.loft([(1.608, .03, .1, -.02), (1.64, .058, .11, .06), (1.69, .073, .107, .09), (1.74, .08, .1, .108), (1.772, .08, .092, .112), (1.788, .084, .114, .113),
                   (1.84, .078, .1, .108), (1.88, .056, .068, .08), (1.9, .02, .02, .03)], mat, keel=1.04)
        self.slab([(-.105, 1.785), (-.15, 1.712), (-.1, 1.7)], .03, (0, 0, 0), mat, (0, -pi / 2, 0), .004)
        for s in (-1, 1):
            self.box((.034, .016, .02), (s * .037, 1.765, -.092), "slab_dark", (0, -s * .3, 0), 0)
        self.box((.05, .009, .02), (0, 1.668, -.105), "slab_dark", bevel=0)
        if beard:
            self.loft([(1.36, .012, .012, .012, 0, -.165), (1.46, .045, .035, .03, 0, -.14), (1.56, .072, .055, .06, 0, -.095), (1.645, .08, .055, .09, 0, -.068), (1.7, .083, .02, .09, 0, -.06)], "slab_light", 10, fold=.1)
            self.box((.09, .022, .03), (0, 1.69, -.118), "slab_light", bevel=.006, top=(.6, 1))

    def leg(self, s, knee, foot, mat="slab", out=.22, plate=False):
        """foot is the sole under the ankle."""
        hip, knee, foot = Vector((s * .088, .95, 0)), Vector(knee), Vector(foot)
        heel = foot + Vector((0, .1, 0))
        calf = knee.lerp(heel, .32) + Vector((0, 0, .014))
        self.tube([hip, hip.lerp(knee, .4), hip.lerp(knee, .88), knee, calf, heel], [.1, .098, .07, .067, .071, .05], mat, 9)
        self.tube([knee.lerp(heel, .26) + Vector((0, 0, .01)), knee.lerp(heel, .36) + Vector((0, 0, .01)), knee.lerp(heel, .72) + Vector((0, 0, .008)), foot + Vector((0, .05, .01))], [.086, .085, .071, .073], "slab_light", 9)
        for size, at, top, shift in (((.12, .035, .3), (0, .0175, -.065), (1, 1), (0, 0)), ((.108, .085, .27), (0, .07, -.062), (.72, .5), (0, .055))):
            turn = -s * out
            x, y, z = at
            self.box(size, foot + Vector((z * sin(turn), y, z * cos(turn))), "slab_light" if y > .03 else "slab_dark", (0, turn, 0), .008, top, shift)
        if plate:
            self.lathe([(.082, 0), (.08, .03), (.045, .07), (0, .085)], knee + Vector((0, .01, -.02)), "slab_light", 8, (-1.35, 0, 0))

    def legs(self, left=(-.13, -.06), right=(.14, .05), mat="slab", plate=False):
        for s, (x, z) in ((-1, left), (1, right)):
            self.leg(s, ((s * .1 + x) / 2 + .015 * s, .53, z * .5 - .03), (x, 0, z), mat, plate=plate)

    def hand(self, at, out, up, grip, thumb=1):
        """A fist round what runs along up, or an open palm facing up; out goes from the wrist to the fingers."""
        rot = facing(up, out)
        at, side, up, out = [Vector(at)] + [spin(rot) @ Vector(v) for v in ((1, 0, 0), (0, 1, 0), (0, 0, -1))]
        if grip:
            self.box((.064, .092, .07), at - out * .012, "slab_light", rot, .012)
            for i in range(4):
                self.box((.074, .02, .04), at + out * .032 + up * (.0345 - .023 * i), "slab_light", rot, 0, (.96, .8))
            self.tube([at + up * .03 - side * thumb * .04 - out * .02, at + up * .052 - side * thumb * .03 + out * .02, at + up * .03 - side * thumb * .005 + out * .058], [.016, .015, .012], "slab_light", 5)
            return
        self.box((.082, .028, .085), at - up * .012, "slab_light", rot, .008)
        for i in range(4):
            root = at + side * (.022 * i - .033) + out * .036 - up * .01
            self.tube([root, root + out * .04 + side * (i - 1.5) * .003, root + out * (.07 + .012 * (i in (1, 2))) + up * .022 + side * (i - 1.5) * .006], [.0135, .013, .009], "slab_light", 4)
        self.tube([at - out * .025 + side * thumb * .035, at + out * .012 + side * thumb * .066 + up * .012, at + out * .045 + side * thumb * .066 + up * .03], [.016, .015, .01], "slab_light", 4)

    def arm(self, side, elbow, hand, up=(0, 1, 0), mat="slab", grip=True, sleeve=0.0, thick=1.0, out=None):
        """hand is the middle of the palm. sleeve is how far the cuff hangs."""
        elbow, hand, root = Vector(elbow), Vector(hand), Vector((side * .23, 1.405, 0))
        way = (hand - elbow).normalized()
        wrist = hand - way * .045
        self.tube([(side * .1, 1.42, 0), root + Vector((-side * .02, .012, 0)), root.lerp(elbow, .3), root.lerp(elbow, .85), elbow.lerp(wrist, .08), elbow.lerp(wrist, .35), wrist, hand],
                  [r * thick for r in (.07, .088, .077, .056, .054, .057, .036, .026)], mat, 9)
        self.hand(hand, out or way, up, grip, -side)
        if not sleeve:
            self.tube([elbow.lerp(wrist, .25), elbow.lerp(wrist, .32), elbow.lerp(wrist, .88), elbow.lerp(wrist, .97)], [r * thick for r in (.068, .07, .048, .052)], "slab_light", 9)
            return
        across = way.cross(Vector((0, 1, 0))).normalized()
        high, verts, faces, count = across.cross(way), [], [], 10
        for t, r, drop in ((-.12, .058, 0), (.35, .066, .25), (.68, .078, .7), (.93, .088, 1), (.93, .074, .93), (.55, .05, .3)):
            for i in range(count):
                a = i * tau / count
                low = max(0, -cos(a)) ** 1.5 * drop * sleeve
                verts.append(self.at(elbow.lerp(wrist, t) + across * sin(a) * r * (1 - .25 * drop * max(0, -cos(a))) + high * cos(a) * r - Vector((0, low, 0)) - way * low * .35))
        for k in range(5):
            faces += [(k * count + i, k * count + (i + 1) % count, (k + 1) * count + (i + 1) % count, (k + 1) * count + i) for i in range(count)]
        self.n.add(verts, faces + [tuple(range(count)), tuple(range(5 * count, 6 * count))], mat)

    def drape(self, a, y, over=None):
        """A point of the skirt; a runs round from the back (0) to the front (pi). over lies on the crests of the folds, that far out."""
        low, seed, knee = self.skirt
        t = 1 - y / 1.02
        r = .15 + (low - .19) * t ** .85 + .04 * max(0, t - .8) * 5
        r += knee * max(0, 1 - ((a - pi + .42) / .5) ** 2) * max(0, 1 - ((t - .5) / .42) ** 2)
        deep = (.015 + .13 * t) * (.65 * sin(7 * a + seed + .7 * sin(2 * a)) + .35 * sin(12 * a + 2 * seed) if over is None else .75)
        r = r * (1 + deep) + (over or 0)
        return r * sin(a), y, r * cos(a) * .86

    def robe(self, mat="slab", low=.33, seed=0.0, knee=.05):
        """Skirt to the ground in uneven folds, one knee pushing through."""
        self.skirt, count, high = (low, seed, knee), 28, (.015, .16, .4, .66, .88, 1.02)
        faces = [tuple(range(count)), tuple(range(5 * count, 6 * count))]
        for k in range(5):
            faces += [(k * count + i, k * count + (i + 1) % count, (k + 1) * count + (i + 1) % count, (k + 1) * count + i) for i in range(count)]
        self.n.add([self.at(self.drape(i * tau / count, y)) for y in high for i in range(count)], faces, mat)

    def panel(self, a, half, low, mat="slab_light", over=.012, chest=False):
        """A strip lying on the skirt round angle a, half as wide in metres; chest carries it up to the neck."""
        rows = []
        for y in (low, .25, .45, .65, .85, .98):
            x, _, z = self.drape(a, y, over)
            rows.append([self.drape(a + d * half / hypot(x, z), y, over) for d in (-1, 0, 1)])
        if chest:
            s = 1 if sin(a) > 0 else -1
            for x, y, z in ((.066, 1.1, -.142), (.08, 1.26, -.175), (.092, 1.38, -.225), (.096, 1.455, -.195), (.092, 1.525, -.15), (.085, 1.59, -.09)):
                rows.append([(s * x - d * half, y, z + .01 * abs(d)) for d in (-1, 0, 1)])
        self.cloth(rows, mat, .02)

    def cape(self, low=.05, wide=.36, back=.2, mat="slab_dark", folds=4, seed=0.0, wrap=.13):
        """Hangs from the shoulders, folds opening downward, the hem worn."""
        rows, count = [], 13
        for t in (0, .1, .28, .5, .75, 1):
            row = []
            for i in range(count):
                u = i / (count - 1) * 2 - 1
                half = .215 + .05 * min(1, t * 8) + (wide - .265) * t ** .8
                y = 1.53 - .06 * u * u + (low - 1.53) * t + t * (.05 * noise(i, seed) + .05 * u * u)
                fold = (.006 + .07 * t ** .8) * sin(u * pi * folds + seed + .5 * sin(3 * u)) * (1 - .4 * abs(u))
                row.append((half * u + .3 * fold, y, .115 + .03 * min(1, t * 8) + back * t ** 1.35- wrap * abs(u) ** 2.5 * (1 - .2 * t) + fold))
            rows.append(row)
        self.cloth(rows, mat, .026)

    def mantle(self, mat="slab", low=1.35, wide=.325, fold=.05):
        """Shoulder cape, closed at the neck."""
        self.loft([(low, wide, .205, .2), (1.45, wide * .97, .18, .18), (1.518, wide * .76, .145, .15), (1.565, .14, .118, .125), (1.62, .1, .1, .105)], mat, 18, fold=fold)

    def hood(self, mat="slab", face="slab_dark", peak=0.0, mantle=True):
        """Cowl open at the front, the face in its shadow."""
        self.head(face)
        rows = []
        for z, w, h, drop in ((-.165 - peak, .1, .165, .012), (-.125, .122, .178, 0), (-.03, .142, .175, 0), (.06, .138, .16, .004), (.125, .1, .12, .02), (.155, .035, .05, .035)):
            rows.append([(w * sin(a) * (1 + .12 * max(0, -cos(a))), 1.755 - drop + h * cos(a) + .02 * max(0, 1 - 3 * abs(a)), z + (.03 if z < -.1 else .0) * (1 - cos(a)))
                         for a in [(i / 5 - 1) * 2.5 for i in range(11)]])
        self.cloth(rows, mat, .024)
        self.loft([(1.54, .11, .02, .14), (1.62, .11, .0, .166), (1.7, .1, -.03, .176), (1.77, .07, -.05, .172), (1.83, .02, -.06, .145)], mat, 9)
        if mantle:
            self.mantle(mat)

    def belt(self, mat="slab_light"):
        self.loft([(.965, .176, .13, .137), (.975, .184, .137, .144), (1.025, .178, .134, .138), (1.035, .168, .126, .13)], mat, 14)
        self.box((.075, .085, .03), (0, 1.0, -.138), mat, bevel=.01)
        self.box((.04, .045, .034), (0, 1.0, -.14), "slab_dark", bevel=0)

    def pauldrons(self, size=1.0):
        """Three plates a side, the top one with a raised rim."""
        for s in (-1, 1):
            for k, (x, y, tilt) in enumerate(((.315, 1.29, .16), (.3, 1.35, .28), (.255, 1.415, .5))):
                r = (.1, .118, .142)[k] * size
                self.lathe([(r, -.01), (r * 1.04, .008), (r * .97, .035), (r * .72, .085), (r * .3, .118), (0, .125)], (s * x, y, 0), ("slab", "slab_light")[k % 2 == 0], 9,(0, 0, -s * tilt), 1.08)

    def blade(self, at, way, face, long, wide, thick=.02, guard=.1):
        """A short blade held at its grip; face is where its flat looks."""
        rot, at = facing(way, face), Vector(at)
        d = Vector(way).normalized()
        self.tube([at - d * .075, at + d * .06], .016, "slab_dark", 6)
        self.ball((.045, .045, .045), at - d * .085, detail=1)
        self.box((guard, .025, .035), at + d * .065, rot=rot, bevel=.006)
        self.slab([(-wide, .075), (wide, .075), (wide * 1.15, long * .6), (0, long), (-wide * 1.15, long * .6)], thick, at, rot=rot, bevel=.006)
        self.box((.012, long * .62, thick + .008), at + d * (.09 + long * .31), "essence_accent", rot, 0)


@model
def prop_essence_statue(m):
    """No class yet: a hooded traveller whose hands close on nothing."""
    f = Figure(m)
    f.robe(low=.32)
    f.torso()
    f.belt()
    f.cape(wide=.36, back=.2)
    f.hood()
    f.panel(pi, .055, .3)
    f.arm(-1, (-.31, 1.17, -.07), (-.07, 1.13, -.29), (.25, 1, .1), grip=False, sleeve=.13, out=(.75, .1, -.6))
    f.arm(1, (.31, 1.17, -.07), (.07, 1.1, -.31), (-.25, 1, .1), grip=False, sleeve=.13, out=(-.75, .1, -.6))


@model
def prop_essence_statue_warrior(m):
    """Plate and cape, both hands on a planted greatsword."""
    f = Figure(m)
    f.legs((-.19, -.05), (.19, .03), plate=True)
    f.torso("slab_light", 1.15, keel=1.18)
    f.loft([(.74, .23, .17, .17), (.85, .205, .155, .16), (.9, .19, .145, .15), (.97, .165, .125, .13)], "slab", 14, fold=.07)
    f.belt()
    for i in range(4):
        a = (i - 1.5) * .72
        f.box((.13, .2, .03), (.2 * sin(a), .86, -.165 * cos(a)), "slab_light", (.2, -a, 0), .01, (.75, 1))
    f.cape(wide=.44, back=.2, wrap=.1)
    f.pauldrons(1.12)
    f.arm(-1, (-.335, 1.17, -.09), (-.012, 1.09, -.33), thick=1.1)
    f.arm(1, (.335, 1.19, -.09), (.012, 1.185, -.33), thick=1.1)
    # Great helm: ridge, slits, crest.
    top = f.mark()
    f.loft([(1.54, .105, .1, .105), (1.6, .092, .1, .1)], "slab", 10)
    f.loft([(1.585, .085, .13, .1), (1.63, .11, .137, .12), (1.77, .116, .135, .128), (1.785, .124, .143, .135), (1.81, .12, .137, .133), (1.87, .095, .105, .11), (1.915, .045, .05, .055)], "slab_light", keel=1.16)
    for s in (-1, 1):
        f.box((.09, .024, .03), (s * .05, 1.75, -.111), "slab_dark", (0, -s * .7, 0), 0)
        for i in range(3):
            f.box((.01, .06, .02), (s * (.033 + .021 * i), 1.665, -.128 + .018 * i), "slab_dark", (0, -s * .65, 0), 0)
    f.slab([(.09, 1.865), (.125, 1.94), (.08, 2.01), (-.02, 2.05), (-.14, 2.01), (-.22, 1.9), (-.235, 1.74), (-.19, 1.66), (-.13, 1.78), (-.08, 1.88), (.02, 1.905)], .035, (0, 0, 0), "slab", (0, pi / 2, 0), 0)
    f.turn(top, (0, 1.57, 0), (-.1, 0, 0))
    # Greatsword, point down.
    f.slab([(-.075, .98), (.075, .98), (.062, .16), (0, .0), (-.062, .16)], .03, (0, 0, -.33), "slab_light", bevel=.011)
    f.box((.016, .62, .04), (0, .62, -.33), "essence_accent", bevel=0)
    f.slab([(-.21, 1.035), (-.2, .975), (-.05, .955), (.05, .955), (.2, .975), (.21, 1.035), (0, 1.02)], .06, (0, 0, -.33), "slab", bevel=.01)
    f.tube([(0, 1.0, -.33), (0, 1.27, -.33)], .021, "slab_dark", 7)
    f.lathe([(.02, 0), (.042, .02), (.042, .045), (.02, .07)], (0, 1.255, -.33), sides=8)


@model
def prop_essence_statue_ranger(m):
    """Short cloak and hood, a long bow at rest, an arrow drawn from the quiver."""
    f = Figure(m)
    f.legs((-.17, -.17), (.16, .1))
    f.torso()
    f.loft([(.68, .225, .175, .18), (.82, .19, .145, .15), (.97, .165, .12, .13)], sides=16, fold=.06)
    f.belt()
    f.cape(low=.6, wide=.35, back=.14, folds=3)
    f.hood(peak=.02, mantle=False)
    f.mantle(low=1.39, wide=.29)
    f.cloth([[(.2 - .4 * t + .022 * d, 1.0 + .44 * t + .022 * d, -.085 - .1 * max(0, sin(t * pi)) ** .6) for d in (-1, 1)] for t in (0, .2, .4, .6, .8, 1)], "slab_light", .02)
    f.arm(-1, (-.32, 1.16, -.06), (-.42, 1.02, -.33), (0, 1, 0))
    f.arm(1, (.47, 1.52, .09), (.27, 1.72, .17), (.13, 1, -.05), out=(-.7, .3, .1))
    # Recurve bow, held at rest.
    bow = [(-.42, 1.02 + y, -.33 + z) for y, z in ((-.95, .11), (-.88, .17), (-.74, .155), (-.44, .06), (-.1, .0), (.1, .0), (.44, .06), (.74, .155), (.88, .17), (.95, .11))]
    f.tube(bow, [.012, .02, .027, .033, .024, .024, .033, .027, .02, .012], "slab_light", 6)
    f.tube([bow[1], bow[-2]], .006, "essence_accent", 4)
    # Quiver; one arrow half out, in the hand.
    low, high = Vector((.02, 1.0, .25)), Vector((.21, 1.5, .23))
    f.tube([low, low.lerp(high, .1), low.lerp(high, .9), low.lerp(high, .92), high], [.045, .06, .074, .084, .084], "slab", 9)
    for i, (x, y, z) in enumerate(((.305, 2.02, .15), (.2, 1.72, .3), (.28, 1.68, .28), (.17, 1.68, .22))):
        top, foot = Vector((x, y, z)), high + Vector((.02 * (i % 2), -.05, .02 * (i // 2)))
        d = (top - foot).normalized()
        f.tube([foot, top], .01, "slab_light", 4)
        for a in (0, pi / 2):
            f.box((.066, .13, .009), top - d * .075,"slab_light", facing(d, (sin(a + i), 0, cos(a + i))), 0, (.5, 1))
    f.box((.03, .2, .02), (.19, .86, -.06), "slab_dark", (0, .9, .1), .006)
    f.box((.09, .1, .06), (-.165, .92, -.09), "slab_light", (0, .9, 0), .015)


@model
def prop_essence_statue_mage(m):
    """Wide hat and long beard, a staff taller than its owner, a shard hanging over the open hand."""
    f = Figure(m)
    f.robe(low=.37, seed=1.3)
    f.torso()
    f.belt()
    f.cape(wide=.42, back=.24, seed=1)
    f.mantle("slab_dark", 1.37, .33)
    top = f.mark()
    f.head(beard=True)
    f.loft([(1.8, .245, .235, .27), (1.812, .255, .245, .28), (1.835, .13, .15, .15),(1.85, .115, .13, .135), (1.95, .09, .1, .105, 0, .015), (2.05, .062, .065, .07, .01, .045),
            (2.13, .04, .04, .045, .03, .09), (2.18, .012, .012, .012, .06, .16)], "slab", 14)
    f.loft([(1.838, .13, .147, .15), (1.875, .118, .133, .14)], "slab_light", 14)
    f.turn(top, (0, 1.57, 0), (.1, .2, 0))
    f.panel(pi, .07, .06)
    f.arm(1, (.36, 1.19, -.05), (.4, 1.2, -.31), sleeve=.2)
    f.arm(-1, (-.36, 1.17, -.09), (-.36, 1.27, -.33), (0, 1, .15), grip=False, sleeve=.2)
    # Staff: a gnarled crook round a shard.
    f.tube([(.4, .01, -.31), (.405, .5, -.305), (.4, 1.2, -.31), (.395, 1.8, -.31), (.4, 1.9, -.31)], [.022, .026, .021, .028, .04], "slab_light", 7)
    for a, tall in ((.4, .36), (2.5, .27), (4.6, .3)):
        f.tube([(.4 + r * sin(a), 1.88 + tall * t, -.31 + r * cos(a)) for r, t in ((.01, 0), (.085, .28), (.09, .6), (.035, 1))], [.026, .024, .018, 0], "slab_light", 6)
    f.shard(.22, .046, (.4, 1.95, -.31))
    f.shard(.2, .05, (-.36, 1.38, -.35), rot=(.1, .4, .1))
    f.box((.15, .19, .05), (-.19, .86, -.11), "slab_light", (-.12, .9, 0), .012)
    f.box((.155, .03, .055), (-.192, .86, -.112), "slab_dark", (-.12, .9, 0), .004)


@model
def prop_essence_statue_cleric(m):
    """Open arms, a stole to the feet, a broken sun behind the head."""
    f = Figure(m)
    f.robe(low=.35, seed=2.4)
    f.torso()
    f.belt()
    f.cape(low=.12, wide=.33, back=.2, mat="slab", folds=3, seed=2)
    f.mantle(low=1.39, wide=.31, fold=.03)
    top = f.mark()
    f.hood(face="slab_light", mantle=False)
    f.turn(top, (0, 1.57, 0), (.1, 0, 0))
    for s in (-1, 1):
        f.panel(pi - s * .42, .042, .1, chest=True)
        f.arm(s, (s * .38, 1.2, -.05), (s * .55, 1.23, -.27), (-s * .1, 1, -.25), grip=False, sleeve=.27)
        f.shard(.09, .022, (s * .56, 1.29, -.29), sides=4)
    # Broken sun, carried on the back.
    x0, y0, z0, count = 0, 1.79, .2, 16
    f.tube([(.285 * sin(a), y0 + .285 * cos(a), z0) for a in [1.75 + i * .354 for i in range(16)]], .03, "slab_light", 4)
    f.tube([(.225 * sin(a), y0 + .225 * cos(a), z0) for a in [2.3 + i * .444 for i in range(11)]], .012, "slab_light", 3)
    for i in range(count):
        a = i * tau / count
        if i in (3, 4) or 6 < i < 10:
            continue
        long, d = (.1, .19)[i % 2], Vector((sin(a), cos(a), 0))
        f.slab([(-.024, 0), (.024, 0), (.03, long * .35), (0, long), (-.03, long * .35)], .022, Vector((x0, y0, z0)) + d * .3, "essence_accent" if i % 2 else "slab_light", facing(d, (0, 0, -1)), 0)
    f.tube([(0, 1.3, .13), (0, 1.45, .2), (0, 1.53, z0)], .026, "slab_dark", 6)


@model
def prop_essence_statue_rogue(m):
    """One foot on a fallen stone, a scarf in the wind, two short blades."""
    f = Figure(m)
    f.n.box((.52, .38, .46), f.at((-.15, .12, -.27)), "slab_dark", (0, .3, .03), .05, (.86, .84), .03)
    f.leg(-1, (-.17, .74, -.31), (-.16, .25, -.23), out=.1)
    f.leg(1, (.17, .53, .06), (.24, 0, .23), out=.35)
    body = f.mark()
    f.loft([(.74, .2, .15, .18), (.87, .178, .132, .15), (.97, .165, .12, .13)], "slab_dark", 14, fold=.05)
    f.torso(wide=.95)
    f.belt()
    f.hood(peak=.035, mantle=False)
    f.mantle(low=1.42, wide=.25, fold=.03)
    f.tube([(.15 * sin(a), 1.575 + .03 * cos(a), .13 * cos(a) - .015) for a in [i * tau / 12 for i in range(13)]], [.05, .042, .05, .044, .052, .046, .055, .046, .052, .044, .05, .042, .05], "slab_light", 7)
    # Two scarf tails on the wind.
    for lift, reach, x in ((.0, .62, .05), (-.13, .44, -.05)):
        f.cloth([[(x + .32 * t + d * (.035 + .035 * t) * .5, 1.57 + lift * t + .055 * sin(t * 6 + lift * 9) * t ** .5 + d * (.04 + .035 * t) * .8, .11 + reach * t) for d in (-1, 0, 1)]
                 for t in [i / 7 for i in range(8)]], "slab_light", .018)
    f.arm(-1, (-.38, 1.21, -.03), (-.26, 1.2, -.31), (.55, .6, -.35), out=(-.1, .2, -1))
    f.arm(1, (.42, 1.25, .1), (.56, 1.02, -.03), (.3, -.55, -.6), out=(.4, -.7, .2))
    f.blade((-.26, 1.2, -.31), (.55, .6, -.35), (.2, -.2, -1), .44, .034, guard=.13)
    f.blade((.56, 1.02, -.03), (.3, -.55, -.6), (.5, .2, -1), .46, .034, guard=.13)
    # Strap with throwing knives.
    f.cloth([[(-.18 + .36 * t + .024 * d, 1.44 - .42 * t + .024 * d, -.09 - .085 * sin(t * pi) ** .6) for d in (-1, 1)] for t in (0, .2, .4, .6, .8, 1)], "slab_dark", .02)
    for i in range(3):
        f.slab([(-.014, .04), (.014, .04), (.02, -.04), (0, -.09), (-.02, -.04)], .016, (-.075 + .085 * i, 1.32 - .1 * i, -.185 + .012 * i), rot=(0, 0, -.5), bevel=0)
    f.turn(body, (0, .93, 0), (-.16, 0, 0))


@model
def prop_essence_statue_summoner(m):
    """A horned cowl; what it called coils up around it and looks over its shoulder."""
    f = Figure(m)
    f.robe(low=.31, seed=3.6)
    f.torso()
    f.belt()
    f.hood()
    for s in (-1, 1):
        f.tube([(s * .085, 1.87, -.02), (s * .17, 1.94, .0), (s * .235, 2.05, .01), (s * .235, 2.17, -.03), (s * .18, 2.27, -.08)], [.042, .04, .032, .021, 0], "slab_light", 7)
    f.arm(-1, (-.37, 1.2, -.06), (-.43, 1.36, -.29), (.2, .5, .8), grip=False, sleeve=.2, out=(0, 1, -.3))
    f.arm(1, (.33, 1.16, -.09), (.19, 1.13, -.36), (0, 1, .1), grip=False, sleeve=.2)
    f.shard(.13, .032, (.18, 1.2, -.39))
    # The serpent: tail at the front, once round the robe, up behind the back and over the right shoulder.
    points = []
    for i in range(33):
        t = i / 32
        a, far = 3.5 + t * 9.0, .47 - .09 * t
        points.append(Vector((far * sin(a), .05 + .05 * t + 1.0 * t ** 1.5, far * cos(a) * .95)))
    points += [Vector(p) for p in ((.12, 1.27, .36), (.27, 1.44, .3), (.36, 1.6, .19), (.4, 1.75, .06), (.41, 1.87, -.06), (.4, 1.91, -.16))]
    last = len(points) - 1
    radii = [.074 * min(1, .12 + i / 16) - .024 * max(0, i / last - .7) / .3 for i in range(last + 1)]
    f.tube(points, [0] + radii[1:], "slab_light", 7)
    for i in range(10, last - 1, 3):
        d = (points[i + 1] - points[i - 1]).normalized()
        core = Vector((0, points[i].y - .12, 0)) if i < 33 else points[i] + Vector((0, -.1, -.1))
        up = points[i] - core
        up = (up - d * up.dot(d)).normalized()
        f.tube([points[i] + up * radii[i] * .6, points[i] + up * (radii[i] + .085) - d * .06], [.04, 0], "slab", 4)
    head = f.mark()
    end = points[-1]
    f.tube([end + Vector((0, y, z)) for y, z in ((0, .05), (.01, -.02), (.008, -.09), (-.008, -.17), (-.014, -.22))], [.052, .068, .058, .036, .022], "slab_light", 8, 1.25)
    f.tube([end + Vector((0, y, z)) for y, z in ((-.03, -.02), (-.075, -.1), (-.09, -.19))], [.042, .032, .014], "slab", 6, 1.3)
    for s in (-1, 1):
        f.ball((.026, .024, .04), end + Vector((s * .058, .032, -.075)), "essence_accent", detail=1)
        f.tube([end + Vector((s * .045, .035, -.02)), end + Vector((s * .085, .085, .07)), end + Vector((s * .08, .15, .15))], [.026, .018, 0], "slab", 5)
        f.tube([end + Vector((s * .028, -.025, -.185)), end + Vector((s * .026, -.07, -.19))], [.009, 0], "slab_light", 4)
    f.turn(head, end, (-.12, .3, 0))


@model
def prop_essence_statue_artificer(m):
    """Apron and goggles, a maul over the shoulder, a great cog at the feet."""
    f = Figure(m)
    f.legs((-.1, .06), (.18, .02))
    f.torso(wide=1.14)
    f.loft([(.72, .215, .165, .175), (.86, .19, .14, .15), (.97, .165, .12, .13)], sides=14, fold=.04)
    # Apron: bib, straps and skirt under the belt.
    f.cloth([[(u * half, y - .03 * u * u * (y < .5), z + bend * u * u) for u in (-1, -.5, 0, .5, 1)] for y, half, z, bend in
             ((1.4, .1, -.172, .02), (1.3, .135, -.172, .035), (1.15, .15, -.15, .05), (1.0, .165, -.142, .06), (.85, .19, -.175, .07), (.65, .205, -.2, .07), (.42, .215, -.215, .05))], "slab_light", .022)
    f.belt("slab_dark")
    for s in (-1, 1):
        f.cloth([[(s * x + .02 * d, y, z) for d in (-1, 1)] for x, y, z in ((.085, 1.38, -.175), (.115, 1.46, -.13), (.125, 1.51, -.03), (.12, 1.48, .1))], "slab_light", .018)
    top = f.mark()
    f.head(beard=True)
    f.loft([(1.77, .09, .06, .122), (1.8, .096, .112, .125), (1.87, .08, .092, .1), (1.915, .035, .04, .045)], "slab", 12)
    f.loft([(1.785, .092, .117, .121), (1.815, .096, .118, .125)], "slab_dark", 12)
    for s in (-1, 1):
        f.lathe([(.034, 0), (.04, .01), (.036, .026)], (s * .043, 1.785, -.094), "slab_light", 9, (-pi / 2, -s * .3, 0))
        f.lathe([(.025, 0), (.016, .008)], (s * .0505, 1.785, -.1185), "essence_accent", 8, (-pi / 2, -s * .3, 0))
    f.turn(top, (0, 1.57, 0), (-.08, .2, 0))
    # Maul: haft over the right shoulder, head behind it.
    low, high = Vector((.25, 1.17, -.4)), Vector((.33, 1.8, .34))
    d = (high - low).normalized()
    rot = facing(d, (1, 0, 0))
    f.lathe([(.12, -.02), (.125, 0), (.1, .05), (.05, .08)], (.27, 1.42, 0), "slab_light", 9, (0, 0, -.45))
    f.arm(1, (.4, 1.2, -.13), low.lerp(high, .2), d, thick=1.12, out=(-.4, .7, -.6))
    f.tube([low, high + d * .05], .023, "slab_dark", 7)
    f.lathe([(.02, 0), (.034, .01), (.034, .05), (.02, .06)], low - d * .03, sides=7, rot=rot)
    f.box((.18, .19, .34), high, "slab_light", rot, .02)
    for s in (-1, 1):
        f.box((.23, .24, .085), high + spin(rot) @ Vector((0, 0, s * .15)), "slab", rot, .022)
    f.box((.19, .04, .15), high, "essence_accent", rot, .0)
    # A great cog on a block, the left hand resting on it.
    teeth, ring = 10, []
    for i in range(teeth):
        a = i * tau / teeth
        for da, r in ((-.21, .235), (-.13, .3), (.13, .3), (.21, .235)):
            ring.append((r * sin(a + da), r * cos(a + da)))
    turn, tilt = .45, -.12
    face = spin((tilt, turn, 0)) @ Vector((0, 0, -1))
    hub = Vector((-.36, .45, -.24))
    f.box((.34, .17, .26), (-.37, .085, -.25), "slab_dark", (0, .45, 0), .02)
    f.slab(ring, .085, hub, "slab_light", (tilt, turn, 0), 0)
    f.lathe([(.17, 0), (.17, .012), (.15, .02), (.085, .024), (.085, .045), (.07, .05)], hub + face * .04, "slab", 12, (-pi / 2 + tilt, turn, 0))
    f.lathe([(.042, 0), (.034, .012)], hub + face * .088, "essence_accent", 8, (-pi / 2 + tilt, turn, 0))
    f.arm(-1, (-.4, 1.13, .02), (-.35, .785, -.2), (0, -1, .15), grip=False, thick=1.12, out=(-.1, -.15, -1))
    f.box((.07, .1, .05), (.18, .92, -.08), "slab_dark", (0, -.9, 0), .012)
    f.tube([(.2, .88, -.09), (.21, 1.05, -.11)], .012, "slab_light", 5)


def main():
    for name in sys.argv[1:] or list(BUILDERS):
        made = Model(name)
        BUILDERS[name](made)
        if not name.startswith(WHOLE):
            FAR[0] = True
            twin = Model(name)
            BUILDERS[name](twin)
            FAR[0] = False
            twin.nodes[0].name = "Far"
            made.nodes += twin.nodes
        made.save()


if __name__ == "__main__":
    main()
