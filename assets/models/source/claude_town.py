"""Town, border, tower and room fittings (B2, B7, B12, B14, B17, B18). Workplaces: pivot in the middle of the
collision box, front -Z, visible part starts at the box bottom."""
from math import cos, pi, sin, tau

from kit import main, model, noise


def planks(node, count, width, height, thick, at, mats, along="x", gap=.012):
    """Upright boards side by side, each a little off."""
    each = width / count
    for i in range(count):
        off = -width / 2 + each * (i + .5)
        tall = height * (1 + .02 * noise(i, count))
        size = (each - gap, tall, thick) if along == "x" else (thick, tall, each - gap)
        x, y, z = at
        spot = (x + off, y + (tall - height) / 2, z) if along == "x" else (x, y + (tall - height) / 2, z + off)
        node.box(size, spot, mats[i % len(mats)])


def lantern(node, at):
    x, y, z = at
    node.box((.13, .03, .13), (x, y - .1, z), "iron_dark")
    node.box((.09, .16, .09), at, "amber")
    for sx in (-1, 1):
        for sz in (-1, 1):
            node.box((.018, .2, .018), (x + .055 * sx, y, z + .055 * sz), "iron_dark")
    node.box((.17, .06, .17), (x, y + .12, z), "iron_dark", top=(.3, .3))


@model
def prop_border_post(m):
    n = m.node()
    n.box((.45, .55, .45), (0, -1.225, 0), "stone_dark", bevel=.04, rough=.015)
    n.box((.34, 2.1, .34), (0, .02, 0), "stone", bevel=.04, top=(.8, .8), rough=.012)
    n.box((.45, .14, .45), (0, 1.12, 0), "stone_dark", bevel=.03)
    n.box((.36, .31, .36), (0, 1.345, 0), "stone", bevel=.03, top=(.25, .25))
    for i in range(4):
        n.box((.18, .56, .03), (.175 * sin(i * tau / 4), .72, .175 * cos(i * tau / 4)), "stone_dark", (0, i * tau / 4, 0))


@model
def prop_tower(m):
    n = m.node()
    n.lathe([(2.55, -4.5), (2.5, -3.6), (2.28, -3.2), (2.1, 2.9), (2.35, 3.3), (2.5, 3.5), (2.5, 4.35), (2.05, 4.35),
             (2.05, 4.0)], (0, 0, 0), "stone", 12, rough=.05)
    for level in range(6):
        for i in range(12):
            if noise(level, i) > -.1:
                a, y = (i + .5 * (level % 2)) * tau / 12, -2.7 + level * 1.0
                r = 2.27 - (y + 3.2) * .03
                n.box((.75, .34, .2), (r * .97 * sin(a), y, r * .97 * cos(a)),
                      "stone_dark" if noise(i, level, 3) > 0 else "stone_light", (0, a, 0), top=(.94, .9), rough=.02)
    for i in range(8):
        a = i * tau / 8
        n.box((.95, .62, .42), (2.28 * sin(a), 4.62, 2.28 * cos(a)), "stone_dark", (0, a, 0), bevel=.05, rough=.02)
    for i in range(4):
        a = i * tau / 4 + .4
        n.box((.34, 1.0, .2), (2.14 * sin(a), .6, 2.14 * cos(a)), "charcoal", (0, a, 0))
        n.box((.62, .18, .3), (2.18 * sin(a), 1.2, 2.18 * cos(a)), "stone_dark", (0, a, 0), bevel=.03)
        n.box((.7, 1.7, .06), (2.4 * sin(a + .78), 2.4, 2.4 * cos(a + .78)), "rust", (0, a + .78, 0), top=(1, 1))
    n.lathe([(.35, 4.0), (.55, 4.65), (.62, 4.75), (.5, 4.75), (0, 4.6)], (0, 0, 0), "iron_dark", 8)
    n.lathe([(.45, 4.68), (.3, 5.05), (0, 5.45)], (0, 0, 0), "glow", 6)
    m.color("glow", "E08A3C", .6)


