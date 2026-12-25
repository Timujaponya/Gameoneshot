"""What stands in the open middle of a town: squares, courts and markets (docs/ART_GUIDE.md "Meydan süsü"). Eight kinds in
the three building styles of HouseStyle: no suffix is the forest, _adobe the steppe, _log the mountain. Same rules as claude_city.py:
pivot on the ground, front +Z, paints of MeshKit.COLORS, a second mesh Far. The three twins of a kind fill the same rule box
(tools/atlas/adorn.py, TownKit.WHOLE), so a new model may change its shape but not its footprint."""
from math import cos, pi, sin, tau

import claude_city as city
from claude_city import STONES, barrel, beam, crate, jug, pick, sack
from kit import BUILDERS, FAR, PAINT, model, noise

OTHERS = set(BUILDERS)
from claude_homes import SANDS, antler  # noqa: E402  registers the house parts, which are not built from here

OTHERS |= set(BUILDERS)
PAINT.update({"trod": ("24272B", .85, 0), "crag_light": ("565A5E", .95, 0), "pool": ("121A1D", .35, 0), "moss": ("3E4634", .95, 0)})
CRAGS = ("crag", "slate", "crag")


def ring_wall(n, r, thick, y0, y1, count, mats, key):
    """Course of dressed stones around the middle; r is its outside."""
    for i in range(count):
        a0, a1 = i * tau / count + .012, (i + 1) * tau / count - .012
        o = r - .02 + .02 * noise(key, i)
        spots = [(o, a0), (o, a1), (r - thick, a1), (r - thick, a0)]
        verts = [(q * sin(a), y, q * cos(a)) for y in (y0, y1) for q, a in spots]
        n.add(verts, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], pick(mats, key, i, 301))


def wheel(n, at, r, spokes=8, mat="wood"):
    """Cart wheel standing in the YZ plane."""
    x, y, z = at
    sides = 6 if FAR[0] else 12
    for i in range(sides):
        a0, a1 = i * tau / sides, (i + 1) * tau / sides
        spots = [(r, a0), (r, a1), (r - .1, a1), (r - .1, a0)]
        verts = [(x + s * .045, y + q * cos(a), z + q * sin(a)) for s in (-1, 1) for q, a in spots]
        n.add(verts, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (2, 6, 7, 3)], "iron" if i % 4 == 0 else mat)
    n.lathe([(.09, -.1), (.11, 0), (.09, .1)], at, "wood_dark", 7, (0, 0, pi / 2))
    if not FAR[0]:
        for i in range(spokes):
            a = i * tau / spokes + .2
            n.rod((x, y, z), (x, y + (r - .06) * cos(a), z + (r - .06) * sin(a)), .026, "wood_light" if i % 3 == 0 else mat, sides=4)


def hanging(n, wide, top, low, z, stripes, split=.18, sway=.05):
    """Banner cloth hung from its upper edge, swallow-tailed; stripes run down it."""
    rows = 2 if FAR[0] else 5
    count = len(stripes)
    for i, mat in enumerate(stripes):
        a, b = -wide / 2 + wide * i / count, -wide / 2 + wide * (i + 1) / count
        end = lambda x: low + split * (1 - abs(x) / (wide / 2))
        n.sheet([[(x, top + (end(x) - top) * k / rows, z + sway * sin(k * 1.4 + x * 4)) for x in (a, b)] for k in range(rows + 1)], mat, .02)


def flame(n, at, size=1.0):
    n.lathe([(.13 * size, 0), (.15 * size, .1 * size), (.08 * size, .26 * size), (0, .44 * size)], at, "glow", 6, (0, .4, 0), 1, .015)


def snow_on(n, at, size):
    n.ball(size, at, "snow", rough=.025)


# --- monument: 2.4 x 2.4 m, 0.7 m base, 0.9 m shaft up to 3 m ---

@model
def prop_city_monument(m):
    """Spring house of the forest towns: an eight-sided basin, water falling from a carved pillar."""
    n = m.node()
    n.lathe([(1.24, -.3), (1.2, .1), (1.12, .12)], (0, 0, 0), "stone_dark", 8, rough=.012)
    ring_wall(n, 1.1, .2, .08, .34, 8, STONES, 1)
    ring_wall(n, 1.08, .2, .35, .58, 8, STONES, 2)
    ring_wall(n, 1.18, .34, .58, .7, 8, ("stone_light", "stone", "stone_light"), 3)
    n.lathe([(.96, .5), (.96, .52)], (0, 0, 0), "pool", 8)
    n.lathe([(.44, .1), (.42, .8), (.36, .86), (.33, 1.9), (.42, 2.0), (.45, 2.16)], (0, 0, 0), "stone", 8, rough=.012)
    n.lathe([(.5, 2.16), (.52, 2.26), (.4, 2.42), (.24, 2.72), (.1, 2.84), (.13, 2.92), (0, 3.04)], (0, 0, 0), "stone_light", 8, rough=.01)
    for k in range(4):
        a = (k + .5) * tau / 4
        s, c = sin(a), cos(a)
        # A worn face with a spout in its mouth.
        n.ball((.3, .36, .2), (.33 * s, 1.44, .33 * c), "stone_light", (0, a, 0), rough=.015)
        n.box((.32, .06, .1), (.37 * s, 1.6, .37 * c), "stone", (0, a, 0), bevel=.015)
        n.tube([(.36 * s, 1.36, .36 * c), (.54 * s, 1.34, .54 * c)], .04, "iron", 5)
        n.tube([(.53 * s, 1.34, .53 * c), (.62 * s, 1.2, .62 * c), (.68 * s, .9, .68 * c), (.7 * s, .5, .7 * c)], [.022, .025, .03, .042], "ice", 5)
        n.lathe([(.16, .515), (.1, .53)], (.7 * s, 0, .7 * c), "ice", 7)
        b = k * tau / 4
        n.box((.14, 1.0, .06), (.33 * sin(b), 1.38, .33 * cos(b)), "stone_light", (0, b, 0), bevel=.015)
    for x, y, z, r in ((.9, .6, .62, .3), (-.98, .3, .4, .26), (-.2, 2.3, .4, .22), (.5, .14, -1.02, .3)):
        n.ball((r, r * .5, r), (x, y, z), "moss", (0, x * 5, 0), rough=.03)
    n.lathe([(.1, .7), (.14, .94), (.12, .94), (0, .76)], (-.72, 0, .72), "wood", 8)


