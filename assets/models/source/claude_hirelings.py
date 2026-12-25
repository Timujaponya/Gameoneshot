"""Kits of hired swords (B15, B17, B20): the guild's paid soldier and the road guard who walks beside a wagon.
Worn over chr_wanderer like claude_outfits; both are armoured in all four zones, so every Armor_* and Shoulder_* is here.
Outline first: the soldier carries his guild's banner on his back, the road guard a pointed helm and a blanket roll across
the body. Neither uses the colours of the other guards: blue (town), white (temple), wine (leased hall)."""
from math import cos, pi, sin, tau

from kit import BUILDERS, main, model
from claude_foes import arm_suit, leg_suit, trunk
from claude_outfits import SIDES, belt, part, rig, ring, shell

BUILDERS.clear()


def on(rows, x, y, out=0.0, back=False):
    """Point on a shell given by (y, half width, half depth) rows, that far outside it."""
    for (y0, w0, d0), (y1, w1, d1) in zip(rows, rows[1:]):
        if y >= y1:
            break
    k = min(1, max(0, (y0 - y) / (y0 - y1)))
    w, d = w0 + (w1 - w0) * k, d0 + (d1 - d0) * k
    z = d * max(0, 1 - (x / w) ** 2) ** .5 + out
    return x, y, z if back else -z


def quilt(n, rows, s, mat, puff=.011, k=9):
    """Half a padded coat on side s: upright rolls of wadding, open at the bottom."""
    sheet = []
    for y, w, d in rows:
        line = []
        for i in range(k + 1):
            a = -pi / 2 + s * pi * i / k
            out = puff if i % 2 else 0
            line.append((cos(a) * (w + out), y, sin(a) * (d + out)))
        sheet.append(line if s > 0 else line[::-1])
    n.sheet(sheet, mat, -.02)


def tail(leg, s, rows, mat, k=8, start=-.42, end=1.0, puff=0.0):
    """Half a coat skirt hung on its leg, so that it opens at a step. rows: (y, radius); start and end are the angles, in half
    turns from straight ahead round the outside to straight back."""
    sheet = []
    for y, r in rows:
        line = []
        for i in range(k + 1):
            a = pi * (start + (end - start) * i / k)
            out = r + (puff if i % 2 else 0)
            line.append((s * (.1 + sin(a) * out), y, -cos(a) * out * 1.12))
        sheet.append(line if s > 0 else line[::-1])
    leg.sheet(sheet, mat, -.018)


