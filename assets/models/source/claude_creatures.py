"""Summons, drake, mounts (B16, B17 Binekler) and game animals (B12 Toplama). Two-legged ones share the node names and pivots of chr_ghoul:
arms are drawn along -Z from the shoulder and the elbow, legs hang from (+-0.135, 0.8, 0)."""
from math import cos, pi, sin, tau

from kit import main, model, noise


def body(m, arm=.34, fore=.34):
    """Returns the empty nodes every two-legged rig needs."""
    root = m.node("Body")
    n = {"Body": root}
    for name in ("Head", "Torso"):
        n[name] = m.node(name, root)
    for s, side in ((-1, "L"), (1, "R")):
        n["Leg_" + side] = m.node("Leg_" + side, root, (s * .135, .8, 0))
        n["UpperArm_" + side] = m.node("UpperArm_" + side)
        n["Forearm_" + side] = m.node("Forearm_" + side)
    return n


def both(n, name):
    return ((-1, n[name + "_L"]), (1, n[name + "_R"]))


def claws(hand, z, long, mat, count=3, spread=.03):
    for i in range(count):
        x = (i - (count - 1) / 2) * spread
        hand.tube([(x, 0, z), (x * 1.2, .012, z - long * .6), (x * 1.25, -.022, z - long)], [.013, .01, 0], mat, 4)
    hand.tube([(.035, -.01, z + .03), (.055, -.02, z - .02), (.045, -.04, z - long * .5)], [.013, .01, 0], mat, 4)


@model
def chr_hound(m):
    """Gaunt wolf that fights on its hind legs."""
    n = body(m)
    m.color("coat", "4A4038", .95)
    m.color("coat_light", "6E6152", .95)
    t = n["Torso"]
    t.tube([(0, .74, .04), (0, .92, .06), (0, 1.12, .03), (0, 1.34, -.02), (0, 1.5, -.05)], [.13, .13, .19, .23, .13], "coat", 9, rough=.012, flat=1.12)
    t.tube([(0, .86, -.05), (0, 1.1, -.12), (0, 1.36, -.18)], [.07, .11, .1], "coat_light", 7)
    for i in range(8):
        y = 1.52 - i * .085
        t.shard(.17 - .008 * i, .045, (.03 * noise(i), y, .17 + .05 * sin(i * .5)), "coat" if i % 2 else "charcoal", (1.15, 0, .2 * noise(i, 1)), 4)
    for s in (-1, 1):
        t.ball((.2, .19, .2), (s * .24, 1.42, -.01), "coat", rough=.012)
    t.tube([(0, .82, .1), (.03, .78, .32), (-.03, .62, .5), (.02, .5, .62)], [.05, .075, .06, 0], "coat", 6, rough=.01)
    h = n["Head"]
    h.tube([(0, 1.44, -.04), (0, 1.6, -.06)], [.12, .1], "coat", 7)
    h.ball((.23, .21, .24), (0, 1.67, -.07), "coat", rough=.008)
    h.tube([(0, 1.66, -.14), (0, 1.635, -.27), (0, 1.62, -.37)], [.078, .057, .036], "coat_light", 7)
    h.tube([(0, 1.6, -.13), (0, 1.565, -.24), (0, 1.565, -.33)], [.05, .038, .02], "coat", 6)
    h.ball((.045, .035, .04), (0, 1.645, -.385), "charcoal")
    m.color("eye", "E0A83C", .3)
    for s in (-1, 1):
        h.lathe([(.045, 0), (.04, .05), (0, .17)], (s * .085, 1.73, -.02), "coat", 4, (.15, 0, -s * .3), squash=.5)
        h.ball((.024, .018, .018), (s * .062, 1.7, -.165), "eye")
        for z in (-.24, -.31):
            h.lathe([(.008, 0), (0, .035)], (s * .03, 1.6, z), "bone", 4, (pi, 0, 0))
        h.shard(.13, .035, (s * .1, 1.58, .02), "coat_light", (1.9, 0, s * .4), 4)
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x, .84, 0), (x, .6, -.09), (x, .42, -.05)], [.105, .1, .06], "coat", 7, rough=.008)
        leg.tube([(x, .44, -.06), (x, .3, .09), (x, .2, .1)], [.06, .043, .035], "coat", 6)
        leg.tube([(x, .22, .1), (x, .07, .0), (x, .04, -.02)], [.036, .034, .045], "coat_light", 6)
        leg.box((.11, .06, .16), (x, .032, -.06), "coat", bevel=.015)
        for k in (-1, 0, 1):
            leg.lathe([(.012, 0), (0, .05)], (x + k * .032, .02, -.135), "charcoal", 4, (-pi / 2, 0, 0))
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .03), (0, 0, -.12), (0, 0, -.35)], [.08, .078, .048], "coat", 7, rough=.008)
    for s, a in both(n, "Forearm"):
        a.tube([(0, 0, .02), (0, 0, -.12), (0, 0, -.3)], [.05, .055, .035], "coat", 7, rough=.006)
        a.shard(.12, .03, (0, -.03, -.05), "coat_light", (1.2, 0, pi), 4)
        a.box((.09, .055, .1), (0, 0, -.33), "coat_light", bevel=.014)
        claws(a, -.36, .085, "charcoal")


def robe(n, mat, hem, top, low, wide):
    """Split skirt: each half hangs from its own leg."""
    for s, leg in both(n, "Leg"):
        for i in range(5):
            a = pi * (i + .5) / 5
            x, z = s * sin(a), -cos(a)
            leg.box((.13, top - low, .035), (s * .1 + x * wide * .72, (top + low) / 2, z * wide), mat, (0, -s * (a - pi / 2) + pi / 2, 0), top=(.75, 1), rough=.008, shift=(0, 0))
            leg.box((.135, .05, .042), (s * .1 + x * wide * .72, low + .02, z * wide), hem, (0, -s * (a - pi / 2) + pi / 2, 0))
        leg.box((.09, .7, .1), (s * .12, .42, 0), mat)


