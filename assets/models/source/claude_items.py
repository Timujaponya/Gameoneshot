"""Weapons, thrown things and items on the ground (B10, 9.44-9.50, K.9-K.14). Weapons: grip at zero, tip -Z.
Ground items: pivot on the ground, already at the enlarged size seen from the camera above."""
from math import cos, pi, sin, tau

from kit import main, model, noise


def crossbow(m, k, heavy):
    n = m.node()
    limb, dark = ("steel", "iron_dark") if heavy else ("wood_light", "wood_dark")

    def box(size, at, mat, **more):
        n.box([v * k for v in size], [v * k for v in at], mat, **more)
    box((.055, .06, .56), (0, 0, -.25), "wood", bevel=.006)
    box((.05, .075, .2), (0, -.012, .1), "wood", top=(1, .9))
    box((.045, .13, .13), (0, -.045, .24), "wood_dark", bevel=.01)
    box((.018, .012, .5), (0, .034, -.27), "bone" if not heavy else "steel")
    box((.02, .07, .025), (0, -.06, .06), "iron", rot=(.35, 0, 0))
    box((.075, .055, .04), (0, .02, -.04), "iron_dark", bevel=.005)
    box((.1, .07, .05), (0, .01, -.49), "iron_dark", bevel=.008)
    for s in (-1, 1):
        path = [(s * .03, .02, -.49), (s * .2, .02, -.475), (s * .335, .02, -.4)]
        n.tube([[v * k for v in p] for p in path], [.026 * k, .021 * k, .011 * k], limb, 5)
        box((.02, .035, .03), (s * .335, .02, -.4), dark)
    n.tube([[v * k for v in p] for p in ((-.045, 0, -.51), (-.05, -.01, -.585), (.05, -.01, -.585), (.045, 0, -.51))], .009 * k, "iron", 4)
    if heavy:
        for s in (-1, 1):
            n.cyl(.045, .045, .02, (s * .05, .02, .2), "iron", (0, 0, pi / 2), 8)
            n.rod((s * .06, .02, .2), (s * .06, .1, .24), .008, "iron_dark")
        box((.07, .03, .12), (0, 0, -.4), "iron")


@model
def wpn_crossbow_light(m):
    crossbow(m, 1, False)


@model
def wpn_crossbow_heavy(m):
    crossbow(m, 1.25, True)


@model
def wpn_bolt(m):
    n = m.node()
    n.rod((0, 0, .21), (0, 0, -.17), .009, "wood_light", sides=5)
    m.color("tip", "9AA3AA", .4, .6)
    n.lathe([(.01, 0), (.02, .02), (0, .08)], (0, 0, -.16), "tip", 4, (-pi / 2, 0, 0))
    for i in range(2):
        n.box((.05, .003, .08), (0, 0, .155), "red", (0, 0, i * pi / 2 + .3))


@model
def wpn_axe_throwing(m):
    n = m.node()
    n.tube([(0, 0, .12), (0, .012, -.15), (0, 0, -.55)], [.017, .015, .014], "wood", 6)
    n.cyl(.019, .019, .15, (0, .003, .03), "leather", (pi / 2, 0, 0), 6)
    head = [(-.045, .03), (-.03, .1), (-.075, .185), (.0, .205), (.075, .16), (.035, .09), (.045, .03), (.03, -.05), (-.03, -.05)]
    n.slab(head, .022, (0, 0, -.48), "steel", (0, pi / 2, 0), bevel=.007)
    n.box((.034, .07, .07), (0, 0, -.48), "iron_dark", bevel=.006)


@model
def wpn_branch(m):
    n = m.node()
    n.tube([(0, 0, .15), (.012, .01, -.1), (-.012, 0, -.38), (.02, .012, -.7)], [.026, .03, .041, .046], "wood_dark", 7, rough=.005)
    n.ball((.085, .085, .07), (.02, .012, -.7), "wood", rough=.006)
    n.tube([(-.01, .01, -.42), (-.09, .05, -.53)], [.02, .008], "wood_dark", 5)
    n.tube([(0, 0, -.2), (.06, .02, -.27)], [.016, .006], "wood_dark", 5)
    n.ball((.05, .05, .02), (-.092, .051, -.535), "wood_light")


