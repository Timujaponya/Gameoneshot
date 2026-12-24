"""Trees of the biomes other than the forest (B17, B20). Same frame as prop_tree_dead: 6.5 m tall, pivot at half height.
Paint: mat_bark and mat_needles take the biome's colour in code, the rest keeps its own."""
from math import cos, pi, sin, tau

from kit import main, model, noise

LOW = -3.25


def bark(m):
    m.color("bark", "3A2E27", .95)
    m.color("needles", "3E4634", .9)
    return m.node()


@model
def prop_tree_snow(m):
    n = bark(m)
    n.tube([(0, LOW - .3, 0), (.04, LOW + 1.2, .02), (0, 2.6, 0)], [.24, .17, .04], "bark", 7)
    for i in range(6):
        y, r = LOW + 1.15 + i * .84, 1.5 - i * .215
        n.lathe([(0, .1), (r, -.12), (r * .55, .42), (.05, 1.15)], (.03 * noise(i), y, .03 * noise(i, 1)), "needles", 9, (.04 * noise(i, 2), i * .7, 0), rough=.09)
        n.lathe([(r * .86, .1), (r * .8, .2), (r * .42, .62), (.03, 1.24)], (.03 * noise(i), y + .02, .03 * noise(i, 1)), "snow", 9, (.04 * noise(i, 2), i * .7 + .3, 0), rough=.07)
    n.lathe([(.7, 0), (.45, .16), (0, .24)], (0, LOW - .02, 0), "snow", 8, rough=.06)


def branches(n, count, low, high, long, rise, thick, mat="bark", twigs=2, broken=0.0):
    tips = []
    for i in range(count):
        a, k = i * 2.4 + .4 * noise(i, 9), i / max(1, count - 1)
        y, reach = low + (high - low) * k, long * (1 - .45 * k) * (1 + .2 * noise(i, 5))
        if broken and noise(i, 6) > 1 - broken * 2:
            reach *= .35
        d = (cos(a), sin(a))
        mid = (d[0] * reach * .5, y + rise * reach * .35 + .1 * noise(i, 7), d[1] * reach * .5)
        end = (d[0] * reach, y + rise * reach, d[1] * reach)
        n.tube([(0, y, 0), mid, end], [thick * (1 - .4 * k), thick * .6, thick * .18], mat, 5)
        tips.append(end)
        for t in range(twigs):
            b = a + (.7 if t % 2 else -.7)
            n.tube([mid, (mid[0] + cos(b) * reach * .4, mid[1] + reach * (.3 * rise + .12), mid[2] + sin(b) * reach * .4)], [thick * .42, thick * .1], mat, 4)
    return tips


@model
def prop_tree_burnt(m):
    n = bark(m)
    n.tube([(0, LOW - .3, 0), (.08, LOW + 1.4, .05), (-.06, 0, -.04), (.1, 1.9, .02), (.16, 3.25, .06)], [.3, .22, .17, .1, .015], "bark", 7, rough=.03)
    branches(n, 7, -1.3, 2.0, 1.5, .55, .09, broken=.35)
    for i in range(4):
        a = i * 1.7
        n.tube([(0, LOW + .3, 0), (cos(a) * .45, LOW, sin(a) * .45), (cos(a) * .75, LOW - .15, sin(a) * .75)], [.14, .09, .03], "bark", 5)
    m.color("ember", "8A3A1C", .8)
    for i in range(5):
        a = i * 2.1
        n.box((.05, .3 + .1 * noise(i), .04), (.2 * cos(a) + .05, LOW + .7 + .38 * i, .2 * sin(a) + .03), "ember", (0, -a, .12 * noise(i, 3)))


@model
def prop_tree_swamp(m):
    n = bark(m)
    n.tube([(.1, LOW - .3, 0), (-.05, LOW + .9, .05), (.22, -.6, -.08), (-.1, .9, .06), (.05, 2.1, 0)], [.46, .27, .22, .17, .08], "bark", 8, rough=.04)
    for i in range(6):
        a = i * tau / 6 + .3 * noise(i)
        n.tube([(.05 * cos(a), LOW + .75, .05 * sin(a)), (cos(a) * .5, LOW + .35, sin(a) * .5), (cos(a) * .85, LOW - .15, sin(a) * .85)], [.13, .1, .05], "bark", 5)
    tips = branches(n, 7, -.2, 1.9, 1.75, .45, .1, twigs=1)
    for i, (x, y, z) in enumerate(tips):
        n.ball((1.25 + .2 * noise(i), .5, 1.1), (x * .92, y + .12, z * .92), "needles", (0, i, .1 * noise(i, 2)), detail=1, rough=.13)
        for k in range(3):
            a = k * 2.1 + i
            px, pz = x * .9 + .38 * cos(a), z * .9 + .38 * sin(a)
            n.tube([(px, y, pz), (px + .04, y - .5, pz), (px, y - .95 - .4 * abs(noise(i, k)), pz + .03)], [.07, .06, .01], "needles", 4, flat=.4)
    n.ball((1.5, .7, 1.4), (0, 2.75, 0), "needles", rough=.16)


@model
def prop_tree_steppe(m):
    """Wind-bent thorn tree; the crown leans the same way on every tree of a row."""
    n = bark(m)
    trunk = [(0, LOW - .3, 0), (.06, LOW + .9, .05), (.35, -.7, .1), (.3, .6, 0), (.75, 1.6, -.05)]
    n.tube(trunk, [.26, .2, .16, .13, .08], "bark", 7, rough=.03)
    crowns = [(1.35, 2.55, .1, 1.0), (-.55, 1.85, .55, .8), (.35, 2.25, -1.0, .75), (1.0, 1.75, 1.05, .7), (.3, 2.85, .1, .9)]
    for i, (x, y, z, k) in enumerate(crowns):
        start = trunk[2 + i % 3]
        n.tube([start, ((start[0] + x) / 2, (start[1] + y) / 2 - .1, (start[2] + z) / 2), (x, y - .05, z)], [.1, .07, .04], "bark", 5)
        n.ball((1.9 * k, .55 * k, 1.6 * k), (x, y + .08, z), "needles", (0, i * 1.3, .08 * noise(i)), detail=1, rough=.16)
    for i in range(7):
        a = i * tau / 7
        n.shard(.5 + .2 * noise(i), .05, (cos(a) * .45, LOW, sin(a) * .45), "needles", (sin(a) * .4, 0, -cos(a) * .4), 4)


if __name__ == "__main__":
    main()