@model
def chr_herald(m):
    """Hooded, winged messenger: heals, never strikes."""
    n = body(m)
    m.color("robe", "B5AD95", .9)
    m.color("trim", "C9A24A", .45, .5)
    m.color("light", "FFE9B0", .4)
    m.color("wing", "D9D3BE", .8)
    t = n["Torso"]
    t.tube([(0, .76, 0), (0, .95, 0), (0, 1.2, -.01), (0, 1.42, 0), (0, 1.52, 0)], [.18, .15, .19, .22, .11], "robe", 9, flat=1.15)
    t.cyl(.165, .165, .05, (0, .95, 0), "trim", sides=9)
    t.box((.09, .55, .02), (0, .7, -.185), "trim", (-.06, 0, 0))
    t.slab([(-.07, .0), (0, .09), (.07, 0), (0, -.12)], .02, (0, 1.25, -.21), "light")
    for s in (-1, 1):
        t.ball((.19, .13, .2), (s * .24, 1.44, 0), "trim", rough=.004)
        t.tube([(s * .08, 1.38, .15), (s * .32, 1.7, .22), (s * .62, 1.82, .2)], [.04, .035, .015], "trim", 5)
        for i in range(8):
            k = i / 7
            root = (s * (.12 + .5 * k), 1.45 + .36 * k - .05 * k * k, .2)
            long = .5 + .48 * sin(k * pi * .75)
            tip = (root[0] + s * long * (.18 + .55 * k), root[1] - long * (1 - .35 * k), .24 + .03 * (i % 2))
            mid = tuple((a + b) / 2 for a, b in zip(root, tip))
            t.tube([root, mid, tip], [.03, .062, .006], "wing" if i % 2 else "robe", 5, flat=.35)
    h = n["Head"]
    h.tube([(0, 1.46, .02), (0, 1.62, .03), (0, 1.78, .02), (0, 1.88, .06)], [.13, .15, .125, .03], "robe", 9, rough=.004)
    h.ball((.18, .22, .1), (0, 1.66, -.09), "charcoal")
    h.ball((.13, .18, .07), (0, 1.655, -.125), "light")
    h.tube([(.15 * sin(a), 1.66 + .16 * cos(a), -.1) for a in [i * tau / 12 + .001 for i in range(13)]], .016, "trim", 4)
    halo = [(.2 * sin(i * tau / 16), 1.84 + .2 * cos(i * tau / 16), .2) for i in range(17)]
    h.tube(halo, .014, "light", 4)
    for i in range(8):
        a = i * tau / 8
        h.tube([(.2 * sin(a), 1.84 + .2 * cos(a), .2), (.3 * sin(a), 1.84 + .3 * cos(a), .2)], [.014, .001], "light", 4)
    robe(n, "robe", "trim", .84, .04, .17)
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .04), (0, -.01, -.2), (0, -.02, -.36)], [.085, .08, .095], "robe", 7)
    for s, a in both(n, "Forearm"):
        a.tube([(0, -.02, .02), (0, -.03, -.14), (0, -.05, -.3)], [.085, .09, .12], "robe", 7)
        a.tube([(0, -.045, -.28), (0, -.052, -.315)], [.124, .126], "trim", 7)
        a.tube([(0, 0, -.2), (0, 0, -.36)], [.04, .03], "light", 6)


@model
def chr_demon(m):
    n = body(m)
    m.color("hide", "5A1E1A", .8)
    m.color("dark", "2A1513", .85)
    m.color("ember", "F07A2A", .5)
    t = n["Torso"]
    t.tube([(0, .74, .02), (0, .92, .02), (0, 1.14, .0), (0, 1.36, -.02), (0, 1.54, -.02)], [.17, .15, .23, .28, .14], "hide", 9, rough=.012, flat=1.18)
    for s in (-1, 1):
        t.ball((.24, .17, .14), (s * .12, 1.36, -.21), "hide", rough=.01)
        t.ball((.27, .25, .26), (s * .33, 1.45, 0), "dark", rough=.02)
        for i in range(3):
            t.lathe([(.035, 0), (0, .16)], (s * (.3 + .06 * i), 1.53 - .02 * i, .05 - .06 * i), "bone", 5, (-.2, 0, -s * (.2 + .35 * i)))
        t.box((.02, .2, .02), (s * .07, 1.14, -.235), "ember", (0, 0, s * .5))
        t.box((.02, .12, .02), (s * .15, 1.24, -.24), "ember", (0, 0, -s * .7))
    t.box((.025, .3, .02), (0, 1.2, -.24), "ember", (.08, 0, .06))
    for i in range(6):
        t.lathe([(.04, 0), (0, .15)], (0, 1.5 - i * .12, .2 + .05 * sin(i * .7)), "dark", 5, (1.2, 0, 0))
    t.cyl(.2, .21, .1, (0, .86, .02), "leather", sides=9)
    t.slab([(-.1, 0), (.1, 0), (.06, -.4), (0, -.5), (-.05, -.38)], .02, (0, .84, -.2), "red", (.1, 0, 0))
    t.tube([(0, .8, .16), (.05, .6, .4), (-.04, .35, .55), (.04, .3, .78)], [.07, .05, .035, .02], "hide", 6)
    t.slab([(-.07, 0), (0, .15), (.07, 0), (0, .04)], .02, (.04, .3, .76), "dark", (pi / 2, 0, 0))
    h = n["Head"]
    h.tube([(0, 1.48, -.01), (0, 1.6, -.03)], [.13, .11], "hide", 8)
    h.ball((.23, .25, .24), (0, 1.67, -.05), "hide", rough=.012)
    h.box((.17, .09, .11), (0, 1.57, -.12), "dark", bevel=.02)
    h.box((.2, .045, .07), (0, 1.715, -.155), "dark", bevel=.012)
    for s in (-1, 1):
        h.box((.055, .02, .02), (s * .05, 1.685, -.17), "ember", (0, 0, s * .3))
        h.tube([(s * .09, 1.74, -.05), (s * .22, 1.82, -.03), (s * .27, 1.96, -.08), (s * .2, 2.07, -.16)], [.05, .042, .028, 0], "bone", 7)
        h.lathe([(.014, 0), (0, .07)], (s * .05, 1.6, -.17), "bone", 4)
        h.lathe([(.03, 0), (0, .13)], (s * .11, 1.66, -.02), "hide", 4, (0, 0, -s * 1.3), squash=.5)
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x, .86, 0), (x, .62, -.07), (x, .42, -.04)], [.14, .125, .075], "hide", 8, rough=.01)
        leg.tube([(x, .45, -.05), (x, .28, .08), (x, .14, .04)], [.078, .062, .045], "dark", 7, rough=.008)
        leg.tube([(x, .17, .045), (x, .06, .0)], [.05, .075], "dark", 7)
        for k in (-1, 1):
            leg.box((.058, .08, .15), (x + k * .036, .04, -.04), "charcoal", (0, k * .1, 0), top=(.8, .7), bevel=.01)
        leg.box((.02, .15, .02), (x, .62, -.19), "ember", (.2, 0, s * .3))
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .04), (0, 0, -.13), (0, 0, -.35)], [.11, .11, .072], "hide", 8, rough=.01)
    for s, a in both(n, "Forearm"):
        a.tube([(0, 0, .03), (0, 0, -.12), (0, 0, -.28)], [.075, .092, .055], "dark", 8, rough=.01)
        a.box((.02, .02, .15), (0, .09, -.13), "ember")
        a.lathe([(.03, 0), (0, .13)], (0, .02, .03), "bone", 5, (1.3, 0, 0))
        a.box((.12, .08, .12), (0, 0, -.33), "hide", bevel=.02)
        claws(a, -.38, .12, "charcoal", 3, .04)


