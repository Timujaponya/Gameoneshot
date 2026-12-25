"""Enemies with a body of their own (B18, B20, docs/WORLD.md): the ghouls of each land, the soldiers and the bosses.
chr_* two-legged models share the nodes and pivots of chr_ghoul, chr_stone_bull those of chr_horse; gear_* are worn
over chr_wanderer. Every one is told apart by its outline first, its colour second.
A material whose name ends in "glow" is drawn unshaded by FighterView."""
from math import atan2, cos, pi, sin, tau

from kit import BUILDERS, main, model, noise
from claude_creatures import body, both, claws, quadruped
from claude_outfits import SIDES, belt, part, pauldron, rig, ring, shell

BUILDERS.clear()


class Hull:
    """Closed body lofted through (y, half width, front z, back z[, x]) rows, low to high."""

    def __init__(self, n, rows, mat, sides=12, swell=None, rough=0.0):
        """swell(y, angle) scales the outline; angle 0 is the front, pi / 2 the right side."""
        self.rows, self.swell = rows, swell
        verts = [self.point(i * tau / sides, row[0]) for row in rows for i in range(sides)]
        faces = [list(range(sides)), list(range(len(verts) - sides, len(verts)))[::-1]]
        for r in range(len(rows) - 1):
            for i in range(sides):
                j = (i + 1) % sides
                faces.append([r * sides + i, r * sides + j, (r + 1) * sides + j, (r + 1) * sides + i])
        n.add(verts, faces, mat, rough=rough)

    def point(self, a, y, out=0.0):
        low = max([r for r in self.rows if r[0] <= y] or [self.rows[0]], key=lambda r: r[0])
        high = min([r for r in self.rows if r[0] >= y] or [self.rows[-1]], key=lambda r: r[0])
        k = 0 if high[0] == low[0] else (y - low[0]) / (high[0] - low[0])
        w, front, back, x = (p + (q - p) * k for p, q in zip((*low[1:], 0)[:4], (*high[1:], 0)[:4]))
        size = self.swell(y, a) if self.swell else 1.0
        half = (back - front) / 2 * size + out
        return (x + sin(a) * (w * size + out), y, (front + back) / 2 - cos(a) * half)

    def crack(self, n, path, wide, mat, out=.0):
        """Ridge along (angle, y) points, half sunk in the skin."""
        n.tube([self.point(a, y, out) for a, y in path], [wide * .35] + [wide] * (len(path) - 2) + [0], mat, 4)


def ribs(y, a, low=1.08, high=1.4, count=4, deep=.075):
    """Costal ridges on the front and the sides."""
    if not low < y < high:
        return 1.0
    a = (a + pi) % tau - pi
    return 1 + deep * sin((y - low) / (high - low) * count * tau) * max(0, cos(a * .62)) * min(1, abs(sin(a)) * 3)


def slots(n, hull, mat, low, high, count, wide=.011, back=2.0):
    """Dark hollows lying in the valleys that ribs() leaves."""
    for i in range(count):
        y = low + (high - low) * (i + .75) / count
        for s in (-1, 1):
            n.tube([hull.point(s * (.3 + (back - .3) * k / 5), y - .012 * (1 - k / 5), -.002) for k in range(6)], [0, wide, wide, wide, wide * .8, 0], mat, 4)


def paw(hand, s, mat, k=1.0):
    """Palm and fingers over the root of the claws, which the game adds as the weapon."""
    hand.tube([(0, 0, -.24), (0, .025, -.31), (0, .045, -.4)], [.04 * k, .066 * k, .074 * k], mat, 8)
    for i in (-1, 0, 1):
        x, fat = i * .058, 1.12 * k if i else k
        hand.tube([(x * .8, .045, -.33), (x, .06, -.39), (x * 1.08, .058, -.45), (x * 1.12, .054, -.485)], [.032 * fat, .04 * fat, .037 * fat, .029 * fat], mat, 6)
    hand.tube([(-s * .04, .01, -.3), (-s * .085, -.01, -.36), (-s * .08, -.035, -.42), (-s * .06, -.05, -.46)], [.026 * k, .025 * k, .019 * k, 0], mat, 5)


def rag(n, hull, y, long, mat, count=9, wide=.09, out=.012, skip=(), key=0):
    """Torn strips hanging from the waist."""
    for i in range(count):
        if i in skip:
            continue
        a = i * tau / count
        drop = long * (.72 + .28 * noise(i, key))
        x, _, z = hull.point(a, y, out)
        n.slab([(-wide * .6, .02), (wide * .6, .02), (wide * .5, -drop * .6), (wide * .12, -drop), (-wide * .1, -drop * .8), (-wide * .45, -drop * .92)],
               .014, (x, y, z), mat, (-.1 * cos(a), pi - a, 0))


def strand(n, path, wide, mat, sides=5, flat=.6):
    n.tube(path, [wide] * (len(path) - 1) + [0], mat, sides, flat=flat)


# ---------------------------------------------------------------- ghouls

def ghoul_legs(m, n, thigh, shin, mat, dark, toe, knee=1.0, foot=1.0):
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x, .86, .005), (x, .72, .0), (x, .56, -.01), (x, .42, -.015)], [thigh * .92, thigh, thigh * .78, shin * 1.05], mat, 8, rough=.006)
        leg.ball((shin * 2.3 * knee, .1, shin * 2.3 * knee), (x, .4, -.03), dark, rough=.004)
        leg.tube([(x, .4, -.01), (x, .28, .015), (x, .14, .012), (x, .06, .0)], [shin, shin * 1.12, shin * .72, shin * .85], mat, 7, rough=.005)
        leg.box((.1 * foot, .06, .15), (x, .034, -.02), mat, top=(.75, .7), bevel=.014)
        for k in (-1, 0, 1):
            leg.tube([(x + k * .03 * foot, .035, -.07), (x + k * .042 * foot, .034, -.13), (x + k * .046 * foot, .012, -.185)], [.02, .018, 0], toe, 4)


def ghoul_arms(m, n, up, fore, mat, dark, knob=1.0, hand=None, palm=1.0):
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .035), (0, 0, -.05), (0, 0, -.2), (0, 0, -.35)], [up * .8, up, up * .8, fore], mat, 8, rough=.005)
    for s, a in both(n, "Forearm"):
        a.ball((fore * 2.2 * knob,) * 3, (0, 0, 0), dark, rough=.003)
        a.tube([(0, 0, .0), (0, 0, -.09), (0, 0, -.22), (0, 0, -.29)], [fore * .95, fore * 1.12, fore * .78, fore * .72], mat, 8, rough=.004)
        paw(a, s, hand or mat, palm)


@model
def chr_ghoul_starved(m):
    """All bones: caved belly, flared ribs, an oversized head with a hanging jaw and a few long hairs."""
    n = body(m)
    m.color("hide", "9C8C74", .85)
    m.color("sunk", "4A3E34", .95)
    m.color("grime", "6B5D4B", .95)
    m.color("rags", "4F4334", .95)
    m.color("hair", "2B2622", .95)
    m.color("eye_glow", "E8D9A0", .5)
    t = n["Torso"]
    h = Hull(t, [(.79, .1, -.07, .08), (.84, .155, -.095, .1), (.9, .15, -.085, .095), (.95, .095, -.045, .085), (1.02, .085, -.03, .085), (1.08, .125, -.095, .1)]
             + [(1.1 + .04 * i, .15 + .009 * i, -.13 - .004 * i, .105 + .004 * i) for i in range(8)]
             + [(1.42, .2, -.115, .115), (1.47, .13, -.075, .095), (1.52, .062, -.055, .06), (1.6, .055, -.07, .04)], "hide", 16, lambda y, a: ribs(y, a, 1.08, 1.4, 4, .11))
    # The hollow under the ribs, the hip bones, the backbone.
    slots(t, h, "sunk", 1.08, 1.4, 4, .013)
    t.tube([(0, 1.4, -.125), (0, 1.28, -.155), (0, 1.12, -.13)], [.016, .02, .014], "hide", 5)
    t.ball((.16, .15, .05), (0, 1.0, -.03), "sunk", rough=.004)
    for s in (-1, 1):
        t.ball((.09, .12, .1), (s * .125, .89, -.05), "hide", (0, 0, s * .4), rough=.004)
        t.tube([(s * .03, 1.43, -.12), (s * .15, 1.45, -.09), (s * .28, 1.41, -.01)], [.018, .021, .026], "hide", 5)
        t.ball((.12, .12, .13), (s * .275, 1.395, 0), "hide", rough=.004)
        t.slab([(-.07, .07), (.05, .09), (.06, -.05), (-.02, -.14)], .03, (s * .12, 1.33, .125), "hide", (.1, 0, 0), bevel=.01)
    for i in range(11):
        t.ball((.036, .04, .05), (0, .88 + .062 * i, .098 + .03 * sin(max(0, i - 2) * .36)), "sunk" if i % 2 else "hide")
    rag(t, h, .88, .3, "rags", 9, .1, key=3)
    t.tube(ring(.89, .165, .1, 12), .016, "sunk", 4)
    e = n["Head"]
    e.tube([(0, 1.5, .0), (0, 1.6, -.02)], [.05, .048], "hide", 7)
    Hull(e, [(1.6, .05, -.03, .05), (1.63, .085, -.09, .09), (1.67, .1, -.115, .115), (1.71, .098, -.112, .13), (1.74, .118, -.135, .14), (1.79, .118, -.118, .135), (1.84, .09, -.075, .1), (1.865, .04, -.03, .05)], "hide", 14, rough=.003)
    for s in (-1, 1):
        e.ball((.07, .062, .05), (s * .048, 1.7, -.105), "sunk")
        e.ball((.022, .022, .02), (s * .05, 1.7, -.124), "eye_glow")
        e.tube([(s * .085, 1.665, -.085), (s * .098, 1.64, -.03), (s * .085, 1.61, .02)], [.016, .02, .012], "hide", 5)
        e.tube([(s * .072, 1.63, .0), (s * .066, 1.55, -.075), (s * .035, 1.525, -.13)], [.016, .017, .016], "hide", 5)
        e.lathe([(.022, 0), (.026, .03), (0, .1)], (s * .11, 1.69, .03), "hide", 4, (.3, 0, -s * .9), squash=.45)
    e.box((.075, .1, .06), (0, 1.585, -.085), "sunk", bevel=.012)
    e.box((.085, .03, .045), (0, 1.525, -.135), "hide", bevel=.01)
    e.lathe([(.016, 0), (0, .03)], (0, 1.655, -.122), "sunk", 3)
    for i in range(5):
        x = -.034 + .017 * i
        e.lathe([(.007, 0), (0, .026)], (x, 1.63, -.112), "bone", 4, (pi, 0, 0))
        e.lathe([(.007, 0), (0, .024)], (x, 1.535, -.145), "bone", 4)
    e.ball((.15, .05, .17), (0, 1.856, .03), "hair", rough=.006)
    for i in range(10):
        a = pi * (.4 + 1.2 * i / 9)
        x, z = sin(a), .015 - cos(a)
        long = .3 + .09 * noise(i)
        strand(e, [(x * .04, 1.868, z * .04 + .02), (x * .1, 1.835, z * .1 + .015), (x * .135, 1.74, z * .138 + .01), (x * .14, 1.74 - long * .5, z * .15 + .02), (x * .11, 1.74 - long, z * .15 + .015)], .021, "hair", 5, .5)
    ghoul_legs(m, n, .062, .036, "hide", "grime", "sunk", 1.15, .92)
    ghoul_arms(m, n, .04, .031, "hide", "grime", 1.15, "grime", .92)