def gate(m, wide, tall, deep, trim, light):
    n = m.node()
    low, side = -tall / 2, wide / 2
    for s in (-1, 1):
        n.box((.5, .3, deep + .14), (s * (side - .2), low + .15, 0), "stone_dark", bevel=.03)
        for i in range(4):
            h = (tall - 1.0) / 4
            n.box((.4, h - .02, deep), (s * (side - .18), low + .3 + h * (i + .5), 0),
                  "stone" if i % 2 else "stone_dark", bevel=.035, rough=.015)
            n.box((.1, .22, deep + .04), (s * (side - .18), low + .32 + h * (i + .5), 0), trim)
    top = low + tall - .7
    points = [(cos(pi * (1 - i / 6)), sin(pi * i / 6)) for i in range(7)]
    for a, b in zip(points, points[1:]):
        r0, r1 = side - .38, side + .06
        n.slab([(a[0] * r0, a[1] * .32), (b[0] * r0, b[1] * .32), (b[0] * r1, b[1] * .66), (a[0] * r1, a[1] * .66)],
               deep, (0, top, 0), "stone", rough=.01)
    n.box((.3, .42, deep + .12), (0, top + .5, 0), "stone_dark", bevel=.04, top=(1.25, 1))
    n.shard(.34, .1, (0, top + .36, -deep / 2 - .08), light)
    veil = [(-side + .36, low + .05), (side - .36, low + .05)] + [(x * (side - .36), top + y * .32) for x, y in points[::-1]]
    n.slab(veil, .05, (0, 0, 0), m.color("veil", m.paint.get(light, ("9F7BD0",))[0], .4))


@model
def prop_essence_gate(m):
    gate(m, 1.8, 3.2, .5, "essence", "glow")


@model
def prop_domain_door(m):
    m.color("trim", "7E93A3", .5)
    m.color("glow", "8FA6D0", .4)
    gate(m, 1.8, 3.2, .5, "trim", "glow")


@model
def prop_rift(m):
    m.color("trim", "3F6B58", .5)
    m.color("glow", "4FB98C", .4)
    gate(m, 2.2, 3.6, .6, "trim", "glow")
    n = m.nodes[0]
    for s in (-1, 1):
        for i in range(3):
            n.tube([(s * (.95 + .05 * i), -1.8 + i * .9, -.25), (s * (1.25 + .06 * i), -1.45 + i * .9, -.42),
                    (s * (1.18 + .05 * i), -1.0 + i * .9, -.5)], [.09, .07, 0], "bone", 5)


def strongbox(m, wide, deep, body, band):
    n = m.node()
    low = -.75
    n.box((wide, .1, deep), (0, low + .05, 0), "wood_dark", bevel=.02)
    n.box((wide - .08, .62, deep - .08), (0, low + .41, 0), body, bevel=.02)
    curve = [(-deep / 2, 0), (-deep / 2, .1), (-deep * .36, .26), (-deep * .12, .33), (deep * .12, .33), (deep * .36, .26),
             (deep / 2, .1), (deep / 2, 0)]
    n.slab(curve, wide, (0, low + .74, 0), body, (0, pi / 2, 0), bevel=.012)
    for x in (-wide * .34, wide * .34):
        n.box((.11, .66, deep), (x, low + .4, 0), band, bevel=.012)
        n.slab([(a * 1.05, b + .02 if b else 0) for a, b in curve], .11, (x, low + .74, 0), band, (0, pi / 2, 0))
    for x in (-wide / 2 + .03, wide / 2 - .03):
        for z in (-deep / 2 + .03, deep / 2 - .03):
            n.box((.1, .7, .1), (x, low + .38, z), band, bevel=.015)
    n.box((.26, .3, .07), (0, low + .72, -deep / 2 - .02), band, bevel=.02)
    n.box((.05, .1, .03), (0, low + .68, -deep / 2 - .06), "charcoal")
    return n, low


@model
def prop_vault(m):
    n, low = strongbox(m, 1.6, 1.0, "wood", "iron")
    n.shard(.2, .05, (0, low + .82, -.56), "glow")