@model
def wpn_spear_hunting(m):
    """1.5 m, balanced in the middle: it is only ever seen in flight."""
    n = m.node()
    n.rod((0, 0, .75), (0, 0, -.5), .016, "wood_light", .014, 6)
    n.slab([(0, .28), (.04, .1), (.016, 0), (-.016, 0), (-.04, .1)], .016, (0, 0, -.49), "steel", (-pi / 2, 0, 0), bevel=.005)
    n.cyl(.021, .019, .08, (0, 0, -.47), "iron_dark", (pi / 2, 0, 0), 6)
    n.cyl(.021, .021, .2, (0, 0, .05), "leather", (pi / 2, 0, 0), 6)
    for s in (-1, 1):
        n.box((.05, .004, .11), (s * .025, -.02, -.36), "red", (0, 0, s * .8))


@model
def prop_ice_lance(m):
    n = m.node()
    m.color("glow", "9CD3EC", .15)
    n.lathe([(0, 0), (.055, .22), (.075, .42), (0, 1.1)], (0, 0, .45), "ice", 6, (-pi / 2, 0, 0), rough=.006)
    n.lathe([(0, 0), (.03, .3), (0, .95)], (.03, .035, .42), "glow", 4, (-pi / 2, 0, .05))
    for i in range(5):
        a = i * tau / 5
        n.shard(.3, .03, (cos(a) * .05, sin(a) * .05, .1 + .05 * noise(i)), "glow", (pi / 2 - .35 * sin(a), .35 * cos(a), 0), 4)


@model
def prop_fire_pot(m):
    n = m.node()
    m.color("glow", "E08A3C", .6)
    n.lathe([(.05, 0), (.12, .05), (.14, .13), (.1, .21), (.055, .24), (.06, .27), (.045, .27)], (0, -.13, 0), "rust", 9)
    n.cyl(.045, .04, .03, (0, .13, 0), "hide", sides=8)
    n.tube([(0, .13, 0), (.01, .2, .01), (.05, .24, 0)], [.014, .012, .01], "canvas", 5)
    n.ball((.05, .07, .05), (.055, .27, 0), "glow", rough=.006)
    for i in range(3):
        a = i * tau / 3
        n.tube([(.13 * cos(a), .02, .13 * sin(a)), (.1 * cos(a + .7), .09, .1 * sin(a + .7))], .008, "canvas", 4)


@model
def prop_repair_kit(m):
    n = m.node()
    n.box((.5, .16, .32), (0, .09, 0), "leather", bevel=.03)
    n.box((.46, .03, .28), (0, .175, 0), "hide", bevel=.012)
    n.tube([(-.2, .2, .02), (.1, .2, .02)], .017, "wood_light", 6)
    n.box((.075, .055, .13), (.13, .21, .02), "steel", bevel=.01)
    n.box((.3, .012, .03), (0, .2, -.08), "steel", (0, .2, 0))
    n.cyl(.05, .05, .035, (-.14, .205, .1), "canvas", sides=9)
    for s in (-1, 1):
        n.box((.04, .175, .33), (s * .17, .095, 0), "leather")
        n.box((.05, .04, .015), (s * .17, .1, -.17), "gold")


@model
def prop_camp_kit(m):
    n = m.node()
    n.box((.46, .44, .26), (0, .25, 0), "hide", bevel=.05, rough=.008)
    n.box((.48, .14, .29), (0, .44, 0), "leather", bevel=.04)
    n.cyl(.1, .1, .62, (0, .58, .02), "canvas", (0, 0, pi / 2), 10)
    n.cyl(.05, .05, .63, (0, .58, .02), "cloth", (0, 0, pi / 2), 8)
    n.cyl(.085, .085, .56, (0, .1, .17), "cloth", (0, 0, pi / 2), 9)
    for s in (-1, 1):
        n.box((.035, .5, .31), (s * .13, .32, 0), "leather")
        n.cyl(.108, .108, .04, (s * .17, .58, .02), "leather", (0, 0, pi / 2), 10)
        n.box((.05, .05, .02), (s * .13, .3, -.155), "gold")
    n.lathe([(.06, 0), (.08, .07), (.07, .07), (.05, .015), (0, .015)], (.28, .22, -.06), "iron_dark", 9, (0, 0, -1.4))
    n.rod((-.27, .06, -.08), (-.27, .6, -.02), .016, "wood_light")


def bowl(m, food, tops):
    n = m.node()
    n.lathe([(.07, 0), (.09, .015), (.17, .1), (.185, .15), (.165, .15), (.14, .1), (0, .09)], (0, 0, 0), "wood", 11)
    n.cyl(.158, .158, .012, (0, .128, 0), food, sides=11)
    for i in range(6):
        a, r = i * 2.4, .05 + .015 * i
        n.box((.04, .018, .03), (r * cos(a), .137, r * sin(a)), tops[i % len(tops)], (0, a, 0), rough=.004)
    n.tube([(.05, .13, .03), (.17, .2, .07), (.26, .25, .1)], [.012, .012, .015], "wood_light", 5)
    for i in range(2):
        n.tube([(.04 * (i * 2 - 1), .17, 0), (.05 * (i * 2 - 1) + .03, .25, .01), (.03 * (i * 2 - 1), .33, 0)], [.002, .009, .001], "frost", 4, flat=.4)