@model
def chr_ghoul_frost(m):
    """Heavy corpse frozen where it fell: a ridge of ice grows out of its back and one arm is a block of it."""
    n = body(m)
    m.color("hide", "525E68", .85)
    m.color("pale", "8298A6", .8)
    m.color("deep", "26313B", .95)
    m.color("pelt", "4C4A48", .95)
    m.color("clear", "A9D4E6", .15)
    m.color("eye_glow", "C9F4FF", .4)
    t = n["Torso"]
    h = Hull(t, [(.79, .13, -.09, .1), (.85, .185, -.125, .135), (.95, .175, -.125, .13), (1.05, .185, -.14, .14), (1.12, .205, -.16, .155), (1.2, .225, -.175, .17), (1.29, .245, -.18, .185), (1.38, .27, -.155, .185), (1.45, .235, -.105, .165), (1.51, .13, -.08, .12), (1.58, .09, -.08, .07)],
             "hide", 14, lambda y, a: ribs(y, a, 1.04, 1.36, 3, .045), rough=.006)
    slots(t, h, "deep", 1.04, 1.36, 3, .011, 1.7)
    for s in (-1, 1):
        t.ball((.25, .16, .12), (s * .115, 1.355, -.115), "hide", (0, 0, s * .12), rough=.006)
        # Rime crept over the chest from the shoulders.
        t.ball((.2, .1, .08), (s * .16, 1.425, -.105), "pale", (0, 0, -s * .35), rough=.014)
        t.tube([(s * .05, 1.44, .02), (s * .16, 1.49, .03), (s * .27, 1.45, .02)], [.085, .08, .06], "hide", 7, rough=.006)
    # Ice: tallest between the shoulder blades, leaning back and outwards.
    for i, (x, y, z, long, wide, lean, side) in enumerate((
            (.02, 1.42, .1, .46, .085, .75, .04), (-.13, 1.42, .08, .36, .07, .62, .42), (.15, 1.4, .09, .33, .066, .7, -.38), (.05, 1.3, .14, .34, .07, 1.05, -.12),
            (-.08, 1.24, .13, .28, .06, 1.2, .22), (-.24, 1.42, .03, .28, .062, .3, .75), (.0, 1.12, .12, .22, .055, 1.35, 0), (.12, 1.2, .13, .2, .05, 1.25, -.3))):
        t.shard(long, wide, (x, y, z), "clear" if i % 3 else "pale", (lean, 0, side), 5)
    for s in (-1, 1):
        t.ball((.2, .2, .22), (s * .285, 1.4, .0), "hide", rough=.01)
    t.ball((.26, .075, .25), (-.27, 1.485, .01), "snow", (0, 0, .32), 2, .012)
    t.ball((.22, .06, .22), (.27, 1.485, .02), "snow", (0, 0, -.32), 2, .01)
    rag(t, h, .96, .36, "pelt", 8, .15, .02, key=1)
    t.tube(ring(.965, .19, .145, 12), .03, "pelt", 6, rough=.006)
    e = n["Head"]
    e.tube([(0, 1.48, .0), (0, 1.62, -.01)], [.1, .085], "hide", 8)
    Hull(e, [(1.545, .055, -.1, .02), (1.58, .09, -.128, .07), (1.63, .105, -.13, .1), (1.68, .108, -.11, .115), (1.715, .128, -.148, .12), (1.76, .125, -.13, .12), (1.81, .1, -.09, .095), (1.84, .05, -.04, .05)], "hide", 12, rough=.005)
    e.box((.22, .04, .06), (0, 1.73, -.122), "hide", (.1, 0, 0), top=(.9, .6), bevel=.014)
    e.ball((.2, .07, .2), (0, 1.832, .0), "snow", rough=.012)
    e.box((.12, .03, .03), (0, 1.605, -.122), "deep", bevel=.006)
    for s in (-1, 1):
        e.ball((.066, .044, .045), (s * .05, 1.693, -.112), "deep")
        e.ball((.03, .022, .022), (s * .05, 1.69, -.13), "eye_glow")
        e.tube([(s * .035, 1.58, -.115), (s * .045, 1.63, -.142), (s * .042, 1.655, -.148)], [.013, .011, 0], "bone", 4)
    # Frozen breath: a beard of icicles, a comb of ice on the crown.
    for i in range(7):
        x = -.078 + .026 * i
        e.lathe([(.019, 0), (.013, .05), (0, .17 - 1.1 * abs(x) + .03 * noise(i))], (x, 1.575 + .25 * abs(x), -.1 + abs(x) * .4), "clear", 4, (pi + .12, 0, 0))
    for i in range(5):
        e.shard(.17 - .022 * i, .032, (.012 * noise(i), 1.8 - .025 * i, -.06 + .05 * i), "clear", (.35 + .3 * i, 0, .16 * noise(i, 1)), 4)
    ghoul_legs(m, n, .1, .06, "hide", "hide", "deep", 1.0, 1.15)
    for s, leg in both(n, "Leg"):
        leg.shard(.17, .035, (s * .175, .24, .02), "clear", (.1, 0, -s * .3), 4)
        leg.ball((.13, .05, .17), (s * .135, .06, -.02), "snow", rough=.008)
    ghoul_arms(m, n, .075, .056, "hide", "hide", palm=1.12)
    ice = n["Forearm_L"]
    ice.tube([(0, 0, .01), (0, .005, -.1), (0, .0, -.24), (0, 0, -.33)], [.07, .105, .092, .06], "clear", 6, rough=.014)
    for i in range(5):
        ice.shard(.16 - .014 * i, .032, (.05 * cos(i * 1.5), .05 * sin(i * 1.5 + .6), -.03 - .045 * i), "clear" if i % 2 else "pale", (.75, 0, -1.2 * cos(i * 1.5)), 4)
    for i in range(4):
        ice.lathe([(.022, 0), (.016, .05), (0, .15 - .02 * i)], (-.05, -.06, -.08 - .06 * i), "clear", 4, (pi, 0, 0))
    n["Forearm_R"].shard(.13, .03, (.02, .04, -.05), "clear", (.8, 0, -.2), 4)


@model
def chr_ghoul_ash(m):
    """Burnt from within: black crust split by embers, ribs open on a live coal, cinder spikes down the back."""
    n = body(m)
    m.color("crust", "4A4546", .95)
    m.color("cinder", "746E6B", .98)
    m.color("coal_glow", "F2702A", .5)
    m.color("heart_glow", "FFB04A", .5)
    t = n["Torso"]
    h = Hull(t, [(.79, .11, -.08, .09), (.85, .17, -.11, .12), (.93, .15, -.1, .11), (1.02, .14, -.1, .11), (1.1, .175, -.135, .135), (1.2, .2, -.15, .15), (1.3, .22, -.155, .165), (1.39, .245, -.13, .165), (1.46, .2, -.09, .14), (1.52, .1, -.07, .09), (1.6, .075, -.08, .055)],
             "crust", 14, lambda y, a: ribs(y, a, 1.06, 1.38, 4, .07), rough=.006)
    # The coal behind the ribs.
    t.ball((.2, .26, .09), (.0, 1.22, -.122), "heart_glow", rough=.01)
    for i in range(4):
        y = 1.12 + i * .065
        for s in (-1, 1):
            t.tube([(s * .17, y + .035, -.09), (s * .11, y + .012, -.16), (s * .018, y - .012 + .02 * noise(i, s), -.182)], [.022, .021, .008], "crust", 5)
    t.tube([(0, 1.4, -.135), (.01, 1.33, -.17), (-.005, 1.27, -.18)], [.03, .024, 0], "crust", 5)
    for path in (((.9, .92), (.6, .99), (.95, 1.05), (.7, 1.1)), ((-.8, .88), (-.5, .95), (-.7, 1.03)), ((1.2, 1.36), (1.5, 1.27), (1.35, 1.18), (1.65, 1.08)), ((-1.3, 1.38), (-1.55, 1.3), (-1.4, 1.2)),
                 ((2.5, 1.4), (2.8, 1.28), (2.55, 1.16), (2.9, 1.02)), ((-2.4, 1.42), (-2.7, 1.33), (-2.5, 1.2), (-2.75, 1.1))):
        h.crack(t, path, .016, "coal_glow")
    for i in range(6):
        t.shard(.27 - .028 * i, .042, (.035 * noise(i), 1.46 - .085 * i, .11 + .03 * sin(i * .8)), "cinder" if i % 2 else "crust", (.62 + .06 * i, 0, .3 * noise(i, 1)), 5)
    for s in (-1, 1):
        t.ball((.18, .17, .19), (s * .275, 1.395, .0), "crust", rough=.014)
        # Shoulders end in burnt stumps like a charred tree.
        for i in range(3):
            t.shard(.2 - .04 * i + (.07 if s > 0 else 0), .038, (s * (.25 + .035 * i), 1.45 - .02 * i, .03 - .05 * i), "crust" if i != 1 else "cinder", (.25 - .25 * i, 0, -s * (.35 + .3 * i)), 4)
    rag(t, h, .9, .27, "cinder", 9, .1, key=7)
    e = n["Head"]
    e.tube([(0, 1.49, .0), (0, 1.62, -.01)], [.078, .07], "crust", 7)
    Hull(e, [(1.6, .07, -.09, .06), (1.63, .098, -.128, .09), (1.68, .1, -.112, .115), (1.715, .12, -.142, .12), (1.76, .118, -.125, .125), (1.81, .09, -.08, .1), (1.84, .04, -.03, .06)], "crust", 12, rough=.006)
    e.ball((.12, .07, .1), (0, 1.595, -.07), "heart_glow")
    e.box((.13, .032, .13), (0, 1.553, -.07), "crust", (.12, 0, 0), bevel=.01)
    for i in range(5):
        x = -.044 + .022 * i
        e.lathe([(.012, 0), (0, .035)], (x, 1.565, -.13 + abs(x) * .4), "cinder", 4)
        e.lathe([(.012, 0), (0, .035)], (x * .9, 1.625, -.128 + abs(x) * .4), "cinder", 4, (pi, 0, 0))
    for s in (-1, 1):
        e.box((.056, .02, .03), (s * .052, 1.692, -.115), "heart_glow", (0, -s * .2, s * .32), bevel=.004)
        e.box((.095, .03, .045), (s * .055, 1.725, -.125), "crust", (0, -s * .2, s * .32), bevel=.008)
        e.shard(.17, .032, (s * .085, 1.76, .02), "crust", (.85, 0, -s * .5), 4)
    e.shard(.2, .034, (.0, 1.79, .04), "cinder", (1.0, 0, .05), 4)
    e.tube([(.03, 1.79, -.108), (.012, 1.82, -.075), (.04, 1.845, -.03)], [.009, .011, 0], "coal_glow", 4)
    ghoul_legs(m, n, .082, .05, "crust", "cinder", "cinder", 1.05, 1.1)
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x + s * .03, .76, -.07), (x + s * .05, .68, -.06), (x + s * .015, .6, -.068), (x + s * .03, .52, -.05)], [.006, .013, .012, 0], "coal_glow", 4)
        leg.tube([(x, .32, -.04), (x + s * .025, .24, -.03), (x, .16, -.022)], [.005, .012, 0], "coal_glow", 4)
    ghoul_arms(m, n, .066, .05, "crust", "cinder", palm=1.05)
    for s, a in both(n, "Forearm"):
        a.tube([(.0, .045, -.03), (.02, .056, -.1), (-.015, .046, -.17), (.01, .034, -.25)], [.006, .015, .013, 0], "coal_glow", 4)
        a.shard(.15, .03, (0, .02, .02), "crust", (1.0, 0, 0), 4)
        for k in (-.5, .5):
            a.tube([(k * .05, .085, -.33), (k * .056, .1, -.38), (k * .06, .09, -.44)], [0, .01, 0], "coal_glow", 4)
    for s, a in both(n, "UpperArm"):
        a.tube([(.02, .06, -.05), (-.01, .064, -.13), (.015, .056, -.22)], [.006, .014, 0], "coal_glow", 4)