@model
def prop_depot(m):
    n, low = strongbox(m, 1.3, .9, "wood_dark", "iron_dark")
    n.box((.6, .5, .5), (.05, low + 1.3, .08), "wood_light", (0, .2, 0), bevel=.02)
    n.box((.62, .08, .52), (.05, low + 1.3, .08), "wood_dark", (0, .2, 0))
    for i in range(3):
        n.cyl(.07, .07, .025, (-.4 + .02 * i, low + 1.09 + .03 * i, -.12), "gold", sides=8)


@model
def prop_carved_stone(m):
    n = m.node()
    n.box((.6, .42, .44), (0, .08, 0), "stone", (.2, 0, .1), bevel=.07, top=(.82, .8), rough=.03)
    for i in range(3):
        n.box((.3 - .08 * i, .035, .03), (-.02, .2 - .09 * i, -.2 + .012 * i), "charcoal", (.2, 0, .1))
    n.box((.05, .25, .03), (.13, .12, -.2), "moss", (.2, 0, .3))
    for i in range(5):
        n.ball((.16, .1, .14), (.36 * cos(i * 1.4), 0, .28 * sin(i * 1.4)), "stone_dark", rough=.02)


@model
def prop_vein_essence(m):
    n = m.node()
    for i in range(6):
        a = i * tau / 6
        n.ball((.36, .24, .32), (.27 * cos(a), .06, .27 * sin(a)), "stone_dark", (0, a, 0), rough=.03)
    n.shard(.95, .13, (0, .02, 0), "glow", (.06, 0, .05), 6)
    for i in range(6):
        a = i * tau / 6 + .4
        n.shard(.62 - .06 * (i % 3), .085, (.17 * cos(a), .03, .17 * sin(a)), "essence" if i % 2 else "glow",
                (.45 * sin(a), a, -.45 * cos(a)), 5)


@model
def prop_board(m):
    n = m.node()
    for s in (-1, 1):
        n.box((.15, 2.3, .15), (s * .92, .05, 0), "wood_dark", bevel=.02, top=(.85, .85))
        n.box((.3, .16, .34), (s * .92, -1.02, 0), "stone_dark", bevel=.04, rough=.015)
    for i in range(4):
        n.box((1.76, .28, .07), (0, -.18 + i * .3, 0), "wood" if i % 2 else "wood_light", (0, 0, .008 * noise(i, 2)))
    for s in (-1, 1):
        n.box((1.2, .05, .5), (s * .53, 1.3, 0), "wood_dark", (0, 0, -s * .32), bevel=.012)
    for i in range(6):
        n.box((.27 + .03 * noise(i), .35 + .04 * noise(i, 5), .012), (-.7 + i * .28, .28 + .28 * noise(i, 1), -.045 - .004 * (i % 2)),
              "paper", (0, 0, .13 * noise(i, 3)))
        n.box((.035, .035, .02), (-.7 + i * .28, .42 + .28 * noise(i, 1), -.055), "rust")
    lantern(n, (0, 1.12, -.2))
    n.rod((0, 1.35, 0), (0, 1.3, -.2), .012, "iron_dark", sides=4)


def desk(n, wide, tall, deep, mats, low):
    planks(n, 6, wide - .1, tall - .1, .06, (0, low + (tall - .1) / 2, -deep / 2 + .06), mats)
    for s in (-1, 1):
        planks(n, 3, deep - .14, tall - .1, .06, (s * (wide / 2 - .07), low + (tall - .1) / 2, .02), mats, "z")
        n.box((.11, tall - .06, .11), (s * (wide / 2 - .055), low + (tall - .06) / 2, -deep / 2 + .055), "wood_dark", bevel=.012)
    n.box((wide + .08, .08, deep + .06), (0, low + tall - .04, 0), "wood_light", bevel=.02)
    n.box((wide - .06, .07, .03), (0, low + .2, -deep / 2 + .02), "wood_dark")