def membrane(n, bones, mat, edge_cut=.18):
    """Fills a fan of finger bones; the outer edge is scooped between them."""
    for a, b in zip(bones, bones[1:]):
        root = a[0]
        rows = []
        for k in range(4):
            t = k / 3
            p, q = [tuple(r + (e - r) * t for r, e in zip(root, end[-1])) for end in (a, b)]
            mid = tuple((u + v) / 2 for u, v in zip(p, q))
            mid = tuple(c + (r - c) * edge_cut * t for c, r in zip(mid, root))
            rows.append([p, mid, q])
        n.sheet(rows, mat, .012)


@model
def chr_drake(m):
    """The raid's winged drake walks upright; wings are part of the torso."""
    n = body(m)
    m.color("scale", "5E2A20", .75)
    m.color("dark", "33211D", .85)
    m.color("belly", "8C6A48", .85)
    m.color("web", "7A3524", .9)
    m.color("eye", "F2B23C", .3)
    t = n["Torso"]
    t.tube([(0, .74, .04), (0, .94, .03), (0, 1.16, 0), (0, 1.38, -.02), (0, 1.54, -.05)], [.16, .17, .22, .23, .13], "scale", 9, rough=.012, flat=1.1)
    for i in range(6):
        t.box((.22 - .012 * abs(i - 3), .1, .05), (0, .86 + i * .11, -.165 - .035 * sin(i * .6)), "belly", (.12, 0, 0), bevel=.014)
    for i in range(7):
        t.lathe([(.04, 0), (0, .15 - .008 * i)], (0, 1.54 - i * .12, .13 + .09 * sin(i * .55)), "dark", 4, (1.0, 0, 0), squash=.5)
    t.tube([(0, .86, .14), (0, .66, .42), (.04, .42, .78), (-.03, .3, 1.15), (.05, .32, 1.5)], [.13, .11, .08, .05, .02], "scale", 7, rough=.008)
    for i in range(6):
        k = i / 5
        t.lathe([(.03, 0), (0, .11)], (.03 * noise(i), .8 - .47 * k + .06, .36 + .95 * k), "dark", 4, (.4, 0, 0), squash=.5)
    t.slab([(-.1, 0), (0, .24), (.1, 0), (0, .05)], .02, (.05, .32, 1.44), "dark", (pi / 2, 0, 0))
    for s in (-1, 1):
        root = (s * .14, 1.45, .13)
        wrist = (s * .72, 2.0, .3)
        t.tube([root, (s * .42, 1.62, .32), wrist], [.06, .05, .04], "scale", 6)
        t.lathe([(.025, 0), (0, .14)], wrist, "bone", 5, (0, 0, -s * .3))
        ends = [(s * 1.75, 1.75, .5), (s * 1.6, 1.2, .55), (s * 1.15, .85, .52), (s * .55, .8, .42)]
        bones = [[wrist, e] for e in ends]
        for e in ends:
            mid = tuple((a + b) / 2 for a, b in zip(wrist, e))
            t.tube([wrist, (mid[0], mid[1] + .05, mid[2] + .02), e], [.03, .02, .004], "dark", 5)
        membrane(t, bones, "web")
        t.sheet([[root, (s * .42, 1.62, .32), wrist], [(s * .15, 1.2, .2), (s * .38, 1.15, .36), (s * .62, 1.4, .37)], [(s * .14, .95, .2), (s * .33, .88, .36), (s * .55, .8, .42)]], "web", .012)
        t.ball((.22, .2, .22), (s * .24, 1.42, -.01), "scale", rough=.015)
    h = n["Head"]
    h.tube([(0, 1.46, -.03), (0, 1.62, -.03), (0, 1.72, -.1)], [.13, .1, .1], "scale", 8, rough=.008)
    h.box((.19, .13, .2), (0, 1.73, -.12), "scale", bevel=.035)
    h.box((.13, .075, .2), (0, 1.715, -.29), "scale", top=(.75, .9), bevel=.02)
    h.box((.11, .04, .22), (0, 1.645, -.26), "belly", bevel=.012)
    for s in (-1, 1):
        h.tube([(s * .06, 1.79, -.04), (s * .1, 1.88, .1), (s * .13, 1.92, .28)], [.035, .026, 0], "bone", 6)
        h.lathe([(.03, 0), (0, .15)], (s * .1, 1.68, -.02), "dark", 4, (1.9, 0, -s * .5), squash=.5)
        h.ball((.03, .024, .03), (s * .082, 1.755, -.18), "eye")
        h.box((.05, .02, .08), (s * .075, 1.785, -.17), "dark", (0, 0, -s * .3))
        h.ball((.02, .016, .02), (s * .035, 1.745, -.385), "charcoal")
        for z in (-.27, -.32, -.37):
            h.lathe([(.009, 0), (0, .035)], (s * .05, 1.685, z), "bone", 4, (pi, 0, 0))
    for s, leg in both(n, "Leg"):
        x = s * .135
        leg.tube([(x, .86, .02), (x, .62, -.08), (x, .42, -.04)], [.135, .125, .07], "scale", 8, rough=.01)
        leg.tube([(x, .45, -.05), (x, .28, .1), (x, .18, .09)], [.072, .052, .042], "scale", 7)
        leg.tube([(x, .2, .09), (x, .06, .0)], [.045, .05], "dark", 6)
        for k in (-1, 0, 1):
            leg.tube([(x, .05, 0), (x + k * .06, .035, -.1), (x + k * .075, .02, -.18)], [.035, .026, 0], "dark", 5)
    for s, a in both(n, "UpperArm"):
        a.tube([(0, 0, .04), (0, 0, -.13), (0, 0, -.35)], [.085, .08, .052], "scale", 7, rough=.008)
    for s, a in both(n, "Forearm"):
        a.tube([(0, 0, .02), (0, 0, -.12), (0, 0, -.29)], [.055, .064, .042], "scale", 7, rough=.006)
        a.lathe([(.025, 0), (0, .1)], (0, .02, .0), "dark", 4, (1.2, 0, 0))
        a.box((.09, .055, .1), (0, 0, -.33), "dark", bevel=.014)
        claws(a, -.36, .1, "bone")