@model
def prop_city_monument_adobe(m):
    """Stone forefather of the steppe on two steps: a broad face, a cup held at the belly, rags tied for wishes."""
    n = m.node()
    n.box((2.4, .6, 2.4), (0, .04, 0), "sand", bevel=.05, rough=.025)
    for a in range(4):
        for i in range(3):
            t = -.78 + i * .78
            s, c = sin(a * pi / 2), cos(a * pi / 2)
            n.box((.7, .25, .06), (1.18 * s + t * c, .16, 1.18 * c - t * s), pick(SANDS, a, i, 311), (0, a * pi / 2, 0), bevel=.03, rough=.012)
    n.box((1.7, .38, 1.7), (0, .5, 0), "sand_light", bevel=.05, rough=.02)
    n.box((.84, 1.7, .56), (0, 1.45, 0), "sand", bevel=.12, top=(1.04, .92), rough=.03)
    n.ball((.76, .86, .66), (0, 2.6, 0), "sand", detail=2, rough=.025)
    n.lathe([(.4, 2.72), (.42, 2.82), (.3, 3.0), (0, 3.1)], (0, 0, 0), "sand_dark", 9, squash=.86, rough=.015)
    n.box((.12, .34, .14), (0, 2.6, .32), "sand_light", (-.12, 0, 0), bevel=.03)
    n.box((.52, .09, .12), (0, 2.76, .28), "sand_light", bevel=.025)
    for s in (-1, 1):
        n.ball((.13, .07, .06), (s * .16, 2.66, .32), "sand_dark")
        n.tube([(s * .05, 2.4, .35), (s * .2, 2.42, .31), (s * .27, 2.34, .24)], [.035, .03, .01], "sand_dark", 4)
        n.tube([(s * .43, 2.1, .06), (s * .47, 1.7, .16), (s * .32, 1.42, .33), (s * .1, 1.46, .37)], [.1, .1, .085, .07], "sand_light", 6)
        n.tube([(s * .36, 2.7, -.05), (s * .4, 2.2, -.12), (s * .34, 1.7, -.26)], [.05, .06, .03], "sand_dark", 5)
    n.lathe([(.06, 1.42), (.12, 1.56), (.13, 1.66), (.1, 1.66)], (0, 0, .38), "sand_light", 8)
    n.box((.9, .11, .6), (0, 1.12, 0), "sand_dark", bevel=.02)
    n.box((.09, .42, .05), (.2, .96, .29), "sand_dark", (0, 0, .1))
    for i, mat in enumerate(("cloth", "cloth_dusk", "cloth_pale", "cloth", "cloth_dusk")):
        x = -.36 + i * .18
        n.sheet([[(x + dx, 2.0 - k * .16 - .03 * (i % 2), .3 + .04 * k) for dx in (-.035, .035)] for k in range(3)], mat, .012)
    n.rod((-.44, 2.02, .29), (.44, 2.02, .29), .018, "rope", sides=4)
    jug(n, (.62, .69, .55), .34, "adobe_pale")
    n.lathe([(.1, .69), (.2, .8), (.17, .8), (0, .73)], (-.6, 0, .62), "adobe_dark", 8)
    n.ball((.2, .09, .2), (-.6, .79, .62), "straw", rough=.02)


@model
def prop_city_monument_log(m):
    """Way cairn of the mountain: boulders around a carved beast post, antlers and old snow on its head."""
    n = m.node()
    for r, (count, out, size, y) in enumerate(((9, .92, .62, .1), (7, .7, .56, .4), (5, .44, .46, .62))):
        for i in range(count):
            a = (i + .5 * (r % 2)) * tau / count
            wide = size * (1 + .16 * noise(r, i, 321))
            n.ball((wide, size * .78, wide * .9), (out * sin(a), y, out * cos(a)), pick(CRAGS, r, i, 322), (.2 * noise(r, i), i * 1.3, 0), rough=.05)
    n.lathe([(.5, -.1), (.44, .7)], (0, 0, 0), "slate_dark", 7)
    n.lathe([(.27, .3), (.25, 1.4), (.27, 2.0), (.24, 2.5)], (0, 0, 0), "log", 8, rough=.012)
    for y in (.98, 1.3, 1.86):
        n.lathe([(.28, y), (.29, y + .05), (.28, y + .1)], (0, 0, 0), "log_dark", 8)
    # The beast looks at whoever comes.
    n.box((.52, .5, .5), (0, 2.3, .06), "log", bevel=.08, rough=.015)
    n.box((.3, .26, .5), (0, 2.18, .42), "log", (.1, 0, 0), bevel=.05, top=(.8, .8))
    n.box((.32, .05, .4), (0, 2.06, .44), "log_dark", (.1, 0, 0))
    for s in (-1, 1):
        n.box((.13, .06, .04), (s * .15, 2.4, .32), "ember", (0, 0, s * .35))
        n.box((.22, .07, .1), (s * .16, 2.48, .31), "log_dark", (0, 0, s * .3), bevel=.015)
        n.box((.05, .1, .05), (s * .09, 2.03, .62), "bone")
        n.slab([(0, 0), (.2, .06), (.08, .24)][::s], .08, (s * .2, 2.52, 0), "log_dark", (0, 0 if s > 0 else pi, 0))
        antler(n, s, (s * .06, 2.52, -.06), .8)
        for k in range(3):
            n.box((.2, .05, .04), (s * .1, 1.5 + k * .13, .25), "log_dark", (0, 0, s * .5))
    snow_on(n, (0, 2.6, -.04), (.44, .17, .46))
    for i in range(5):
        a = i * 1.35 + .7
        out = (.95, .7)[i % 2]
        snow_on(n, (out * sin(a), (.38, .62)[i % 2], out * cos(a)), (.46, .13, .38))
    for x, z in ((.34, .72), (-.4, .7)):
        n.lathe([(.06, .4), (.05, .7)], (x, 0, z), "bone", 6)
        n.lathe([(.03, .7), (.035, .74), (0, .83)], (x, 0, z), "glow", 5)
    n.tube([(-.26, 1.72, .1), (0, 1.62, .3), (.26, 1.72, .1), (0, 1.76, -.27), (-.26, 1.72, .1)], .025, "rope", 4)
    for x in (-.14, .12):
        n.sheet([[(x + dx, 1.64 - k * .2, .31 + .02 * k) for dx in (-.05, .05)] for k in range(3)], "hide", .012)


# --- planter: 1.6 x 1.6 m, 0.9 m to the rim; what grows above it is not solid ---

def twig(n, base, tip, r, mat):
    mid = tuple((a + b) / 2 + .06 * noise(a * 9, b * 7, i) for i, (a, b) in enumerate(zip(base, tip)))
    n.tube([base, mid, tip], [r, r * .7, r * .3], mat, 5)