@model
def prop_guard_desk(m):
    n = m.node()
    low = -.6
    desk(n, 1.8, 1.0, .8, ["wood_dark", "wood"], low)
    for s in (-1, 1):
        n.box((.1, 2.9, .1), (s * .95, low + 1.45, .36), "wood_dark", bevel=.015)
        n.cyl(.06, 0, .16, (s * .95, low + 2.97, .36), "iron", sides=4)
        rows = [[(s * .95 + x, low + 2.72 - y * .4 - (.16 if y == 3 and x == 0 else 0), .28 - .03 * sin(y + x * 6)) for x in (-.26, 0, .26)]
                for y in range(4)]
        n.sheet(rows, "blue")
        n.rod((s * .95 - .3, low + 2.74, .28), (s * .95 + .3, low + 2.74, .28), .025, "wood_dark")
    n.box((.32, .04, .36), (-.4, low + 1.03, -.05), "leather", (0, .2, 0))
    n.box((.29, .05, .33), (-.4, low + 1.06, -.05), "paper", (0, .2, 0))
    n.lathe([(.15, 0), (.17, .1), (.12, .22), (0, .27)], (.5, low + 1.0, 0), "iron", 8)
    n.box((.03, .12, .06), (.5, low + 1.1, -.17), "iron_dark")
    lantern(n, (.05, low + 1.12, .22))