# ---------------------------------------------------------------- worn over chr_wanderer

def plate(n, mat, trim, rows=((1.48, .15, .105), (1.42, .235, .175), (1.3, .255, .21), (1.16, .24, .2), (1.03, .235, .185)), thick=.02):
    shell(n, rows, mat, thick)
    y, w, d = rows[-1]
    n.sheet([ring(y + .035, w + .008, d + .008, 12), ring(y - .02, w + .014, d + .014, 12)], trim, -.018)


def lames(n, rows, cuts, mat, under, dip=.03, gap=.012, seam=0.0):
    """Breastplate of overlapping bands; what is under them shows as thin lines between.
    rows: (y, half width, half depth) top to bottom; cuts: heights where one band ends and the next begins."""
    def at(y, out=0.0):
        for (y0, w0, d0), (y1, w1, d1) in zip(rows, rows[1:]):
            if y >= y1:
                break
        k = (y0 - y) / (y0 - y1)
        return w0 + (w1 - w0) * k + out, d0 + (d1 - d0) * k + out

    top, low = rows[0][0], rows[-1][0]
    lit = sorted({top - dip - .02, *cuts, *(y for y, _, _ in rows[1:-1] if y < top - dip - .03), low + .03}, reverse=True)
    shell(n, [(y, *at(y, -.01 if y in cuts else -.028)) for y in lit], under, .006)
    edges = [top, *cuts, low]
    for i, (y0, y1) in enumerate(zip(edges, edges[1:])):
        y0 -= gap if i else 0
        heights = [y0] + [y for y, _, _ in rows if y1 + .02 < y < y0 - .02] + [y1]
        sheet = []
        for j, y in enumerate(heights):
            line = []
            for x, _, z in ring(y, 1, 1, 12, open_front=seam if i else 0):
                # The band sinks at the front; its width is that of the height it sinks to.
                drop = y - dip * max(0, -z)
                w, d = at(max(low, drop), .006 if j == len(heights) - 1 else 0)
                line.append((x * w, drop, z * d))
            sheet.append(line)
        n.sheet(sheet, mat, -.018)


def trunk(n, mat):
    """Chest and hips under the kit, in the kit's own colour."""
    Hull(n["Torso"], [(.79, .165, -.12, .125), (.95, .185, -.135, .14), (1.1, .19, -.14, .145), (1.3, .215, -.15, .15), (1.42, .2, -.12, .135), (1.5, .095, -.075, .1), (1.56, .08, -.06, .09)], mat, 10)


def leg_suit(n, s, mat, boot, thigh=.112, shin=.09):
    """The whole leg: the game bends it at the knee. What is worn as Armor_Legs turns with the shin, so thighs belong here."""
    x = s * .135
    n.tube([(x, .87, 0), (x, .76, 0), (x, .6, -.006), (x, .47, -.01), (x, .42, -.01)], [thigh * .9, thigh, thigh * .95, thigh * .78, thigh * .74], mat, 9)
    n.tube([(x, .42, -.01), (x, .34, .0), (x, .2, .004), (x, .1, 0)], [shin * .92, shin, shin * .82, shin * .8], mat, 8)
    n.tube([(x, .17, .003), (x, .05, .003), (x, .0, .003)], [shin * .95, shin * .98, shin * 1.02], boot, 8)
    n.box((.125, .075, .2), (x, .038, -.09), boot, top=(.75, .55), bevel=.018, shift=(0, .02))


def leg_plate(n, s, mat, trim, spike=0.0):
    """Knee cop, greave and foot plate."""
    x = s * .135
    n.tube([(x, .405, -.012), (x, .3, -.01), (x, .14, -.0)], [.1, .106, .088], mat, 8)
    n.tube([(x, .165, -.0), (x, .135, .0)], [.096, .1], trim, 8)
    n.ball((.15, .15, .1), (x, .445, -.07), trim)
    if spike:
        n.lathe([(.032, 0), (0, spike)], (x, .46, -.105), trim, 4, (-pi / 2 + .5, 0, 0))
    n.box((.142, .072, .2), (x, .047, -.1), mat, top=(.74, .55), bevel=.016, shift=(0, .02))


def arm_suit(n, side, mat, glove, up=.09, fore=.072):
    """Upper arm, sleeve and a closed fist."""
    n["UpperArm_" + side].tube([(0, 0, .04), (0, 0, -.06), (0, 0, -.2), (0, 0, -.35)], [up * .8, up, up * .92, up * .8], mat, 8)
    a = n["Forearm_" + side]
    a.ball((fore * 2.1,) * 3, (0, 0, 0), mat)
    a.tube([(0, 0, .0), (0, 0, -.12), (0, 0, -.27)], [fore, fore, fore * .78], mat, 8)
    a.box((.09, .085, .11), (0, 0, -.315), glove, bevel=.02)
    a.box((.035, .05, .08), (.04 if side == "L" else -.04, .025, -.33), glove, bevel=.012)


def arm_plate(n, mat, trim):
    n.tube([(0, 0, .02), (0, 0, -.08), (0, 0, -.23)], [.092, .092, .07], mat, 8)
    n.tube([(0, 0, -.215), (0, 0, -.25)], [.08, .088], trim, 8)
    n.lathe([(.05, 0), (0, .09)], (0, .05, .0), trim, 5, (.6, 0, 0), squash=.7)
    n.box((.1, .035, .1), (0, .045, -.31), mat, bevel=.01)


def hood(n, mat):
    """Neck and skull small enough to stay inside a closed helm."""
    n["Head"].tube([(0, 1.46, .015), (0, 1.56, .01), (0, 1.7, .0), (0, 1.8, .0)], [.1, .09, .105, .07], mat, 8)


def tattered(n, rows, mat, tear, key=0, thick=.02):
    """Cape through (y, half width, z) rows; the lowest row is torn."""
    n.sheet([[(w * k, y - (tear * (.5 + .5 * noise(i, key)) if r == len(rows) - 1 else 0), z - .05 * k * k) for i, k in enumerate((-1, -.7, -.4, -.12, .12, .4, .7, 1))]
             for r, (y, w, z) in enumerate(rows)], mat, thick)


@model
def gear_ember_warden(m):
    """The Warden's dead brother: black plate over live coals, a broken ring of flame-shaped horns round the helm."""
    n = rig(m)
    m.color("plate", "534F4E", .7, .05)
    m.color("scorch", "5E473B", .85, .05)
    m.color("burnt", "3C312E", .95)
    m.color("coal_glow", "F2702A", .5)
    m.color("heart_glow", "FFB04A", .5)
    hood(n, "burnt")
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.125, 0), (.158, .05), (.166, .17), (.135, .28), (.06, .34), (0, .345)], (0, 1.52, 0), "plate", 10)
    h.box((.032, .3, .05), (0, 1.7, -.15), "scorch", (-.06, 0, 0), bevel=.008)
    for s in (-1, 1):
        h.box((.085, .022, .03), (s * .058, 1.705, -.152), "heart_glow", (0, -s * .35, s * .22))
        for i in range(3):
            h.box((.012, .065 - .012 * i, .02), (s * (.045 + .03 * i), 1.6 + .006 * i, -.158 + .012 * i), "coal_glow", (0, 0, s * .15))
    for i in range(7):
        a = -pi * .72 + i * pi * .24
        long = (.14, .24, .3, .2, .32, .07, .17)[i]
        x, z = .145 * sin(a + pi), .145 * cos(a + pi)
        h.tube([(x, 1.76, -z * .95), (x * 1.35, 1.8 + long * .4, -z * 1.3), (x * 1.1, 1.78 + long, -z * 1.15 + .04)], [.034, .027, 0], "plate" if i % 2 else "scorch", 5)
    trunk(n, "burnt")
    t = part(m, n, "Armor_Torso", "Torso")
    # Bands of plate; the fire inside shows where they part.
    lames(t, ((1.5, .14, .1), (1.42, .235, .175), (1.3, .255, .21), (1.16, .24, .2), (1.03, .24, .19)), (1.37, 1.27, 1.17), "plate", "coal_glow", .045, .019, .12)
    t.slab([(-.075, .0), (0, .09), (.075, 0), (0, -.12)], .03, (0, 1.375, -.2), "scorch", (.2, 0, 0), bevel=.01)
    t.tube(ring(1.485, .15, .115, 12), .022, "scorch", 5)
    for s in (-1, 1):
        t.box((.1, .3, .022), (s * .1, .9, -.18), "plate", (.1, -s * .25, s * .06), top=(1, 1), bevel=.008)
        t.box((.09, .26, .022), (s * .215, .91, -.02), "scorch", (0, s * pi / 2, 0), bevel=.008)
        t.box((.11, .28, .022), (s * .1, .9, .18), "plate", (-.1, s * .2, 0), bevel=.008)
    belt(t, 1.01, "burnt", "scorch", .25, .205, .06)
    c = part(m, n, "Cape", "Body")
    tattered(c, ((1.5, .21, .16), (1.25, .29, .24), (.95, .31, .28), (.62, .3, .31)), "burnt", .34, 5)
    for s, side in SIDES:
        sh = part(m, n, "Shoulder_" + side, "Body")
        big = 1.18 if s < 0 else 1.0
        pauldron(sh, s, "plate", "scorch", big)
        # A rim of fire under the top plate.
        sh.ball((.222 * big, .108, .252 * big), (s * .292, 1.448, 0), "coal_glow", (0, 0, -s * .5))
        for i in range(3 if s < 0 else 1):
            sh.tube([(s * (.24 + .07 * i), 1.52 - .025 * i, .03), (s * (.3 + .1 * i), 1.64 - .04 * i, .05), (s * (.29 + .13 * i), 1.76 - .08 * i, .02)], [.034, .024, 0], "scorch", 5)
        arm_suit(n, side, "burnt", "burnt")
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        arm_plate(a, "plate", "scorch")
        a.box((.016, .016, .15), (0, .088, -.11), "coal_glow")
        leg_suit(n["Leg_" + side], s, "plate", "burnt")
        g = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        leg_plate(g, s, "plate", "scorch", .1)
        g.box((.014, .13, .02), (s * .135, .26, -.106), "coal_glow", (.05, 0, 0))