@model
def prop_city_planter(m):
    """Raised stone bed with an old thorn tree clipped low."""
    n = m.node()
    n.box((1.36, 1.0, 1.36), (0, .2, 0), "stone_dark")
    for r in range(2):
        for a in range(4):
            for i in range(2):
                s, c = sin(a * pi / 2), cos(a * pi / 2)
                w, t = (.8, -.34 if i == 0 else .41) if (i + r) % 2 == 0 else (.68, -.41 if i == 0 else .34)
                n.box((w, .37, .14), (.7 * s + t * c, .14 + r * .38, .7 * c - t * s), pick(STONES, r, a, i, 331), (0, a * pi / 2, 0), bevel=.03, rough=.014)
    for a in range(4):
        s, c = sin(a * pi / 2), cos(a * pi / 2)
        n.box((1.6, .15, .28), (.66 * s, .77, .66 * c), "stone_light" if a % 2 else "stone", (0, a * pi / 2, 0), bevel=.03, rough=.012)
    n.box((1.1, .06, 1.1), (0, .78, 0), "bark", rough=.03)
    n.tube([(.02, .7, 0), (.1, 1.15, .04), (-.04, 1.5, .0), (.02, 1.8, -.03)], [.12, .09, .075, .04], "bark", 6)
    twig(n, (-.02, 1.45, 0), (-.46, 1.85, .16), .05, "bark")
    twig(n, (.06, 1.3, .03), (.5, 1.72, -.14), .05, "bark")
    for i, (x, y, z, r) in enumerate(((-.44, 1.92, .16, .62), (.46, 1.84, -.12, .66), (.04, 2.14, -.04, .78), (.08, 1.86, .4, .5), (-.1, 1.8, -.42, .54))):
        n.ball((r, r * .68, r), (x, y, z), "leaf" if i % 3 else "moss", (.2, i, 0), rough=.075)
    for i in range(7):
        a = i * tau / 7
        r = .2 + .06 * noise(i, 332)
        n.ball((r, r * .8, r), (.42 * sin(a), .86, .42 * cos(a)), ("moss", "leaf", "cloth_pale")[i % 3], (0, i, 0), rough=.03)


@model
def prop_city_planter_adobe(m):
    """Great clay jars of steppe thorn and dry grass on a mud step."""
    n = m.node()
    n.lathe([(.8, -.2), (.78, .14), (.7, .2), (0, .2)], (0, 0, 0), "adobe", 9, rough=.02)
    for i, (x, z, r, h, mat) in enumerate(((-.22, -.22, .44, .72, "adobe_pale"), (.4, .06, .32, .56, "adobe_dark"), (-.1, .46, .25, .42, "adobe"))):
        n.lathe([(r * .6, 0), (r, h * .42), (r * .94, h * .7), (r * .7, h * .9), (r * .8, h), (r * .66, h), (r * .6, h * .92), (0, h * .92)], (x, .18, z), mat, 9, rough=.008)
        n.lathe([(r * 1.015, h * .5), (r * 1.015, h * .6)], (x, .18, z), "cloth" if i == 1 else "adobe_dark", 9)
        for k in range((9, 7, 6)[i]):
            a = k * 2.4
            out, tall = r * (.5 + .5 * (k % 3) / 2), h * (1.4 + .5 * noise(i, k, 341))
            if FAR[0] and k % 2:
                continue
            n.tube([(x + r * .3 * sin(a), .15 + h, z + r * .3 * cos(a)), (x + out * sin(a), .15 + h + tall * .6, z + out * cos(a)), (x + out * 1.7 * sin(a), .15 + h + tall * .85, z + out * 1.7 * cos(a))],
                   [.03, .028, 0], "straw" if k % 3 else "moss", 4, flat=2.2)
    twig(n, (-.22, .8, -.22), (-.34, 1.9, -.3), .045, "bark")
    twig(n, (-.24, 1.1, -.22), (.12, 1.75, -.1), .035, "bark")
    for i in range(8 if FAR[0] else 22):
        a, up = i * 2.4, .1 + .85 * ((i * 7) % 22) / 22
        long = .3 + .2 * (1 - up) + .06 * noise(i, 345)
        x, y, z = -.26 + .06 * sin(a), 1.12 + up * .75, -.24 + .06 * cos(a)
        tip = (x + long * sin(a), y + .2 + .22 * up, z + long * cos(a))
        n.tube([(x, y, z), ((x + tip[0]) / 2, y + .05, (z + tip[2]) / 2), tip], [.024, .02, 0], "bark" if i % 3 else "hide_dark", 4)
        n.ball((.17, .09, .15), ((x + tip[0] * 2) / 3, (y + tip[1] * 2) / 3 + .02, (z + tip[2] * 2) / 3), "leaf" if i % 2 else "moss", (.3, a, .3), rough=.03)


@model
def prop_city_planter_log(m):
    """Young fir in a box of logs, bent under snow."""
    n = m.node()
    for r in range(4):
        way = r % 2
        for s in (-1, 1):
            at = (0, .1 + r * .2, s * .56) if way else (s * .56, .1 + r * .2, 0)
            n.lathe([(.11, -.78), (.105, .78)], at, "log" if (r + s) % 3 else "log_dark", 6, (0, 0, pi / 2) if way else (pi / 2, 0, 0))
    n.box((1.0, .7, 1.0), (0, .36, 0), "log_dark")
    n.box((1.06, .1, 1.06), (0, .72, 0), "snow", bevel=.03, rough=.03)
    n.lathe([(.08, .6), (.05, 2.4)], (0, 0, 0), "bark", 6)
    for i, (y, r, h) in enumerate(((.98, .74, .62), (1.38, .58, .56), (1.76, .42, .5), (2.1, .26, .46))):
        n.lathe([(r * .3, y + .04), (r, y - .1), (r * .52, y + h * .42), (.04, y + h)], (0, 0, 0), "leaf", 8, (.02 * noise(i, 351), i * .5, .02 * noise(i, 352)), 1, .02)
        n.lathe([(r * .6, y + h * .3 + .02), (r * .5, y + h * .42 + .07), (.05, y + h + .05), (0, y + h + .07)], (.02 * noise(i, 353), 0, 0), "snow", 8, (.02 * noise(i, 351), i * .5, .02 * noise(i, 352)), 1, .02)
    for x, z in ((.5, .5), (-.48, .52)):
        n.ball((.34, .24, .3), (x, .78, z), "crag", (0, x * 4, 0), rough=.03)


# --- seat: 2 x 0.6 m, 0.5 m high ---

@model
def prop_city_seat(m):
    """Stone bench worn hollow in the middle."""
    n = m.node()
    for s in (-1, 1):
        n.box((.26, .44, .5), (s * .7, .17, 0), "stone", bevel=.04, rough=.014, top=(.88, .92))
        n.box((.36, .1, .56), (s * .7, .02, 0), "stone_dark", bevel=.025, rough=.012)
    n.slab([(-1, .37), (1, .37), (1.0, .5), (.5, .485), (0, .47), (-.5, .485), (-1.0, .5)], .58, (0, 0, 0), "stone_light", bevel=.025, rough=.01)
    n.ball((.34, .1, .3), (-.82, .5, -.1), "moss", rough=.025)
    n.ball((.3, .2, .24), (.72, .04, .26), "moss", (0, 1, 0), rough=.03)
    n.box((.34, .05, .26), (.5, .52, .04), "cloth", (0, .3, 0), bevel=.015)