@model
def prop_broth(m):
    m.color("broth", "8A5A30", .3)
    bowl(m, "broth", ["hide", "leaf"])


@model
def prop_barley_soup(m):
    m.color("soup", "A89058", .5)
    bowl(m, "soup", ["straw", "leaf", "straw"])


@model
def prop_barley(m):
    n = m.node()
    for i in range(15):
        a, r = i * 2.4, .013 * i ** .5 * 1.8
        x, y = cos(a) * r, .12 + sin(a) * r
        fx, fy = cos(a) * r * 3.4, max(.05, .12 + sin(a) * r * 3.2)
        n.tube([(x * 2, .1 + (y - .12) * 1.6, .38), (x, y, 0), (fx, fy, -.32)], [.007, .008, .005], "straw", 4)
        n.tube([(fx, fy, -.3), (fx * 1.1, fy + .012, -.39), (fx * 1.2, fy, -.48)], [.012, .02, .003], "gold" if i % 3 == 0 else "straw", 4)
    n.cyl(.075, .075, .05, (0, .12, 0), "red", (pi / 2, 0, 0), 9)


def scroll(n, wide, mark):
    rows = []
    for i in range(9):
        z = -.22 + i * .055
        lift = .05 * max(0, abs(i - 4) - 2) ** 1.3
        rows.append([(x * wide, .02 + lift, z) for x in (-.5, -.17, .17, .5)])
    n.sheet(rows, "paper", .008)
    for s in (-1, 1):
        n.cyl(.032, .032, wide * 1.02, (0, .095, s * .235), "paper", (0, 0, pi / 2), 8)
    if mark:
        for i in range(7):
            n.box((.02, .006, .035), (-.14 + i * .045, .028, .08 - .05 * i + .02 * noise(i)), "charcoal", (0, .7, 0))
        for s in (-1, 1):
            n.box((.09, .007, .018), (.17, .03, -.1), "red", (0, s * pi / 4, 0))
        for i, (x, z) in enumerate(((-.15, -.08), (-.09, -.11), (.05, .1), (.12, .08))):
            n.slab([(-.035, 0), (0, .06), (.035, 0)], .006, (x, .027, z), "leaf" if i > 1 else "stone", (-pi / 2, 0, 0))


@model
def prop_parchment(m):
    scroll(m.node(), .42, False)


@model
def prop_map(m):
    scroll(m.node(), .52, True)


@model
def prop_compass(m):
    n = m.node()
    n.cyl(.17, .17, .07, (0, .04, 0), "gold", sides=16, chamfer=.012)
    n.cyl(.145, .145, .01, (0, .078, 0), "paper", sides=16)
    n.lathe([(.022, 0), (.04, .02), (.022, .04)], (0, .04, .19), "gold", 8, (0, 0, 0))
    for i in range(8):
        a = i * tau / 8
        n.box((.008, .004, .035 if i % 2 else .05), (.115 * sin(a), .085, .115 * cos(a)), "charcoal", (0, a, 0))
    n.slab([(0, .11), (.022, 0), (-.022, 0)], .01, (0, .092, 0), "red", (-pi / 2, .45, 0))
    n.slab([(0, -.11), (.022, 0), (-.022, 0)], .01, (0, .092, 0), "steel", (-pi / 2, .45, 0))
    n.cyl(.014, .014, .02, (0, .097, 0), "gold", sides=8)
    n.cyl(.17, .165, .025, (0, .15, .23), "gold", (-1.15, 0, 0), 16)


def ring(n, r, y, thick, mat, start=0, turns=1, rise=0, flat=1):
    k = int(12 * turns)
    n.tube([(r * cos(start + i * tau / 12), y + rise * i / 12, r * sin(start + i * tau / 12) * flat) for i in range(k + 1)], thick, mat, 5)


@model
def prop_rope(m):
    n = m.node()
    for i in range(4):
        ring(n, .19 - .012 * (i % 2), .03 + i * .045, .026, "canvas" if i % 2 else "straw", i * .8)
    n.tube([(.18, .17, 0), (.27, .1, .06), (.33, .03, .12)], .024, "canvas", 5)
    n.box((.05, .2, .1), (-.18, .1, 0), "leather", bevel=.012)
    n.rod((.0, .23, .0), (.0, .22, -.2), .018, "iron")
    for a in (-1, 0, 1):
        n.tube([(0, .22, -.2), (a * .11, .25, -.28), (a * .15, .2, -.36 + abs(a) * .1)], [.018, .015, 0], "iron", 5)