@model
def gear_house_guard(m):
    """Doorkeeper of a leased guild hall: closed helm with a crest from ear to ear, tall collar, mantle on the left
    shoulder, the hall's key on the chest and its keys on the belt. Nothing on him is blue: the town guard's colour."""
    n = rig(m)
    m.color("wine", "6C2A30", .9)
    m.color("wine_dark", "48262A", .95)
    m.color("dark_plate", "565A5E", .55, .3)
    hood(n, "wine_dark")
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.135, 0), (.16, .07), (.163, .19), (.135, .29), (.07, .35), (0, .36)], (0, 1.52, 0), "dark_plate", 12)
    h.sheet([[(x, y, z - .012) for x, _, z in ring(y, .165, .166, 12)] for y in (1.788, 1.758)], "gold", -.012)
    # T-shaped opening: dark slot, gold lip.
    for s in (-1, 1):
        h.box((.09, .04, .03), (s * .056, 1.7, -.15), "charcoal", (0, -s * .35, 0))
        h.box((.1, .015, .038), (s * .058, 1.728, -.153), "gold", (0, -s * .35, 0), bevel=.004)
        h.tube([(s * .1, 1.675, -.14), (s * .032, 1.675, -.168), (s * .028, 1.6, -.172), (s * .022, 1.54, -.155)], .008, "gold", 4)
    h.box((.044, .15, .03), (0, 1.62, -.156), "charcoal", (-.04, 0, 0))
    # Crest: a fan of bristles on a gold rail, thicker at the root.
    h.tube([(.168 * sin(a), 1.735 + .152 * cos(a), .02) for a in (-1.35, -.9, -.45, 0, .45, .9, 1.35)], [.02, .024, .026, .026, .026, .024, .02], "gold", 6)
    arc = [-1.3 + 2.6 * i / 13 for i in range(14)]
    for i, (a, b) in enumerate(zip(arc, arc[1:])):
        out = .012 * (i % 2)
        rows = [[(sin(q) * w, 1.735 + cos(q) * r + up) for q in (a, b)] for w, r, up in ((.166, .148, 0), (.24 + out, .23 + out, .01), (.305 + out, .315 + out, .02))]
        verts = [(x, y, .02 + f * deep) for row, deep in zip(rows, (.04, .046, .026)) for f in (-1, 1) for x, y in row]
        faces = [(8, 9, 11, 10), (0, 1, 3, 2)]
        for k in (0, 4):
            faces += [(k, k + 1, k + 5, k + 4), (k + 2, k + 3, k + 7, k + 6), (k, k + 2, k + 6, k + 4), (k + 1, k + 3, k + 7, k + 5)]
        h.add(verts, faces, "wine" if i % 2 else "wine_dark")
    trunk(n, "wine_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    chest = ((1.49, .15, .11), (1.42, .238, .178), (1.3, .256, .212), (1.16, .24, .2), (1.03, .238, .19))
    lames(t, chest, (1.2, 1.115), "dark_plate", "wine", .035, .014)
    # Collar up to the chin.
    t.sheet([ring(y, w, d, 12) for y, w, d in ((1.565, .15, .145), (1.52, .135, .125), (1.46, .19, .15))], "dark_plate", -.016)
    t.tube(ring(1.565, .15, .145, 12), .011, "gold", 5)

    def front(x, y, out):
        """Point that far in front of the breastplate."""
        for (y0, w0, d0), (y1, w1, d1) in zip(chest, chest[1:]):
            if y >= y1:
                break
        k = (y0 - y) / (y0 - y1)
        return x, y, -(d0 + (d1 - d0) * k) * (1 - (x / (w0 + (w1 - w0) * k)) ** 2) ** .5 - out

    # The hall's arms: a dark shield lying on the plate, its gold key with the wards down.
    form = ((1.435, .098), (1.38, .102), (1.3, .1), (1.215, .078), (1.15, .042), (1.115, .006))
    t.sheet([[front(w * k, y, .016) for k in (-1, -.5, 0, .5, 1)] for y, w in form], "wine_dark", -.024)
    rim = [front(w, y, .014) for y, w in form]
    t.tube([front(0, 1.435, .014), *rim, *[(-x, y, z) for x, y, z in rim[::-1]], front(0, 1.435, .014)], .008, "gold", 4)
    t.tube([front(.04 * sin(i * tau / 9), 1.375 + .04 * cos(i * tau / 9), .024) for i in range(10)], .0135, "gold", 5)
    t.tube([front(0, y, .024) for y in (1.34, 1.3, 1.22, 1.165)], .014, "gold", 4)
    for y, long in ((1.225, .058), (1.182, .046)):
        t.tube([front(0, y, .024), front(long, y, .024)], .0125, "gold", 4)
    # Coat tails: front and back panels, the sides stay open for the legs.
    for f in (-1, 1):
        rows = [[(w * k, y, f * (d - .035 * k * k + fold * (1 if i % 2 else -1))) for i, k in enumerate((-1, -.66, -.33, 0, .33, .66, 1))]
                for y, w, d, fold in ((1.03, .17, .198, 0), (.87, .182, .214, .006), (.7, .2, .238, .012), (.655, .204, .244, .013))]
        rows = rows if f < 0 else [r[::-1] for r in rows]
        t.sheet(rows[:3], "wine" if f < 0 else "wine_dark", -.016)
        t.sheet([[(x, y, z + f * .003) for x, y, z in r] for r in rows[2:]], "gold", -.022)
    belt(t, 1.01, "leather", "gold", .25, .207, .06)
    # Ring of keys on the right hip, clear of the sword hand's path.
    ax, ay, az = .272, .925, -.05
    t.box((.024, .08, .04), (ax - .014, .985, az), "leather", bevel=.005)
    t.tube([(ax + .006, ay + .052 * cos(a), az + .052 * sin(a)) for a in (i * tau / 9 for i in range(10))], .009, "gold", 5)
    for i, lean in enumerate((-.42, 0, .42)):
        x, y, z = ax + .006 + .01 * (i - 1), ay - .045 + .008 * abs(i - 1), az + .032 * (i - 1)
        long = .13 + .025 * (i % 2)
        end = (x, y - long * cos(lean), z + long * sin(lean))
        mat = "gold" if i == 1 else "dark_plate"
        t.rod((x, y, z), end, .01, mat, sides=4)
        t.box((.014, .042, .04), (x, end[1] + .02, end[2] + .02), mat, (-lean, 0, 0))
    c = part(m, n, "Cape", "Body")
    # Mantle hung from the left shoulder: long and wrapped round that side, cut away to the right.
    cols = (-1, -.78, -.56, -.34, -.12, .1, .32, .54, .76, .95)
    cloth = [[(w * k + (.03 * r * (k < -.9)), y - drop * (.5 - .5 * k), z - (.05 if k > 0 else wrap) * k * k + fold * (1 if i % 2 else -1)) for i, k in enumerate(cols)]
             for r, (y, w, z, drop, wrap, fold) in enumerate(((1.515, .22, .155, 0, .05, .002), (1.37, .3, .228, .03, .09, .007), (1.18, .325, .262, .13, .1, .012),
                                                              (1.0, .335, .285, .27, .1, .017), (.88, .335, .3, .34, .1, .02), (.845, .335, .304, .345, .1, .02)))]
    c.sheet(cloth[:5], "wine", .018)
    c.sheet([[(x, y, z + .002) for x, y, z in r] for r in cloth[4:]], "gold", .022)
    # Its rolled edge comes over the shoulder to a brooch.
    c.tube([(.17, 1.5, .13), (.05, 1.525, .165), (-.09, 1.53, .155), (-.17, 1.545, .07), (-.175, 1.53, -.03), (-.155, 1.475, -.12)], [.022, .034, .038, .038, .036, .024], "wine", 7)
    c.lathe([(.036, -.014), (.036, .004), (.018, .016), (0, .018)], (-.15, 1.462, -.142), "gold", 8, (-pi / 2 + .35, 0, 0))
    for s, side in SIDES:
        sh = part(m, n, "Shoulder_" + side, "Body")
        k = 1.26 if s < 0 else 1.1
        for i, mat in enumerate(("dark_plate", "gold", "dark_plate")):
            sh.ball((.23 * k - .03 * i, .115 - .012 * (i == 1), .26 * k - .02 * i), (s * (.27 + .045 * i), 1.47 - .045 * i, 0), mat, (0, 0, -s * .5))
        if s < 0:
            # Upright guard on the shield side.
            wall = [[(-.292 - .009 * j + .035 * abs(q) ** 2, 1.505 + (.062 - .02 * q * q) * j, q * .12) for q in (-1, -.5, 0, .5, 1)] for j in (2, 1, 0)]
            sh.sheet(wall, "dark_plate", .018)
            sh.tube([(x + .004, y, z) for x, y, z in wall[0]], .013, "gold", 5)
        arm_suit(n, side, "wine_dark", "leather")
        arm_plate(part(m, n, "Armor_Arms_" + side, "Forearm_" + side), "dark_plate", "gold")
        leg_suit(n["Leg_" + side], s, "wine_dark", "leather", .104, .08)
        leg_plate(part(m, n, "Armor_Legs_" + side, "Leg_" + side), s, "dark_plate", "gold")
    # Two plates on the left thigh, the upper over the lower; the right one carries the keys.
    for rows, mat in ((((.82, .124), (.715, .137)), "dark_plate"), (((.715, .14), (.69, .143)), "gold"), (((.955, .124), (.8, .15)), "dark_plate")):
        n["Leg_L"].sheet([[(-.135 - r * cos(b), y, r * sin(b) * 1.05) for b in (-.95, -.5, 0, .5, .95)] for y, r in rows], mat, .014)


def husk(m, n, skin, eye):
    """Dried dead face, hands and legs under the kit of a soldier."""
    e = n["Head"]
    Hull(e, [(1.53, .04, -.09, .02), (1.56, .07, -.115, .05), (1.6, .076, -.11, .08), (1.65, .09, -.1, .11), (1.7, .098, -.105, .12), (1.735, .112, -.125, .125), (1.79, .105, -.105, .12), (1.84, .05, -.05, .06)], skin, 12, rough=.004)
    e.tube([(0, 1.48, .01), (0, 1.58, .01)], [.055, .05], skin, 7)
    for s in (-1, 1):
        e.ball((.06, .048, .04), (s * .044, 1.692, -.1), "charcoal")
        e.ball((.024, .02, .02), (s * .044, 1.69, -.116), eye)
    e.lathe([(.015, 0), (0, .032)], (0, 1.64, -.108), "charcoal", 3)
    e.box((.075, .012, .015), (0, 1.603, -.108), "charcoal")
    for i in range(5):
        e.box((.009, .024, .012), (-.028 + .014 * i, 1.603, -.112), "bone")


@model
def gear_ash_soldier(m):
    """Soldier of the routed army, still on watch under a crust of ash: broken standard on his back, an arrow in his side."""
    n = rig(m)
    m.color("ashen", "746D66", .98)
    m.color("dead", "5E5148", .95)
    m.color("coat", "472A26", .95)
    m.color("crest", "5A211B", .95)
    m.color("trousers", "3D3935", .95)
    m.color("eye_glow", "F2702A", .5)
    husk(m, n, "dead", "eye_glow")
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.2, 0), (.16, .03), (.15, .09), (.1, .16), (0, .19)], (0, 1.735, .005), "iron_dark", 11, (.05, 0, .06), rough=.006)
    h.box((.03, .13, .025), (0, 1.705, -.137), "iron_dark", bevel=.005)
    h.box((.022, .1, .26), (0, 1.9, .01), "crest", (.05, 0, .06), top=(1, .65), rough=.012)
    h.lathe([(.12, .1), (.09, .165), (0, .2)], (0, 1.735, .02), "ashen", 9, (.12, 0, .06), rough=.01)
    trunk(n, "trousers")
    t = part(m, n, "Armor_Torso", "Torso")
    shell(t, [(1.5, .14, .1), (1.43, .232, .168), (1.28, .248, .198), (1.1, .236, .188), (.95, .24, .19)], "iron_dark", .018)
    # Tabard, torn off below on one side.
    for f in (-1, 1):
        rows = [[(x * w, y - (.16 * abs(noise(i, f)) + (.16 if x > 0 else 0) if y < .5 else 0), f * (d + .012 * cos(x * 2))) for i, x in enumerate((-1, -.5, 0, .5, 1))]
                for y, w, d in ((1.46, .12, .15), (1.3, .15, .215), (1.05, .155, .208), (.8, .17, .212), (.45, .19, .235))]
        t.sheet(rows if f < 0 else [r[::-1] for r in rows], "coat", -.016)
    t.slab([(-.07, .0), (0, .075), (.07, 0), (0, -.1)], .012, (0, 1.29, -.243), "ashen")
    belt(t, 1.0, "leather", "iron", .252, .208)
    # The arrow that did not kill him.
    t.tube([(.12, 1.33, -.17), (.19, 1.4, -.3), (.24, 1.45, -.4)], [.011, .01, .009], "wood", 5)
    for k in (0, 1):
        t.slab([(-.02, 0), (.02, 0), (.02, .08), (0, .06), (-.02, .08)], .006, (.225, 1.435, -.37), "ashen", (-1.05, -.45, k * pi / 2))
    t.box((.2, .26, .1), (0, 1.22, .24), "leather", bevel=.03, rough=.006)
    p = part(m, n, "Standard", "Body")
    # The pole is snapped below the crossbar; the cloth hangs from what is left.
    p.rod((-.08, .82, .27), (-.15, 2.0, .3), .017, "wood_dark", .014)
    p.rod((-.15, 2.0, .3), (-.03, 2.17, .32), .014, "wood_dark", .004)
    p.rod((-.33, 1.93, .3), (.13, 2.03, .3), .012, "wood_dark")
    p.sheet([[(-.3 + .4 * k - .03 * r, 1.935 + .085 * k - .13 * r - ((.03 + .22 * abs(noise(i, 4))) if r == 3 else 0), .305 + .035 * sin(r * 1.4 + i * 1.1)) for i, k in enumerate((0, .2, .4, .6, .8, 1))] for r in range(4)], "crest", .012)
    c = part(m, n, "Cape", "Body")
    tattered(c, ((1.5, .2, .15), (1.4, .28, .19), (1.2, .29, .235), (1.0, .27, .27)), "coat", .3, 9)
    c.sheet([[(k * w, y - (.05 * abs(noise(i, 6)) if r == 2 else 0) - .02 * k * k, z - .05 * k * k) for i, k in enumerate((-1, -.6, -.2, .2, .6, 1))] for r, (y, w, z) in enumerate(((1.525, .19, .155), (1.44, .285, .205), (1.36, .29, .228)))], "ashen", .014)
    for s, side in SIDES:
        arm_suit(n, side, "trousers", "dead")
        leg_suit(n["Leg_" + side], s, "trousers", "leather")
        sh = part(m, n, "Shoulder_" + side, "Body")
        pauldron(sh, s, "iron_dark", "iron", .95)
        sh.ball((.2, .05, .2), (s * .285, 1.525, .01), "ashen", (0, 0, -s * .5), rough=.012)
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, .01), (0, 0, -.1), (0, 0, -.25)], [.084, .084, .07], "leather" if s > 0 else "iron_dark", 7)
        g = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        x = s * .135
        g.tube([(x, .4, -.01), (x, .3, -.01), (x, .15, 0)], [.099, .1, .084], "iron_dark", 8)
        g.ball((.15, .13, .09), (x, .44, -.07), "iron_dark")