@model
def prop_city_seat_adobe(m):
    """Low divan: a rug and two cushions over planks."""
    n = m.node()
    n.box((1.96, .1, .58), (0, .33, 0), "wood", bevel=.02, rough=.006)
    for x in (-.86, 0, .86):
        for z in (-.2, .2):
            n.lathe([(.05, 0), (.035, .12), (.055, .3)], (x, 0, z), "wood_dark", 6)
    stripes = ("cloth_dusk", "cloth", "straw", "cloth", "cloth_dusk", "cloth", "straw", "cloth", "cloth_dusk")
    for i, mat in enumerate(stripes):
        a, b = -.88 + 1.76 * i / 9, -.88 + 1.76 * (i + 1) / 9
        n.sheet([[(x, y, z) for x in (a, b)] for y, z in ((.12 + .02 * (i % 2), .315), (.36, .31), (.405, .26), (.4, -.26))][::-1], mat, .02)
    for i, (x, mat) in enumerate(((-.66, "cloth_pale"), (.7, "cloth_dusk"))):
        n.lathe([(.06, -.24), (.12, -.2), (.13, 0), (.12, .2), (.06, .24)], (x, .52, -.06), mat, 8, (pi / 2, 0, 0))
    n.lathe([(.16, .41), (.19, .44), (.17, .44)], (.1, 0, 0), "iron", 9)
    jug(n, (.08, .43, .0), .2, "iron")


@model
def prop_city_seat_log(m):
    """Half a trunk on two stumps, a pelt thrown over it."""
    n = m.node()
    half = [(.27 * cos(pi + pi * k / 6), .46 + .26 * sin(pi + pi * k / 6)) for k in range(7)]
    n.slab(half, 1.96, (0, 0, 0), "log", (0, pi / 2, 0), rough=.008)
    n.box((1.94, .03, .5), (0, .465, 0), "wood_light", bevel=.008)
    for s in (-1, 1):
        n.lathe([(.23, -.05), (.21, .26)], (s * .62, 0, 0), "log_dark", 8, squash=.95)
    pelt = ((.17, .37, .2, .8), (.3, .35, .34, .95), (.46, .3, .3, 1.1), (.505, .12, .38, 1), (.51, -.1, .33, 1), (.46, -.3, .36, 1.1), (.28, -.35, .24, .9))
    n.sheet([[(-.06 + w * t * (1 + .14 * noise(i, k, 355)), y - .02 * abs(t), z) for k, t in enumerate((-1, -.5, 0, .5, 1))] for i, (y, z, w, _) in enumerate(pelt)][::-1], "hide", .03)
    # Legs of the pelt hang over the edge.
    for s, z in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        n.sheet([[(-.06 + s * (.3 + d + .05 * k), .44 - k * .13, z * (.31 + .03 * k)) for d in (-.07 + .02 * k, .07 - .02 * k)] for k in range(3)][::s * z], "hide_dark", .02)
    snow_on(n, (.72, .49, -.04), (.46, .08, .42))
    snow_on(n, (-.8, .49, 0), (.28, .07, .4))


# --- lamp: 0.5 x 0.5 m foot, 3 m tall; the game puts its light at 2.6 m ---

@model
def prop_city_lamp(m):
    """Timber post with an iron lantern on each side."""
    n = m.node()
    n.box((.5, .34, .5), (0, .06, 0), "stone", bevel=.05, rough=.014, top=(.84, .84))
    beam(n, -.085, .085, .1, 2.92, -.085, .085, "wood", 3)
    n.box((.27, .08, .27), (0, 2.94, 0), "wood_dark", bevel=.02)
    n.lathe([(.16, 2.98), (0, 3.14)], (0, 0, 0), "wood_dark", 4)
    for s in (-1, 1):
        n.box((.5, .07, .08), (s * .28, 2.72, 0), "wood_dark", bevel=.01)
        n.rod((s * .08, 2.42, 0), (s * .4, 2.69, 0), .03, "wood_dark", sides=4)
        x = s * .46
        n.rod((x, 2.7, 0), (x, 2.58, 0), .012, "iron", sides=3)
        n.lathe([(.14, 2.46), (.05, 2.58)], (x, 0, 0), "iron", 6)
        n.lathe([(.085, 2.18), (.1, 2.3), (.085, 2.46)], (x, 0, 0), "glow", 6)
        n.lathe([(.12, 2.13), (.12, 2.18)], (x, 0, 0), "iron", 6)
        if not FAR[0]:
            for k in range(6):
                a = k * tau / 6
                n.rod((x + .11 * sin(a), 2.17, .11 * cos(a)), (x + .12 * sin(a), 2.47, .12 * cos(a)), .011, "iron", sides=3)
    n.lathe([(.12, 1.5), (.125, 1.62)], (0, 0, 0), "rope", 7)


@model
def prop_city_lamp_adobe(m):
    """Fire bowl on a tall tapering clay foot."""
    n = m.node()
    n.lathe([(.27, -.1), (.25, .3), (.17, .5), (.13, 1.5), (.12, 2.1), (.2, 2.24), (.12, 2.32)], (0, 0, 0), "adobe", 9, rough=.012)
    for y in (.52, 1.2, 1.98):
        n.lathe([(.165 - y * .012, y), (.17 - y * .012, y + .07)], (0, 0, 0), "adobe_pale", 9)
    n.lathe([(.1, 2.28), (.26, 2.44), (.33, 2.6), (.29, 2.6), (.2, 2.48), (0, 2.46)], (0, 0, 0), "iron", 10)
    for k in range(5):
        a = k * tau / 5
        n.tube([(.29 * sin(a), 2.54, .29 * cos(a)), (.35 * sin(a), 2.72, .35 * cos(a)), (.3 * sin(a), 2.8, .3 * cos(a))], [.022, .018, 0], "iron", 4)
        n.ball((.16, .12, .14), (.12 * sin(a), 2.56, .12 * cos(a)), "ember" if k % 2 else "bark", (0, k, 0), rough=.015)
    flame(n, (0, 2.56, 0), 1.0)
    flame(n, (.09, 2.54, .05), .6)
    for i, mat in enumerate(("cloth", "cloth_pale", "cloth_dusk")):
        a = i * 2.1 + .4
        n.sheet([[((.135 + .012 * k) * sin(a + d), 2.0 - k * .17, (.135 + .012 * k) * cos(a + d)) for d in (-.22, .22)] for k in range(3)], mat, .012)