@model
def gear_guild_soldier(m):
    """Guild soldier: sallet with a long tail, padded coat halved in ochre and soot, the guild's banner on the back.
    The banner's cloth is a material of its own (mat_guild), for the day guilds choose a colour."""
    n = rig(m)
    m.color("guild", "A87A2C", .9)
    m.color("ochre", "94702F", .92)
    m.color("soot", "484A4E", .95)
    m.color("sallet", "7C8388", .5, .35)
    m.color("sallet_dark", "5A6066", .55, .35)
    m.node("NoCape", n["Body"])
    half = {-1: "ochre", 1: "soot"}
    n["Head"].tube([(0, 1.46, .015), (0, 1.56, .01), (0, 1.7, 0), (0, 1.8, 0)], [.1, .1, .115, .08], "soot", 9)
    h = part(m, n, "Armor_Head", "Head")
    # Skull and tail in one sweep; below the slit it opens over the chin plate.
    h.sheet([ring(y, w, d, 16, f, b, gap) for y, w, d, f, b, gap in ((1.905, .02, .03, 0, .02, .1), (1.885, .075, .095, 0, .015, .1), (1.83, .135, .15, 0, .01, .1),
             (1.755, .158, .172, -.004, .008, .1), (1.715, .163, .178, -.006, .015, .1))], "sallet", .018)
    h.sheet([ring(y, w, d, 16, f, b, gap) for y, w, d, f, b, gap in ((1.69, .165, .182, -.004, .02, .1), (1.64, .17, .184, 0, .045, 1.5),
             (1.585, .182, .185, 0, .09, 2.3), (1.55, .196, .19, 0, .13, 2.7))], "sallet", .018)
    h.sheet([[(x, y, z) for x, y, z in ring(y, .15, .165, 12) if z < .06] for y in (1.725, 1.68)], "charcoal", .008)
    h.tube([(0, 1.7, -.195), (0, 1.78, -.185), (0, 1.87, -.125), (0, 1.918, .01), (0, 1.88, .125), (0, 1.78, .185), (0, 1.66, .23), (0, 1.565, .3)],
           [.01, .014, .016, .018, .016, .014, .013, .01], "sallet_dark", 5)
    h.ball((.09, .03, .12), (0, 1.895, .01), "sallet")
    for s in (-1, 1):
        h.ball((.03, .03, .022), (s * .163, 1.735, -.045), "gold")
    # Chin plate.
    h.sheet([[(x, y, z) for x, y, z in ring(y, w, d, 14) if z < .03] for y, w, d in ((1.655, .135, .165), (1.6, .14, .165), (1.53, .15, .15), (1.475, .185, .165))], "sallet_dark", -.018)
    trunk(n, "soot")
    t = part(m, n, "Armor_Torso", "Torso")
    coat = ((1.5, .14, .105), (1.43, .232, .165), (1.29, .25, .2), (1.12, .235, .186), (.96, .242, .194))
    for s, _ in SIDES:
        quilt(t, coat, s, half[s])
    t.tube(ring(1.5, .145, .115, 12), .03, "soot", 6)
    # Short iron plate over the breast and the strap that carries the banner.
    form = ((1.41, .115), (1.35, .15), (1.27, .155), (1.2, .125), (1.155, .06))
    t.sheet([[on(coat, w * k, y, .022) for k in (-1, -.6, -.2, .2, .6, 1)] for y, w in form], "sallet", -.024)
    t.tube([on(coat, 0, y, .03) for y in (1.405, 1.3, 1.16)], [.006, .013, .006], "sallet_dark", 4)
    t.tube([on(coat, .165, 1.44, .012), on(coat, .13, 1.41, .03), on(coat, -.13, 1.21, .034), on(coat, -.205, 1.12, .015), (-.255, 1.09, 0),
            on(coat, -.17, 1.12, .015, True), on(coat, 0, 1.24, .03, True), (.15, 1.46, .13), (.18, 1.5, .03), on(coat, .165, 1.44, .012)], .018, "leather", 4)
    belt(t, 1.02, "leather", "iron", .254, .212, .065)
    # Water flask and a dagger, both behind the hip line.
    t.lathe([(.03, 0), (.062, .035), (.066, .09), (.04, .135), (.018, .15), (.02, .175)], (.262, .84, .075), "hide", 8, squash=.6)
    t.rod((-.262, 1.02, .03), (-.29, .8, .07), .02, "leather", .012, 5)
    t.rod((-.262, 1.03, .03), (-.25, 1.12, .012), .013, "wood_dark", sides=5)
    t.box((.02, .018, .09), (-.262, 1.035, .028), "iron")
    # Banner: a pole in a leather socket, a cross rod and a swallow-tailed cloth that clears the helm.
    b = part(m, n, "Banner", "Body")
    x0, z0 = -.185, .275
    b.cyl(.036, .03, .3, (x0, 1.18, z0 - .01), "leather", sides=7)
    for y in (1.09, 1.27):
        b.box((.075, .03, .16), (x0 + .005, y, z0 - .065), "leather", bevel=.006)
    b.rod((x0, 1.05, z0 - .01), (x0, 2.33, z0 + .03), .0145, "wood_light", sides=6)
    b.lathe([(.024, 0), (.014, .03), (.026, .055), (0, .12)], (x0, 2.32, z0 + .03), "gold", 6)
    b.rod((x0 - .19, 2.275, z0 + .045), (x0 + .19, 2.275, z0 + .045), .011, "wood_light", sides=5)
    cols = (-1, -.6, -.2, .2, .6, 1)
    cloth = [[(x0 + .175 * k, y - low * (abs(k) - .55), z0 + .05 + .012 * r * sin(k * 3 + r)) for k in cols]
             for r, (y, low) in enumerate(((2.275, 0), (2.15, 0), (2.02, 0), (1.89, 0), (1.83, .13)))]
    b.sheet(cloth, "guild", .012)
    b.sheet([[(x, y, z + .003) for x, y, z in r[4:]] for r in cloth], "soot", .018)
    b.sheet([[(x, y, z + .003) for x, y, z in r[:2]] for r in cloth], "soot", .018)
    # A plain ring on both faces, where a guild's own sign can go one day.
    for f in (-1, 1):
        b.tube([(x0 + .062 * sin(a), 2.08 + .062 * cos(a), z0 + .044 + f * .014 + .012 * sin(.355 * 3 * sin(a) + 2)) for a in (i * tau / 10 for i in range(11))], .012, "soot", 4)
    for s, side in SIDES:
        other = half[-s]
        sh = part(m, n, "Shoulder_" + side, "Body")
        sh.ball((.25, .13, .27), (s * .275, 1.475, 0), "sallet", (0, 0, -s * .5), detail=2)
        sh.ball((.21, .1, .24), (s * .325, 1.42, 0), "sallet_dark", (0, 0, -s * .62), detail=2)
        arm_suit(n, side, other, "leather", .094, .076)
        u = n["UpperArm_" + side]
        for z in (-.11, -.18, -.25):
            u.tube([(0, 0, z + .03), (0, 0, z), (0, 0, z - .03)], [.084, .1, .084], other, 8)
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, .0), (0, 0, -.1), (0, 0, -.24)], [.088, .088, .07], "leather", 8)
        a.box((.09, .03, .2), (0, .075, -.115), "sallet", (-.06, 0, 0), bevel=.01, top=(.7, .95))
        a.ball((.13, .11, .13), (0, .02, .025), "sallet_dark")
        g = n["Leg_" + side]
        leg_suit(g, s, other, "leather", .108, .084)
        tail(g, s, ((1.04, .118), (.98, .15), (.86, .168), (.7, .185), (.645, .19)), half[s], 10, -.3, 1.2, .01)
        p = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        x = s * .135
        p.tube([(x, .39, -.008), (x, .28, -.004), (x, .11, .0)], [.097, .1, .086], "leather", 8)
        p.box((.1, .23, .03), (x, .255, -.1), "sallet", (.06, 0, 0), top=(1.1, 1), bevel=.01)
        p.ball((.15, .14, .1), (x, .445, -.07), "sallet_dark")