@model
def prop_bridge_folded(m):
    n = m.node()
    for i in range(6):
        n.box((.72, .035, .15), (0, .04 + (i % 3) * .075, -.17 + .34 * (i // 3) + .01 * noise(i)), "wood_light" if i % 2 else "wood", (0, .02 * noise(i, 2), 0))
    for s in (-1, 1):
        n.box((.07, .22, .52), (s * .27, .125, 0), "wood_dark", bevel=.01)
        n.box((.05, .26, .56), (s * .12, .13, 0), "leather", bevel=.01)
        n.cyl(.035, .035, .05, (s * .31, .13, -.18), "iron_dark", (0, 0, pi / 2), 8)
    ring(n, .12, .28, .02, "canvas")
    ring(n, .115, .31, .02, "straw")


@model
def prop_trail_kit(m):
    n = m.node()
    n.box((.34, .3, .14), (0, .17, 0), "hide", bevel=.035)
    n.box((.36, .16, .17), (0, .27, -.005), "leather", bevel=.03)
    n.box((.05, .06, .02), (0, .2, -.095), "gold")
    n.tube([(-.16, .3, .02), (-.12, .47, .04), (.12, .47, .04), (.16, .3, .02)], .014, "leather", 5)
    n.lathe([(.05, 0), (.075, .01), (.075, .03), (.05, .035)], (.24, .06, -.06), "gold", 10, (.9, 0, 0))
    n.lathe([(.05, .012), (0, .03)], (.24, .062, -.06), "ice", 10, (.9, 0, 0))
    n.rod((.24, .03, 0), (.28, .015, .14), .013, "wood")
    for i in range(3):
        n.tube([(-.2 - .03 * i, .02, .05), (-.24 - .03 * i, .14, 0), (-.27 - .04 * i, .22, -.05)], [.006, .012, .001], "leaf", 4)


@model
def prop_ward_seal(m):
    n = m.node()
    m.color("glow", "7FC4E8", .3)
    n.cyl(.16, .16, .05, (0, .03, 0), "stone_light", sides=8, chamfer=.012)
    n.cyl(.125, .125, .01, (0, .057, 0), "stone_dark", sides=8)
    n.box((.018, .012, .18), (0, .062, 0), "glow")
    for s in (-1, 1):
        n.box((.018, .012, .11), (s * .037, .062, -.045), "glow", (0, s * .75, 0))
        n.box((.018, .012, .08), (s * .03, .062, .055), "glow", (0, -s * .75, 0))
    for i in range(8):
        a = i * tau / 8
        n.box((.02, .02, .02), (.145 * cos(a), .056, .145 * sin(a)), "gold", (0, a, 0))


@model
def prop_dungeon_essence(m):
    n = m.node()
    m.color("glow", "5FD0A0", .25)
    n.shard(.5, .13, (0, .08, 0), "glow", sides=6, tip=.35)
    for i in range(5):
        a = i * tau / 5 + .3
        n.shard(.26 + .05 * noise(i), .06, (cos(a) * .13, .05, sin(a) * .13), "glow", (sin(a) * .5, 0, -cos(a) * .5), 5)
        n.tube([(cos(a) * .22, .03, sin(a) * .22), (cos(a + .5) * .19, .14, sin(a + .5) * .19), (cos(a + .9) * .1, .28, sin(a + .9) * .1)], [.022, .018, .008], "iron_dark", 5)
    n.cyl(.24, .2, .07, (0, .035, 0), "stone_dark", sides=8, rough=.01)


@model
def prop_legend_essence(m):
    n = m.node()
    m.color("glow", "E0B050", .25)
    n.lathe([(0, 0), (.085, .11), (.06, .2), (0, .32)], (0, .06, 0), "glow", 6)
    for k in range(3):
        a0 = k * tau / 3
        n.tube([(.05 * cos(a0), .02, .05 * sin(a0)), (.14 * cos(a0 + .4), .12, .14 * sin(a0 + .4)), (.13 * cos(a0 + .9), .26, .13 * sin(a0 + .9)), (.04 * cos(a0 + 1.4), .4, .04 * sin(a0 + 1.4))],
               [.018, .016, .013, .003], "gold", 5)
    n.lathe([(.1, 0), (.08, .03), (.04, .045)], (0, 0, 0), "gold", 9)


if __name__ == "__main__":
    main()