@model
def prop_city_lamp_log(m):
    """Fire basket on a trunk wedged in stones."""
    n = m.node()
    for i in range(5):
        a = i * tau / 5
        n.ball((.3, .32, .28), (.16 * sin(a), .08, .16 * cos(a)), pick(CRAGS, i, 361), (0, i, 0), rough=.03)
    n.lathe([(.13, 0), (.12, 1.2), (.11, 2.3)], (0, 0, 0), "log", 7, rough=.012)
    for y in (.7, 2.16):
        n.lathe([(.135, y), (.135, y + .07)], (0, 0, 0), "iron", 7)
    n.tube([(0, 1.3, .1), (.1, 1.52, .24)], [.035, .025], "log_dark", 5)
    n.lathe([(.08, 2.26), (.2, 2.32), (.2, 2.36), (0, 2.36)], (0, 0, 0), "iron", 8)
    for k in range(7):
        a = k * tau / 7
        n.tube([(.18 * sin(a), 2.32, .18 * cos(a)), (.27 * sin(a), 2.54, .27 * cos(a)), (.3 * sin(a), 2.78, .3 * cos(a))], [.02, .02, .008], "iron", 4)
    n.lathe([(.275, 2.55), (.285, 2.6)], (0, 0, 0), "iron", 9)
    for i in range(4):
        n.rod((.16 * sin(i * 1.7), 2.4, .16 * cos(i * 1.7)), (-.12 * sin(i * 1.7), 2.7, -.12 * cos(i * 1.7)), .05, "bark", sides=5)
    n.ball((.3, .16, .3), (0, 2.44, 0), "ember", rough=.02)
    flame(n, (0, 2.54, 0), 1.05)
    flame(n, (-.08, 2.52, .06), .65)
    snow_on(n, (.13, .24, .1), (.26, .09, .24))


# --- flag: 0.5 x 0.5 m foot, 4 m tall ---

@model
def prop_city_flag(m):
    """Long town banner on a crossbar: dusk blue with a pale spring drop."""
    n = m.node()
    n.box((.5, .3, .5), (0, .06, 0), "stone", bevel=.05, rough=.012, top=(.8, .8))
    n.tube([(0, .1, 0), (0, 2.2, 0), (0, 3.86, 0)], [.06, .05, .04], "wood", 6)
    n.lathe([(.05, 3.84), (.085, 3.92), (0, 4.12)], (0, 0, 0), "iron", 6)
    n.rod((-.5, 3.62, .05), (.5, 3.62, .05), .03, "wood_dark", sides=5)
    for s in (-1, 1):
        n.ball((.09, .09, .09), (s * .52, 3.62, .05), "iron")
        n.rod((s * .42, 3.64, .05), (0, 3.84, .02), .009, "rope", sides=3)
    hanging(n, .86, 3.6, 1.86, .08, ("cloth_dusk", "cloth_pale", "cloth_dusk", "cloth_dusk", "cloth_dusk", "cloth_pale", "cloth_dusk"), .24)
    if not FAR[0]:
        for z in (.015, .15):
            n.slab([(0, 3.3), (.1, 3.02), (.13, 2.86), (.08, 2.72), (0, 2.68), (-.08, 2.72), (-.13, 2.86), (-.1, 3.02)], .02, (0, 0, z), "cloth_pale")


@model
def prop_city_flag_adobe(m):
    """Horsetail standard: three tails under a bronze ball, a narrow pennant."""
    n = m.node()
    n.lathe([(.27, -.1), (.25, .2), (.12, .36)], (0, 0, 0), "adobe", 8, rough=.015)
    n.tube([(0, .1, 0), (0, 2.2, 0), (0, 3.78, 0)], [.055, .05, .04], "wood", 6)
    for y in (1.2, 1.32, 2.4):
        n.lathe([(.062, y), (.066, y + .06)], (0, 0, 0), "cloth", 6)
    n.lathe([(.05, 3.7), (.12, 3.8), (.13, 3.88), (.05, 3.98), (0, 4.14)], (0, 0, 0), "iron", 8)
    n.lathe([(.2, 3.5), (.22, 3.54), (.08, 3.68)], (0, 0, 0), "cloth_pale", 8)
    n.rod((-.42, 3.12, 0), (.42, 3.12, 0), .028, "wood_dark", sides=5)
    for x, y, long, key in ((0, 3.5, 1.0, 1), (-.4, 3.1, .82, 2), (.4, 3.1, .82, 3)):
        n.lathe([(.05, 0), (.07, .05), (.04, .1)], (x, y - .06, .03), "cloth", 6)
        for k in range(1 if FAR[0] else 4):
            a = k * tau / 4 + key
            dx, dz = (.05 * sin(a), .05 * cos(a)) if not FAR[0] else (0, .02)
            n.tube([(x + dx * .4, y - .04, .03 + dz * .4), (x + dx, y - long * .5, .06 + dz), (x + dx * 1.3 + .04, y - long * (1 + .08 * noise(key, k)), .05 + dz)],
                   [.035, .06, 0], ("hide_dark", "bark", "hide")[key % 3], 5)
    n.sheet([[(.05 + x, 2.72 - x * .16 + s * (.2 - x * .13), .03 * sin(x * 6)) for s in (1, -1)] for x in (0, .35, .7, 1.05)], "cloth", .015)


@model
def prop_city_flag_log(m):
    """Hunters' pole: a horned skull above long strips of hide."""
    n = m.node()
    for i in range(4):
        a = i * tau / 4 + .3
        n.ball((.32, .3, .28), (.14 * sin(a), .06, .14 * cos(a)), pick(CRAGS, i, 371), (0, i, 0), rough=.03)
    n.tube([(0, 0, 0), (.02, 1.6, 0), (0, 3.7, 0)], [.085, .075, .06], "log", 7, rough=.008)
    n.rod((-.44, 3.16, .04), (.44, 3.16, .04), .035, "log_dark", sides=5)
    n.ball((.24, .3, .24), (0, 3.52, .1), "bone", rough=.01)
    n.box((.13, .28, .13), (0, 3.34, .2), "bone", (-.25, 0, 0), bevel=.03, top=(1.3, 1.1))
    for s in (-1, 1):
        n.ball((.07, .07, .04), (s * .06, 3.5, .21), "iron")
        antler(n, s, (0, 3.58, .06), .92)
        for i, (x, long, mat) in enumerate(((.38, 1.2, "hide_dark"), (.2, 1.5, "hide"))):
            n.sheet([[(s * (x + dx * (1 - k * .19) + .05 * noise(i, k, s, 375)), 3.15 - long * (1 + .12 * noise(i, s, 376)) * k / 4, .08 + .07 * sin(k * 1.9 + i + s)) for dx in (-.1, .1)] for k in range(5)][::s], mat, .016)
        n.rod((s * .4, 3.1, .04), (s * .42, 2.84, .06), .012, "rope", sides=3)
        n.ball((.08, .12, .06), (s * .42, 2.8, .06), "bone")
    n.lathe([(.09, 2.96), (.1, 3.08)], (0, 0, 0), "rope", 7)
    snow_on(n, (0, 3.68, .04), (.24, .08, .22))