@model
def gear_keep_lord(m):
    """Lord of the bottomless keep: helm like a gatehouse with a portcullis for a face, battlements for shoulders."""
    n = rig(m)
    m.color("wall", "5B5F64", .75, .35)
    m.color("wall_dark", "363A40", .7, .45)
    m.color("mantle", "3A1C22", .95)
    m.color("pelt", "8A8378", .98)
    m.color("eye_glow", "BFE0F0", .4)
    hood(n, "wall_dark")
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.15, 0), (.17, .04), (.165, .28), (.19, .3), (.19, .36), (0, .36)], (0, 1.52, 0), "wall", 8, phase=.5)
    for i in range(8):
        a = i * tau / 8 + tau / 16
        h.box((.082, .075, .045), (.162 * sin(a), 1.91, -.162 * cos(a)), "wall", (0, -a, 0), bevel=.006)
    h.box((.17, .23, .05), (0, 1.64, -.142), "charcoal", bevel=.01)
    for s in (-1, 1):
        h.ball((.035, .024, .02), (s * .042, 1.7, -.168), "eye_glow")
    # Jambs and lintel stand proud of the gate.
    for s in (-1, 1):
        h.box((.034, .25, .06), (s * .098, 1.645, -.158), "wall_dark", (0, -s * .3, 0), bevel=.008)
    h.box((.235, .045, .065), (0, 1.79, -.16), "wall_dark", top=(.8, 1), bevel=.01)
    for i in range(5):
        x = -.068 + .034 * i
        h.box((.013, .24, .014), (x, 1.645, -.178), "gold" if i == 2 else "wall_dark")
        h.lathe([(.012, 0), (0, .035)], (x, 1.527, -.178), "wall_dark", 4, (pi, 0, 0))
    for y in (1.59, 1.66, 1.735):
        h.box((.17, .012, .012), (0, y, -.174), "wall_dark")
    trunk(n, "wall_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    # Coursed like a wall: five rows of blocks, joints staggered.
    rows = ((1.5, .14, .1), (1.42, .235, .175), (1.3, .255, .21), (1.16, .245, .2), (1.03, .24, .19))
    lames(t, rows, (1.405, 1.31, 1.22, 1.13), "wall", "charcoal", 0, .009)
    for r, y in enumerate((1.355, 1.26, 1.17, 1.08)):
        for i in range(5):
            a = (i - 2 + .5 * (r % 2)) * .5
            t.box((.01, .078, .02), ((.25 - .002 * r) * sin(a), y, -(.194, .207, .2, .194)[r] * cos(a)), "charcoal", (0, -a, 0))
    t.sheet([ring(1.065, .25, .2, 12), ring(1.02, .256, .206, 12)], "gold", -.018)
    # Chain of office with the keys of the keep.
    chain = [(-.2, 1.47, -.1), (-.13, 1.36, -.225), (0, 1.29, -.245), (.13, 1.36, -.225), (.2, 1.47, -.1)]
    t.tube(chain, .015, "gold", 5)
    t.cyl(.045, .045, .02, (0, 1.265, -.25), "gold", (pi / 2, 0, 0), 8)
    belt(t, 1.0, "leather", "gold", .252, .208, .07)
    t.tube([(.2 + .035 * cos(i * tau / 8), .93 + .035 * sin(i * tau / 8), -.155) for i in range(9)], .008, "gold", 4)
    for i, x in enumerate((.175, .225)):
        t.rod((x, .91, -.165), (x + .01, .75 - .03 * i, -.17), .011, "gold", sides=5)
        t.box((.045, .035, .012), (x + .028, .775 - .03 * i, -.17), "gold")
    for s in (-1, 1):
        t.box((.16, .36, .025), (s * .1, .85, -.18), "mantle", (.12, -s * .2, 0), top=(.85, 1))
        t.box((.15, .34, .025), (s * .22, .86, 0), "mantle", (0, s * pi / 2, 0), top=(.85, 1))
    c = part(m, n, "Cape", "Body")
    tattered(c, ((1.52, .24, .16), (1.25, .33, .25), (.85, .37, .31), (.4, .4, .36), (.12, .42, .4)), "mantle", .06, 2, .025)
    for i in range(13):
        a = -pi * .62 + i * pi * 1.24 / 12
        c.shard(.17 + .03 * noise(i), .06, (.25 * sin(a), 1.53, .03 + .17 * cos(a)), "pelt", (pi - .75 * cos(a), 0, 1.05 * sin(a)), 4)
    for s, side in SIDES:
        sh = part(m, n, "Shoulder_" + side, "Body")
        # A round tower lies on each shoulder.
        sh.cyl(.135, .15, .17, (s * .33, 1.47, 0), "wall", (0, 0, -s * .38), 9, chamfer=.012)
        sh.cyl(.165, .165, .035, (s * .365, 1.56, 0), "wall_dark", (0, 0, -s * .38), 9)
        for i in range(6):
            a = i * tau / 6
            x, z = .135 * cos(a), .135 * sin(a)
            sh.box((.055, .07, .055), (s * (.385 + x * .93), 1.605 - x * .37, z), "wall", (0, -a, -s * .38))
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        arm_suit(n, side, "wall_dark", "leather")
        arm_plate(a, "wall", "gold")
        g = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        leg_suit(n["Leg_" + side], s, "wall_dark", "leather")
        leg_plate(g, s, "wall", "wall_dark")


@model
def gear_black_regent(m):
    """Regent of Karatas: thin robed judge with a stone mask, half a crown and the black rock growing through him."""
    n = rig(m)
    m.color("robe", "26222B", .92)
    m.color("lining", "5A1F26", .92)
    m.color("basalt", "1B1D24", .6, 0)
    m.color("mask", "8E887C", .8)
    m.color("eye_glow", "E0523A", .5)
    e = n["Head"]
    e.tube([(0, 1.46, .02), (0, 1.6, .02), (0, 1.76, .03), (0, 1.84, .05)], [.09, .13, .135, .06], "robe", 9)
    h = part(m, n, "Armor_Head", "Head")
    # Calm face, cracked across one eye.
    Hull(h, [(1.53, .035, -.13, -.07), (1.57, .062, -.148, -.06), (1.64, .085, -.155, -.05), (1.72, .098, -.15, -.04), (1.79, .09, -.135, -.03), (1.83, .06, -.11, -.02)], "mask", 10)
    h.box((.02, .09, .024), (0, 1.665, -.16), "mask", (-.1, 0, 0), top=(.7, .6))
    h.box((.045, .009, .012), (0, 1.598, -.152), "charcoal")
    for s in (-1, 1):
        h.box((.05, .013, .018), (s * .042, 1.698, -.149), "eye_glow", (0, -s * .25, -s * .1))
        h.box((.058, .012, .02), (s * .042, 1.72, -.15), "mask", (0, -s * .25, -s * .1))
    h.tube([(.07, 1.82, -.112), (.035, 1.75, -.151), (.06, 1.69, -.146), (.03, 1.62, -.153)], [.004, .008, .006, 0], "charcoal", 4)
    h.tube(ring(1.8, .15, .15, 12), .018, "gold", 5)
    for i in range(6):
        a = -.2 + i * .42
        h.lathe([(.024, 0), (.018, .06), (0, .2 - .018 * abs(i - 2))], (-.148 * sin(a), 1.8, -.148 * cos(a)), "gold", 4, (.1 * -cos(a), a, .1 * sin(a)), squash=.45)
    for i in range(3):
        h.shard(.24 - .05 * i, .035, (.09 + .025 * i, 1.79 - .03 * i, -.04 + .06 * i), "basalt", (.15 * i, 0, -.3 - .25 * i), 4)
    trunk(n, "robe")
    t = part(m, n, "Armor_Torso", "Torso")
    shell(t, [(1.5, .13, .1), (1.43, .225, .16), (1.28, .235, .19), (1.1, .205, .17), (.98, .2, .165)], "robe", .02)
    # High collar that frames the mask, open at the front.
    for k, mat, grow in ((0, "robe", 0), (1, "lining", -.014)):
        # Highest behind the head, falling to the shoulders at the front.
        t.sheet([[(x, y + rise * z / d, z) for x, _, z in ring(y, w + grow, d + grow, 12, 0, b, 1.5)] for y, w, d, b, rise in ((1.45, .19, .14, 0, 0), (1.56, .215, .165, .03, .04), (1.655, .275, .2, .08, .1))], mat, -.005 if k else -.008)
    t.tube([(x, 1.655 + .1 * z / .2, z) for x, _, z in ring(1.655, .277, .202, 12, 0, .08, 1.5)], .012, "gold", 4)
    t.box((.15, .95, .02), (0, .85, -.215), "lining", (.045, 0, 0), top=(.75, 1))
    for i in range(4):
        t.slab([(-.028, 0), (0, .035), (.028, 0), (0, -.035)], .012, (0, 1.2 - .19 * i, -.215 - .009 * i), "gold")
    t.tube([(-.2, 1.46, -.09), (-.1, 1.3, -.215), (0, 1.22, -.235), (.1, 1.3, -.215), (.2, 1.46, -.09)], .014, "gold", 5)
    belt(t, 1.0, "lining", "gold", .215, .18, .08)
    for i, (x, y, z, long, wide, a, b) in enumerate(((.17, 1.38, .1, .42, .065, .5, -.45), (.06, 1.34, .16, .36, .058, .62, -.12), (.2, 1.2, .06, .24, .05, .45, -.9), (-.07, 1.28, .16, .24, .045, .75, .25), (.14, 1.12, .15, .26, .05, .8, -.4))):
        t.shard(long, wide, (x, y, z), "basalt", (a, 0, b), 5)
    c = part(m, n, "Cape", "Body")
    tattered(c, ((1.46, .22, .15), (1.2, .3, .23), (.8, .35, .3), (.35, .4, .37), (.04, .43, .43)), "robe", .03, 1)
    for s, side in SIDES:
        # Robe in halves, one for each leg, so it opens when he walks. The knee bends inside it.
        g = n["Leg_" + side]
        g.tube([(s * .075, .93, 0), (s * .1, .8, 0), (s * .12, .55, 0), (s * .13, .42, 0)], [.105, .138, .15, .152], "robe", 10)
        g.tube([(s * .13, .42, 0), (s * .145, .2, .0), (s * .15, .035, .005)], [.152, .175, .2], "robe", 10, rough=.004)
        g.tube([(s * .149, .065, .005), (s * .15, .03, .005)], [.2, .206], "gold", 10)
        # Hides the greaves of the body beneath.
        part(m, n, "Armor_Legs_" + side, "Leg_" + side).box((.1, .1, .1), (s * .135, .3, 0), "robe")
        sh = part(m, n, "Shoulder_" + side, "Body")
        if s < 0:
            sh.ball((.24, .13, .26), (s * .27, 1.46, 0), "robe", (0, 0, -s * .45))
            sh.tube([(s * .2, 1.5, -.13), (s * .37, 1.42, -.1), (s * .4, 1.4, .0), (s * .37, 1.42, .1), (s * .2, 1.5, .13)], .014, "gold", 4)
        else:
            for i in range(5):
                sh.shard(.3 - .035 * i, .06, (s * (.21 + .045 * i), 1.42 - .02 * i, .05 - .045 * (i % 3)), "basalt", (.25 - .2 * (i % 3), 0, -s * (.15 + .28 * i)), 5)
        arm_suit(n, side, "robe", "charcoal", .082, .066)
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, .01), (0, -.01, -.12), (0, -.035, -.25)], [.075, .088, .115], "robe", 8, flat=.8)
        a.tube([(0, -.033, -.24), (0, -.036, -.265)], [.119, .122], "gold", 8, flat=.8)
        if s > 0:
            a.shard(.2, .038, (.02, .05, -.06), "basalt", (.9, 0, -.4), 4)