@model
def gear_road_guard(m):
    """Road guard: pointed nasal helm over a wound scarf, long dust coat split for walking, a blanket roll from the left
    shoulder to the right hip and a signal horn."""
    n = rig(m)
    m.color("coat", "786D57", .92)
    m.color("coat_dark", "5C5343", .95)
    m.color("scarf", "854631", .92)
    m.color("wool", "7F7767", .95)
    m.color("helm", "7A7F80", .5, .35)
    m.color("helm_dark", "55595A", .6, .3)
    m.node("NoCape", n["Body"])
    n["Head"].tube([(0, 1.46, .015), (0, 1.56, .01)], [.1, .1], "coat_dark", 9)
    n["Head"].ball((.23, .3, .25), (0, 1.69, -.005), "skin", detail=2)
    n["Head"].box((.036, .06, .04), (0, 1.67, -.13), "skin", top=(.6, .4), bevel=.008)
    for s in (-1, 1):
        n["Head"].ball((.03, .016, .02), (s * .046, 1.7, -.116), "charcoal")
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.155, 0), (.158, .05), (.142, .12), (.1, .2), (.045, .285), (0, .345)], (0, 1.725, .0), "helm", 12, (.04, 0, 0))
    h.lathe([(.166, 0), (.166, .036)], (0, 1.722, .0), "helm_dark", 12, (.04, 0, 0))
    h.box((.032, .13, .018), (0, 1.68, -.168), "helm_dark", (.04, 0, 0), top=(1.3, 1), bevel=.006)
    for i in range(4):
        a = pi / 4 + i * pi / 2
        h.tube([(.158 * sin(a), 1.76, -.158 * cos(a)), (.145 * sin(a), 1.845, -.145 * cos(a)), (.103 * sin(a), 1.925, -.103 * cos(a)), (0, 2.065, 0)], [.011, .011, .01, .006], "helm_dark", 4)
    # Mail over the neck, then the scarf: up to the chin, its ends down the back.
    h.sheet([[(x, y, z) for x, y, z in ring(y, w, d, 14) if z > -.05] for y, w, d in ((1.74, .16, .16), (1.64, .168, .17), (1.55, .19, .19))], "helm_dark", -.016)
    for y, r, lean, mat in ((1.575, .138, .012, "scarf"), (1.525, .158, -.014, "scarf"), (1.48, .175, .008, "scarf")):
        h.tube([(r * cos(a), y + lean * cos(a) - .012 * sin(a), .004 + r * .95 * sin(a)) for a in (i * tau / 14 for i in range(15))], .037, mat, 6)
    for x, low in ((.05, 1.08), (.115, 1.17)):
        h.tube([(x * .8, 1.5, .175), (x, 1.4, .24), (x * 1.1, 1.26, .275), (x * 1.3, low, .285)], [.03, .046, .05, .055], "scarf", 5, flat=.35)
    trunk(n, "coat_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    coat = ((1.49, .14, .105), (1.42, .232, .165), (1.29, .245, .193), (1.12, .23, .182), (.97, .238, .19))
    shell(t, coat, "coat", .02)
    # Riveted leather over the coat: scales of a brigandine in rows.
    for r, y in enumerate((1.4, 1.31, 1.22, 1.13)):
        for i in range(-2, 3):
            x = (i + (.5 if r % 2 else 0)) * .082
            if abs(x) < .2:
                px, py, pz = on(coat, x, y - .03, .012)
                t.box((.076, .1, .016), (px, py, pz), "hide", (.06, -x * 2.6, 0), bevel=.006)
                t.ball((.018, .018, .014), (px, py + .028, pz - .012), "helm")
    belt(t, 1.0, "leather", "iron", .25, .203, .075)
    # The horn on its cord, mouth forward.
    t.tube([(-.25, 1.0, .1), (-.29, .9, .08), (-.312, .845, .0), (-.31, .85, -.09), (-.305, .91, -.17)], [.012, .024, .036, .048, .062], "bone", 8)
    t.tube([(-.311, .8485, -.07), (-.31, .853, -.095)], [.052, .054], "gold", 8)
    t.tube([(-.3055, .9, -.158), (-.304, .925, -.186)], [.066, .068], "gold", 8)
    t.tube([(-.304, .925, -.18), (-.3037, .927, -.189)], [.056, .056], "charcoal", 8)
    t.tube([(-.25, 1.0, .1), (-.245, 1.02, .05)], .009, "leather", 4)
    t.tube([(-.308, .87, -.1), (-.26, .99, -.08)], .009, "leather", 4)
    # Purse for the toll.
    t.box((.045, .1, .11), (.262, .93, -.06), "hide", (0, 0, .06), bevel=.014)
    # Blanket roll: grey wool with a rust band near each end, tied at the hip.
    r = part(m, n, "Blanket", "Body")
    loop = []
    for i in range(21):
        a = i * tau / 20
        # The circle lies in a plane that leans from the left shoulder to the right hip.
        up = cos(a)
        loop.append((-.03 - .185 * up, 1.285 + .265 * up, .005 - (.262 if sin(a) > 0 else .245) * sin(a)))
    # Closed inside the shoulder, where the ends do not show.
    r.tube(loop, [.07 + .003 * (i % 2) for i in range(21)], "wool", 9)
    for i in (2, 17):
        r.tube(loop[i:i + 2], .077, "scarf", 9)
    for i in (6, 9, 11, 15):
        a, b = loop[i], loop[i + 1]
        r.tube([a, [p + (q - p) * .3 for p, q in zip(a, b)]], .076, "leather", 8)
    for s, side in SIDES:
        sh = part(m, n, "Shoulder_" + side, "Body")
        for i, mat in enumerate(("hide", "leather", "hide")):
            sh.ball((.22 - .025 * i, .1, .25 - .02 * i), (s * (.268 + .042 * i), 1.46 - .05 * i, 0), mat, (0, 0, -s * .55), detail=1)
        arm_suit(n, side, "coat", "leather", .09, .074)
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        # Gauntlet with a wide cuff.
        a.tube([(0, 0, -.03), (0, 0, -.1), (0, 0, -.25)], [.112, .088, .066], "hide", 9)
        a.tube([(0, 0, -.022), (0, 0, -.045)], [.117, .114], "leather", 9)
        a.box((.1, .04, .11), (0, .04, -.31), "hide", bevel=.012)
        g = n["Leg_" + side]
        leg_suit(g, s, "coat_dark", "leather", .104, .082)
        tail(g, s, ((1.04, .113), (.96, .148), (.82, .172), (.58, .2), (.36, .225)), "coat", 10, .12, 1.2)
        # Taller than .08 m: the knee cut drops narrower strips.
        tail(g, s, ((.445, .226), (.35, .24)), "scarf", 10, .12, 1.2)
        x = s * .135
        p = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        p.tube([(x, .4, -.008), (x, .25, .0), (x, .08, .002)], [.102, .096, .09], "leather", 8)
        p.tube([(x, .425, -.01), (x, .36, -.008)], [.12, .114], "hide", 8)


if __name__ == "__main__":
    main()