# --- trough: 2.4 x 1 m, 0.8 m high ---

@model
def prop_city_trough(m):
    """Stone trough on two feet, a bucket at its end."""
    n = m.node()
    for s in (-1, 1):
        n.box((.3, .3, .74), (s * .62, .06, 0), "stone_dark", bevel=.03, rough=.015)
    for s in (-1, 1):
        n.box((2.0, .5, .14), (-.18, .42, s * .33), "stone", bevel=.035, rough=.014)
        n.box((.15, .5, .56), (-.18 + s * .925, .42, 0), "stone_light" if s > 0 else "stone", bevel=.03, rough=.014)
    n.box((1.8, .42, .6), (-.18, .36, 0), "stone_dark")
    n.box((1.76, .02, .56), (-.18, .585, 0), "pool")
    n.ball((.36, .08, .17), (-.88, .67, .3), "moss", rough=.02)
    n.lathe([(.13, 0), (.18, .34), (.155, .34), (0, .1)], (1.02, 0, .12), "wood", 9)
    n.lathe([(.165, .22), (.175, .27)], (1.02, 0, .12), "iron", 9)
    n.tube([(.86, .33, .12), (.94, .5, .12), (1.1, .5, .12), (1.18, .33, .12)], .012, "iron", 4)


@model
def prop_city_trough_adobe(m):
    """Mud trough under a hitching rail."""
    n = m.node()
    for s in (-1, 1):
        n.box((2.2, .5, .16), (0, .23, .12 + s * .27), "adobe", bevel=.05, rough=.018)
        n.box((.18, .5, .5), (s * 1.02, .23, .12), "adobe_pale", bevel=.05, rough=.018)
        n.rod((s * 1.08, -.1, -.36), (s * 1.06, .96, -.36), .06, "wood", sides=6)
    n.box((2.0, .36, .46), (0, .16, .12), "adobe_dark")
    n.box((1.96, .02, .42), (0, .36, .12), "pool")
    n.rod((-1.18, .84, -.36), (1.18, .84, -.36), .05, "wood_dark", sides=6)
    for x in (-.5, .42):
        n.lathe([(.062, -.05), (.066, .05)], (x, .84, -.36), "rope", 7, (0, 0, pi / 2))
        n.tube([(x, .8, -.31), (x + .04, .6, -.26), (x - .02, .42, -.2)], .014, "rope", 4)
    n.sheet([[(x, y, z) for x in (-.16, .02, .2)] for y, z in ((.52, -.27), (.88, -.29), (.91, -.36), (.88, -.43), (.44, -.46))], "cloth", .02)


@model
def prop_city_trough_log(m):
    """Hollowed trunk, its water skinned with ice."""
    n = m.node()
    outer = [(.44 * cos(a), .46 + .42 * sin(a)) for a in [pi * 1.0 + pi * k / 7 for k in range(8)]]
    n.slab([*outer, (.36, .62), (.29, .5), (.2, .36), (-.2, .36), (-.29, .5), (-.36, .62)], 2.3, (0, 0, 0), "log", (0, pi / 2, 0), rough=.012)
    for s in (-1, 1):
        n.slab(outer + [(.4, .6), (-.4, .6)], .12, (s * 1.1, 0, 0), "log_dark", (0, pi / 2, 0), rough=.008)
        n.lathe([(.2, 0), (.2, .02)], (s * 1.16, .34, 0), "wood_light", 8, (0, 0, -s * pi / 2))
        for z in (-1, 1):
            n.rod((s * .7, -.05, z * .46), (s * .7, .4, z * .3), .06, "log_dark", sides=5)
    n.box((2.08, .02, .6), (0, .52, 0), "pool")
    for i, (x, z, wide, turn) in enumerate(((-.78, .06, .3, .3), (-.2, -.08, .24, 1.4), (.24, .1, .17, .8), (.76, -.04, .28, 2.2))):
        n.lathe([(wide, 0), (wide * .94, .035)], (x, .525, z), "ice" if i % 2 else "crag_light", 5, (.03, turn, .04), .7, .03)
    snow_on(n, (-.6, .62, .36), (.8, .09, .16))
    snow_on(n, (.5, .62, -.36), (.9, .09, .16))
    snow_on(n, (-.95, .06, .36), (.5, .16, .24))


# --- cargo: 2 x 1.4 m, 1.1 m high ---

