"""Player buildings and siege engines (B15, 9.51-9.65, B17 wagon). Building pieces: pivot at Piece.place_of, width X,
thickness Z, nothing sticks out of the rule box. Engines: pivot on the ground, front -Z."""
from math import cos, pi, sin, tau

from kit import main, model, noise


def bricks(n, wide, tall, thick, low, rows, cols, light="stone_light", dark="stone", sides=(-1, 1)):
    """Staggered blocks on both faces of a dark core."""
    n.box((wide, tall, thick * .8), (0, low + tall / 2, 0), "stone_dark")
    h = tall / rows
    for side in sides:
        for r in range(rows):
            cuts = [-wide / 2] + [-wide / 2 + wide * (i + (.5 if r % 2 else 0)) / cols for i in range(0 if r % 2 else 1, cols)] + [wide / 2]
            for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
                n.box((b - a - .025, h - .025, thick * .12), ((a + b) / 2, low + h * (r + .5), side * thick * .44),
                      light if noise(i, r, side) > .25 else dark, top=(.985, 1))


def rivets(n, spots, z, size=.05):
    for x, y in spots:
        for s in (-1, 1):
            n.box((size, size, .02), (x, y, s * z), "iron")


@model
def prop_build_foundation_wood(m):
    n = m.node()
    n.box((2.9, .9, 2.9), (0, -.75, 0), "earth")
    for i in range(6):
        n.box((3.0, .14, .485), (0, -.07, -1.25 + i * .5), "wood" if i % 2 else "wood_light")
    for x in (-1.41, 0, 1.41):
        for z in (-1.41, 0, 1.41):
            if x or z:
                n.cyl(.09, .09, 1.06, (x, -.67, z), "wood_dark", sides=6)
    for s in (-1, 1):
        n.box((3, .16, .1), (0, -.24, s * 1.44), "wood_dark")
        n.box((.1, .16, 3), (s * 1.44, -.24, 0), "wood_dark")


def slab_floor(n, count, y, thick, mats):
    each = 3.0 / count
    for ix in range(count):
        for iz in range(count):
            n.box((each - .03, thick, each - .03), (-1.5 + each * (ix + .5), y - thick / 2, -1.5 + each * (iz + .5)),
                  mats[0 if noise(ix, iz) > -.2 else 1], top=(.975, .975))


@model
def prop_build_foundation_stone(m):
    n = m.node()
    n.box((2.98, 1.1, 2.98), (0, -.65, 0), "stone_dark")
    slab_floor(n, 3, 0, .12, ["stone", "stone_light"])
    for k in range(4):
        c, s = round(cos(k * tau / 4)), round(sin(k * tau / 4))
        for r in range(3):
            for i in range(3):
                x = -1 + i + (.11 if r % 2 else .04)
                n.box((.9, .3, .06), (c * (x - .075) * 1.04 + s * 1.47, -.3 - r * .34, -s * (x - .075) * 1.04 + c * 1.47),
                      "stone" if noise(i, r, k) > 0 else "stone_light", (0, k * tau / 4, 0), top=(.97, 1))


@model
def prop_build_foundation_metal(m):
    n = m.node()
    n.box((2.96, 1.1, 2.96), (0, -.65, 0), "stone_dark")
    slab_floor(n, 2, 0, .1, ["iron", "iron_dark"])
    for s in (-1, 1):
        n.box((3, .2, .06), (0, -.12, s * 1.47), "iron_dark")
        n.box((.06, .2, 3), (s * 1.47, -.12, 0), "iron_dark")
        for i in range(5):
            for t in (-1, 1):
                n.cyl(.035, .03, .02, (-1.2 + i * .6, -.0, s * (.08 if t > 0 else 1.38)), "iron", sides=6)