# tall: hip height, long: hip to hip and a bit, wide, deep: as in mount_shape.gd
def quadruped(m, tall, long, wide, deep, coat, dark, light):
    m.color("coat", coat, .95)
    m.color("dark", dark, .95)
    m.color("light", light, .9)
    root = m.node("Body")
    legs = []
    for i in range(4):
        x, z = wide * .34 * (1 if i % 2 == 0 else -1), long * (.4 if i > 1 else -.4)
        legs.append((m.node(f"Leg_{i + 1}", root, (x, tall + .05, z)), x, z, i > 1))
    neck = m.node("Neck", root, (0, tall + deep * .55, -long * .46))
    return root, legs, neck


def hoofed(legs, tall, thick, hoof=.06, split=False, tuft=None):
    for leg, x, z, back in legs:
        bend = .07 if back else -.02
        leg.tube([(x, tall + .12, z), (x, tall * .72, z - (.03 if back else 0)), (x, tall * .5, z + bend * .8)], [thick * 1.7, thick * 1.45, thick * .85], "coat", 7)
        leg.tube([(x, tall * .52, z + bend * .8), (x, tall * .3, z + bend), (x, .1, z + bend * .3)], [thick * .85, thick * .55, thick * .6], "dark", 6)
        if tuft:
            leg.lathe([(hoof * 1.25, 0), (hoof * .9, .11)], (x, .045, z + bend * .3), tuft, 7, rough=.006)
        if split:
            leg.tube([(x, .13, z + bend * .33), (x, .045, z)], [thick * .62, thick * .72], "dark", 6)
            for k in (-1, 1):
                leg.box((hoof * .8, .08, hoof * 2), (x + k * hoof * .5, .04, z - .01), "charcoal", top=(.8, .7), bevel=.008)
        else:
            leg.lathe([(hoof * 1.15, 0), (hoof * .85, .08)], (x, 0, z + bend * .1), "charcoal", 8)


def tack(m, root, tall, long, wide, deep, pack):
    s = m.node("Saddle", root, (0, 0, 0))
    m.color("saddle", "4A2A1C", .75)
    top = tall + deep * .8
    s.sheet([[(wide * .56 * sin(a), tall + deep * .3 + deep * .52 * cos(a), z) for a in (-1.5, -.9, -.35, .35, .9, 1.5)] for z in (-.3, 0, .34)], "red", .03)
    s.box((wide * .62, .07, .46), (0, top + .02, .02), "saddle", bevel=.025)
    s.box((wide * .42, .15, .07), (0, top + .08, -.22), "saddle", (-.2, 0, 0), bevel=.02)
    s.box((wide * .66, .17, .07), (0, top + .09, .27), "saddle", (.25, 0, 0), bevel=.025)
    s.tube([(wide * .57 * sin(a), tall + deep * .3 + deep * .6 * cos(a), -.08) for a in [i * tau / 10 for i in range(11)]], .018, "leather", 4)
    for k in (-1, 1):
        x = k * (wide * .5 + .1)
        s.box((.16, pack * .8, pack), (x, tall + deep * .32, .38), "leather", bevel=.03, rough=.006)
        s.box((.18, pack * .3, pack * 1.05), (x, tall + deep * .32 + pack * .3, .38), "saddle", bevel=.02)
        s.box((.02, .05, .04), (x + k * .09, tall + deep * .32 + pack * .12, .38), "gold")
        s.rod((k * wide * .55, tall + deep * .4, .0), (k * wide * .6, tall - .12, -.02), .01, "leather")
        s.box((.09, .02, .1), (k * wide * .6, tall - .14, -.02), "iron")