# ---------------------------------------------------------------- bosses with a body of their own

@model
def chr_root_mother(m):
    """A dead tree that walks: skirt of roots, hollow trunk with sap light inside, a crown of branches."""
    n = body(m)
    m.color("bark", "4E3D2E", .95)
    m.color("bark_dark", "2C231C", .95)
    m.color("face", "8C7452", .85)
    m.color("sap_glow", "E5A33A", .4)
    t = n["Torso"]
    h = Hull(t, [(.78, .19, -.16, .17), (.88, .16, -.13, .14), (1.0, .14, -.12, .12), (1.12, .165, -.145, .14), (1.25, .2, -.165, .165), (1.36, .23, -.15, .165), (1.44, .2, -.11, .14), (1.52, .1, -.08, .09), (1.6, .07, -.07, .06)],
             "bark", 11, lambda y, a: 1 + .07 * sin(a * 5 + y * 9), rough=.008)
    # A split in the trunk, sap burning at the bottom of it.
    t.slab([(-.045, .2), (.02, .13), (.075, .03), (.06, -.1), (.015, -.21), (-.05, -.14), (-.095, -.03), (-.06, .09)], .06, (.01, 1.2, -.15), "bark_dark", bevel=.01)
    t.slab([(-.03, .14), (.01, .08), (.044, .02), (.034, -.08), (.008, -.16), (-.026, -.09), (-.058, -.03), (-.036, .06)], .03, (.01, 1.2, -.172), "sap_glow")
    for path in (((-.05, 1.0), (.2, .95), (.02, .89), (.14, .82)), ((.5, 1.3), (.75, 1.36), (.65, 1.42)), ((-.75, 1.1), (-1.0, 1.02), (-.85, .95))):
        h.crack(t, path, .011, "sap_glow", .002)
    for y, tilt in ((1.265, .5), (1.135, -.45)):
        t.tube([(-.13, y - .13 * tilt, -.13), (-.04, y - .03 * tilt, -.19), (.05, y + .04 * tilt, -.192), (.14, y + .13 * tilt, -.13)], [.013, .017, .015, .012], "bark", 5, rough=.004)
    # Roots wound round the trunk; two of them close over the hollow.
    for k, (a0, turn, low, high, r) in enumerate(((-.9, 2.6, .8, 1.42, .03), (.7, -2.3, .82, 1.4, .034), (2.4, 2.2, .8, 1.45, .03), (-2.4, -2.0, .85, 1.38, .026), (1.9, 1.6, .9, 1.46, .024))):
        t.tube([h.point(a0 + turn * i / 6, low + (high - low) * i / 6, .008) for i in range(7)], [r * .7, r, r * .8, r, r * .85, r, 0], "bark_dark" if k % 2 else "bark", 5, rough=.005)
    for s in (-1, 1):
        t.ball((.2, .18, .2), (s * .27, 1.4, 0), "bark", rough=.02)
        t.ball((.22, .09, .24), (s * .26, 1.48, .02), "moss", (0, 0, -s * .3), rough=.02)
        t.tube([(s * .2, 1.44, .06), (s * .34, 1.62, .1), (s * .32, 1.78, .16), (s * .43, 1.92, .16)], [.045, .032, .022, 0], "bark_dark", 5, rough=.004)
        t.tube([(s * .335, 1.68, .12), (s * .46, 1.72, .08), (s * .52, 1.82, .06)], [.02, .014, 0], "bark_dark", 4)
    for i in range(9):
        a = pi * .45 + i * pi * 1.1 / 8
        x, y, z = h.point(a, 1.42, .03)
        t.slab([(-.035, 0), (.035, 0), (.02, -.2), (0, -.3 - .06 * noise(i)), (-.022, -.18)], .014, (x, y, z), "moss" if i % 3 else "leaf", (-.12 * cos(a), pi - a, 0))
    e = n["Head"]
    e.tube([(0, 1.47, .0), (0, 1.62, .01)], [.085, .1], "bark", 8, rough=.006)
    Hull(e, [(1.55, .05, -.1, .06), (1.6, .09, -.125, .1), (1.68, .115, -.13, .125), (1.76, .12, -.12, .125), (1.83, .09, -.08, .1)], "bark", 10, rough=.008)
    # Carved wooden face, long and narrow.
    Hull(e, [(1.51, .025, -.14, -.09), (1.56, .058, -.162, -.08), (1.64, .078, -.17, -.07), (1.73, .088, -.162, -.06), (1.8, .06, -.135, -.05)], "face", 9)
    e.box((.022, .1, .025), (0, 1.67, -.172), "face", (-.08, 0, 0), top=(.6, .6))
    e.ball((.03, .042, .02), (0, 1.588, -.158), "bark_dark")
    for s in (-1, 1):
        e.ball((.048, .03, .03), (s * .04, 1.705, -.153), "bark_dark", (0, 0, s * .35))
        e.ball((.024, .018, .02), (s * .04, 1.703, -.165), "sap_glow")
        base = (s * .06, 1.8, -.01)
        fork, tip = (s * .17, 1.99, .03), (s * .2, 2.24, -.02)
        e.tube([base, (s * .13, 1.9, .03), fork, (s * .16, 2.12, .0), tip], [.04, .034, .026, .018, 0], "bark_dark", 6, rough=.004)
        e.tube([fork, (s * .31, 2.07, .05), (s * .36, 2.2, .02)], [.022, .016, 0], "bark_dark", 5)
        e.tube([(s * .1, 1.86, .02), (s * .24, 1.89, .09), (s * .34, 1.96, .14), (s * .35, 2.06, .16)], [.028, .02, .014, 0], "bark_dark", 5)
        e.tube([(s * .16, 2.1, .0), (s * .08, 2.2, -.05), (s * .1, 2.29, -.08)], [.016, .011, 0], "bark_dark", 4)
        for i, (x, y, z) in enumerate(((.36, 2.19, .02), (.2, 2.22, -.02), (.35, 2.05, .16), (.1, 2.27, -.08), (.31, 2.08, .05))):
            e.slab([(-.028, 0), (0, .045), (.028, 0), (0, -.06)], .01, (s * x, y, z), "leaf" if i % 2 else "straw", (.6 * noise(i), noise(i, 1), .8 * noise(i, s)))
    e.tube([(0, 1.82, .02), (.03, 1.97, .05), (-.02, 2.1, .05)], [.034, .022, 0], "bark_dark", 5)
    # Skirt of roots: they run down and out, then crawl along the ground.
    for s, leg in both(n, "Leg"):
        leg.tube([(s * .05, .96, 0), (s * .07, .84, 0), (s * .08, .45, 0), (s * .09, .03, 0)], [.08, .12, .12, .15], "bark_dark", 7, rough=.012)
        for i in range(6):
            a = .12 + i * (pi - .24) / 5
            out = .3 + .1 * noise(i, s) + .05 * sin(a)
            x, z = s * sin(a), -cos(a)
            r = .05 - .006 * (i % 3)
            leg.tube([(x * .115, .97, z * .105), (x * .165, .82, z * .155), (x * .2, .6, z * .19), (x * .2, .3, z * .2), (x * (out * .85), .07, z * out * .85), (x * (out + .16), .02, z * (out + .14))],
                     [r * .5, r, r * 1.05, r, r * .85, 0], "bark" if i % 2 else "bark_dark", 6, rough=.006)
        # Shelf fungus and moss where the roots leave the trunk.
        leg.ball((.12, .05, .12), (s * .2, .74, -.06), "moss", (0, 0, -s * .5), rough=.012)
        leg.ball((.13, .05, .13), (s * .13, .5, -.21), "moss", (.5, 0, 0), rough=.012)
        for i in range(3):
            leg.lathe([(.055 - .01 * i, 0), (.045 - .01 * i, .018), (0, .026)], (s * (.225 + .004 * i), .62 - .07 * i, .03 + .03 * (i % 2)), "face", 7)
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .04), (.01, .01, -.1), (-.01, 0, -.22), (0, 0, -.35)], [.075, .07, .055, .05], "bark", 7, rough=.008)
        a.tube([(.05, .04, .0), (-.02, .07, -.1), (-.055, 0, -.2), (.0, -.05, -.33)], [.018, .022, .02, .012], "bark_dark", 4)
    for s, a in both(n, "Forearm"):
        a.tube([(0, 0, .02), (0, .01, -.1), (0, 0, -.24), (0, 0, -.33)], [.052, .06, .045, .052], "bark", 7, rough=.007)
        a.tube([(.04, .02, -.02), (0, .06, -.1), (-.045, .02, -.19), (0, -.04, -.28)], [.014, .018, .016, .01], "bark_dark", 4)
        a.tube([(0, .03, -.06), (s * .04, .13, -.06), (s * .05, .2, -.02)], [.02, .014, 0], "bark_dark", 4)
        paw(a, s, "bark_dark", 1.0)
        a.tube([(s * .05, .06, -.3), (s * .09, .1, -.36), (s * .1, .16, -.38)], [.018, .013, 0], "bark_dark", 4)


