"""House parts of the dry steppe (mud brick, flat roofs) and of the snowy mountain (logs, stone slabs), and what stands
against the houses of each biome (docs/ART_GUIDE.md "Şehir parçası"). Same rules as claude_city.py: a facade part looks +Z
with its foot at y = 0, a roof part has x along the ridge and +Z down the slope. HouseStyle says which town wears what."""
from math import atan2, cos, pi, sin, tau

import claude_city as city
from claude_city import BACK, barrel, beam, block, casement, jug, pick, plaster, sack, tiles
from kit import BUILDERS, FAR, PAINT, model, noise

# Same tones as MeshKit.COLORS.
PAINT.update({
    "adobe": ("6B5844", .95, 0), "adobe_dark": ("47382A", .95, 0), "adobe_pale": ("8C7A61", .95, 0),
    "sand": ("66553E", .95, 0), "sand_dark": ("403426", .95, 0), "sand_light": ("7A6A50", .95, 0),
    "cloth_dusk": ("2B3640", .95, 0), "log": ("35271D", .9, 0), "log_dark": ("241B15", .9, 0), 
    "slate": ("33373C", .8, 0), "slate_dark": ("24262A", .8, 0), "crag": ("42464B", .95, 0),
    "hide": ("4A3828", .95, 0), "hide_dark": ("33261C", .95, 0), "bone": ("7D7460", .8, 0),
    "ice": ("8094A3", .25, 0), "snow": ("A3ABB0", .95, 0), "leaf": ("2E3820", .95, 0),
})
CITY = set(BUILDERS)
MUD = ("sand", "adobe_dark", "sand")
SANDS = ("sand", "sand_light", "sand")


# --- steppe: mud brick ---

@model
def prop_city_wall_adobe_a(m):
    plaster(m.node(), 31, (), "adobe", MUD, .035, .03)


@model
def prop_city_wall_adobe_b(m):
    """The coat has fallen off low down, where the rain splashes."""
    plaster(m.node(), 32, [(-.35, .16, .5), (.5, .05, .36)], "adobe", MUD, .035, .03)


@model
def prop_city_wall_adobe_c(m):
    plaster(m.node(), 33, [(.45, 1.05, .4)], "adobe", MUD, .035, .03)


@model
def prop_city_viga(m):
    """2 m of a wall's top with the ends of the roof beams coming through; the beams' middle is at y = 0."""
    n = m.node()
    for i in range(3):
        x, out = -.68 + i * .68 + .05 * noise(i, 201), .4 + .09 * noise(i, 202)
        if FAR[0]:
            n.box((.16, .16, out), (x, 0, out / 2), "wood")
            continue
        n.lathe([(.088, -.12), (.082, out)], (x, .012 * noise(i, 203), 0), "wood", 7, (pi / 2, 0, 0), phase=.3 * i)
        n.lathe([(.066, 0), (.062, .012)], (x, .012 * noise(i, 203), out), "wood_light", 7, (pi / 2, 0, 0), phase=.3 * i)
        # Mud thumbed around the hole.
        n.lathe([(.17, -.02), (.12, .035)], (x, 0, 0), "adobe", 8, (pi / 2, 0, 0), .9, .015)


@model
def prop_city_corner_adobe(m):
    """Swollen corner of a mud house, 2 m tall; hides where two walls meet at any angle."""
    m.node().lathe([(.36, -.1), (.33, .3), (.27, 1.1), (.25, 1.8), (.2, 1.94), (.08, 2.0), (0, 2.01)], (0, 0, 0), "adobe", 9, (0, .2, 0), 1, .02)


def parapet(n, key, dip=0.0):
    """2 m of roof edge standing on the wall, 0.55 tall; seen from both sides. dip lowers a worn stretch of it."""
    count = 2 if FAR[0] else 8
    verts, faces = [], []
    for i in range(count + 1):
        x = -1 + 2 * i / count
        inner = 0 < i < count
        top = .55 + (.045 * noise(key, i, 1) - dip * max(0, 1 - abs(x - .2) / .5) if inner else 0)
        ring = [(.19, -.12), (.185, top * .6), (.13, top - .05), (0, top), (-.13, top - .05), (-.185, top * .6), (-.19, -.12)]
        verts += [(x, y, z + (.02 * noise(key, i, k, 2) if inner else 0)) for k, (z, y) in enumerate(ring)]
    for i in range(count):
        faces += [(i * 7 + k, i * 7 + k + 7, i * 7 + k + 8, i * 7 + k + 1) for k in range(6)]
    n.add(verts, faces, "adobe")


@model
def prop_city_parapet_a(m):
    parapet(m.node(), 41)


@model
def prop_city_parapet_b(m):
    """With a wooden spout for the rain."""
    n = m.node()
    parapet(n, 42, .1)
    for s in (-1, 1):
        n.box((.04, .13, .5), (-.4 + s * .09, .06, .3), "wood", (.12, 0, 0))
    n.box((.2, .04, .5), (-.4, .0, .3), "wood_dark", (.12, 0, 0))
    n.box((.36, .3, .14), (-.4, .06, .17), "adobe", bevel=.05, rough=.015)