@model
def prop_build_wall_wood(m):
    n = m.node()
    n.box((2.96, 2.5, .1), (0, 1.3, 0), "wood_dark")
    for i in range(8):
        x = -1.3125 + i * .375
        n.box((.355, 2.56, .2), (x, 1.3, 0), "wood" if noise(i, 1) > -.1 else "wood_light", top=(.98, 1))
    for y in (.35, 2.2):
        for s in (-1, 1):
            n.box((3.0, .2, .05), (0, y, s * .125), "wood_dark")
    for x in (-1.42, 1.42):
        n.box((.16, 2.6, .3), (x, 1.3, 0), "wood_dark")
    rivets(n, [(-1.3125 + i * .375, y) for i in range(8) for y in (.35, 2.2)], .148, .035)


@model
def prop_build_wall_stone(m):
    n = m.node()
    bricks(n, 3, 2.42, .3, 0, 6, 4)
    n.box((3, .18, .3), (0, 2.51, 0), "stone")


@model
def prop_build_wall_metal(m):
    n = m.node()
    n.box((2.98, 2.56, .16), (0, 1.3, 0), "iron_dark")
    for s in (-1, 1):
        for i in range(3):
            for k in range(2):
                n.box((.94, 1.2, .05), (-1 + i, .67 + k * 1.26, s * .1), "iron", top=(1, 1), bevel=.015)
    for x in (-1.45, -.5, .5, 1.45):
        n.box((.1, 2.6, .3), (x, 1.3, 0), "iron_dark")
    for y in (.05, 2.55):
        n.box((3, .1, .3), (0, y, 0), "iron_dark")


def door(m, plank, light, band):
    """Two leaves hung on the ends of the slot; the code swings them for the open gate."""
    root = m.node("Gate")
    for s, name in ((-1, "Leaf_L"), (1, "Leaf_R")):
        n = m.node(name, root, (s * 1.44, 0, 0))
        for i in range(3):
            n.box((.485, 2.54, .13), (s * (.25 + i * .5), 1.3, 0), plank if i % 2 else light)
        for f in (-1, 1):
            for y in (.42, 1.3, 2.18):
                n.box((1.48, .16, .045), (s * .75, y, f * .088), band)
            n.box((.05, 2.5, .03), (s * .035, 1.3, f * .085), band)
            n.box((.05, .22, .05), (s * .22, 1.0, f * .1), "iron_dark")
        rivets(n, [(s * (.25 + i * .5), y) for i in range(3) for y in (.42, 2.18)], .11, .05)


@model
def prop_build_gate_wood(m):
    door(m, "wood", "wood_light", "iron_dark")


@model
def prop_build_gate_stone(m):
    door(m, "wood_dark", "wood", "stone_dark")


@model
def prop_build_gate_metal(m):
    door(m, "iron", "iron", "iron_dark")


@model
def prop_build_floor_wood(m):
    n = m.node()
    for i in range(6):
        n.box((3.0, .08, .485), (0, -.04, -1.25 + i * .5), "wood_light" if i % 2 else "wood")
    for i in range(4):
        n.box((.14, .12, 3.0), (-1.4 + i * .933, -.14, 0), "wood_dark")


@model
def prop_build_floor_stone(m):
    n = m.node()
    n.box((3, .1, 3), (0, -.15, 0), "stone_dark")
    slab_floor(n, 3, 0, .11, ["stone", "stone_light"])


@model
def prop_build_floor_metal(m):
    n = m.node()
    n.box((2.98, .1, 2.98), (0, -.11, 0), "iron_dark")
    slab_floor(n, 3, 0, .07, ["iron", "iron_dark"])
    for i in range(4):
        n.box((.1, .06, 3), (-1.4 + i * .933, -.17, 0), "iron_dark")


def stair(m, tread, side, core):
    n = m.node()
    for i in range(10):
        z, h = 1.5 - .3 * (i + .5), .28 * (i + 1)
        n.box((1.6, .07, .3), (0, h - .035, z), tread)
        n.box((1.44, h - .07, .28), (0, (h - .07) / 2, z), core if i % 2 else side)
        for s in (-1, 1):
            n.box((.07, h - .07, .1), (s * .75, (h - .07) / 2, z), side)


@model
def prop_build_stair_wood(m):
    stair(m, "wood_light", "wood", "wood_dark")