@model
def prop_city_cargo(m):
    """Crates, sacks and a cask waiting for their buyer."""
    n = m.node()
    crate(n, (-.52, 0, -.22), (.86, .56, .78), None, .06, 1)
    crate(n, (-.46, .57, -.26), (.6, .42, .52), ("straw", "moss", "cloth"), -.14, 2)
    barrel(n, (.36, 0, -.3), .32, .92)
    barrel(n, (.76, 0, .3), .2, .5)
    sack(n, (-.72, 0, .42), .5, key=1)
    sack(n, (-.24, 0, .46), .44, "straw", key=4)
    sack(n, (.3, 0, .36), .5, key=6)
    n.lathe([(.14, 0), (.2, .16), (.18, .16), (0, .06)], (.36, .94, -.3), "wood_light", 8)
    for i in range(4):
        n.ball((.13, .12, .13), (.36 + .07 * (i % 2 * 2 - 1), 1.07, -.3 + .07 * (i // 2 * 2 - 1)), "cloth" if i % 2 else "straw", (0, i, 0))
    n.tube([(-.98, .3, .22), (-.6, .34, .24), (-.1, .28, .2)], .022, "rope", 4)


def bale(n, at, size, mats, yaw=0.0):
    """Goods rolled in a rug and roped."""
    w, h, d = size
    x, y, z = at
    count = len(mats)
    c, s = cos(yaw), sin(yaw)
    for i, mat in enumerate(mats):
        t = -w / 2 + w * (i + .5) / count
        n.box((w / count + .002, h, d), (x + t * c, y + h / 2, z - t * s), mat, (0, yaw, 0), bevel=.05, rough=.008)
    for t in (-w * .28, w * .28):
        n.box((.04, h + .03, d + .03), (x + t * c, y + h / 2, z - t * s), "rope", (0, yaw, 0))


@model
def prop_city_cargo_adobe(m):
    """Caravan goods: roped rug bales, oil jars and a saddle."""
    n = m.node()
    bale(n, (-.4, 0, -.2), (1.1, .46, .7), ("cloth", "straw", "cloth", "cloth_dusk", "cloth"), .05)
    bale(n, (-.46, .46, -.22), (.9, .38, .6), ("cloth_dusk", "cloth_pale", "cloth_dusk"), -.12)
    jug(n, (.5, 0, -.32), .82, "adobe_pale")
    jug(n, (.78, 0, .14), .6, "adobe_dark")
    sack(n, (.3, 0, .32), .46, key=2)
    n.lathe([(.26, 0), (.31, .2), (.27, .2), (.23, .1), (0, .1)], (-.62, 0, .42), "straw", 9)
    for i in range(6):
        n.ball((.15, .13, .15), (-.62 + .11 * sin(i * 1.05), .2, .42 + .11 * cos(i * 1.05)), pick(("cloth", "straw", "moss"), i, 381), (0, i, 0))
    # The saddle over the bales.
    seat = ((-.32, .17), (-.24, .19), (-.12, .08), (.06, .06), (.18, .12), (.25, .24), (.31, .2))
    n.sheet([[(-.44 + x, .84 + top - 2.2 * z * z, -.22 + z) for z in (.32, .22, .1, 0, -.1, -.22, -.32)] for x, top in seat], "hide_dark", .05)
    n.ball((.1, .1, .1), (-.18, 1.09, -.22), "bone")
    for z in (.33, -.33):
        n.sheet([[(-.44 + x * w, y, -.22 + z * f) for x in (-.18, 0, .18)] for y, w, f in ((.86, 1, .8), (.66, 1.1, 1.08), (.5, .7, 1.12))][::1 if z > 0 else -1], "hide", .025)
        n.lathe([(.05, 0), (.06, .02)], (-.44, .42, -.22 + z * 1.16), "iron", 6)


@model
def prop_city_cargo_log(m):
    """Furs, a cask and shed antlers under a dusting of snow."""
    n = m.node()
    crate(n, (-.5, 0, -.2), (.92, .5, .76), None, -.05, 1)
    # Furs rolled hair outwards, roped in threes.
    for i, (y, z, mat) in enumerate(((.62, -.42, "hide"), (.62, -.18, "hide_dark"), (.62, .06, "hide"), (.82, -.3, "hide_dark"), (.82, -.06, "bone"), (1.0, -.18, "hide"))):
        long = .44 + .04 * noise(i, 391)
        n.lathe([(.05, -long), (.12, -long + .03), (.14, -.2), (.13, .1), (.14, .25), (.12, long - .03), (.05, long)], (-.5, y, z), mat, 9, (0, 0, pi / 2), 1, .018, phase=i)
        for s in (-1, 1):
            n.lathe([(.07, 0), (.07, .012)], (-.5 + s * long, y, z), "hide_dark" if mat != "hide_dark" else "hide", 7, (0, 0, -s * pi / 2))
    for x in (-.72, -.28):
        n.tube([(x, .5, -.58), (x, .7, -.57), (x, 1.02, -.32), (x, 1.15, -.18), (x, 1.02, -.02), (x, .7, .21), (x, .5, .22)], .018, "rope", 4)
    barrel(n, (.42, 0, -.28), .33, .88)
    snow_on(n, (.42, .9, -.28), (.56, .12, .54))
    sack(n, (-.6, 0, .44), .46, "hide", key=3)
    sack(n, (.05, 0, .36), .4, "cloth_pale", key=5)
    for s in (-1, 1):
        antler(n, s, (.62, .06, .36), .8)
    n.ball((.22, .16, .26), (.62, .1, .34), "bone", rough=.012)
    snow_on(n, (-.84, .06, .1), (.34, .16, .5))


# --- cart: 2.8 x 1.5 m with its shafts, 1.2 m high ---

@model
def prop_city_cart(m):
    """Two-wheeled hay cart resting on its shafts, which point to +X."""
    n = m.node()
    lean = -.13
    for i in range(4):
        n.box((1.62, .05, .25), (-.42, .66 + .004 * i, -.4 + i * .265), "wood_light" if i == 1 else "wood", (0, 0, lean), bevel=.01)
    for s in (-1, 1):
        n.tube([(-1.2, .72, s * .42), (.4, .52, s * .42), (1.38, .1, s * .3)], [.045, .05, .035], "wood_dark", 5)
        for k in range(2):
            n.box((1.6, .12, .04), (-.42, .82 + k * .19, s * .54), "wood", (0, 0, lean), bevel=.01)
        for x in (-1.1, -.42, .28):
            n.box((.06, .48, .06), (x, .85 - (x + .42) * .13, s * .575), "wood_dark", (0, 0, lean))
    n.rod((-.45, .5, -.74), (-.45, .5, .74), .045, "wood_dark", sides=6)
    for s in (-1, 1):
        spoked(n, (-.45, .5, s * .67), .5)
    for i, (x, y, z, r) in enumerate(((-.8, .98, -.1, .84), (-.2, .92, .1, .86), (-.5, 1.14, 0, .8), (-.95, .94, .22, .54), (.1, .84, -.2, .5))):
        n.ball((r, r * .5, r * .86), (x, y, z), "straw", (0, i, .1), rough=.055)
    for i in range(0 if FAR[0] else 26):
        a, out = i * 2.4, .2 + .22 * (i % 3)
        x, z = -.45 + out * 1.3 * sin(a), out * .8 * cos(a)
        y = 1.36 - .42 * (out / .64) ** 2
        n.tube([(x, y - .12, z), (x + .13 * sin(a), y + .05, z + .13 * cos(a)), (x + .27 * sin(a), y - .03 + .06 * noise(i, 395), z + .25 * cos(a))], [.022, .016, 0], "straw", 3)
    # The fork stands in the hay, its prongs up.
    n.rod((-.2, .9, .16), (.12, 1.42, .3), .02, "wood_light", sides=5)
    n.rod((.06, 1.43, .2), (.18, 1.41, .4), .016, "iron", sides=4)
    for k in range(3):
        n.tube([(.06 + .06 * k, 1.43 - .01 * k, .2 + .1 * k), (.12 + .06 * k, 1.55, .22 + .1 * k), (.16 + .06 * k, 1.68, .22 + .1 * k)], [.014, .013, 0], "iron", 4)


def spoked(n, at, r):
    """wheel() turned so that it rolls along x."""
    x, y, z = at
    first = len(n.verts)
    wheel(n, (0, 0, 0), r)
    for v in n.verts[first:]:
        v.x, v.y, v.z = v.z + x, v.y + y, v.x + z


@model
def prop_city_cart_adobe(m):
    """High-wheeled wagon of the steppe under a hooped cloth, shafts to +X."""
    n = m.node()
    for i in range(3):
        n.box((1.7, .06, .3), (-.42, .72, -.32 + i * .32), "wood_light" if i == 1 else "wood", bevel=.012)
    for s in (-1, 1):
        n.tube([(-1.28, .68, s * .4), (.4, .66, s * .4), (1.38, .4, s * .3)], [.05, .05, .035], "wood_dark", 5)
        n.box((1.7, .24, .05), (-.42, .87, s * .5), "wood", bevel=.012)
        for k in range(4):
            n.box((.16, .16, .03), (-1.0 + k * .4, .87, s * .53), "cloth" if k % 2 else "straw", (0, 0, pi / 4))
        spoked(n, (-.42, .56, s * .68), .56)
    n.rod((-.42, .56, -.75), (-.42, .56, .75), .05, "wood_dark", sides=6)
    n.rod((1.0, .46, -.34), (1.0, .46, .34), .035, "wood_dark", sides=5)
    n.rod((.98, .44, 0), (1.02, -.02, 0), .035, "wood", sides=5)
    arch = 3 if FAR[0] else 6
    for i, mat in enumerate(("cloth_pale", "cloth", "cloth_pale", "cloth_dusk", "cloth_pale")):
        a, b = -1.24 + i * .33, -1.24 + (i + 1) * .33
        n.sheet([[(x, .92 + .74 * sin(pi * k / arch) - .02 * (x == b) * (i % 2), .52 * cos(pi * k / arch)) for x in (a, b)] for k in range(arch + 1)], mat, .02)
    bale(n, (-.3, .75, 0), (.9, .34, .7), ("cloth_dusk", "straw", "cloth_dusk"))
    jug(n, (-1.05, .75, .1), .4, "adobe_pale")


@model
def prop_city_cart_log(m):
    """Sledge with logs and pelts; its runners curl up at +X."""
    n = m.node()
    for s in (-1, 1):
        n.tube([(-1.3, .06, s * .42), (.7, .06, s * .42), (1.1, .16, s * .42), (1.32, .46, s * .4), (1.2, .66, s * .38)], [.05, .05, .05, .045, .03], "wood", 6)
        for x in (-1.0, -.2, .6):
            n.box((.09, .3, .09), (x, .2, s * .42), "wood_dark", bevel=.012)
        for x in (-1.12, .7):
            n.rod((x, .3, s * .5), (x + .02, 1.14, s * .56), .04, "wood_dark", sides=5)
    for x in (-1.0, -.2, .6):
        n.box((.12, .08, 1.08), (x, .37, 0), "wood_dark", bevel=.012)
    n.rod((1.26, .5, -.42), (1.26, .5, .42), .035, "wood_dark", sides=5)
    for r, count in enumerate((4, 3, 2)):
        for i in range(count):
            z, y = (i - (count - 1) / 2) * .25, .53 + r * .215
            x = -.22 + .06 * noise(r, i, 401)
            n.lathe([(.125, -.95), (.12, .95)], (x, y, z), "bark" if (r + i) % 3 else "log", 7, (0, 0, pi / 2), phase=i)
            for s in (-1, 1):
                n.lathe([(.1, 0), (.1, .008)], (x + s * .95, y, z), "wood_light", 7, (0, 0, -s * pi / 2))
    for x in (-.8, .34):
        n.tube([(x, .42, -.52), (x, .78, -.42), (x, 1.12, -.12), (x, 1.12, .12), (x, .78, .42), (x, .42, .52)], .02, "rope", 4)
    n.sheet([[(x, y, z) for x in (-.56, -.24, .08)] for y, z in ((.62, .5), (.86, .42), (1.13, .14), (1.13, -.14), (.84, -.42))][::-1], "hide", .03)
    snow_on(n, (-.92, 1.1, 0), (.34, .1, .5))
    snow_on(n, (.52, 1.09, .02), (.4, .1, .46))


# --- inlay: 6 m circle around the soul stone, at most 5 cm above the ground, walked upon ---

def paving(n, rings, key, inner=.55, top=.028):
    """Rings of flat stones: (outer radius, count, paints)."""
    r0 = inner
    for r, (r1, count, mats) in enumerate(rings):
        if FAR[0]:
            count = max(5, count // 3)
        for i in range(count):
            gap = .02 / r1
            a0, a1 = (i + .5 * (r % 2)) * tau / count + gap, (i + 1 + .5 * (r % 2)) * tau / count - gap
            y = top + .008 * noise(key, r, i)
            am = (a0 + a1) / 2
            spots = [(r0 + .02, a0), (r1 - .02, a0), (r1 - .02 + .03 * noise(key, r, i, 5), am), (r1 - .02, a1), (r0 + .02, a1)]
            up = [(q * sin(a), y, q * cos(a)) for q, a in spots]
            down = [(q * sin(a), -.12, q * cos(a)) for q, a in spots]
            n.add(up + down, [(0, 1, 2, 3, 4)] if FAR[0] else [(0, 1, 2, 3, 4)] + [(k + 5, (k + 1) % 5 + 5, (k + 1) % 5, k) for k in range(5)], pick(mats, key, r, i))
        r0 = r1


@model
def prop_city_inlay(m):
    """Old flagstones in rings, eight pale rays among them."""
    n = m.node()
    paving(n, ((1.1, 8, ("stone_light",)), (1.75, 12, ("stone_dark",)), (2.4, 16, ("stone", "stone", "stone_light")), (2.98, 22, STONES)), 1)
    for k in range(8):
        a = k * tau / 8
        n.slab([(-.15, 0), (.15, 0), (0, .52)], .02, (1.16 * sin(a), .04, 1.16 * cos(a)), "stone_light", (pi / 2, a, 0))


@model
def prop_city_inlay_adobe(m):
    """Sun of sandstone and limewashed brick."""
    n = m.node()
    paving(n, ((1.15, 9, ("sand_light",)), (1.5, 18, ("adobe_dark",)), (2.4, 14, SANDS), (2.98, 26, ("sand", "adobe_dark", "sand"))), 2)
    for k in range(12):
        a = k * tau / 12
        n.slab([(-.16, 0), (.16, 0), (0, .74)], .02, (1.56 * sin(a), .04, 1.56 * cos(a)), "adobe_pale", (pi / 2, a, 0))


@model
def prop_city_inlay_log(m):
    """Dark slate slabs, trodden free of snow."""
    n = m.node()
    paving(n, ((1.2, 6, ("trod",)), (2.05, 9, ("trod", "slate_dark", "trod")), (2.95, 13, ("trod",))), 3)


if __name__ == "__main__":
    city.main([name for name in BUILDERS if name not in OTHERS])