def lattice(n, pane, is_plain):
    """0.66 x 0.8 opening around the pivot in a limewashed arch, wooden lattice before the light."""
    n.hidden = [BACK]
    n.box((.66, .84, .04), (0, .02, .02), pane)
    steps = 3 if FAR[0] else 6
    arch = [(.33 * cos(pi * k / steps), .3 + .2 * sin(pi * k / steps)) for k in range(steps + 1)]
    outer = [(.5 * cos(pi * k / steps), .34 + .33 * sin(pi * k / steps)) for k in range(steps + 1)]
    for k in range(steps):
        (x0, y0), (x1, y1), (u0, v0), (u1, v1) = arch[k], arch[k + 1], outer[k], outer[k + 1]
        n.add([(x0, y0, .09), (u0, v0, .075), (u1, v1, .075), (x1, y1, .09), (x0, y0, 0), (x1, y1, 0), (u0, v0, -.03), (u1, v1, -.03)],
              [(0, 1, 2, 3), (4, 0, 3, 5), (1, 6, 7, 2)], "adobe_pale")
    for s in (-1, 1):
        n.box((.17, .82, .11), (s * .415, -.06, .035), "adobe_pale", bevel=.015, rough=.008)
    n.box((1.04, .1, .24), (0, -.48, .07), "adobe_pale", bevel=.025, rough=.012)
    if is_plain:
        n.box((.04, .8, .04), (0, 0, .055), "wood_dark")
        return
    for i in range(4):
        n.box((.03, .86, .03), (-.21 + i * .14, .02, .075), "wood_dark")
    for i in range(6):
        n.box((.66, .03, .03), (0, -.36 + i * .14, .09), "wood_dark")


@model
def prop_city_window_adobe_lit(m):
    lattice(m.node(), "pane", False)


@model
def prop_city_window_adobe_dark(m):
    n = m.node()
    lattice(n, "iron", False)
    # A small rug aired over the sill.
    n.sheet([[(x, y, z) for x in (-.26, 0, .26)] for y, z in ((-.41, .1), (-.4, .21), (-.62, .225), (-.95, .2))], "cloth", .02)
    n.sheet([[(x, y, z) for x in (-.26, 0, .26)] for y, z in ((-.68, .232), (-.8, .224))], "cloth_pale", .012)


@model
def prop_city_window_adobe_plain(m):
    lattice(m.node(), "pane", True)


@model
def prop_city_door_adobe(m):
    """Closed door under a pointed limewashed arch, 1.2 x 2.1."""
    n = m.node()
    n.hidden = [BACK]
    for i in range(4):
        block(n, -.44 + i * .22 + .005, -.44 + (i + 1) * .22 - .005, 0, 1.95, -.02, .03 + .01 * noise(i, 211), "wood_light" if i == 1 else "wood", .012)
    for y in (.35, 1.0, 1.6):
        n.box((.86, .09, .03), (0, y, .045), "wood_dark")
        for i in range(4):
            n.box((.045, .045, .03), (-.33 + i * .22, y, .065), "iron", (0, 0, pi / 4))
    n.lathe([(.07, -.012), (.07, .012)], (.28, 1.18, .08), "iron", 8, (pi / 2, 0, 0))
    inner = [(.45, 1.5), (.38, 1.72), (.22, 1.9), (0, 2.02), (-.22, 1.9), (-.38, 1.72), (-.45, 1.5)]
    outer = [(.66, 1.5), (.62, 1.84), (.4, 2.12), (0, 2.27), (-.4, 2.12), (-.62, 1.84), (-.66, 1.5)]
    for k in range(6):
        (x0, y0), (x1, y1), (u0, v0), (u1, v1) = inner[k], inner[k + 1], outer[k], outer[k + 1]
        n.add([(x0, y0, .15), (u0, v0, .12), (u1, v1, .12), (x1, y1, .15), (x0, y0, -.02), (x1, y1, -.02), (u0, v0, -.05), (u1, v1, -.05)],
              [(0, 1, 2, 3), (4, 0, 3, 5), (1, 6, 7, 2)], "adobe_pale")
    for s in (-1, 1):
        n.box((.22, 1.56, .2), (s * .56, .74, .04), "adobe_pale", bevel=.02, rough=.012)
        n.box((.3, .3, .28), (s * .56, .1, .05), "sand", bevel=.03, rough=.015)
    n.box((1.3, .2, .62), (0, -.06, .34), "sand", bevel=.03, rough=.02)


@model
def prop_city_door_side_adobe(m):
    """One jamb of an open doorway in mud brick, 2 m tall; the way in is on +X."""
    n = m.node()
    n.box((.3, 2, .46), (-.13, 1, 0), "adobe_pale", bevel=.04, rough=.015)
    for z in (-.17, .17):
        n.slab([(0, 1.4), (0, 2), (.55, 2), (.44, 1.86), (.2, 1.7)], .12, (-.02, 0, z), "adobe_pale", bevel=.015)
    n.box((.4, .34, .56), (-.12, .15, 0), "sand", bevel=.03, rough=.015)


@model
def prop_city_awning(m):
    """Cloth shade over a door, 2 m wide, reaching 1.35 m out; fixed to the wall at y = 0."""
    n = m.node()
    city.awning(n, 2.0, .1, -.3, .02, 1.35, 5, ("cloth", "straw", "cloth_dusk"), .07)
    n.rod((-1.02, .1, .04), (1.02, .1, .04), .035, "wood_dark", sides=5)
    n.rod((-1.02, -.31, 1.33), (1.02, -.31, 1.33), .035, "wood_dark", sides=5)
    for s in (-1, 1):
        n.rod((s * .96, -.9, .04), (s * .96, -.33, 1.3), .035, "wood", sides=5)