@model
def prop_build_stair_stone(m):
    stair(m, "stone_light", "stone", "stone_dark")


@model
def prop_build_stair_metal(m):
    stair(m, "iron", "iron_dark", "stone_dark")


@model
def prop_build_pillar_wood(m):
    n = m.node()
    n.box((.32, 2.5, .32), (0, 1.3, 0), "wood", bevel=.03)
    for y in (.09, 2.51):
        n.box((.45, .18, .45), (0, y, 0), "wood_dark", bevel=.02)
    for y in (.5, 2.1):
        n.box((.35, .07, .35), (0, y, 0), "iron_dark")


@model
def prop_build_pillar_stone(m):
    n = m.node()
    for i in range(5):
        n.box((.38, .44, .38), (0, .4 + i * .455, 0), "stone" if i % 2 else "stone_light", bevel=.025, rough=.006)
    for y in (.09, 2.51):
        n.box((.45, .18, .45), (0, y, 0), "stone_dark", bevel=.025)


@model
def prop_build_pillar_metal(m):
    n = m.node()
    n.box((.12, 2.5, .36), (0, 1.3, 0), "iron")
    for s in (-1, 1):
        n.box((.36, 2.5, .07), (0, 1.3, s * .16), "iron")
    for y in (.06, 2.54):
        n.box((.45, .12, .45), (0, y, 0), "iron_dark", bevel=.015)
    rivets(n, [(x, y) for x in (-.13, .13) for y in (.4, 1.3, 2.2)], .2)


@model
def prop_build_plate(m):
    n = m.node()
    for s in (-1, 1):
        n.box((2.4, 1.8, .05), (0, 1.3, s * .185), "iron", bevel=.015)
        for x in (-1.12, 0, 1.12):
            n.box((.14, 1.8, .03), (x, 1.3, s * .215), "iron_dark")
        for y in (.48, 2.12):
            n.box((2.4, .14, .03), (0, y, s * .215), "iron_dark")
    for x in (-1.16, 1.16):
        for y in (.6, 2.0):
            n.box((.07, .12, .4), (x, y, 0), "iron_dark")
    rivets(n, [(x, y) for x in (-1.12, 0, 1.12) for y in (.48, 1.3, 2.12)], .222, .06)


@model
def prop_build_chest(m):
    n = m.node()
    n.box((1.06, .44, .66), (0, .24, 0), "wood", bevel=.015)
    curve = [(-.33, 0), (-.33, .06), (-.22, .18), (0, .22), (.22, .18), (.33, .06), (.33, 0)]
    n.slab(curve, 1.06, (0, .47, 0), "wood_light", (0, pi / 2, 0))
    for x in (-.38, .38):
        n.box((.1, .46, .7), (x, .24, 0), "iron_dark")
        n.slab([(a * 1.05, b * 1.05) for a, b in curve], .1, (x, .465, 0), "iron_dark", (0, pi / 2, 0))
    n.box((1.1, .06, .7), (0, .03, 0), "wood_dark")
    n.box((.2, .2, .05), (0, .44, -.335), "iron", bevel=.012)
    n.box((.04, .07, .02), (0, .42, -.355), "charcoal")


@model
def prop_build_banner(m):
    n = m.node()
    m.color("cloth", "7A2420", .9)
    n.box((.2, .22, .2), (0, .11, 0), "stone_dark", bevel=.03)
    n.cyl(.05, .04, 2.7, (0, 1.45, 0), "wood_dark", sides=7)
    n.lathe([(.05, 0), (.075, .06), (0, .24)], (0, 2.76, 0), "gold", 6)
    n.rod((-.05, 2.72, 0), (1.05, 2.72, 0), .028, "wood_dark")
    rows = []
    for i in range(6):
        y = 2.7 - i * .24
        rows.append([(.06 + .235 * k, y - (.18 if i == 5 and k in (1, 3) else 0), .035 * sin(k * 1.7 + i * .8) * (i / 5)) for k in range(5)])
    n.sheet(rows, "cloth", .015)
    n.slab([(0, -.17), (.13, 0), (0, .17), (-.13, 0)], .05, (.53, 2.15, 0), "bone")