@model
def chr_rime_mother(m):
    """Queen of the frozen fall: gown of icicles, a fan of ice behind the head, hair frozen as it blew."""
    n = body(m)
    m.color("flesh", "8399A8", .7)
    m.color("gown", "3F566B", .85)
    m.color("gown_dark", "2E3F50", .9)
    m.color("clear", "B4DCEC", .12)
    m.color("white", "C9D6DE", .8)
    m.color("eye_glow", "D6F6FF", .4)
    t = n["Torso"]
    h = Hull(t, [(.78, .17, -.14, .15), (.88, .145, -.12, .125), (.98, .115, -.095, .105), (1.08, .13, -.11, .11), (1.2, .165, -.15, .125), (1.3, .185, -.165, .135), (1.38, .2, -.13, .135), (1.44, .17, -.09, .11), (1.5, .075, -.055, .065), (1.6, .05, -.06, .045)], "gown", 13)
    t.tube([(0, 1.42, -.01), (0, 1.5, -.005), (0, 1.6, -.005)], [.105, .066, .054], "flesh", 9)
    for s in (-1, 1):
        t.ball((.15, .14, .16), (s * .265, 1.39, 0), "flesh", rough=.004)
        t.tube([h.point(s * (1.15 - 1.1 * k / 6), 1.4 - .38 * k / 6, .006) for k in range(7)], [.012, .016, .016, .016, .015, .014, .012], "white", 5)
    t.lathe([(0, -.06), (.035, 0), (0, .06)], (0, 1.02, -.115), "clear", 5)
    t.tube(ring(1.0, .125, .108, 12), .017, "white", 5)
    # Peplum: icicles hang from the belt over the gown, longest at the sides.
    for i in range(14):
        a = (i + .5) * tau / 14
        x, z = sin(a), -cos(a)
        t.lathe([(.034, 0), (.03, .07), (0, .2 + .1 * abs(x) + .04 * noise(i, 3))], (x * .128, .995, z * .112), "clear" if i % 2 else "white", 5, (pi - .5 * z, 0, -.5 * x), squash=.55)
    # Mantle of ice: hangs in points round the shoulders, stands behind the neck.
    for i in range(15):
        a = .75 + i * (tau - 1.5) / 14
        x, z = sin(a) * .27, -cos(a) * .17
        t.lathe([(.042, 0), (.034, .08), (0, .24 + .07 * noise(i))], (x, 1.44, z), "clear" if i % 2 else "white", 5, (pi - .22 * cos(a), 0, .3 * sin(a)), squash=.6)
    for i in range(9):
        a = (i - 4) * .27
        long = .5 - .055 * abs(i - 4) + (.05 if i % 2 else 0)
        t.shard(long, .045, (.17 * sin(a) * 1.2, 1.42, .13), "clear" if i % 2 else "white", (.42, 0, -a * 1.05), 5, tip=.4)
    e = n["Head"]
    e.tube([(0, 1.52, .0), (0, 1.6, -.005)], [.05, .05], "flesh", 8)
    Hull(e, [(1.545, .028, -.11, -.02), (1.575, .055, -.118, .02), (1.62, .078, -.118, .07), (1.68, .09, -.112, .1), (1.74, .094, -.112, .105), (1.8, .075, -.08, .09), (1.83, .035, -.03, .045)], "flesh", 12)
    e.box((.018, .06, .022), (0, 1.66, -.118), "flesh", (-.12, 0, 0), top=(.6, .5))
    e.box((.04, .009, .012), (0, 1.602, -.114), "gown_dark")
    for s in (-1, 1):
        e.ball((.046, .026, .025), (s * .038, 1.69, -.104), "gown_dark", (0, 0, s * .2))
        e.ball((.026, .015, .018), (s * .038, 1.69, -.113), "eye_glow", (0, 0, s * .2))
        # Hair blown to the back and frozen there.
        for i in range(4):
            y = 1.8 - .05 * i
            e.tube([(s * (.03 + .018 * i), y + .02, -.075 + .03 * i), (s * (.1 + .006 * i), y - .03, .03), (s * (.13 + .02 * i), y - .18 - .04 * i, .14 + .02 * i), (s * (.1 + .05 * i), y - .42 - .05 * i, .2 + .04 * i)],
                   [.022, .034, .027, 0], "white", 5, flat=.7)
    e.tube([(0, 1.83, -.05), (0, 1.78, .1), (.02, 1.55, .19), (-.02, 1.22, .24)], [.03, .05, .045, 0], "white", 6)
    for i in range(7):
        a = (i - 3) * .42
        e.shard((.3, .2, .16, .11)[abs(i - 3)], .024, (.095 * sin(a), 1.785, -.09 * cos(a) + .01), "clear", (.12 * cos(a) - .05, 0, -.42 * sin(a)), 4, tip=.5)
    e.tube([(.1 * sin(a), 1.785, .01 - .098 * cos(a)) for a in [(i - 5) * .3 for i in range(11)]], .012, "white", 4)
    # Gown: each half hangs from its own leg and ends in icicles.
    for s, leg in both(n, "Leg"):
        leg.tube([(s * .04, .96, .0), (s * .06, .84, .0), (s * .09, .55, .0), (s * .12, .2, .0), (s * .13, .03, .0)], [.075, .13, .165, .205, .24], "gown", 9, rough=.006)
        for i in range(6):
            a = .15 + i * (pi - .3) / 5
            x, z = s * sin(a), -cos(a)
            # Frost climbs the hem in tongues.
            top = .3 + .12 * noise(i, s)
            leg.slab([(-.05, 0), (.05, 0), (.03, top * .55), (0, top), (-.026, top * .5)], .02, (s * .13 + x * .232, .02, z * .232), "white" if i % 2 else "clear", (.14, atan2(-x, -z), 0))
            leg.shard(.16 + .05 * noise(i, 4), .04, (s * .13 + x * .2, .0, z * .22), "clear", (z * .4, 0, -x * .4), 4)
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .035), (0, 0, -.1), (0, 0, -.35)], [.055, .05, .036], "flesh", 8)
    for s, a in both(n, "Forearm"):
        a.tube([(0, 0, .01), (0, 0, -.1), (0, 0, -.28)], [.038, .04, .027], "flesh", 8)
        for i in range(5):
            a.lathe([(.024, 0), (.018, .06), (0, .2 - .025 * i)], (0, -.02, .0 - .05 * i), "clear" if i % 2 else "white", 4, (pi - .15, 0, 0), squash=.6)
        paw(a, s, "flesh", .88)