@model
def prop_city_windcatcher(m):
    """Wind tower of a steppe house: 1 m square, 2.2 m tall, vents on all sides."""
    n = m.node()
    n.box((.94, 1.5, .94), (0, .7, 0), "adobe", bevel=.06, rough=.02, top=(.94, .94))
    n.box((.6, .8, .6), (0, 1.7, 0), "iron")
    for a in range(4):
        x, z = (-1 if a % 2 else 1), (-1 if a // 2 else 1)
        n.box((.2, .86, .2), (x * .35, 1.75, z * .35), "adobe", bevel=.03, rough=.012)
    for k in range(4):
        a = k * pi / 2
        n.box((.09, .8, .1), (.36 * sin(a), 1.72, .36 * cos(a)), "adobe_pale", (0, a, 0))
        for s in (-1, 1):
            n.rod((s * .25 * cos(a) + .4 * sin(a), 1.2, -s * .25 * sin(a) + .4 * cos(a)), (s * .25 * cos(a) + .72 * sin(a), 1.2, -s * .25 * sin(a) + .72 * cos(a)), .05, "wood", sides=5)
    n.box((1.08, .16, 1.08), (0, 2.2, 0), "adobe_pale", bevel=.04, rough=.015)
    n.box((.7, .12, .7), (0, 2.32, 0), "adobe", bevel=.04, rough=.015)


@model
def prop_city_dome(m):
    """Limewashed dome of a great steppe house: 3 m across, 2.6 m tall, small lit openings in its drum."""
    n = m.node()
    n.lathe([(1.56, -.2), (1.5, .55), (1.6, .6), (1.6, .72), (1.46, .76)], (0, 0, 0), "adobe", 14, rough=.012)
    n.lathe([(1.44, .7), (1.42, 1.05), (1.26, 1.5), (.96, 1.92), (.52, 2.24), (.14, 2.4), (0, 2.44)], (0, 0, 0), "adobe_pale", 14, rough=.018)
    for k in range(7):
        a = k * tau / 7 + .2
        n.box((.26, .34, .1), (1.49 * sin(a), .24, 1.49 * cos(a)), "pane", (0, a, 0))
        n.box((.38, .08, .16), (1.5 * sin(a), .45, 1.5 * cos(a)), "adobe_pale", (0, a, 0))
    n.lathe([(.12, 2.38), (.05, 2.5), (.1, 2.62), (.03, 2.72), (0, 3.0)], (0, 0, 0), "iron", 7)


def on_roof(n, x, z, long, deep, stripes, yaw=0.0):
    """A rug spread flat."""
    c, s, count = cos(yaw), sin(yaw), len(stripes)
    for i, mat in enumerate(stripes):
        a, b = -long / 2 + long * i / count, -long / 2 + long * (i + 1) / count
        n.sheet([[(x + p * c + q * s, .05 + .012 * noise(i, k), z - p * s + q * c) for k, q in enumerate((-deep / 2, 0, deep / 2))] for p in (a, b)][::-1], mat, .02)


@model
def prop_city_rooftop_a(m):
    """Life on a flat roof, about 2.2 x 1.6 m: a rug with cushions, a water jar."""
    n = m.node()
    on_roof(n, -.15, 0, 1.7, 1.15, ("cloth_dusk", "cloth", "straw", "cloth", "cloth_dusk"), .12)
    for i, (x, z, mat) in enumerate(((-.75, -.35, "cloth_pale"), (-.8, .2, "cloth"), (.3, -.45, "cloth_dusk"))):
        n.box((.42, .16, .34), (x, .12, z), mat, (.05, .4 * i + .1, 0), bevel=.06, rough=.02)
    n.lathe([(.12, .05), (.26, .08), (.24, .1)], (0, 0, .05), "iron", 9)
    jug(n, (.02, .1, .05), .26, "iron")
    jug(n, (.95, 0, -.4), .72, "adobe_pale")
    jug(n, (1.0, 0, .15), .5, "adobe_dark")


@model
def prop_city_rooftop_b(m):
    """Straw mats with peppers and grain drying, sacks beside them."""
    n = m.node()
    for x, z, mat, yaw in ((-.55, -.05, "cloth", .06), (.45, .1, "straw", -.1)):
        on_roof(n, x, z, .9, 1.3, ("straw",), yaw)
        for i in range(12):
            n.ball((.2, .09, .16), (x + .27 * (i % 3 - 1) + .05 * noise(i, 5, x), .09, z + .3 * (i // 3 - 1.5) + .05 * noise(i, 6, x)), mat, (0, i, 0))
    sack(n, (1.1, 0, -.35), .5, key=3)
    sack(n, (1.12, 0, .15), .42, "straw", key=5)


@model
def prop_city_rooftop_c(m):
    """Reed shade on poles over the hatch, the ladder's head coming out of it."""
    n = m.node()
    n.box((1.0, .16, .9), (0, .08, 0), "wood_dark", bevel=.02)
    n.box((.78, .02, .68), (0, .165, 0), "iron")
    for s in (-1, 1):
        n.rod((s * .2, -.2, .1), (s * .2, .85, -.3), .035, "wood_light", sides=5)
    for y in (.32, .6):
        n.rod((-.2, y, -.1 - (y - .32) * .38), (.2, y, -.1 - (y - .32) * .38), .025, "wood_light", sides=4)
    for x, z, h in ((-1, -.7, 1.75), (1, -.7, 1.7), (-1, .7, 1.5), (1, .7, 1.55)):
        n.rod((x, -.1, z), (x, h, z), .045, "wood", sides=5)
    lean = atan2(.22, 1.4)
    for i in range(7):
        n.box((.35, .05, 1.75 + .12 * noise(i, 221)), (-1.05 + i * .35, 1.68 + .02 * noise(i, 222), 0), "straw", (lean, .03 * noise(i, 223), 0), bevel=.012)
    for z in (-.5, .5):
        n.box((2.4, .06, .06), (0, 1.73 - z * .157, z), "wood_dark", (lean, 0, 0))


def horned(n, key, broken):
    """Stepped mud battlement, 1 m wide."""
    n.box((1.02, .34, .4), (0, .16, 0), "adobe", bevel=.05, rough=.015)
    if broken:
        n.box((.5, .24, .36), (-.2, .42, 0), "adobe", (0, 0, -.1), bevel=.06, rough=.03)
        return
    n.box((.72, .3, .37), (0, .45, 0), "adobe", bevel=.05, rough=.015)
    n.box((.4, .34, .34), (0, .74, 0), "adobe", bevel=.06, rough=.015, top=(.6, .75))


@model
def prop_city_merlon_adobe_a(m):
    horned(m.node(), 1, False)


@model
def prop_city_merlon_adobe_b(m):
    horned(m.node(), 2, True)


@model
def prop_city_bastion_adobe(m):
    """Round mud tower of a steppe wall: 3.4 m wide, 6 m to the walk, stepped battlements and a watch fire above."""
    n, sides = m.node(), 14
    n.lathe([(2.12, -.6), (2.05, .4), (1.86, 2.2), (1.72, 4.4), (1.68, 5.75)], (0, 0, 0), "adobe", sides, rough=.03)
    # Stone skirt against rams.
    for r in range(3):
        y, count = -.6 + r * .46, 13
        for i in range(count):
            a0, a1 = (i + .5 * (r % 2)) * tau / count + .01, (i + 1 + .5 * (r % 2)) * tau / count - .01
            out = 2.32 - .05 * r + .035 * noise(r, i, 231)
            verts = [(rr * sin(a), yy, rr * cos(a)) for rr, yy in ((1.9, y + .45), (out, y + .43), (out + .03, y)) for a in (a0, a1)]
            n.add(verts, [(0, 1, 3, 2), (2, 3, 5, 4)], pick(SANDS, r, i, 232))
    for row, (y, r) in enumerate(((3.1, 1.78), (5.0, 1.7))):
        for k in range(10):
            a = (k + .5 * row) * tau / 10
            n.rod((r * .9 * sin(a), y, r * .9 * cos(a)), ((r + .42) * sin(a), y, (r + .42) * cos(a)), .075, "wood", sides=5)
    for k in range(4):
        a = k * tau / 4 + .55
        for y, r in ((2.2, 1.81), (4.1, 1.69)):
            n.box((.2, .8, .12), (r * sin(a), y, r * cos(a)), "iron", (0, a, 0))
            n.box((.5, .14, .2), (r * sin(a), y + .48, r * cos(a)), "adobe_pale", (0, a, 0), bevel=.03)
    n.lathe([(1.66, 5.6), (1.98, 5.85), (2.02, 6.2), (1.7, 6.22), (1.66, 6.02), (0, 6.02)], (0, 0, 0), "adobe", sides, rough=.015)
    for k in range(9):
        a = k * tau / 9
        s, c = sin(a), cos(a)
        for wide, tall, y in ((1.04, .34, 6.3), (.72, .28, 6.6), (.4, .3, 6.88)):
            n.box((wide, tall, .34), (1.86 * s, y, 1.86 * c), "adobe", (0, a, 0), bevel=.045, rough=.012)
    # Watch fire under a reed hood.
    n.lathe([(.16, 6.0), (.12, 6.7), (.42, 6.95), (.46, 7.1), (.3, 7.05)], (0, 0, 0), "iron", 8)
    n.lathe([(.3, 7.02), (.24, 7.25), (.1, 7.5), (0, 7.7)], (0, 0, 0), "glow", 6, rough=.03)
    for k in range(4):
        a = (k + .5) * tau / 4
        n.rod((1.15 * sin(a), 6.0, 1.15 * cos(a)), (1.05 * sin(a), 8.3, 1.05 * cos(a)), .065, "wood_dark", sides=5)
    n.lathe([(1.62, 8.2), (.95, 8.75), (.1, 9.3), (0, 9.34)], (0, 0, 0), "straw", 11, rough=.05)
    n.lathe([(1.6, 8.14), (1.62, 8.2)], (0, 0, 0), "wood_dark", 11)


@model
def prop_city_rug(m):
    """A woven rug hung on the wall from a pole, 1.3 x 1.8 m, foot at y = 0."""
    n = m.node()
    n.rod((-.74, 1.8, .1), (.74, 1.8, .1), .032, "wood_dark", sides=5)
    lines = (("cloth_dusk", 1.8, 1.58), ("cloth", 1.58, 1.3), ("straw", 1.3, 1.2), ("cloth", 1.2, .62), ("straw", .62, .52), ("cloth", .52, .26), ("cloth_dusk", .26, .06))
    for mat, y0, y1 in lines:
        n.sheet([[(x, y, .1 + .025 * sin(x * 5 + y)) for x in (-.62, -.31, 0, .31, .62)] for y in (y0, y1)], mat, .02)
    if not FAR[0]:
        for x in (-.32, 0, .32):
            n.box((.2, .2, .02), (x, .91, .125 + .025 * sin(x * 5 + .91)), "cloth_pale", (0, 0, pi / 4))
            n.box((.09, .09, .02), (x, .91, .135 + .025 * sin(x * 5 + .91)), "cloth_dusk", (0, 0, pi / 4))
        for i in range(8):
            n.box((.02, .1, .02), (-.56 + i * .16, .02, .1), "rope")


@model
def prop_city_jars(m):
    """Water and oil jars in the shade of a wall, 1.3 x 0.5 m."""
    n = m.node()
    for i, (x, z, h, mat) in enumerate(((-.42, .24, .85, "adobe_pale"), (.05, .27, .68, "adobe_dark"), (.42, .22, .52, "adobe_pale"), (.28, .5, .34, "cloth"))):
        jug(n, (x, 0, z), h, mat)
        if i < 2:
            n.lathe([(h * .19, h), (h * .19, h + .035)], (x, 0, z), "wood", 8)
    n.box((1.3, .07, .56), (0, .0, .28), "sand", bevel=.02, rough=.015)


# --- mountain: logs and slabs ---

LOGS = 7


def log_wall(n, key):
    """2 x 2 m of round logs; the log lines meet in the next panel."""
    high = 2 / LOGS
    block(n, -1, 1, 0, 2, -.1, .015, "log_dark", 0)
    for r in range(LOGS):
        cuts = (-1, 1) if FAR[0] else (-1, -.35 + .2 * noise(key, r, 1), .4 + .2 * noise(key, r, 2), 1)
        arc = (-1.2, 0, 1.2) if FAR[0] else (-1.45, -.8, 0, .8, 1.45)
        verts = []
        for i, x in enumerate(cuts):
            inner = 0 < i < len(cuts) - 1
            fat = high * .5 * (1.02 + (.09 * noise(key, r, i, 3) if inner else 0))
            sway = .012 * noise(key, r, i, 4) if inner else 0
            verts += [(x, (r + .5) * high + sway + fat * sin(a), .13 * cos(a) * fat / high * 2) for a in arc]
        w = len(arc)
        n.add(verts, [(i * w + k, i * w + w + k, i * w + w + k + 1, i * w + k + 1) for i in range(len(cuts) - 1) for k in range(w - 1)],
              "log_dark" if noise(key, r, 5) > .5 else "log")
        if not FAR[0] and noise(key, r, 6) > .1:
            # Knots.
            n.lathe([(.05, 0), (.03, .02), (0, .012)], (.8 * noise(key, r, 7), (r + .5) * high, .125), "log_dark", 6, (pi / 2, 0, 0))


@model
def prop_city_wall_log_a(m):
    log_wall(m.node(), 51)


@model
def prop_city_wall_log_b(m):
    log_wall(m.node(), 52)


@model
def prop_city_corner_log(m):
    """Notched corner, 2 m tall: the ends of both walls' logs cross and stick out."""
    n, high = m.node(), 2 / LOGS
    for r in range(LOGS):
        for way in range(2):
            y = (r + .5 * way + .25) * high
            for s in (-1, 1):
                out = .5 + .06 * noise(r, way, s, 241)
                turn = (pi / 2, way * pi / 2 + (0 if s > 0 else pi), 0)
                x, z = ((0, s) if way == 0 else (s, 0))
                if FAR[0]:
                    if way == r % 2:
                        n.box((.24 if x == 0 else out, high * .98, .24 if z == 0 else out), (x * out / 2, y, z * out / 2), "log")
                    continue
                n.lathe([(.135, 0), (.125, out)], (0, y, 0), "log", 7, turn)
                n.lathe([(.1, 0), (.09, .01)], (x * out, y, z * out), "wood_light", 7, turn)


def carved(n, pane, is_plain):
    """0.6 x 0.66 window in a heavy frame, a carved board above."""
    n.hidden = [BACK]
    n.box((.6, .66, .05), (0, 0, .1), pane)
    for s in (-1, 1):
        beam(n, s * .37 - .09, s * .37 + .09, -.42, .42, -.02, .2, "wood_dark", s)
    beam(n, -.52, .52, -.5, -.36, -.02, .27, "wood_dark")
    n.box((.045, .66, .05), (0, 0, .135), "wood_dark")
    n.box((.6, .045, .05), (0, .04, .135), "wood_dark")
    if is_plain:
        beam(n, -.52, .52, .36, .5, -.02, .22, "wood_dark")
        return
    n.slab([(-.62, .36), (.62, .36), (.66, .5), (.4, .54), (.24, .7), (0, .82), (-.24, .7), (-.4, .54), (-.66, .5)], .22, (0, 0, .13), "wood", bevel=.015)
    for a in range(3):
        n.box((.09, .09, .03), (-.2 + a * .2, .53 + .06 * (a == 1), .25), "wood_light", (0, 0, pi / 4))
    n.hide_until = len(n.faces)


@model
def prop_city_window_log_lit(m):
    n = m.node()
    carved(n, "pane", False)
    for s in (-1, 1):
        for i in range(2):
            n.box((.17, .7 - .03 * i, .045), (s * (.57 + i * .16), 0, .2 - .02 * i), "wood" if i else "wood_light", (0, -s * .12, 0))
        n.box((.32, .07, .03), (s * .65, .2, .235), "wood_dark", (0, -s * .12, 0))


@model
def prop_city_window_log_dark(m):
    n = m.node()
    carved(n, "iron", False)
    for i in range(4):
        n.box((.15, .7 - .03 * (i % 2), .045), (-.225 + i * .15, 0, .2), "wood_light" if i == 2 else "wood")
    for y in (-.2, .2):
        n.box((.6, .07, .03), (0, y, .235), "iron")


@model
def prop_city_window_log_plain(m):
    carved(m.node(), "pane", True)


def antler(n, s, at, size=1.0):
    x, y, z = at
    p = lambda a, b, c: (x + s * a * size, y + b * size, z + c * size)
    n.tube([p(.03, 0, 0), p(.2, .1, .08), p(.36, .3, .1), p(.34, .56, .04)], [.03, .028, .02, 0], "bone", 5)
    n.tube([p(.2, .1, .08), p(.26, .3, .16)], [.022, 0], "bone", 4)
    n.tube([p(.35, .28, .1), p(.52, .42, .12)], [.02, 0], "bone", 4)


@model
def prop_city_door_log(m):
    """Low iron-bound door in a log wall, 1.2 x 2.1, antlers over the lintel."""
    n = m.node()
    n.hidden = [BACK]
    for i in range(4):
        block(n, -.44 + i * .22 + .006, -.44 + (i + 1) * .22 - .006, 0, 1.86, .0, .12 + .014 * noise(i, 251), "wood_light" if i == 2 else "wood", .014)
    for y in (.3, .95, 1.6):
        n.box((.86, .1, .03), (0, y, .145), "iron")
        for i in range(4):
            n.box((.04, .04, .03), (-.33 + i * .22, y, .165), "iron", (0, 0, pi / 4))
    n.lathe([(.08, -.014), (.08, .014)], (.3, 1.15, .165), "iron", 8, (pi / 2, 0, 0))
    for s in (-1, 1):
        beam(n, s * .56 - .13, s * .56 + .13, 0, 1.92, -.04, .26, "wood_dark", s)
    n.slab([(-.86, 1.86), (.86, 1.86), (.92, 2.04), (.5, 2.16), (-.5, 2.16), (-.92, 2.04)], .36, (0, 0, .12), "wood_dark", bevel=.02)
    n.ball((.17, .24, .16), (0, 2.12, .34), "bone", (.3, 0, 0))
    n.hide_until = len(n.faces)
    for s in (-1, 1):
        antler(n, s, (0, 2.16, .32))
    n.box((1.34, .2, .66), (0, -.06, .4), "crag", bevel=.03, rough=.02)
    n.box((.9, .16, .3), (-.05, -.13, .84), "crag", (0, -.06, 0), bevel=.03, rough=.02)


def drift(n, key):
    """Old snow over the whole panel. Its ends have the same profile, so that neighbours join; they are closed for where none follows."""
    xs, zs = (2, 3) if FAR[0] else (7, 5)
    profile = (.1, .19, .17) if FAR[0] else (.1, .17, .2, .21, .16)
    verts = []
    for k in range(zs):
        for i in range(xs):
            inner = 0 < i < xs - 1
            verts.append((-1 + 2 * i / (xs - 1), profile[k] * (1 + (.22 * noise(key, i, k) if inner else 0)),
                          1.1 * k / (zs - 1) + (.06 * noise(key, i, 5) if inner and k == zs - 1 else 0)))
    faces = [(k * xs + i, (k + 1) * xs + i, (k + 1) * xs + i + 1, k * xs + i + 1) for k in range(zs - 1) for i in range(xs - 1)]
    low = len(verts)
    verts += [(x, -.03, z) for x, _, z in verts[-xs:]]
    faces += [(low - xs + i, low + i, low + i + 1, low - xs + i + 1) for i in range(xs - 1)]
    for i in (0, xs - 1):
        edge = [k * xs + i for k in range(zs)] + [low + i]
        verts.append((verts[i][0], -.03, 0))
        edge.append(len(verts) - 1)
        faces.append(edge if i == 0 else edge[::-1])
    n.add(verts, faces, "snow")


@model
def prop_city_roof_slate_a(m):
    """2 m along the ridge, 1 m down: heavy split slabs."""
    tiles(m.node(), 2, 2, .56, 1, ("slate", "slate_dark", "slate", "crag"), 61, .1)


@model
def prop_city_roof_slate_b(m):
    tiles(m.node(), 2, 2, .6, 1, ("slate", "slate", "slate_dark"), 64, .1)


@model
def prop_city_roof_slate_snow(m):
    """The same slabs buried: for the eave and the ridge."""
    n = m.node()
    tiles(n, 2, 2, .6, 1, ("slate", "slate", "slate_dark"), 66, .1)
    drift(n, 67)


@model
def prop_city_gable_log(m):
    """One log across a gable, 2 m; stacked shorter and shorter. Its middle is at y = 0."""
    n = m.node()
    n.lathe([(.145, -1), (.15, -.3), (.142, .4), (.146, 1)], (0, 0, 0), "log", 7, (0, 0, pi / 2))


@model
def prop_city_ridge_slate(m):
    """1 m of ridge: a log pressing the slabs down under a crest of snow."""
    n = m.node()
    for s in (-1, 1):
        n.box((1.02, .06, .4), (0, -.0, s * .15), "slate_dark", (s * .7, 0, 0), bevel=.012)
    n.lathe([(.12, -.51), (.125, 0), (.12, .51)], (0, .14, 0), "log", 7, (0, 0, pi / 2))
    n.lathe([(.1, -.51), (.13, -.2), (.12, .15), (.1, .51)], (0, .23, 0), "snow", 7, (0, 0, pi / 2), 1.1, .015)
    if not FAR[0]:
        for s in (-1, 1):
            n.rod((.2, .3, -s * .04), (.2, -.12, s * .36), .03, "wood_dark", sides=4)


@model
def prop_city_icicles(m):
    """2 m of ice under an eave; hangs from y = 0."""
    n = m.node()
    for i in range(4 if FAR[0] else 7):
        x = (-.75 + .5 * i) if FAR[0] else (-.85 + (i % 4) * .13 + (i // 4) * 1.05 + .06 * noise(i, 261))
        long, r = .14 + .26 * abs(noise(i, 262)), .03 + .012 * noise(i, 264)
        ring = [(x + r * sin(k * tau / 4), .03, r * cos(k * tau / 4)) for k in range(4)]
        n.add(ring + [(x + .01 * noise(i, 265), -long, 0)], [(k, (k + 1) % 4, 4) for k in range(4)], "ice")


@model
def prop_city_gable_horns(m):
    """Crossed boards at a gable's peak, ending in beast heads; the ridge comes in at y = 0, looks +Z."""
    n = m.node()
    for s in (-1, 1):
        head = [(-.09, -.75), (.09, -.75), (.1, .28), (.2, .42), (.44, .5), (.47, .6), (.3, .66), (.34, .82), (.16, .72), (0, .62), (-.09, .4)]
        # Each board leans the way its slope runs and crosses the other one.
        n.slab([(x * s, y) for x, y in head][::s], .07, (0, 0, .04 + .04 * s), "wood" if s > 0 else "wood_dark", (0, 0, -s * .62), .012)
    n.lathe([(.07, 0), (.05, .06)], (0, .02, .11), "iron", 7, (pi / 2, 0, 0))


@model
def prop_city_firewood(m):
    """Split logs stacked against a wall under two slabs, 2 x 0.55 m, 1.3 m tall."""
    n = m.node()
    for x in (-.96, .96):
        beam(n, x - .05, x + .05, 0, 1.25, .2, .32, "wood_dark", x)
    for r in range(6):
        for i in range(10):
            x, y = -.82 + i * .182 + .09 * (r % 2) + .02 * noise(r, i), .1 + r * .165
            if x > .86 or (r == 5 and noise(i, 271) > .2):
                continue
            size, deep = .09 + .008 * noise(r, i, 2), .5 + .05 * noise(r, i, 3)
            if FAR[0]:
                if i % 2 == 0:
                    n.box((.34, .16, .5), (x + .06, y, .27), "bark")
                continue
            sides = 3 if noise(r, i, 4) > 0 else 6
            n.lathe([(size * 1.12, -deep / 2), (size * 1.12, deep / 2)], (x, y, .27), "bark", sides, (pi / 2, 0, 0), phase=noise(r, i, 5) * 2)
            n.lathe([(size * .95, 0), (size * .95, .008)], (x, y, .27 + deep / 2), "wood_light", sides, (pi / 2, 0, 0), phase=noise(r, i, 5) * 2)
    for i in range(3):
        n.box((.72, .07, .74), (-.68 + i * .68, 1.24 + .02 * noise(i, 272), .3), "slate", (.16, .03 * noise(i, 273), 0), bevel=.015, rough=.012)


@model
def prop_city_hide_rack(m):
    """A pelt stretched on a frame that leans on the wall, 1.5 x 1.8 m."""
    n = m.node()
    lean = -.16
    up = lambda x, y, z=0: (x, y * cos(lean), .42 + y * sin(lean) + z)
    for s in (-1, 1):
        n.rod(up(s * .68, 0), up(s * .62, 1.95), .045, "wood", sides=5)
    for y in (.18, 1.78):
        n.rod(up(-.78, y), up(.78, y), .04, "wood_dark", sides=5)
    skin = [(0, .3), (.2, .36), (.46, .26), (.44, .52), (.34, .8), (.38, 1.2), (.5, 1.5), (.42, 1.62), (.18, 1.5), (0, 1.66)]
    skin += [(-x, y) for x, y in skin[-2:0:-1]]
    n.slab(skin, .035, (0, 0, .43), "hide", (lean, 0, 0), .008)
    n.slab([(x * .5, .96 + (y - .96) * .62) for x, y in skin], .02, (0, 0, .455), "hide_dark", (lean, 0, 0))
    if not FAR[0]:
        for x, y in ((.46, .26), (.5, 1.5), (-.46, .26), (-.5, 1.5), (.38, 1.0), (-.38, 1.0)):
            n.rod(up(x, y, .02), up(.66 * (1 if x > 0 else -1), y + .05, .0), .01, "rope", sides=3)


@model
def prop_city_tent_hide(m):
    """Winter tent of sewn hides, 5.4 x 4.6 m, 2.7 m to the smoke hole; the way in is on +Z."""
    n, sides, half = m.node(), 11, (2.62, 2.24)
    ring = lambda k, r: (half[0] * r * sin(k * tau / sides), half[1] * r * cos(k * tau / sides))
    steps = ((1.03, -.2), (.98, .45), (.8, 1.15), (.52, 1.9), (.2, 2.72))
    for k in range(sides):
        # The doorway is the panel around +Z.
        k0, k1 = k + .5, k + 1.5
        if k == sides - 1:
            for s in (-1, 1):
                a = ring(s * .5, 1)
                n.sheet([[(a[0] * f * (1 - w), y, a[1] * f + out * w) for w, out in ((0, 0), (.38, .22), (.6, .5))] for f, y in ((1.02, -.15), (.95, .7), (.78, 1.35))][::s], "hide_dark", .03)
            steps_here = steps[2:]
        else:
            steps_here = steps
        rows = []
        for f, y in steps_here:
            a, b, mid = ring(k0, f), ring(k1, f), ring((k0 + k1) / 2, f * .95)
            rows.append([(a[0], y, a[1]), (mid[0], y - .03, mid[1]), (b[0], y, b[1])])
        for i in range(len(rows) - 1):
            n.sheet(rows[i:i + 2], pick(("hide", "hide_dark", "hide"), k, i, 281), .03)
        a, top = ring(k0, 1.0), ring(k0 + sides / 2, .16)
        n.rod((a[0], -.2, a[1]), (top[0], 3.35 + .15 * noise(k, 282), top[1]), .05, "wood_dark", .035, 5)
        if k != sides - 1:
            a = ring((k0 + k1) / 2, 1.06)
            n.ball((.42, .3, .36), (a[0], .02, a[1]), pick(("crag", "slate", "crag"), k, 283), (0, k, 0), rough=.03)
    n.lathe([(.5, 2.5), (.44, 2.58)], (0, 0, 0), "rope", 9)
    # Snow caught where the hides sag, thinning out sideways.
    for k in (2, 3, 6, 7, 8):
        rows = []
        for f, y in ((.8, 1.12), (.7, 1.42), (.55, 1.8)):
            p, q, mid = ring(k + .5, f + .02), ring(k + 1.5, f + .02), ring(k + 1, f - .005)
            rows.append([(p[0], y, p[1]), (mid[0], y + .05, mid[1]), (q[0], y, q[1])])
        n.sheet(rows, "snow", .035)
    n.box((1.3, .05, 1.2), (0, .02, half[1] * .85), "hide", bevel=.02, rough=.02)


# --- forest: against the timber houses ---

@model
def prop_city_bench(m):
    """Bench and rain barrel by a wall, 2 x 0.6 m."""
    n = m.node()
    n.box((1.25, .08, .36), (-.3, .46, .26), "wood_light", bevel=.015, rough=.006)
    for x in (-.78, .18):
        n.box((.1, .44, .32), (x, .21, .26), "wood_dark", (0, 0, .05), bevel=.012)
    barrel(n, (.72, 0, .34), .29, .82)
    n.lathe([(.24, .76), (.24, .77)], (.72, 0, .34), "iron", 10)
    n.lathe([(.1, .5), (.14, .72), (.12, .72), (0, .56)], (-.62, 0, .28), "wood", 8)
    sack(n, (.12, .5, .24), .26, key=2)


@model
def prop_city_ivy(m):
    """Ivy climbing a wall, about 1.7 x 2.4 m, foot at y = 0."""
    n = m.node()
    stems = ([(-.2, 0), (-.28, .7), (-.1, 1.3), (-.32, 2.1)], [(-.1, 0), (.18, .6), (.34, 1.2), (.62, 1.75)], [(-.28, .4), (-.6, 1.0), (-.72, 1.5)])
    for j, stem in enumerate(stems):
        if not FAR[0]:
            n.tube([(x, y, .05) for x, y in stem], [.032 - .008 * i for i in range(len(stem))], "bark", 4)
        for i in range(len(stem) - 1):
            (x0, y0), (x1, y1) = stem[i], stem[i + 1]
            for k in range(1 if FAR[0] else 6):
                t = (k + .5) / (1 if FAR[0] else 6)
                x, y = x0 + (x1 - x0) * t + .17 * noise(j, i, k, 1), y0 + (y1 - y0) * t + .1 * noise(j, i, k, 2)
                size = (.4 if FAR[0] else .25) * (1 + .3 * noise(j, i, k, 3)) * (.65 + .35 * min(1, y))
                n.ball((size * 1.25, size * 1.1, size * .55), (x, y + .08, .07), "leaf" if noise(j, i, k, 4) > -.35 else "moss", (.3, .4 * noise(k, i), k), rough=.035)


if __name__ == "__main__":
    city.main([name for name in BUILDERS if name not in CITY])