@model
def prop_build_workshop(m):
    n = m.node()
    for x in (-.78, .78):
        for z in (-.34, .34):
            n.box((.12, .84, .12), (x, .42, z), "wood_dark", bevel=.01)
    n.box((1.5, .06, .6), (0, .22, 0), "wood")
    n.box((1.8, .12, .9), (0, .9, 0), "wood_light", bevel=.02)
    n.box((1.6, .12, .06), (0, .78, -.36), "wood_dark")
    n.box((.26, .12, .2), (.5, 1.02, -.15), "iron_dark", bevel=.015)
    n.box((.4, .1, .14), (.5, 1.13, -.15), "iron", bevel=.02)
    n.lathe([(.07, 0), (0, .16)], (.3, 1.13, -.15), "iron", 6, (0, 0, pi / 2))
    n.rod((-.5, 1.0, .1), (-.15, .99, -.05), .02, "wood_dark")
    n.box((.13, .08, .07), (-.13, 1.0, -.06), "steel", (0, .4, 0))
    n.box((.45, .02, .1), (-.35, .975, .28), "steel", (0, .15, 0))
    for i in range(3):
        n.box((.7, .07, .12), (-.2, .29 + .07 * (i // 2), -.15 + .14 * (i % 2)), "wood_light", (0, .06 * noise(i), 0))
    n.box((.3, .26, .3), (.5, .38, 0), "hide", bevel=.03)


def heap(m, mats, long, steel=False):
    n = m.node()
    for i in range(13):
        a, r = i * 2.4, .22 * i ** .5
        y = max(.1, .5 - .11 * i ** .9 * .6)
        size = (.5 + .15 * noise(i), .24, .3) if not long else (1.2 + .3 * noise(i), .12 + .05 * abs(noise(i, 2)), .17)
        if steel:
            size = (.8 + .2 * noise(i), .07, .5)
        n.box(size, (r * 1.15 * cos(a), y, r * .85 * sin(a)), mats[i % len(mats)],
              (.45 * noise(i, 4), a, .4 * noise(i, 5)), top=(.9, .85) if not long else (1, 1), rough=.03 if not steel else .015)
    for i in range(9):
        a = i * .7
        n.ball((.2, .13, .17), (.95 * cos(a), .04, .7 * sin(a)), mats[-1], (0, a, 0), rough=.03)


@model
def prop_rubble_wood(m):
    heap(m, ["wood", "wood_light", "wood_dark"], True)


@model
def prop_rubble_stone(m):
    heap(m, ["stone", "stone_light", "stone_dark"], False)


@model
def prop_rubble_metal(m):
    heap(m, ["iron", "rust", "iron_dark"], False, True)


def wheel(m, name, parent, at, r=.38, thick=.12):
    """Node turns around its own X axis."""
    w = m.node(name, parent, at)
    ring = [(r * .8, -thick / 2), (r, -thick / 2), (r, thick / 2), (r * .8, thick / 2), (r * .8, -thick / 2)]
    verts, faces, sides = [], [], 12
    for i in range(sides):
        a = i * tau / sides
        verts += [(y, rr * cos(a), rr * sin(a)) for rr, y in ring[:4]]
    for i in range(sides):
        j = (i + 1) % sides
        for k in range(4):
            q = (k + 1) % 4
            faces.append([i * 4 + k, i * 4 + q, j * 4 + q, j * 4 + k])
    w.add(verts, faces, "wood_dark", at)
    for i in range(4):
        w.box((thick * .55, r * 1.7, .06), at, "wood", (i * pi / 4, 0, 0))
    w.cyl(.09, .09, thick * 1.5, at, "iron_dark", (0, 0, pi / 2), 8)
    return w


def wheels(m, parent, wide, long, r=.38):
    for i in range(4):
        wheel(m, f"Wheel_{i + 1}", parent, ((wide / 2 - .06) * (-1 if i % 2 else 1), r, (long / 2 - .5) * (-1 if i < 2 else 1)), r)


@model
def prop_ballista(m):
    root = m.node("Mount")
    for s in (-1, 1):
        for z in (-1, 1):
            root.tube([(s * .6, .04, z * .55), (s * .14, .92, z * .1)], [.07, .06], "wood_dark", 4)
        root.box((.12, .1, 1.24), (s * .6, .06, 0), "wood", bevel=.012)
    root.box((1.3, .1, .12), (0, .06, .5), "wood")
    root.box((1.3, .1, .12), (0, .06, -.5), "wood")
    root.cyl(.2, .17, .16, (0, .95, 0), "iron_dark", sides=10)
    root.cyl(.1, .1, .1, (0, 1.05, 0), "iron", sides=8)
    pivot = (0, 1.1, 0)
    arm = m.node("Arm", root, pivot)
    arm.box((.2, .14, 1.9), (0, 1.12, 0), "wood", bevel=.02)
    arm.box((.07, .04, 1.86), (0, 1.2, 0), "wood_dark")
    arm.box((.5, .3, .16), (0, 1.16, -.68), "wood_dark", bevel=.025)
    for s in (-1, 1):
        arm.cyl(.07, .07, .4, (s * .2, 1.18, -.68), "iron_dark", sides=8)
    arm.rod((-.3, 1.12, .8), (.3, 1.12, .8), .035, "iron", sides=6)
    for s in (-1, 1):
        arm.rod((s * .3, .98, .8), (s * .3, 1.26, .8), .022, "wood_light")
    arm.box((.09, .1, .16), (0, 1.24, .55), "iron")
    for s, name in ((-1, "Bow_L"), (1, "Bow_R")):
        bow = m.node(name, arm, (s * .2, 1.18, -.68))
        bow.tube([(s * .2, 1.18, -.68), (s * .6, 1.18, -.6), (s * .95, 1.18, -.36)], [.07, .055, .03], "iron", 6)
        bow.rod((s * .93, 1.19, -.37), (0, 1.22, .5 if False else .1), .009, "bone", sides=3)
    load = m.node("Load", arm, pivot)
    bolt(load, (0, 1.25, -.3), 1.3)


def bolt(n, at, long):
    x, y, z = at
    n.rod((x, y, z + long / 2), (x, y, z - long / 2 + .2), .025, "wood_light", sides=6)
    n.lathe([(.026, 0), (.055, .05), (0, .28)], (x, y, z - long / 2 + .24), "iron", 4, (-pi / 2, 0, 0))
    for i in range(3):
        a = i * tau / 3 + pi / 2
        n.box((.012, .1, .26), (x + .055 * cos(a), y + .055 * sin(a), z + long / 2 - .16), "rust", (0, 0, a - pi / 2))


@model
def prop_siege_bolt(m):
    bolt(m.node(), (0, 0, 0), 1.4)


@model
def prop_siege_stone(m):
    m.node().ball((.5, .46, .5), (0, 0, 0), "stone", detail=2, rough=.03)


@model
def prop_catapult(m):
    root = m.node("Base")
    for s in (-1, 1):
        root.box((.2, .24, 2.3), (s * .75, .2, 0), "wood", bevel=.025)
        for z in (-.95, .95):
            root.box((.34, .1, .3), (s * .75, .05, z), "wood_dark")
    for z in (-.9, .9):
        root.box((1.6, .2, .2), (0, .22, z), "wood_dark", bevel=.02)
    root.cyl(.09, .09, 1.7, (0, .4, .55), "wood_light", (0, 0, pi / 2), 8)
    for s in (-1, 1):
        for k in range(4):
            root.rod((s * .9, .4, .55), (s * .9, .4 + .26 * cos(k * pi / 2), .55 + .26 * sin(k * pi / 2)), .02, "wood_dark", sides=4)
    frame = m.node("Frame", root, (0, 0, 0))
    for s in (-1, 1):
        frame.box((.18, 1.5, .18), (s * .75, 1.02, -.3), "wood_dark", bevel=.02)
        frame.tube([(s * .75, .3, .62), (s * .75, 1.45, -.24)], .065, "wood", 4)
        frame.cyl(.15, .15, .08, (s * .87, .55, -.3), "iron_dark", (0, 0, pi / 2), 9)
    frame.box((1.72, .22, .22), (0, 1.66, -.3), "wood_dark", bevel=.025)
    frame.box((.7, .2, .12), (0, 1.62, -.17), "hide", bevel=.04)
    frame.cyl(.12, .12, 1.36, (0, .55, -.3), "bone", (0, 0, pi / 2), 8)
    pivot = (0, .55, -.3)
    arm = m.node("Arm", root, pivot)
    arm.tube([(0, .55, -.5), (0, .55, .6), (0, .57, 1.55)], [.11, .1, .075], "wood_light", 6)
    for z in (0, .5, 1.0):
        arm.cyl(.115, .11, .08, (0, .55, z), "iron_dark", (pi / 2, 0, 0), 6)
    arm.lathe([(.12, 0), (.28, .08), (.34, .22), (.3, .22), (.22, .11), (0, .08)], (0, .5, 1.68), "iron_dark", 9)
    load = m.node("Load", arm, pivot)
    load.ball((.44, .4, .44), (0, .78, 1.68), "stone", rough=.03)


@model
def prop_ram(m):
    root = m.node("Frame")
    wheels(m, root, 1.6, 3.0)
    for s in (-1, 1):
        root.box((.16, .18, 3.0), (s * .6, .46, 0), "wood", bevel=.02)
        for z in (-1.32, 0, 1.32):
            root.box((.14, 1.2, .14), (s * .6, 1.08, z), "wood_dark", bevel=.015)
        root.tube([(s * .6, .6, -.6), (s * .6, 1.6, -1.25)], .045, "wood", 4)
        root.tube([(s * .6, .6, .6), (s * .6, 1.6, 1.25)], .045, "wood", 4)
        for i in range(5):
            root.box((.82, .07, .6), (s * .4, 1.73, -1.24 + i * .62), "hide" if i % 2 else "leather", (0, 0, -s * .5), rough=.012)
        root.box((.86, .06, .06), (s * .4, 1.78, -1.5), "iron_dark", (0, 0, -s * .5))
        root.box((.86, .06, .06), (s * .4, 1.78, 1.5), "iron_dark", (0, 0, -s * .5))
    for z in (-1.32, 1.32):
        root.box((1.3, .14, .14), (0, .5, z), "wood_dark")
        root.box((1.3, .12, .12), (0, 1.62, z), "wood_dark")
    root.box((.14, .12, 3.1), (0, 1.94, 0), "wood_dark")
    pivot = (0, 1, 0)
    arm = m.node("Arm", root, pivot)
    arm.tube([(0, 1, 1.35), (0, 1, 1.2), (0, 1, -1.35)], [.15, .19, .19], "wood_light", 9)
    for z in (-1.0, -.1, .8):
        arm.cyl(.205, .205, .09, (0, 1, z), "iron_dark", (pi / 2, 0, 0), 9)
    arm.lathe([(.24, 0), (.26, .12), (.24, .34), (.12, .5), (0, .54)], (0, 1, -1.32), "iron", 8, (-pi / 2, 0, 0))
    for s in (-1, 1):
        arm.tube([(s * .1, 1.08, -1.56), (s * .26, 1.18, -1.6), (s * .34, 1.32, -1.75)], [.06, .05, 0], "iron_dark", 5)
        for z in (-1.0, .8):
            arm.rod((s * .16, 1.1, z), (s * .32, 1.68, z), .02, "iron_dark", sides=4)


@model
def prop_ram_part(m):
    root = m.node("Frame")
    wheels(m, root, 1.6, 3.0)
    for s in (-1, 1):
        root.box((.16, .18, 3.0), (s * .6, .46, 0), "wood", bevel=.02)
    for z in (-1.32, 1.32):
        root.box((1.3, .14, .14), (0, .5, z), "wood_dark")
    root.tube([(.1, .72, 1.2), (.1, .72, -1.2)], .16, "wood_light", 9)
    for i in range(3):
        root.box((.12, .1, 1.6), (-.32 + .02 * i, .6 + .1 * i, -.1), "wood_dark", (0, .06 * noise(i), 0))


TOWER = (2.2, 3.0, 4.2)
DECK = 1.2


@model
def prop_siege_tower(m):
    root = m.node("Frame")
    w, h, d = TOWER
    wheels(m, root, w + .1, d, .42)
    front = -d / 2
    for i in range(4):
        root.box((w - .06, .09, .28), (0, h - .045, front + .16 + i * .295), "wood_light" if i % 2 else "wood")
    run = (d - DECK) / 11
    for i in range(11):
        y = h * (i + 1) / 11
        z = d / 2 - run * (i + .5)
        root.box((w - .2, .07, run + .06), (0, y - .035, z), "wood_light" if i % 2 else "wood")
        root.box((w - .3, .05, .04), (0, y - .15, z - run / 2), "wood_dark")
    for s in (-1, 1):
        x = s * (w / 2 - .07)
        for z in (front + .08, front + DECK - .08):
            root.box((.15, h - .1, .15), (x, h / 2, z), "wood_dark", bevel=.015)
        root.tube([(x, .3, d / 2 - .05), (x, h - .12, front + DECK - .1)], .08, "wood_dark", 4)
        root.box((.14, .16, d - .1), (x, .42, 0), "wood_dark")
        root.box((.1, 1.3, .1), (x, .95, .9), "wood_dark")
        for i in range(5):
            root.box((.06, .46, DECK - .2), (s * (w / 2 - .03), .75 + i * .48, front + DECK / 2), "wood" if i % 2 else "hide")
    for i in range(5):
        root.box((w - .16, .46, .06), (0, .75 + i * .48, front + .03), "hide" if i % 2 else "wood", rough=.008)
    for s in (-1, 1):
        for i in range(3):
            root.box((.03, .1, .02), (s * .7, 1.0 + i * .7, front - .01), "iron_dark")
    root.slab([(-.3, .5), (.3, .5), (.3, -.1), (0, -.45), (-.3, -.1)], .02, (0, 1.75, front - .01), "red")


@model
def prop_tower_part(m):
    """Half-built tower: the chassis and up to three stacks, shown one by one."""
    root = m.node("Frame")
    w, h, d = TOWER
    wheels(m, root, w + .1, d, .42)
    for s in (-1, 1):
        root.box((.14, .16, d - .1), (s * (w / 2 - .07), .42, 0), "wood_dark")
    for z in (-1.8, 0, 1.8):
        root.box((w - .1, .14, .16), (0, .42, z), "wood_dark")
    for k in range(3):
        stack = m.node(f"Stack_{k + 1}", root, (0, 0, 0))
        for i in range(4):
            stack.box((w - .5 - .1 * k, .09, .24), (0, .56 + .1 * k, -1.4 + k * 1.3 + i * .26 - .4), "wood_light" if (i + k) % 2 else "wood",
                      (0, .03 * noise(i, k), 0))


@model
def prop_wagon(m):
    """The cart alone: pivot on the ground in the middle of its bed, the animal stands in front."""
    root = m.node("Cart")
    wheels(m, root, 1.76, 2.7)
    for i in range(5):
        root.box((.27, .07, 2.7), (-.56 + i * .28, .66, 0), "wood" if i % 2 else "wood_light")
    for z in (-.85, .85):
        root.box((1.5, .1, .1), (0, .56, z), "wood_dark")
        root.rod((-.8, .4, z), (.8, .4, z), .035, "iron_dark")
    for s in (-1, 1):
        for k in range(2):
            root.box((.06, .19, 2.7), (s * .71, .8 + k * .21, 0), "wood" if k else "wood_dark")
        for z in (-1.25, 0, 1.25):
            root.box((.08, .52, .1), (s * .755, .88, z), "wood_dark")
        root.tube([(s * .4, .62, -1.3), (s * .42, .74, -2.2), (s * .4, .8, -3.1)], [.05, .045, .035], "wood_dark", 5)
    root.box((1.42, .4, .06), (0, .88, 1.33), "wood")
    root.box((1.42, .3, .06), (0, .84, -1.33), "wood")
    rows = []
    for i in range(6):
        z = -1.2 + i * .48
        sag = .05 * (i % 2)
        rows.append([(.74 * cos(pi * (1 - k / 6)) * (1.02), .98 + (.78 - sag) * sin(pi * k / 6), z) for k in range(7)])
    root.sheet(rows, "canvas", .03)
    for z in (-1.2, 0, 1.2):
        points = [(.72 * cos(pi * (1 - k / 6)), .96 + .74 * sin(pi * k / 6), z) for k in range(7)]
        root.tube(points, .022, "wood_dark", 4)
    root.box((.5, .4, .5), (-.3, .9, .9), "wood_light", (0, .2, 0), bevel=.02)
    root.ball((.5, .5, .42), (.32, .92, .85), "hide", rough=.03)


@model
def prop_barricade(m):
    n = m.node()
    for i in range(3):
        x = (i - 1) * .27
        n.tube([(x, 0, .22), (x * 1.08, .9, .02), (x * 1.15, 1.32, -.08), (x * 1.18, 1.52, -.13)], [.075, .07, .06, 0], "wood" if i % 2 else "wood_light", 6)
    for y, z in ((.45, .2), (1.0, .08)):
        n.box((.86, .13, .07), (0, y, z), "wood_dark", (-.2, 0, .05 if y < .6 else -.06), bevel=.012)
    for i in range(3):
        for y, z in ((.45, .2), (1.0, .08)):
            n.cyl(.095, .095, .07, ((i - 1) * .285, y, z - .05), "hide", sides=6)
    for s in (-1, 1):
        n.tube([(s * .3, .5, .1), (s * .32, .02, -.14)], .045, "wood_dark", 5)


@model
def prop_rope_hook(m):
    """Grapnel: the rope ties to the ring at the origin."""
    n = m.node()
    n.cyl(.03, .03, .22, (0, .02, -.02), "iron", (pi / 2, 0, 0), 6)
    for a in (-1, 0, 1):
        c, s = cos(a * 1.2), sin(a * 1.2)
        n.tube([(0, .02, -.1), (s * .14, .05, -.12 - c * .14), (s * .25, .02, -.14 - c * .2), (s * .27, -.08, -.14 - c * .2)], [.026, .024, .02, 0], "iron", 5)
    n.lathe([(.045, 0), (.045, .03)], (0, .02, .09), "iron_dark", 8, (pi / 2, 0, 0))


@model
def prop_bridge(m):
    """Folding bridge laid towards -Z; pivot at its near end, 0.3 m inside."""
    n = m.node()
    for s in (-1, 1):
        for z in (-.75, -3.0, -5.25):
            n.box((.12, .18, 2.22 if z == -3.0 else 2.1), (s * .62, -.07, z), "wood_dark", bevel=.012)
        for z in (-1.87, -4.12):
            n.box((.17, .22, .3), (s * .62, -.07, z), "iron_dark", bevel=.01)
        n.tube([(s * .66, .08, .2), (s * .66, .08, -6.2)], .022, "hide", 5)
    for i in range(16):
        n.box((1.4, .055, .34), (.015 * noise(i), .03, .1 - i * .4), "wood_light" if noise(i, 3) > .1 else "wood", (0, .02 * noise(i, 1), 0))


@model
def prop_cairn(m):
    n = m.node()
    y = 0
    for i, (w, h) in enumerate(((.44, .16), (.36, .14), (.27, .13), (.17, .13))):
        n.ball((w, h * 1.25, w * .85), (.02 * noise(i), y + h / 2, .02 * noise(i, 2)), "stone" if i % 2 else "stone_light", (0, i * 1.3, 0), rough=.012)
        y += h
    for x, z in ((0, -.4), (0, -.6), (0, -.8), (-.14, -.66), (.14, -.66)):
        n.ball((.14, .09, .14), (x, .035, z), "stone_light", (0, z * 9, 0), rough=.01)


if __name__ == "__main__":
    main()