@model
def chr_sleeping_forge(m):
    """The mountain's own furnace: slabs of basalt round a grate, two chimneys for shoulders, a face that is still asleep."""
    n = body(m)
    m.color("rock", "38363A", .95)
    m.color("slab", "55504F", .95)
    m.color("grate", "1C1A1C", .6, .5)
    m.color("lava_glow", "F2602A", .5)
    m.color("heart_glow", "FFC25A", .5)
    t = n["Torso"]
    h = Hull(t, [(.77, .16, -.13, .14), (.86, .205, -.165, .17), (.98, .2, -.165, .17), (1.1, .24, -.19, .2), (1.24, .275, -.21, .23), (1.38, .29, -.19, .235), (1.47, .24, -.13, .2), (1.55, .12, -.09, .12)], "rock", 10, rough=.012)
    # Furnace mouth in the chest.
    t.slab([(-.13, -.12), (.13, -.12), (.145, .03), (.09, .13), (0, .165), (-.09, .13), (-.145, .03)], .07, (0, 1.21, -.2), "slab", bevel=.014)
    t.slab([(-.095, -.09), (.095, -.09), (.105, .025), (.06, .1), (0, .125), (-.06, .1), (-.105, .025)], .03, (0, 1.21, -.228), "heart_glow")
    for i in range(5):
        x = -.07 + .035 * i
        t.box((.012, .2 - .9 * abs(x), .016), (x, 1.205 - .2 * abs(x), -.248), "grate")
    t.box((.21, .014, .016), (0, 1.19, -.25), "grate")
    t.box((.3, .045, .1), (0, 1.075, -.225), "slab", bevel=.012)
    for path in (((.75, 1.02), (.55, .95), (.8, .88), (.5, .8)), ((-.7, 1.03), (-.95, .94), (-.6, .87)), ((1.15, 1.4), (1.4, 1.28), (1.2, 1.15), (1.5, 1.02)), ((-1.15, 1.42), (-1.45, 1.3), (-1.2, 1.18), (-1.45, 1.05)),
                 ((2.7, 1.42), (3.0, 1.28), (2.75, 1.15), (3.1, 1.0)), ((-2.5, 1.35), (-2.8, 1.22), (-2.55, 1.08))):
        h.crack(t, path, .02, "lava_glow", .003)
    for i in range(7):
        a = 1.3 + i * .62
        x, y, z = h.point(a, 1.18 + .1 * (i % 3), .01)
        t.box((.19, .17, .07), (x, y, z), "slab" if i % 2 else "rock", (.1 * noise(i), pi - a, .2 * noise(i, 2)), top=(.8, .7), bevel=.02, rough=.012)
    for s in (-1, 1):
        t.ball((.3, .28, .3), (s * .33, 1.44, 0), "rock", rough=.03)
        t.box((.28, .1, .3), (s * .35, 1.56, .0), "slab", (0, .2 * s, -s * .32), top=(.75, .75), bevel=.022, rough=.014)
        # Chimneys lean back and out; fire stands in their mouths.
        long = .52 if s < 0 else .38
        x, z = s * .2, .17
        top = (x + s * .1, 1.46 + long, z + .12)
        t.tube([(x, 1.36, z), tuple((a + b) / 2 for a, b in zip((x, 1.36, z), top)), top], [.115, .092, .085], "rock", 8, rough=.012)
        t.tube([(top[0] - s * .012, top[1] - .06, top[2] - .014), (top[0] + s * .002, top[1] + .012, top[2] + .002)], [.106, .11], "slab", 8, rough=.006)
        t.tube([(top[0], top[1] - .01, top[2]), (top[0] + s * .005, top[1] + .022, top[2] + .004)], [.082, .076], "lava_glow", 8)
        t.tube([(top[0], top[1], top[2]), (top[0] + s * .006, top[1] + .03, top[2] + .006)], [.05, .036], "heart_glow", 6)
    e = n["Head"]
    e.tube([(0, 1.5, .01), (0, 1.62, -.005)], [.12, .115], "rock", 8, rough=.008)
    e.box((.25, .2, .24), (0, 1.7, -.015), "rock", top=(.8, .8), bevel=.04, rough=.012)
    e.box((.27, .06, .14), (0, 1.755, -.08), "slab", (.16, 0, 0), top=(.85, .7), bevel=.018, rough=.006)
    e.box((.18, .075, .1), (0, 1.585, -.115), "slab", (-.1, 0, 0), top=(1.15, 1), bevel=.016, rough=.006)
    e.box((.12, .012, .03), (0, 1.63, -.14), "lava_glow")
    for s in (-1, 1):
        # Lids nearly shut.
        e.box((.075, .013, .03), (s * .06, 1.695, -.137), "heart_glow", (0, -s * .15, -s * .16))
        e.box((.09, .035, .04), (s * .06, 1.718, -.135), "rock", (0, -s * .15, -s * .16), bevel=.008)
        e.box((.06, .15, .16), (s * .125, 1.675, .0), "slab", (0, 0, s * .1), top=(.7, .7), bevel=.014, rough=.008)
    e.box((.17, .06, .17), (0, 1.825, .01), "slab", (.1, 0, 0), top=(.6, .6), bevel=.016, rough=.01)
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x, .88, 0), (x, .7, .0), (x, .5, -.01), (x, .42, -.01)], [.14, .145, .115, .095], "rock", 8, rough=.012)
        leg.box((.17, .17, .06), (x + s * .01, .67, -.125), "slab", (.08, 0, s * .08), top=(.8, .7), bevel=.018, rough=.01)
        leg.tube([(x, .43, -.01), (x, .3, .0), (x, .05, .0)], [.095, .13, .115], "rock", 8, rough=.012)
        leg.box((.17, .2, .06), (x, .25, -.115), "slab", (0, 0, -s * .06), top=(.75, .7), bevel=.018, rough=.01)
        leg.box((.24, .09, .33), (x + s * .01, .045, -.045), "slab", top=(.8, .75), bevel=.022, rough=.008)
        leg.tube([(x - s * .06, .78, -.12), (x - s * .08, .66, -.12), (x - s * .05, .56, -.105)], [.008, .016, 0], "lava_glow", 4)
        leg.tube([(x - s * .11, .32, -.06), (x - s * .095, .22, -.075), (x - s * .1, .12, -.06)], [.008, .016, 0], "lava_glow", 4)
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .05), (0, 0, -.1), (0, 0, -.24), (0, 0, -.36)], [.115, .12, .095, .08], "rock", 8, rough=.012)
        a.box((.13, .05, .19), (0, .1, -.12), "slab", top=(.8, .8), bevel=.014, rough=.008)
        a.tube([(.08, .07, -.26), (0, .095, -.27), (-.08, .06, -.26)], [.01, .016, 0], "lava_glow", 4)
    for s, a in both(n, "Forearm"):
        a.ball((.17, .17, .17), (0, 0, 0), "rock", rough=.012)
        a.tube([(0, 0, -.02), (0, 0, -.1), (0, 0, -.25)], [.085, .125, .11], "rock", 8, rough=.012)
        a.box((.18, .06, .2), (0, .1, -.13), "slab", top=(.8, .85), bevel=.018, rough=.01)
        a.tube([(.115, .0, -.05), (.118, .02, -.14), (.1, -.01, -.23)], [.008, .018, 0], "lava_glow", 4)
        a.tube([(-.115, .0, -.05), (-.118, -.02, -.14), (-.1, .01, -.23)], [.008, .018, 0], "lava_glow", 4)
        # Fists like hammer heads.
        a.box((.21, .17, .2), (0, .035, -.35), "slab", bevel=.03, rough=.012)
        for k in (-1, 0, 1):
            a.box((.06, .075, .06), (k * .064, .062, -.45), "rock", bevel=.012, rough=.006)
            if k:
                a.box((.012, .06, .02), (k * .032, .065, -.452), "lava_glow")


@model
def chr_stone_bull(m):
    """A standing stone that got up: all weight in the hump, short legs, horns as wide as the beast is long."""
    tall, long, wide, deep = .56, 1.24, .58, .6
    root, legs, neck = quadruped(m, tall, long, wide, deep, "565A58", "34383A", "77796F")
    m.color("lichen", "5D6A3C", .95)
    m.color("horn", "B5AA90", .7)
    m.color("eye_glow", "F0A23A", .4)
    y = tall + deep * .4
    root.tube([(0, y - .03, .64), (0, y - .04, .46), (0, y - .02, .14), (0, y + .1, -.16), (0, y + .15, -.4), (0, y + .07, -.62)],
              [.13, .235, .26, .36, .4, .23], "coat", 11, flat=.84, rough=.02)
    root.tube([(0, y - .17, .4), (0, y - .2, .05), (0, y - .13, -.4)], [.12, .18, .22], "dark", 8, rough=.014)
    # Plates of rock shingled along the back, biggest on the hump.
    for i in range(6):
        z = -.52 + i * .2
        lift = y + .1 + .4 * max(.36, cos((z + .38) * 1.45))
        size = .38 - .04 * i
        root.box((size, .13, .27), (.02 * noise(i), lift, z), "light" if i % 2 else "coat", (.24, .2 * noise(i, 3), .12 * noise(i, 1)), top=(.7, .7), bevel=.028, rough=.02)
    # Slabs over the shoulder and the ribs, like stones of a dry wall.
    for s in (-1, 1):
        for i, (dy, z, out, tall_, long_) in enumerate(((.2, -.42, .345, .34, .3), (.02, -.24, .335, .28, .24), (.2, -.12, .3, .26, .28), (.03, .06, .27, .24, .27), (.15, .22, .23, .22, .27), (.0, .34, .235, .22, .25))):
            root.box((.1, tall_, long_), (s * out, y + dy, z), "light" if (i + (s > 0)) % 3 == 0 else "coat", (.16 * noise(i, s), 0, s * (.1 + dy * 1.3)), top=(.8, .75), bevel=.028, rough=.018)
    for i, (x, dy, z) in enumerate(((.06, .47, -.36), (-.12, .42, -.18), (.1, .35, .1), (-.05, .28, .38), (.24, .3, -.4), (-.27, .25, -.05))):
        root.ball((.22, .06, .2), (x, y + dy, z), "lichen", (0, i, -x * 1.3), rough=.018)
    root.shard(.34, .09, (.03, y + .4, -.33), "coat", (.35, 0, .12), 5)
    root.shard(.25, .075, (-.13, y + .38, -.2), "light", (.45, 0, .35), 5)
    root.tube([(0, y + .08, .62), (0, y - .08, .74), (.02, y - .32, .72)], [.05, .04, .032], "dark", 6)
    root.ball((.12, .15, .12), (.02, y - .38, .72), "light", rough=.02)
    for leg, x, z, back in legs:
        leg.tube([(x * .75, tall + .3, z), (x * .95, tall + .12, z), (x, tall * .72, z), (x, tall * .45, z + (.03 if back else 0))], [.09, .16 if back else .175, .145, .1], "coat", 7, rough=.014)
        leg.tube([(x, tall * .5, z + (.03 if back else 0)), (x, .16, z), (x, .06, z)], [.09, .085, .105], "dark", 7, rough=.01)
        leg.box((.19, .17, .07), (x, tall * .78, z - .12), "light", (.12, 0, .1 * noise(x, z)), top=(.8, .7), bevel=.02, rough=.012)
        leg.box((.21, .1, .23), (x, .05, z - .015), "coat", top=(.8, .8), bevel=.022, rough=.01)
    hy, hz = y + .0, -.9
    neck.tube([(0, y + .1, -.42), (0, y + .08, -.64), (0, hy + .05, hz + .04)], [.33, .3, .215], "coat", 9, rough=.02)
    neck.box((.36, .32, .32), (0, hy + .03, hz), "coat", (.25, 0, 0), top=(.95, .8), bevel=.05, rough=.014)
    neck.box((.27, .24, .28), (0, hy - .11, hz - .15), "light", (.35, 0, 0), top=(1.05, .9), bevel=.045, rough=.01)
    neck.box((.4, .13, .2), (0, hy + .16, hz - .06), "light", (.35, 0, 0), top=(.85, .7), bevel=.034, rough=.012)
    neck.box((.19, .06, .19), (0, hy - .25, hz - .1), "dark", (.25, 0, 0), bevel=.015)
    for s in (-1, 1):
        neck.ball((.045, .035, .04), (s * .07, hy - .1, hz - .293), "charcoal")
        neck.ball((.05, .036, .05), (s * .16, hy + .065, hz - .14), "charcoal")
        neck.ball((.034, .028, .04), (s * .167, hy + .062, hz - .157), "eye_glow")
        neck.tube([(s * .11, hy + .17, hz + .0), (s * .3, hy + .2, hz + .01), (s * .5, hy + .23, hz - .08), (s * .6, hy + .33, hz - .24), (s * .58, hy + .46, hz - .36)], [.1, .092, .072, .046, 0], "horn", 7, rough=.006)
        neck.tube([(s * .17, hy + .175, hz), (s * .23, hy + .185, hz + .004)], [.114, .11], "dark", 7)
        neck.lathe([(.035, 0), (.045, .06), (0, .17)], (s * .15, hy + .07, hz + .06), "dark", 4, (.3, 0, -s * 1.9), squash=.5)
        neck.box((.1, .2, .17), (s * .24, y + .12, -.6), "light", (.2, 0, s * .35), top=(.8, .7), bevel=.024, rough=.014)
    neck.tube([(.052 * cos(i * tau / 10), hy - .225 + .055 * sin(i * tau / 10), hz - .29 - .012 * sin(i * tau / 10)) for i in range(11)], .013, "iron", 5)


if __name__ == "__main__":
    main()