def horse_like(m, tall, long, wide, deep, reach, coat, dark, light, ears, pack, mane):
    root, legs, neck = quadruped(m, tall, long, wide, deep, coat, dark, light)
    y = tall + deep * .32
    r = deep * .5
    root.tube([(0, y + .04, long * .56), (0, y + .02, long * .36), (0, y - .03, 0), (0, y, -long * .3), (0, y + .06, -long * .5)],
              [r * .55, r * 1.05, r * .98, r * 1.08, r * .6], "coat", 10, flat=wide / deep, rough=.006)
    root.tube([(0, y + .12, long * .58), (0, y - .05, long * .68), (.02, y - .42, long * .7), (0, y - .62, long * .68)], [.045, .07, .065, .01], mane, 6)
    hoofed(legs, tall, .062, tuft="dark" if mane == "charcoal" else None)
    base = (0, tall + deep * .4, -long * .4)
    top = (0, tall + deep * .55 + reach * .78, -long * .46 - reach * .62)
    neck.tube([base, tuple((a + b) / 2 + c for a, b, c in zip(base, top, (0, .03, .05))), top], [.17, .125, .095], "coat", 8, flat=.75)
    hx, hy, hz = top
    neck.tube([(0, hy + .06, hz + .05), (0, hy + .0, hz - .1), (0, hy - .14, hz - .3), (0, hy - .2, hz - .38)], [.085, .1, .062, .05], "coat", 8, flat=.82)
    neck.tube([(0, hy - .165, hz - .31), (0, hy - .215, hz - .405)], [.063, .05], "light" if mane != "charcoal" else "dark", 8)
    for s in (-1, 1):
        neck.lathe([(.028, 0), (.034, ears * .4), (0, ears)], (s * .05, hy + .1, hz + .02), "coat", 5, (-.1, 0, -s * (.2 if ears < .2 else .45)), squash=.55)
        neck.ball((.02, .028, .034), (s * .078, hy + .015, hz - .11), "charcoal")
        neck.ball((.012, .02, .02), (s * .036, hy - .175, hz - .39), "charcoal")
        neck.rod((s * .082, hy + .08, hz + .0), (s * .06, hy - .13, hz - .28), .009, "leather")
        neck.tube([(s * .062, hy - .16, hz - .3), (s * .14, hy - .3, hz + .05), (s * .1, tall + deep * .85, -long * .2)], .008, "leather", 4)
    neck.tube([(.075 * cos(a), hy - .125 + .06 * sin(a), hz - .28 + .035 * sin(a)) for a in [i * tau / 8 for i in range(9)]], .009, "leather", 4)
    for i in range(9):
        k = i / 8
        p = [a + (b - a) * k for a, b in zip((0, tall + deep * .72, -long * .3), (0, hy + .12, hz + .06))]
        neck.box((.035, .13, .1), (.02 * noise(i), p[1] + .02, p[2] + .06 - .03 * sin(k * pi)), mane, (-.8, 0, .25 * noise(i, 1)), top=(.5, .6))
    if mane != "charcoal" or ears < .2:
        neck.box((.04, .13, .05), (0, hy + .04, hz - .09), mane, (.5, 0, 0), top=(1.2, 1))
    tack(m, root, tall, long, wide, deep, pack)


@model
def chr_horse(m):
    horse_like(m, .78, 1.35, .44, .5, .72, "5A3A28", "33231B", "8C7B69", .14, .24, "charcoal")


@model
def chr_mule(m):
    horse_like(m, .7, 1.3, .5, .54, .62, "6A6058", "443C36", "A69C8C", .27, .52, "dark")