@model
def prop_registry_desk(m):
    n = m.node()
    low = -.55
    desk(n, 1.6, .9, .8, ["wood", "wood_dark"], low)
    n.box((.5, .03, .38), (-.15, low + .935, -.08), "leather", (.1, .08, 0))
    for s in (-1, 1):
        n.box((.22, .035, .33), (-.15 + s * .115, low + .97, -.08), "paper", (.1, .08, s * .08))
    n.cyl(.045, .035, .08, (.28, low + .94, -.2), "charcoal", sides=7)
    n.tube([(.28, low + .96, -.2), (.33, low + 1.12, -.16), (.42, low + 1.27, -.12)], [.006, .025, 0], "paper", 4, flat=.3)
    for i in range(5):
        n.rod((.5 + .02 * noise(i), low + .95 + .045 * (i // 3), .06 + .07 * (i % 3)), (.74, low + .95 + .045 * (i // 3), .08 + .07 * (i % 3)), .03, "paper")
    n.cyl(.03, .035, .12, (-.62, low + .97, .1), "bone", sides=6)
    n.lathe([(.012, 0), (.022, .03), (0, .08)], (-.62, low + 1.03, .1), "amber", 5)
    n.box((.44, .5, .02), (0, low + .5, -.43), "gold", bevel=.008)
    n.box((.38, .44, .025), (0, low + .5, -.435), "rust")


@model
def prop_guide_post(m):
    n = m.node()
    n.tube([(0, -.75, 0), (.02, .5, 0), (0, 1.95, 0)], [.1, .08, .065], "wood_dark", 7)
    n.cyl(.09, 0, .16, (0, 2.02, 0), "iron_dark", sides=6)
    for i in range(5):
        n.ball((.24, .18, .22), (.17 * cos(i * 1.26), -.7, .17 * sin(i * 1.26)), "stone", rough=.02)
    for i, turn in enumerate((-.5, .35, 2.7)):
        c, s, y = cos(turn), sin(turn), 1.62 - i * .34
        shape = [(-.16, -.1), (.46, -.11), (.6, .0), (.46, .1), (-.16, .1)]
        n.slab(shape, .05, (-s * .09, y, -c * .09), "wood_light" if i % 2 else "wood", (0, turn, .03 * noise(i)), bevel=.008)
        n.box((.05, .24, .02), (-s * .125, y, -c * .125), "iron_dark", (0, turn, 0))
        n.box((.24, .025, .012), (-s * .12 + c * .24, y, -c * .12 - s * .24), "leather", (0, turn, 0))
    n.rod((0, 1.0, 0), (.0, 1.02, -.3), .02, "iron_dark")
    lantern(n, (0, .88, -.28))


@model
def prop_stable(m):
    n = m.node()
    low, w, d = -1.4, 4.0, 1.6
    planks(n, 14, w - .1, 2.5, .07, (0, low + 1.25, d / 2 - .05), ["wood_dark", "wood", "wood_dark"])
    for i in range(4):
        x = w * (i / 3 - .5) * .97
        n.box((.15, 2.2, .15), (x, low + 1.1, -d / 2 + .08), "wood_dark", bevel=.02)
        for k in range(3):
            n.box((.06, .3, d - .15), (x, low + .35 + k * .38, 0), "wood")
        n.rod((x, low + 1.7, -d / 2 + .1), (x + (.4 if i < 3 else -.4), low + 2.12, -d / 2 + .1), .04, "wood_dark", sides=4)
    n.box((w + .1, .14, .14), (0, low + 2.2, -d / 2 + .08), "wood_dark")
    for i in range(3):
        x = w * (i - 1) / 3
        n.box((1.0, .32, .36), (x, low + .5, -d / 2 + .3), "wood_light", bevel=.02, top=(1.05, 1.15))
        n.ball((.95, .3, .34), (x, low + .68, -d / 2 + .3), "straw", rough=.05)
        n.ball((1.1, .16, .9), (x, low + .04, .2), "straw", rough=.04)
    for i in range(9):
        n.box((.52, .06, 2.35), (-2.08 + i * .52, low + 2.53 + .02 * (i % 2), -.05), "straw" if i % 3 else "hide", (-.2, 0, 0), rough=.02)
    n.tube([(1.72, low + 1.5, -d / 2 - .03), (1.6, low + 1.32, -d / 2 - .05), (1.72, low + 1.18, -d / 2 - .05), (1.84, low + 1.32, -d / 2 - .05),
            (1.75, low + 1.5, -d / 2 - .03)], .018, "leather", 4)


@model
def prop_grand_anvil(m):
    n = m.node()
    low = -.55
    n.lathe([(.44, 0), (.42, .1), (.36, .3), (.37, .48)], (0, low, 0), "wood_dark", 9, rough=.02)
    n.lathe([(.4, .36), (.4, .43)], (0, low, 0), "iron", 9)
    n.lathe([(.34, .485), (0, .49)], (0, low, 0), "wood_light", 9)
    n.box((.52, .12, .42), (0, low + .54, 0), "iron_dark", bevel=.03)
    n.box((.3, .2, .24), (0, low + .69, 0), "iron_dark", bevel=.03, top=(1.3, 1.15))
    n.box((.95, .22, .36), (.05, low + .89, 0), "iron", bevel=.03)
    n.lathe([(.16, 0), (.12, .2), (0, .42)], (-.4, low + .9, 0), "iron", 8, (0, 0, pi / 2))
    n.box((.88, .02, .3), (.06, low + 1.005, 0), "steel")
    n.box((.14, .05, .12), (.5, low + 1.02, 0), "charcoal")
    n.rod((.1, low + 1.05, .1), (.62, low + 1.1, -.16), .022, "wood_light")
    n.box((.12, .13, .24), (.12, low + 1.06, .09), "iron_dark", (0, .46, 0), bevel=.015)
    for i in range(3):
        n.box((.4, .055, .1), (-.18, low + 1.03, -.02), "glow", (0, .15, 0)) if i == 0 else None
    m.color("glow", "E0702C", .6)
    n.lathe([(.2, 0), (.24, .34), (.2, .34), (.18, .06)], (.66, low, .28), "wood", 8)
    n.lathe([(.24, .1), (.245, .15)], (.66, low, .28), "iron_dark", 8)
    n.lathe([(.2, .3), (0, .3)], (.66, low, .28), "ice", 8)


@model
def prop_dungeon_wall(m):
    n = m.node()
    n.box((4, .5, 1.0), (0, -1.95, 0), "stone_dark")
    n.box((4, 3.6, .8), (0, .05, 0), "charcoal")
    n.box((4, .32, 1.0), (0, 2.02, 0), "stone_dark")
    m.color("brick", "464A4B", .95)
    m.color("brick_dark", "323637", .95)
    for side in (-1, 1):
        for row in range(6):
            count = 4
            for i in range(count):
                x = -1.5 + i + (.0 if row % 2 else .0)
                wide = 1 + .16 * noise(i, row, side)
                if noise(row, i, side) < -.85:
                    continue
                n.box((min(wide, .97), .56, .12), (x, -1.4 + row * .6, side * .43), "brick" if noise(i, row, 7) > -.2 else "brick_dark",
                      top=(.97, .7), rough=.012)
        for x in (-1.75, 1.75):
            n.box((.42, 3.7, .16), (x, .0, side * .43), "stone_dark", bevel=.03)


@model
def prop_dungeon_floor(m):
    """4 x 4 tile, top at y = 0."""
    n = m.node()
    m.color("tile", "35393A", .95)
    m.color("tile_dark", "2B2E30", .95)
    n.box((4, .2, 4), (0, -.14, 0), "charcoal")
    for ix in range(3):
        for iz in range(3):
            n.box((1.29, .1, 1.29), (-1.333 + ix * 1.333, -.05 - .008 * abs(noise(ix, iz)), -1.333 + iz * 1.333),
                  "tile" if noise(ix, iz, 2) > -.3 else "tile_dark", top=(.97, .97))


@model
def prop_torch(m):
    """Wall torch: pivot on the wall, sticks out towards -Z."""
    n = m.node()
    n.box((.14, .34, .05), (0, 0, -.02), "iron_dark", bevel=.012)
    n.rod((0, -.08, -.04), (0, -.02, -.22), .022, "iron_dark")
    n.tube([(0, -.26, -.17), (0, .2, -.27)], [.03, .042], "wood", 6)
    n.lathe([(.05, 0), (.09, .12), (.075, .13)], (0, .16, -.26), "iron", 7)
    n.lathe([(.07, 0), (.085, .1), (.04, .24), (0, .36)], (0, .26, -.27), "glow", 6, rough=.012)
    m.color("glow", "E08A3C", .6)


@model
def prop_watchtower(m):
    """Pivot on the ground, 7.5 m tall."""
    n = m.node()
    for sx in (-1, 1):
        for sz in (-1, 1):
            n.box((.3, 7.4, .3), (sx * 1.2, 3.5, sz * 1.2), "wood_dark", bevel=.03, top=(.8, .8), shift=(-sx * .12, -sz * .12))
            n.box((.5, .4, .5), (sx * 1.24, .1, sz * 1.24), "stone_dark", bevel=.06, rough=.02)
    for level in range(3):
        for i in range(4):
            c, s = round(cos(i * tau / 4)), round(sin(i * tau / 4))
            y, r = .9 + level * 1.55, 1.18 - level * .025
            n.rod((-c * r + s * r, y - .6, s * r + c * r), (c * r + s * r, y + .7, -s * r + c * r), .06, "wood", sides=4)
            n.rod((-c * r + s * r, y + .75, s * r + c * r), (c * r + s * r, y + .75, -s * r + c * r), .07, "wood_dark", sides=4)
    for i in range(7):
        n.box((.46, .12, 3.3), (-1.44 + i * .48, 5.55, 0), "wood" if i % 2 else "wood_light", (0, 0, .01 * noise(i)))
    for i in range(4):
        c, s = round(cos(i * tau / 4)), round(sin(i * tau / 4))
        for k in range(6):
            x = -1.3 + k * .52
            n.box((.42, .75, .06) if c else (.06, .75, .42), (c * x + s * 1.55, 6.0, s * x + c * 1.55), "wood_dark" if k % 2 else "wood")
        n.box((3.2, .1, .12) if c else (.12, .1, 3.2), (s * 1.55, 6.42, c * 1.55), "wood_dark")
    n.lathe([(2.45, 7.25), (2.4, 7.33), (0, 8.35)], (0, 0, 0), "hide", 4, rough=.0)
    n.lathe([(2.5, 7.2), (2.5, 7.27)], (0, 0, 0), "wood_dark", 4)
    for i in range(11):
        n.box((.5, .05, .07), (0, .4 + i * .48, -1.36 + i * .012), "wood_light")
    for s in (-1, 1):
        n.rod((s * .27, .05, -1.36), (s * .27, 5.6, -1.24), .035, "wood_dark", sides=4)
    lantern(n, (0, 6.95, 0))
    n.rod((0, 7.4, 0), (0, 7.05, 0), .015, "iron_dark", sides=4)


@model
def prop_garden_bed(m):
    n = m.node()
    low = -.25
    for s in (-1, 1):
        for k in range(2):
            n.box((3.4, .22, .1), (0, low + .12 + .23 * k, s * .65), "wood" if k else "wood_dark", bevel=.012)
            n.box((.1, .22, 1.22), (s * 1.65, low + .12 + .23 * k, 0), "wood_dark" if k else "wood", bevel=.012)
        for x in (-1.62, 0, 1.62):
            n.box((.11, .54, .06), (x, low + .27, s * .72), "wood_dark", bevel=.01)
    n.box((3.2, .36, 1.2), (0, low + .2, 0), "soil")
    for i in range(3):
        n.box((3.1, .12, .26), (0, low + .42, -.4 + i * .4), "earth", top=(.99, .3), rough=.012)


@model
def prop_barley_sprout(m):
    n = m.node()
    for i in range(5):
        a = i * 1.26
        n.tube([(0, 0, 0), (.03 * cos(a), .12, .03 * sin(a)), (.1 * cos(a), .2, .1 * sin(a))], [.012, .012, 0], "leaf", 3, flat=.4)


@model
def prop_barley_ripe(m):
    n = m.node()
    for i in range(7):
        a, r = i * .9, .03 + .012 * i
        top = (r * 3.2 * cos(a), .5 + .06 * noise(i), r * 3.2 * sin(a))
        n.tube([(r * cos(a) * .5, 0, r * sin(a) * .5), (r * 1.6 * cos(a), .3, r * 1.6 * sin(a)), top], .008, "straw", 3)
        tip = (top[0] * 1.35, top[1] + .1, top[2] * 1.35)
        n.tube([top, tuple((p + q) / 2 for p, q in zip(top, tip)), tip], [.012, .03, 0], "straw", 4)
    for i in range(3):
        a = i * 2.1
        n.tube([(0, 0, 0), (.08 * cos(a), .2, .08 * sin(a)), (.2 * cos(a), .22, .2 * sin(a))], [.012, .018, 0], "leaf", 3, flat=.4)


@model
def prop_herb_sprout(m):
    n = m.node()
    for i in range(4):
        a = i * 1.6
        n.tube([(0, 0, 0), (.05 * cos(a), .08, .05 * sin(a)), (.12 * cos(a), .1, .12 * sin(a))], [.012, .035, 0], "leaf", 4, flat=.4)


@model
def prop_domain_floor(m):
    """Floating 16.6 m island of the Inner Domain room, top at y = 0."""
    n = m.node()
    m.color("slab", "3B3A45", .95)
    m.color("slab_dark", "302F3A", .95)
    m.color("inlay", "6A5C80", .7)
    n.box((16.6, .5, 16.6), (0, -.3, 0), "slab_dark", bevel=.1)
    n.lathe([(1.2, -5.6), (3.5, -4.2), (6.6, -2.2), (10.2, -.9), (11.3, -.5)], (0, 0, 0), "slab_dark", 8, phase=.5, rough=.35)
    for ix in range(6):
        for iz in range(6):
            n.box((2.66, .1, 2.66), (-6.9 + ix * 2.76, -.05 - .01 * abs(noise(ix, iz)), -6.9 + iz * 2.76), "slab", top=(.98, .98))
    for r, wide in ((3.2, .1), (4.4, .16)):
        for i in range(24):
            a = i * tau / 24
            n.box((r * tau / 24 * .92, .012, wide), (r * sin(a), .002, r * cos(a)), "inlay", (0, a, 0))
    for i in range(8):
        a = i * tau / 8
        n.box((.1, .012, 1.0), (3.8 * sin(a), .002, 3.8 * cos(a)), "inlay", (0, a, 0))
    for i in range(4):
        for k in range(6):
            if k in (2, 3):
                continue
            c, s = round(cos(i * tau / 4)), round(sin(i * tau / 4))
            x = -6.9 + k * 2.76
            tall = .5 + .18 * noise(i, k)
            n.box((2.5, tall, .4) if c else (.4, tall, 2.5), (c * x + s * 8.15, tall / 2 - .02, s * x + c * 8.15), "slab_dark", bevel=.05, rough=.03)


@model
def prop_domain_crystal(m):
    """Floating shard, pivot in the middle."""
    n = m.node()
    n.lathe([(0, -.9), (.2, -.35), (.3, .15), (0, 1.0)], (0, 0, 0), "essence", 6, squash=.8, rough=.02)
    n.lathe([(0, -.45), (.1, -.15), (.13, .05), (0, .4)], (.3, -.2, .08), "glow", 5, (0, 0, -.25))
    n.lathe([(0, -.3), (.08, 0), (0, .35)], (-.28, .15, -.05), "essence", 5, (0, 0, .35))


def cliff(m, stone, dark, columns, rows, ridge):
    """9 x 8.4 x 9 with a flat top; pivot in the middle. The faces bulge out of the box by at most 0.3 m."""
    n = m.node()
    for face in range(4):
        c, s = round(cos(face * tau / 4)), round(sin(face * tau / 4))
        grid = []
        for k in range(rows + 1):
            row = []
            for i in range(columns + 1):
                x = -4.5 + 9 * i / columns
                edge = i in (0, columns)
                # Corner points must agree between neighbouring faces.
                out = .1 if edge else .3 * abs(noise(i, 0 if ridge else k, face, k * .1 if ridge else 0))
                y = -4.2 + 8.4 * k / rows
                if not edge:
                    x += .28 * noise(i, k, face, 2) * (9 / columns)
                if 0 < k < rows:
                    y += .3 * noise(1 if edge else i, k, 0 if edge else face, 5) * (8.4 / rows) * (0 if edge else 1)
                if k == rows:
                    out = .06
                x = max(-4.6, min(4.6, x)) if not edge else (4.6 if i else -4.6)
                r = 4.5 + out
                row.append((c * x + s * r, y, -s * x + c * r))
            grid.append(row)
        for k in range(rows):
            for i in range(columns):
                quad = [grid[k][i], grid[k][i + 1], grid[k + 1][i + 1], grid[k + 1][i]]
                n.add(quad, [[0, 1, 2], [0, 2, 3]] if noise(i, k, face) > 0 else [[0, 1, 3], [1, 2, 3]],
                      stone if noise(i, k if not ridge else 0, face, 9) > -.3 else dark)
    return n


@model
def prop_cliff(m):
    m.color("ground", "4C4E47", .95)
    n = cliff(m, "stone", "stone_dark", 6, 7, False)
    n.box((9.2, .3, 9.2), (0, 4.05, 0), "ground", top=(.97, .97))
    for i in range(16):
        c, s = round(cos(i * tau / 4)), round(sin(i * tau / 4))
        x = 3.5 * noise(i, 4)
        n.box((1.3, .22, .4), (c * x + s * 4.62, -3.4 + i * .46, -s * x + c * 4.62), "moss" if i % 3 == 0 else "stone_light",
              (0, i * tau / 4, 0), top=(.85, .6), rough=.05)


@model
def prop_ice_cliff(m):
    m.color("ice", "7E93A3", .08)
    m.color("ice_dark", "5F7A8E", .08)
    n = cliff(m, "ice", "ice_dark", 7, 3, True)
    n.box((9.3, .3, 9.3), (0, 4.05, 0), "snow", top=(.97, .97))
    for i in range(36):
        a = (i % 4) * tau / 4
        c, s = round(cos(a)), round(sin(a))
        x = -4.2 + (i // 4) * 1.05 + .3 * noise(i)
        tall = .4 + .6 * abs(noise(i, 2))
        n.cyl(0, .1, tall, (c * x + s * 4.62, 3.95 - tall / 2, -s * x + c * 4.62), "snow", sides=5)


if __name__ == "__main__":
    main()