@model
def chr_mountain_goat(m):
    tall, long, wide, deep = .6, 1.0, .42, .46
    root, legs, neck = quadruped(m, tall, long, wide, deep, "A8A090", "6E675B", "CFC8B8")
    y = tall + deep * .32
    root.tube([(0, y + .02, .5), (0, y, .3), (0, y - .02, 0), (0, y + .04, -.28), (0, y + .06, -.46)], [.12, .24, .23, .25, .14], "coat", 9, flat=.92, rough=.018)
    for i in range(16):
        s = -1 if i % 2 else 1
        z = -.38 + (i // 2) * .11
        root.box((.03, .24, .13), (s * .195, y - .19, z), "light" if i % 3 else "coat", (0, 0, s * .15), top=(1, 1.1), rough=.012)
    root.lathe([(.05, 0), (.04, .1), (0, .17)], (0, y + .1, .5), "light", 5, (.9, 0, 0))
    hoofed(legs, tall, .05, .045, split=True)
    hy, hz = tall + deep * .55 + .33, -.7
    neck.tube([(0, y + .08, -.38), (0, hy - .08, hz + .08)], [.17, .11], "coat", 8, rough=.012)
    neck.tube([(0, hy + .03, hz + .08), (0, hy, hz - .06), (0, hy - .1, hz - .24)], [.085, .095, .05], "coat", 8, flat=.85)
    neck.tube([(0, hy - .1, hz - .22), (0, hy - .12, hz - .27)], [.052, .04], "dark", 7)
    neck.lathe([(.045, 0), (.03, .1), (0, .24)], (0, hy - .12, hz - .15), "light", 5, (pi - .15, 0, 0), rough=.008)
    m.color("horn", "4F453A", .7)
    for s in (-1, 1):
        neck.tube([(s * .05, hy + .07, hz), (s * .09, hy + .25, hz + .06), (s * .13, hy + .32, hz + .22), (s * .18, hy + .24, hz + .37), (s * .21, hy + .1, hz + .4)],
                  [.05, .045, .038, .027, 0], "horn", 6)
        for k in range(3):
            neck.ball((.095, .035, .09), (s * (.065 + .02 * k), hy + .12 + .07 * k, hz + .01 + .025 * k), "horn", (.4 * k, 0, 0))
        neck.lathe([(.022, 0), (.028, .05), (0, .12)], (s * .085, hy + .04, hz + .05), "coat", 4, (0, 0, -s * 1.7), squash=.5)
        neck.ball((.018, .024, .03), (s * .077, hy + .01, hz - .09), "charcoal")
    tack(m, root, tall, long, wide, deep, .28)


@model
def chr_marsh_strider(m):
    """Low, long-tailed marsh lizard with webbed feet."""
    tall, long, wide, deep = .72, 1.35, .56, .4
    root, legs, neck = quadruped(m, tall, long, wide, deep, "3F4F38", "2A3628", "7C7F58")
    y = tall + deep * .3
    root.tube([(0, y - .28, 1.75), (.05, y - .22, 1.35), (-.03, y - .06, .95), (0, y, .55), (0, y + .01, 0), (0, y + .02, -.42), (0, y + .03, -.66)],
              [.012, .06, .12, .21, .23, .22, .13], "coat", 9, flat=1.25, rough=.012)
    root.tube([(0, y - .1, .55), (0, y - .12, 0), (0, y - .08, -.5)], [.14, .17, .13], "light", 8, flat=1.3)
    for i in range(13):
        z = -.6 + i * .16
        if -.38 < z < .5:
            continue
        lift = .23 if z < .5 else .23 - (z - .5) * .32
        root.slab([(-.07, 0), (.01, .15 - .006 * i), (.07, 0)], .02, (0, y + lift - .03 - max(0, z - .5) * .1, z), "dark", (0, pi / 2, 0))
    for leg, x, z, back in legs:
        s = 1 if x > 0 else -1
        out = x + s * .1
        leg.tube([(x, tall + .06, z), (x + s * .13, tall * .7, z - .05), (out + s * .06, tall * .42, z + .07)], [.1, .085, .05], "coat", 7, rough=.008)
        leg.tube([(out + s * .06, tall * .44, z + .07), (out + s * .03, .07, z - .02)], [.052, .04], "dark", 6)
        toes = [(out + s * .03 + .12 * sin(a), .015, z - .02 - .19 * cos(a)) for a in (-.75, -.25, .25, .75)]
        leg.sheet([[(out + s * .03 + .03 * (k - 1.5), .05, z - .01) for k in range(4)], toes], "light", .014)
        for t in toes:
            leg.tube([(out + s * .03, .05, z - .02), t], [.024, .005], "dark", 4)
    hy, hz = tall + deep * .55 + .14, -long * .46 - .33
    neck.tube([(0, y + .03, -.58), (0, hy, hz + .06)], [.14, .11], "coat", 8, flat=1.1)
    neck.box((.27, .13, .3), (0, hy + .02, hz - .05), "coat", bevel=.045, top=(.8, .85))
    neck.box((.23, .075, .32), (0, hy, hz - .3), "coat", bevel=.03, top=(.7, .9))
    neck.box((.21, .045, .5), (0, hy - .065, hz - .2), "light", bevel=.015)
    m.color("eye", "D9A93C", .3)
    for s in (-1, 1):
        neck.ball((.08, .08, .09), (s * .095, hy + .085, hz - .08), "coat")
        neck.ball((.035, .04, .05), (s * .128, hy + .095, hz - .095), "eye")
        neck.ball((.018, .014, .02), (s * .05, hy + .035, hz - .44), "charcoal")
        for k in range(3):
            neck.tube([(s * .12, hy, hz + .06), (s * (.22 + .02 * k), hy + .1 - .09 * k, hz + .17)], [.022, .003], "light", 4)
    tack(m, root, tall, long, wide, deep, .3)


# Game animals (PreyShape): node names of the mounts, no saddle. Size is before the fighter's own scale.

def eyes(neck, x, y, z, size=.02, mat="charcoal"):
    for s in (-1, 1):
        neck.ball((size * .8, size, size * 1.3), (s * x, y, z), mat)


@model
def chr_deer(m):
    tall, long, wide, deep = .66, 1.05, .3, .36
    root, legs, neck = quadruped(m, tall, long, wide, deep, "6E4A2E", "3D2A1E", "A8906C")
    y = tall + deep * .4
    root.tube([(0, y + .05, .56), (0, y + .04, .42), (0, y + .01, .16), (0, y - .01, -.12), (0, y + .01, -.38), (0, y + .05, -.54)],
              [.07, .165, .165, .185, .185, .1], "coat", 9, flat=.84, rough=.005)
    root.tube([(0, y - .1, .4), (0, y - .1, .16), (0, y - .1, -.12), (0, y - .1, -.38)], [.07, .115, .125, .09], "light", 8, flat=.95)
    # Pale rump and a short flag of a tail: what is seen of a deer that runs away.
    root.ball((.2, .2, .1), (0, y + .02, .535), "light")
    root.tube([(0, y + .12, .54), (0, y + .03, .6), (0, y - .08, .6)], [.04, .045, 0], "coat", 5)
    for s in (-1, 1):
        root.ball((.13, .3, .3), (s * .09, y - .03, .4), "coat", (.25, 0, 0), rough=.004)
        root.ball((.11, .26, .22), (s * .1, y - .04, -.36), "coat", (-.2, 0, 0), rough=.004)
    hoofed(legs, tall, .042, .034, split=True)
    hy, hz = tall + deep + .27, -.76
    neck.tube([(0, y - .01, -.38), (0, y + .16, -.58), (0, hy - .04, hz + .07)], [.165, .115, .08], "coat", 8, flat=.78)
    neck.tube([(0, y - .05, -.46), (0, y + .11, -.605), (0, hy - .07, hz + .06)], [.105, .09, .062], "light", 8, flat=.85)
    neck.tube([(0, hy + .02, hz + .1), (0, hy + .015, hz), (0, hy - .035, hz - .14), (0, hy - .08, hz - .265)], [.06, .092, .066, .042], "coat", 8, flat=.86)
    neck.tube([(0, hy - .062, hz - .2), (0, hy - .088, hz - .29)], [.047, .034], "dark", 7)
    eyes(neck, .072, hy + .025, hz - .055, .025)
    m.color("horn", "8F7F64", .7)
    for s in (-1, 1):
        neck.lathe([(.018, 0), (.042, .06), (.03, .12), (0, .17)], (s * .06, hy + .045, hz + .05), "coat", 5, (.25, 0, -s * 1.15), squash=.4)
        base, fork, bend, tip = (s * .035, hy + .075, hz + .02), (s * .12, hy + .24, hz + .12), (s * .23, hy + .42, hz + .13), (s * .2, hy + .6, hz + .02)
        neck.tube([base, fork, bend, tip], [.02, .017, .013, 0], "horn", 5)
        neck.tube([(s * .06, hy + .12, hz + .045), (s * .1, hy + .17, hz - .06), (s * .1, hy + .25, hz - .12)], [.014, .011, 0], "horn", 4)
        neck.tube([(s * .17, hy + .33, hz + .13), (s * .22, hy + .4, hz + .03), (s * .21, hy + .48, hz - .02)], [.013, .01, 0], "horn", 4)
        neck.tube([bend, (s * .31, hy + .5, hz + .16), (s * .33, hy + .6, hz + .12)], [.012, .009, 0], "horn", 4)


@model
def chr_hare(m):
    """Drawn at twice its size; the fighter's scale halves it."""
    tall, long, wide = .22, .5, .24
    root, legs, neck = quadruped(m, tall, long, wide, .24, "7A6A54", "4A3F33", "B5A88F")
    root.tube([(0, .3, .33), (0, .33, .2), (0, .335, .04), (0, .3, -.14), (0, .31, -.26)], [.06, .155, .16, .12, .07], "coat", 9, flat=.86, rough=.005)
    root.tube([(0, .25, .2), (0, .25, 0), (0, .25, -.18)], [.08, .1, .07], "light", 7)
    root.ball((.12, .12, .12), (0, .34, .34), "light", rough=.01)
    for leg, x, z, back in legs:
        s = 1 if x > 0 else -1
        if back:
            # Folded spring of a hind leg on a long flat foot.
            leg.ball((.12, .25, .27), (x + s * .025, .25, z - .03), "coat", (-.35, 0, 0), rough=.004)
            leg.tube([(x + s * .03, .23, z + .03), (x + s * .03, .12, z + .08), (x + s * .03, .035, z + .1)], [.07, .05, .034], "coat", 6)
            leg.tube([(x + s * .03, .035, z + .12), (x + s * .03, .035, z - .03), (x + s * .03, .022, z - .14)], [.032, .036, .02], "light", 6)
        else:
            leg.tube([(x * .8, .27, z), (x * .75, .13, z - .01), (x * .75, .04, z)], [.05, .032, .025], "coat", 6)
            leg.tube([(x * .75, .03, z + .02), (x * .75, .02, z - .06)], [.028, .02], "light", 6)
    neck.tube([(0, .31, -.12), (0, .37, -.24), (0, .44, -.33)], [.11, .1, .07], "coat", 9)
    neck.ball((.15, .165, .21), (0, .47, -.35), "coat", (-.25, 0, 0), detail=2)
    neck.ball((.1, .085, .09), (0, .43, -.435), "light")
    neck.ball((.028, .02, .02), (0, .45, -.474), "charcoal")
    eyes(neck, .068, .495, -.385, .03)
    for s in (-1, 1):
        neck.lathe([(.022, 0), (.045, .13), (.036, .26), (0, .34)], (s * .04, .53, -.3), "coat", 5, (.3, 0, -s * .16), squash=.4)
        neck.lathe([(.012, 0), (.028, .12), (.02, .23), (0, .29)], (s * .04, .54, -.318), "light", 5, (.3, 0, -s * .16), squash=.3)
        neck.lathe([(.034, 0), (.03, .03), (0, .1)], (s * .078, .765, -.228), "charcoal", 5, (.3, 0, -s * .16), squash=.5)


@model
def chr_boar(m):
    tall, long, wide, deep = .4, 1.0, .44, .46
    root, legs, neck = quadruped(m, tall, long, wide, deep, "3A2F27", "1F1A17", "6B5A48")
    y = tall + deep * .36
    # The weight is in the shoulders; the back falls away to the rump.
    root.tube([(0, y - .02, .54), (0, y - .02, .4), (0, y + .0, .12), (0, y + .05, -.16), (0, y + .08, -.38), (0, y + .04, -.52)],
              [.1, .195, .235, .27, .27, .18], "coat", 9, flat=.88, rough=.014)
    root.tube([(0, y - .13, .34), (0, y - .15, 0), (0, y - .1, -.36)], [.09, .13, .12], "dark", 7)
    for i in range(12):
        z = .4 - i * .083
        lift = .19 + .15 * sin(min(1, i / 9) * pi / 2)
        root.slab([(-.075, -.05), (-.02, .1 + .035 * noise(i)), (.075, -.03)], .035, (.012 * noise(i, 1), y + lift - .02, z), "dark", (0, -pi / 2, .15 * noise(i, 2)))
    root.tube([(0, y + .08, .53), (.03, y + .02, .61), (-.01, y - .1, .64)], [.02, .014, .012], "coat", 5)
    root.ball((.045, .08, .045), (-.012, y - .14, .642), "dark")
    hoofed(legs, tall, .062, .04, split=True)
    hy, hz = tall + deep * .4, -.66
    neck.tube([(0, y + .08, -.38), (0, hy + .08, hz + .02)], [.25, .185], "coat", 8, flat=.88, rough=.01)
    neck.tube([(0, hy + .07, hz + .06), (0, hy + .03, hz - .08), (0, hy - .035, hz - .22), (0, hy - .07, hz - .32)], [.2, .175, .12, .088], "coat", 8, flat=.84, rough=.006)
    neck.tube([(0, hy + .0, hz + .1), (0, hy - .045, hz - .06), (0, hy - .08, hz - .25)], [.16, .14, .08], "coat", 8)
    m.color("snout", "6A4C42", .7)
    neck.cyl(.08, .09, .045, (0, hy - .075, hz - .33), "snout", (pi / 2 - .25, 0, 0), 9, chamfer=.01)
    m.color("eye", "A8642C", .3)
    eyes(neck, .128, hy + .085, hz - .12, .026, "eye")
    for s in (-1, 1):
        neck.ball((.02, .026, .02), (s * .03, hy - .078, hz - .354), "charcoal")
        neck.tube([(s * .06, hy - .1, hz - .21), (s * .125, hy - .1, hz - .25), (s * .15, hy - .03, hz - .27), (s * .13, hy + .055, hz - .25)], [.026, .025, .018, 0], "bone", 6)
        neck.tube([(s * .07, hy - .06, hz - .19), (s * .125, hy - .045, hz - .21), (s * .13, hy + .01, hz - .2)], [.018, .015, 0], "bone", 5)
        neck.lathe([(.05, 0), (.055, .06), (0, .17)], (s * .1, hy + .17, hz + .03), "coat", 5, (.1, 0, -s * .55), squash=.4)


@model
def chr_wolf(m):
    tall, long, wide, deep = .5, .98, .28, .34
    root, legs, neck = quadruped(m, tall, long, wide, deep, "50535A", "2B2D32", "8E8B84")
    y = tall + deep * .4
    root.tube([(0, y, .52), (0, y + .0, .38), (0, y + .015, .14), (0, y - .015, -.16), (0, y - .005, -.38), (0, y + .04, -.52)],
              [.08, .135, .125, .175, .19, .12], "coat", 9, flat=.8, rough=.008)
    root.tube([(0, y - .08, -.02), (0, y - .115, -.3), (0, y - .06, -.51)], [.07, .125, .11], "light", 7, flat=.85, rough=.008)
    # Dark saddle of long guard hair, laid backwards.
    for i in range(9):
        z = -.44 + i * .1
        root.shard(.17 - .006 * i, .055, (.03 * noise(i), y + .125 - .002 * i, z - .05), "dark", (1.32, 0, .3 * noise(i, 1)), 4)
    root.tube([(0, y + .04, .5), (0, y - .02, .63), (.02, y - .15, .74), (0, y - .3, .79)], [.04, .07, .075, 0], "coat", 7, rough=.01)
    root.tube([(.016, y - .2, .745), (0, y - .38, .8)], [.06, 0], "dark", 6)
    for leg, x, z, back in legs:
        if back:
            leg.ball((.13, .3, .24), (x, tall + .0, z - .02), "coat", (.25, 0, 0), rough=.005)
            leg.tube([(x, tall * .85, z - .02), (x, tall * .55, z - .03), (x, tall * .38, z + .08)], [.075, .055, .036], "coat", 7)
            leg.tube([(x, tall * .4, z + .08), (x, .05, z + .03)], [.034, .028], "light", 6)
        else:
            leg.tube([(x, tall + .12, z), (x, tall * .72, z + .02), (x, tall * .42, z)], [.085, .06, .038], "coat", 7)
            leg.tube([(x, tall * .44, z), (x, .05, z + .015)], [.036, .03], "light", 6)
        leg.box((.075, .05, .12), (x, .025, z - .01), "light", top=(.8, .7), bevel=.012)
        for k in (-1, 0, 1):
            leg.rod((x + k * .023, .02, z - .06), (x + k * .025, .006, z - .09), .008, "charcoal", 0, 4)
    hy, hz = tall + deep * .95, -.72
    neck.tube([(0, y + .03, -.38), (0, y + .1, -.54), (0, hy, hz + .06)], [.17, .15, .1], "coat", 8, flat=.86, rough=.01)
    # Ruff: thick fur that ends in a ragged edge behind the head.
    neck.tube([(0, y + .0, -.22), (0, y + .03, -.36), (0, y + .08, -.5), (0, hy - .07, hz + .13), (0, hy - .02, hz + .06)], [.12, .19, .2, .165, .12], "coat", 11, flat=.84, rough=.022)
    neck.tube([(0, y - .03, -.42), (0, y + .02, -.56), (0, hy - .09, hz + .08)], [.13, .15, .1], "light", 9, flat=.8, rough=.016)
    for i in range(5):
        neck.shard(.2, .055, (.02 * noise(i), hy + .02 - .05 * i, hz + .06 + .085 * i), "dark", (1.25, 0, .2 * noise(i, 1)), 4)
    neck.ball((.2, .19, .21), (0, hy + .02, hz), "coat", rough=.006)
    neck.tube([(0, hy + .015, hz - .05), (0, hy - .015, hz - .15), (0, hy - .025, hz - .235)], [.082, .06, .044], "coat", 7)
    neck.tube([(0, hy - .045, hz - .02), (0, hy - .06, hz - .14), (0, hy - .062, hz - .205)], [.064, .045, .028], "light", 6)
    neck.ball((.04, .032, .035), (0, hy - .01, hz - .25), "charcoal")
    m.color("eye", "D8A43C", .3)
    eyes(neck, .062, hy + .048, hz - .085, .02, "eye")
    for s in (-1, 1):
        neck.lathe([(.045, 0), (.04, .05), (0, .135)], (s * .066, hy + .085, hz + .02), "coat", 4, (.08, 0, -s * .2), squash=.5)
        neck.lathe([(.026, 0), (.022, .04), (0, .095)], (s * .066, hy + .09, hz + .006), "charcoal", 4, (.08, 0, -s * .2), squash=.4)
        neck.ball((.07, .13, .13), (s * .075, hy - .035, hz + .02), "light", rough=.006)
        for z in (-.16, -.21):
            neck.lathe([(.008, 0), (0, .03)], (s * .032, hy - .045, hz + z), "bone", 4, (pi, 0, 0))


if __name__ == "__main__":
    main()
