"""Clothes of the people who live in the settlements (B18, B20): elder, trader, smith, healer, hunter, innkeeper.
Worn over chr_wanderer like claude_outfits, but the head stays bare: the game puts a face of the character sheet there, so
hats leave room for hair (nothing inside .125 m of the skull above the brow). Head and arms carry no armour,
so nothing on them is called Armor_* or Shoulder_*; "Head" or "Arm" in a name gives the part its hit zone.
Each trade is told apart by its outline first, its colour second. Materials ending in _skin take the colour of the person."""
from math import cos, pi, sin, tau

from kit import BUILDERS, main, model, noise
from claude_foes import arm_suit, leg_suit, trunk
from claude_outfits import SIDES, belt, part, rig, ring, shell

BUILDERS.clear()


def person(m):
    n = rig(m)
    m.color("hands_skin", "8C7361", .8)
    m.color("shirt", "857B68", .92)
    m.color("shoe", "3A2A20", .8)
    return n


def sleeves(m, n, mat, bare=False, up=.088, fore=.07, cap=None):
    """Arms with bare hands; bare rolls the sleeve up over the elbow. A cap on the shoulder covers the joint."""
    for s, side in SIDES:
        part(m, n, "ArmTop_" + side, "Body").ball((up * 2.45, up * 1.95, up * 2.2), (s * .255, 1.385, 0), cap or mat, (0, 0, -s * .6), detail=2)
        n["UpperArm_" + side].ball((up * 1.96,) * 3, (0, 0, .0), mat, detail=2)
        arm_suit(n, side, mat, "hands_skin", up, fore)
        if bare:
            a = n["Forearm_" + side]
            a.verts, a.faces, a.paints, a.mats = [], [], [], []
            a.ball((.135,) * 3, (0, 0, 0), "hands_skin")
            a.tube([(0, 0, 0), (0, 0, -.1), (0, 0, -.27)], [.062, .066, .046], "hands_skin", 8)
            a.box((.085, .08, .11), (0, 0, -.315), "hands_skin", bevel=.02)
            a.box((.033, .045, .08), (-s * .04, .025, -.33), "hands_skin", bevel=.012)
            u = n["UpperArm_" + side]
            for z in (-.27, -.305):
                u.tube([(0, 0, z), (0, 0, z - .035)], [up * 1.04, up * 1.08], mat, 8)


def robe(m, n, mat, hem, low=.05, wide=1.0):
    """Skirt in halves, one for each leg, so it opens at a step. The knee bends inside it."""
    for s, side in SIDES:
        g = n["Leg_" + side]
        g.tube([(s * .075, .95, 0), (s * .1, .8, 0), (s * .118, .56, 0), (s * .128, .42, 0)], [.108, .138, .15, .155 * wide], mat, 10)
        g.tube([(s * .128, .42, 0), (s * .14, .2, 0), (s * .145, low, .004)], [.155 * wide, .178 * wide, .2 * wide], mat, 10, rough=.004)
        g.tube([(s * .145, low + .045, .004), (s * .145, low - .01, .004)], [.2 * wide, .207 * wide], hem, 10)
        g.box((.105, .06, .12), (s * .135, .035, -.19), "shoe", top=(.75, .55), bevel=.016)
        # Hides the greaves of the body beneath.
        part(m, n, "Armor_Legs_" + side, "Leg_" + side).box((.09, .1, .09), (s * .135, .3, 0), mat)


def boots(m, n, s, side, mat, cuff, top=.36):
    x = s * .135
    g = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
    g.tube([(x, top, -.004), (x, .24, .002), (x, .1, .002)], [.1, .092, .086], mat, 8)
    g.tube([(x, top + .02, -.004), (x, top - .035, -.004)], [.112, .106], cuff, 8)


def flap(leg, s, mat, hem, low, out=.15):
    """One half of an apron, hung on its leg so that a step does not push through the cloth."""
    rows = []
    for y, z in ((.98, out + .03), (.8, out + .012), (.6, out + .008), (.42, out + .012), (low, out + .035)):
        wide = .235 + .03 * (.98 - y)
        rows.append([(s * (-.012 + (wide + .012) * k), y, -z + .13 * max(0, k - .35) ** 1.4) for k in (0, .25, .5, .75, 1)])
    leg.sheet(rows if s > 0 else [r[::-1] for r in rows], mat, -.016)
    leg.sheet([[(x, y + d, z - .004) for x, _, z in rows[-1][::s]] for y, d in ((low, .035), (low, -.006))], hem, -.02)


def curve(rows, x, y, out=0.0):
    """Point in front of a shell given by (y, half width, half depth) rows."""
    for (y0, w0, d0), (y1, w1, d1) in zip(rows, rows[1:]):
        if y >= y1:
            break
    k = min(1, max(0, (y0 - y) / (y0 - y1)))
    w, d = w0 + (w1 - w0) * k, d0 + (d1 - d0) * k
    return x, y, -d * max(0, 1 - (x / w) ** 2) ** .5 - out


@model
def gear_folk_elder(m):
    """Elder: tall felt cap in a fur ring, robe to the ground, fur stole, the chain and seal of the office."""
    n = person(m)
    m.color("robe", "64495A", .92)
    m.color("robe_dark", "4E3A48", .95)
    m.color("felt", "513E4A", .95)
    m.color("pelt", "8E816B", .95)
    m.color("pelt_dark", "6C604F", .95)
    h = part(m, n, "HeadWear", "Head")
    h.lathe([(.142, 0), (.15, .06), (.158, .2), (.15, .245), (.09, .262), (0, .264)], (0, 1.735, .012), "felt", 12, (.09, 0, 0), rough=.004)
    h.tube([(.15 * cos(a), 1.762 + .012 * sin(a), .008 + .152 * sin(a)) for a in (i * tau / 14 for i in range(15))], [.036 + .004 * noise(i % 14) for i in range(15)], "pelt", 6, rough=.007)
    h.tube([(.0, 1.8, -.155), (.0, 1.88, -.153), (0, 1.94, -.143)], [.008, .012, .008], "gold", 4)
    h.lathe([(.028, 0), (.024, .012), (0, .02)], (0, 1.86, -.152), "gold", 8, (-pi / 2, 0, 0))
    trunk(n, "robe_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    coat = ((1.5, .13, .1), (1.43, .228, .163), (1.28, .242, .192), (1.1, .222, .178), (.94, .225, .18))
    shell(t, coat, "robe", .02)
    t.sheet([[curve(coat, x * w, y, .012) for x in (-1, 0, 1)] for y, w in ((1.45, .03), (1.28, .055), (1.1, .055), (.95, .06))], "shirt", -.014)
    belt(t, 1.03, "robe_dark", "gold", .238, .192, .085)
    # The chain lies on the shoulders; the seal hangs over the breastbone.
    chain = [(-.2, 1.475, -.05), curve(coat, -.165, 1.4, .055), curve(coat, -.09, 1.3, .045), curve(coat, 0, 1.25, .04),
             curve(coat, .09, 1.3, .045), curve(coat, .165, 1.4, .055), (.2, 1.475, -.05)]
    t.tube(chain, .0135, "gold", 5)
    for a, b in zip(chain[1:], chain[2:-1]):
        t.ball((.042, .042, .03), [(p + q) / 2 for p, q in zip(a, b)], "gold")
    t.lathe([(.058, 0), (.058, .012), (.04, .02), (0, .022)], curve(coat, 0, 1.195, .035), "gold", 10, (-pi / 2, 0, 0))
    t.lathe([(.024, 0), (0, .012)], curve(coat, 0, 1.195, .056), "red", 6, (-pi / 2, 0, 0))
    # Decrees rolled up in the sash.
    for i, (x, tilt) in enumerate(((-.15, .5), (-.105, .3))):
        t.cyl(.024, .024, .27, (x, 1.06, -.185 - .012 * i), "paper", (.1, 0, tilt), 7)
        t.cyl(.028, .028, .025, (x, 1.06, -.185 - .012 * i), "red", (.1, 0, tilt), 7)
    f = part(m, n, "Stole", "Body")
    f.tube([(.215 * cos(a), 1.475 + .02 * sin(a), .02 + .15 * sin(a)) for a in (pi * i / 8 for i in range(9))], [.062, .068, .072, .072, .075, .072, .072, .068, .062], "pelt", 7, rough=.01)
    for s in (-1, 1):
        f.tube([(s * .215, 1.475, .02), (s * .195, 1.43, -.11), (s * .155, 1.3, -.2), (s * .14, 1.12, -.2), (s * .145, .98, -.205), (s * .15, .84, -.215)], [.062, .058, .05, .046, .048, .05], "pelt", 6, rough=.009, flat=1.15)
        for i in range(3):
            f.ball((.02, .05, .02), (s * (.12 + .03 * i), .82 - .01 * (i % 2), -.215), "pelt_dark")
    c = part(m, n, "Cape", "Body")
    cols = (-1, -.66, -.33, 0, .33, .66, 1)
    c.sheet([[(w * k, y, z - .07 * k * k + f * (1 if i % 2 else -1)) for i, k in enumerate(cols)] for y, w, z, f in
             ((1.47, .2, .165, .0), (1.25, .29, .23, .008), (.9, .32, .27, .014), (.5, .35, .31, .018), (.24, .37, .34, .02))], "robe_dark", .02)
    c.tube([(.37 * k, .235, .35 - .07 * k * k) for k in cols], .036, "pelt", 6, rough=.008)
    robe(m, n, "robe", "gold")
    sleeves(m, n, "robe")
    for s, side in SIDES:
        a = part(m, n, "ArmWear_" + side, "Forearm_" + side)
        a.tube([(0, 0, .0), (0, -.012, -.12), (0, -.035, -.245)], [.075, .09, .12], "robe", 8, flat=.8)
        a.tube([(0, -.033, -.235), (0, -.036, -.268)], [.126, .13], "pelt", 8, flat=.8, rough=.005)


@model
def gear_folk_trader(m):
    """Stallholder: wound turban with a plume, long open vest, broad sash, ledger bag and a pair of scales."""
    n = person(m)
    m.color("saffron", "98713A", .9)
    m.color("saffron_dark", "74552C", .92)
    m.color("teal", "3A5557", .9)
    m.color("teal_dark", "344A4C", .95)
    m.node("NoCape", n["Body"])
    h = part(m, n, "HeadWear", "Head")
    h.lathe([(.14, 0), (.145, .06), (.1, .13), (0, .155)], (0, 1.755, .01), "teal", 11)
    for i in range(4):
        # Each winding leans the other way.
        lean, y, r = .035 * (-1) ** i, 1.77 + .038 * i, .15 - .012 * max(0, i - 1)
        h.tube([(r * cos(a), y + lean * cos(a) + .01 * sin(a), .012 + r * sin(a)) for a in (k * tau / 14 for k in range(15))], .04, "saffron_dark" if i == 1 else "saffron", 6)
    h.lathe([(.03, 0), (.022, .014), (0, .02)], (0, 1.815, -.17), "gold", 8, (-pi / 2, 0, 0))
    h.tube([(0, 1.83, -.17), (.012, 1.95, -.155), (.02, 2.04, -.1), (.022, 2.07, -.04)], [.008, .026, .024, .003], "shirt", 5, flat=.35)
    h.tube([(-.05, 1.76, .14), (-.08, 1.66, .185), (-.085, 1.54, .19), (-.075, 1.44, .195)], [.03, .042, .044, .03], "saffron", 5, flat=.45)
    trunk(n, "shirt")
    t = part(m, n, "Armor_Torso", "Torso")
    vest = [(1.49, .15, .11), (1.42, .234, .17), (1.28, .247, .196), (1.08, .238, .187), (.95, .25, .2), (.76, .27, .225)]
    t.sheet([ring(y, w, d, 14, open_front=.6 + .35 * abs(y - 1.1)) for y, w, d in vest], "saffron", -.02)
    for s in (-1, 1):
        t.tube([p[0 if s > 0 else -1] for p in (ring(y, w + .006, d + .006, 14, open_front=.6 + .35 * abs(y - 1.1)) for y, w, d in vest)], .014, "teal", 5)
    t.tube(ring(.76, .272, .227, 14, open_front=.72), .015, "teal", 5)
    # Sash in folds, its ends hanging on the left.
    for i, mat in enumerate(("teal", "teal_dark", "teal")):
        t.tube(ring(1.07 - .042 * i, .238 + .004 * i, .195 + .004 * i, 14), .03, mat, 5, flat=.6)
    for i, x in enumerate((-.1, -.05)):
        t.slab([(-.03, 0), (.03, 0), (.042, -.3 - .05 * i), (-.042, -.3 - .05 * i)], .014, (x, 1.02, -.222 - .012 * i), "teal" if i else "teal_dark", (.04, 0, .05))
        for k in (-1, 0, 1):
            t.box((.012, .045, .012), (x + .017 + .026 * k, .7 - .05 * i, -.24 - .012 * i), "gold")
    # Ledger bag on a strap across the chest.
    t.tube([(.19, 1.47, .02), (.12, 1.4, -.17), (0, 1.27, -.212), (-.14, 1.12, -.19), (-.24, 1.02, -.06), (-.2, 1.1, .13), (0, 1.3, .2), (.15, 1.45, .13), (.19, 1.47, .02)], .016, "leather", 4)
    t.box((.12, .23, .27), (-.31, .86, .02), "hide", bevel=.025)
    t.box((.13, .13, .285), (-.312, .93, .02), "wood_dark", bevel=.02)
    t.box((.02, .04, .04), (-.38, .88, .02), "gold", bevel=.006)
    t.box((.05, .1, .2), (-.3, 1.01, .02), "paper", (0, 0, .08))
    t.box((.075, .1, .21), (-.3, 1.0, .03), "red", (0, 0, .08), bevel=.006)
    # Scales on the right hip.
    t.rod((.262, 1.04, -.04), (.3, .9, -.04), .008, "iron_dark", sides=4)
    t.rod((.3, .9, -.15), (.3, .9, .07), .0095, "gold", sides=5)
    for z in (-.145, .065):
        for d in (-.034, .034):
            t.rod((.3, .9, z), (.3, .765, z + d), .004, "iron_dark", sides=3)
        t.lathe([(.012, -.016), (.045, 0), (.05, .01)], (.3, .755, z), "gold", 9)
    # A fat purse beside the buckle.
    t.lathe([(.03, 0), (.058, .035), (.05, .08), (.018, .105), (.032, .125)], (.125, .885, -.235), "leather", 8)
    t.tube([(.125 + .022 * cos(a), .99, -.235 + .022 * sin(a)) for a in (k * tau / 7 for k in range(8))], .007, "gold", 4)
    sleeves(m, n, "shirt", up=.095, fore=.082)
    for s, side in SIDES:
        n["Forearm_" + side].tube([(0, 0, -.235), (0, 0, -.27)], [.075, .078], "teal", 8)
        x, g = s * .135, n["Leg_" + side]
        # Wide trousers gathered under the knee, shoes with a turned-up toe.
        g.tube([(x, .9, 0), (x, .76, 0), (x * 1.04, .58, 0), (x * 1.04, .44, 0)], [.112, .138, .148, .14], "teal_dark", 9, rough=.004)
        g.tube([(x * 1.04, .46, 0), (x * 1.03, .36, .004), (x, .27, .004), (x, .22, .002)], [.14, .142, .122, .085], "teal_dark", 9, rough=.004)
        g.tube([(x, .25, 0), (x, .05, 0)], [.068, .07], "shirt", 8)
        a = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        a.box((.12, .075, .22), (x, .038, -.06), "saffron_dark", top=(.75, .7), bevel=.016)
        a.tube([(x, .05, -.13), (x, .046, -.2), (x, .08, -.235), (x, .115, -.215)], [.043, .032, .018, 0], "saffron_dark", 6)


@model
def gear_folk_smith(m):
    """Smith: bare arms, scorched hide apron, gauntlets, a sledge slung over the back and tongs on the belt."""
    n = person(m)
    m.color("apron", "6E4830", .85)
    m.color("apron_dark", "4E3222", .9)
    m.color("wool", "5B5450", .95)
    m.color("band", "7A3428", .92)
    m.node("NoCape", n["Body"])
    h = part(m, n, "HeadWear", "Head")
    h.tube([(.118 * cos(a), 1.752 + .012 * sin(a), -.006 + .13 * sin(a)) for a in (i * tau / 14 for i in range(15))], .021, "band", 6, flat=.6)
    h.ball((.05, .045, .045), (.03, 1.76, .135), "band")
    for x, z in ((.03, .2), (.08, .185)):
        h.tube([(.03, 1.755, .14), (x, 1.7, z), (x * 1.15, 1.63, z + .005)], [.012, .024, .008], "band", 4, flat=.4)
    trunk(n, "wool")
    t = part(m, n, "Armor_Torso", "Torso")
    bib = ((1.45, .2, .15), (1.38, .24, .178), (1.25, .247, .2), (1.08, .24, .193), (.92, .25, .2))
    t.sheet([[(x, y, z) for x, y, z in ring(y, w, d, 10, open_front=0) if z < .02 + .2 * (y < 1.2)] for y, w, d in bib[:3]], "apron", -.022)
    shell(t, bib[2:], "apron", .022)
    t.sheet([[curve(bib, x, y + dy, .008) for x in (-.15, -.075, 0, .075, .15)] for y, dy in ((1.44, 0), (1.4, 0))], "apron_dark", -.02)
    for s in (-1, 1):
        # Straps cross on the back.
        t.tube([curve(bib, s * .14, 1.42, .012), (s * .155, 1.5, -.05), (s * .13, 1.51, .07), (s * .03, 1.37, .185), (-s * .13, 1.17, .185)], .019, "apron_dark", 4)
        t.ball((.036, .036, .024), curve(bib, s * .14, 1.42, .028), "iron")
    # Old burns.
    for i in range(6):
        t.ball((.05 + .02 * noise(i), .035, .012), curve(bib, .15 * noise(i, 4), 1.14 + .042 * i, .004), "char", (0, 0, noise(i, 2)))
    belt(t, .99, "apron_dark", "iron", .262, .212, .075)
    # Tongs on the left, small hammer on the right.
    for d in (-1, 1):
        t.tube([(-.272, 1.05, -.02 + d * .035), (-.285, .88, -.02 + d * .02), (-.288, .8, -.02), (-.29, .74, -.02 - d * .028), (-.288, .66, -.02 - d * .008)], [.011, .012, .015, .013, .009], "iron", 5)
    t.rod((.272, 1.03, -.03), (.29, .74, -.04), .014, "wood_light")
    t.box((.055, .06, .15), (.274, 1.06, -.03), "iron", bevel=.012)
    # The sledge: its head stands over the right shoulder.
    w = part(m, n, "Sledge", "Body")
    w.rod((-.2, .78, .235), (.235, 1.6, .225), .02, "wood_light", sides=7)
    w.box((.15, .16, .3), (.262, 1.65, .222), "iron", (0, 0, -.488), bevel=.026)
    for z in (.07, .374):
        w.box((.165, .175, .022), (.262, 1.65, z), "iron_dark", (0, 0, -.488), bevel=.008)
    w.tube([(-.17, 1.4, .13), (-.02, 1.24, .22), (.03, 1.2, .262), (.06, 1.21, .262), (.05, 1.24, .21)], .013, "leather", 4)
    # Kerchief at the neck.
    k = part(m, n, "Kerchief", "Body")
    k.tube([(.1 * cos(a), 1.5 + .025 * sin(a), .012 + .1 * sin(a)) for a in (i * tau / 12 for i in range(13))], .032, "band", 6, flat=.8)
    k.slab([(-.075, .02), (.075, .02), (.01, -.1), (-.01, -.1)], .018, (0, 1.485, -.12), "band", (-.35, 0, 0))
    sleeves(m, n, "wool", bare=True, up=.098)
    for s, side in SIDES:
        a = part(m, n, "ArmWear_" + side, "Forearm_" + side)
        a.tube([(0, 0, -.1), (0, 0, -.19), (0, 0, -.27)], [.1, .078, .07], "apron_dark", 8)
        a.tube([(0, 0, -.085), (0, 0, -.11)], [.106, .104], "apron", 8)
        a.box((.106, .1, .13), (0, 0, -.32), "apron_dark", bevel=.026)
        a.box((.045, .06, .09), (-s * .048, .028, -.335), "apron_dark", bevel=.014)
        g = n["Leg_" + side]
        leg_suit(g, s, "wool", "shoe")
        flap(g, s, "apron", "apron_dark", .33)
        boots(m, n, s, side, "shoe", "apron_dark", .3)
        # Iron toe cap.
        n_boot = part(m, n, "LegWear_" + side, "Leg_" + side)
        n_boot.box((.14, .08, .1), (s * .135, .042, -.155), "iron_dark", top=(.75, .5), bevel=.016, shift=(0, .015))
    guard = part(m, n, "ArmGuard", "Body")
    for i in range(3):
        guard.ball((.25 - .028 * i, .115, .27 - .02 * i), (-(.262 + .045 * i), 1.47 - .048 * i, 0), "apron" if i % 2 else "apron_dark", (0, 0, .5))


@model
def gear_folk_healer(m):
    """Healer: white robe under a green hood and mantle, vials across the chest, a basket of herbs on the hip."""
    n = person(m)
    m.color("linen", "9A9382", .92)
    m.color("linen_dark", "7F7767", .95)
    m.color("sage", "586C52", .92)
    m.color("sage_dark", "455744", .95)
    m.color("lilac", "85709A", .9)
    m.color("tonic", "4F9A6A", .3)
    m.color("wine", "8E3440", .3)
    h = part(m, n, "HeadWear", "Head")
    # Hood: tight over the crown, wide over the shoulders, open round the face.
    h.sheet([ring(y, w, d, 14, 0, b, gap) for y, w, d, b, gap in ((1.832, .055, .06, .02, .5), (1.8, .11, .12, .02, .9), (1.745, .132, .14, .02, 1.25), (1.65, .137, .14, .025, 1.5),
                                                                (1.56, .14, .135, .035, 1.35), (1.5, .165, .15, .05, 1.1), (1.42, .215, .18, .06, 1.2))], "sage", .018)
    h.ball((.13, .05, .15), (0, 1.832, .012), "sage")
    # White lining rolled back round the face, soft point at the back.
    edge = [(1.42, .155, -.115), (1.5, .118, -.105), (1.57, .112, -.085), (1.65, .108, -.09), (1.735, .1, -.095), (1.785, .07, -.112)]
    h.tube([(x, y, z) for y, x, z in edge] + [(0, 1.806, -.12)] + [(-x, y, z) for y, x, z in edge[::-1]], .019, "linen", 6)
    h.tube([(0, 1.8, .1), (0, 1.74, .2), (0, 1.66, .235)], [.085, .05, 0], "sage", 7)
    trunk(n, "linen_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    gown = ((1.5, .13, .1), (1.43, .226, .16), (1.28, .236, .187), (1.1, .212, .172), (.93, .222, .18))
    shell(t, gown, "linen", .02)
    # Long front and back panels, narrower than the skirt so that it can open beside them.
    for f in (-1, 1):
        rows = [[(x * w, y, f * (d + .01 * cos(x * 3))) for x in (-1, -.5, 0, .5, 1)] for y, w, d in ((1.42, .1, .175), (1.28, .12, .2), (1.05, .115, .187), (.8, .125, .195), (.55, .14, .215))]
        t.sheet(rows if f < 0 else [r[::-1] for r in rows], "sage", -.016)
        t.sheet([[(.142 * x, y, f * (d + .004 + .01 * cos(x * 3))) for x in (-1, -.5, 0, .5, 1)][::-f] for y, d in ((.59, .212), (.54, .217))], "linen", -.02)
    belt(t, 1.02, "hide", "gold", .228, .2, .05)
    # Vials on a strap.
    line = [curve(gown, x, y, out) for x, y, out in ((-.17, 1.43, .02), (-.1, 1.34, .035), (0, 1.22, .035), (.1, 1.11, .035), (.17, 1.04, .03))]
    t.tube([(-.16, 1.49, .02), *line, (.23, 1.0, .02), (.1, 1.2, .2), (-.1, 1.44, .15), (-.16, 1.49, .02)], .02, "hide", 4)
    for i, mat in enumerate(("tonic", "amber", "wine", "lilac")):
        k = (i + .6) / 4 * (len(line) - 1)
        a, b = line[int(k)], line[min(int(k) + 1, len(line) - 1)]
        x, y, z = (p + (q - p) * (k % 1) for p, q in zip(a, b))
        t.lathe([(.017, -.055), (.023, -.045), (.023, .0), (.01, .02), (.012, .032)], (x, y, z - .025), mat, 7)
        t.cyl(.011, .011, .02, (x, y + .038, z - .025), "wood_light", sides=6)
    # Basket on the left hip, herbs standing out of it.
    b = part(m, n, "Basket", "Body")
    at = (-.32, .82, .0)
    b.lathe([(.07, 0), (.1, .06), (.105, .16), (.095, .16), (.09, .1)], at, "straw", 9, squash=1.25)
    for y in (.05, .1, .15):
        b.tube([(at[0] + .108 * cos(a), at[1] + y, .134 * sin(a)) for a in (k * tau / 10 for k in range(11))], .009, "wood", 4)
    b.tube([(-.31, .97, -.12), (-.27, 1.02, -.08), (-.235, 1.03, 0), (-.27, 1.02, .08), (-.31, .97, .12)], .012, "hide", 4)
    for i in range(9):
        a = i * 2.4
        x, z, tall = at[0] + .055 * cos(a), .08 * sin(a), .2 + .05 * noise(i)
        tip = (x - .035 * abs(cos(a)), .93 + tall, z * 1.6)
        b.tube([(x, .93, z), tip], [.007, .005], "leaf", 3)
        if i % 3:
            for k in (.55, .8, 1):
                b.ball((.055, .03, .05), (x + (tip[0] - x) * k, .93 + tall * k, z + (tip[2] - z) * k), "sage" if i % 2 else "leaf", (0, i + k * 5, .5 * noise(i, k)))
        else:
            b.lathe([(.02, 0), (.026, .02), (0, .09)], (tip[0], tip[1] - .02, tip[2]), "lilac", 5)
    # Rolled bandages on the right.
    for i in range(2):
        t.cyl(.036, .036, .06, (.245, .955 - .02 * i, -.07 + .085 * i), "linen", (0, 0, pi / 2), 9)
        t.cyl(.014, .014, .064, (.246, .955 - .02 * i, -.07 + .085 * i), "red", (0, 0, pi / 2), 6)
    c = part(m, n, "Cape", "Body")
    shell(c, [(1.5, .16, .13, 14, 0, .02, 1.0), (1.44, .29, .185, 14, 0, .02, 1.0), (1.33, .375, .225, 14, 0, .02, 1.2), (1.16, .4, .25, 14, 0, .02, 1.5)], "sage", .018)
    c.tube(ring(1.155, .403, .253, 14, 0, .02, 1.5), .016, "sage_dark", 5)
    c.ball((.045, .045, .03), (-.075, 1.44, -.165), "gold")
    c.tube([(-.13, 1.45, -.14), (0, 1.43, -.185), (.13, 1.45, -.14)], .012, "sage_dark", 4)
    robe(m, n, "linen", "sage", wide=.95)
    sleeves(m, n, "linen", up=.084, cap="sage")
    for s, side in SIDES:
        a = part(m, n, "ArmWear_" + side, "Forearm_" + side)
        a.tube([(0, 0, -.19), (0, 0, -.255)], [.07, .076], "sage", 8)


@model
def gear_folk_hunter(m):
    """Hunter: the head and hide of a wolf over the shoulders, quiver and bow on the back, a hare on the belt."""
    n = person(m)
    m.color("wolf", "6A655E", .95)
    m.color("wolf_dark", "4C4844", .95)
    m.color("wolf_light", "8A8478", .95)
    m.color("jerkin", "5B5A38", .88)
    m.color("jerkin_dark", "42402B", .92)
    h = part(m, n, "HeadWear", "Head")
    # The wolf's scalp sits like a hood: muzzle over the brow, ears up.
    h.sheet([ring(y, w, d, 14, 0, b, gap) for y, w, d, b, gap in ((1.845, .05, .06, .02, .3), (1.81, .115, .125, .02, .7), (1.745, .14, .146, .025, 1.3), (1.65, .148, .15, .03, 1.75), (1.55, .16, .155, .045, 1.8), (1.46, .2, .175, .06, 2.0))], "wolf", .022)
    h.ball((.21, .1, .24), (0, 1.825, .0), "wolf", rough=.008)
    h.box((.125, .075, .16), (0, 1.815, -.155), "wolf", (-.12, 0, 0), top=(.7, .85), bevel=.018, rough=.004)
    h.box((.085, .05, .09), (0, 1.798, -.25), "wolf_light", (-.12, 0, 0), top=(.75, .85), bevel=.014)
    h.ball((.04, .028, .028), (0, 1.815, -.3), "charcoal")
    for s in (-1, 1):
        h.ball((.024, .014, .03), (s * .053, 1.848, -.17), "charcoal", (0, 0, -s * .4))
        h.lathe([(.042, 0), (.038, .045), (0, .125)], (s * .078, 1.85, .02), "wolf_dark", 5, (.12, 0, -s * .22), squash=.55)
        h.lathe([(.026, .01), (0, .09)], (s * .08, 1.858, .003), "wolf_light", 4, (.12, 0, -s * .22), squash=.4)
        for i in range(3):
            h.lathe([(.008, 0), (0, .03)], (s * (.026 + .007 * i), 1.775, -.265 + .035 * i), "bone", 4, (pi, 0, 0))
        for i in range(4):
            h.shard(.1, .03, (s * (.135 + .008 * i), 1.72 - .07 * i, -.03), "wolf_light" if i % 2 else "wolf", (pi - .2, 0, s * .25), 4)
    c = part(m, n, "Cape", "Body")
    cols = (-1, -.7, -.4, -.13, .13, .4, .7, 1)
    c.sheet([[(w * k, y - (.09 * abs(noise(i, 7)) if low else 0), z - .06 * k * k) for i, k in enumerate(cols)] for y, w, z, low in
             ((1.5, .19, .15, 0), (1.38, .3, .195, 0), (1.15, .3, .235, 0), (.9, .27, .255, 0), (.72, .22, .27, 1))], "wolf", .03)
    # Ruff over the shoulders, darker ridge down the middle, hind paws and the tail.
    for i in range(18):
        a = -.45 + i * (pi + .9) / 17
        c.shard(.17 + .03 * noise(i), .05, (.24 * cos(a), 1.475, .02 + .14 * sin(a)), ("wolf", "wolf_dark", "wolf_light")[i % 3], (pi - .75 * sin(a), 0, .85 * cos(a)), 4)
    for i in range(7):
        c.shard(.15, .045, (.02 * noise(i), 1.36 - .085 * i, .215 + .011 * i), "wolf_dark", (pi - .2, 0, .25 * noise(i, 1)), 4)
    c.tube([(0, .8, .27), (.02, .62, .3), (.03, .45, .31), (.02, .32, .3)], [.035, .055, .05, 0], "wolf_dark", 6, rough=.012)
    for s in (-1, 1):
        c.tube([(s * .21, .82, .22), (s * .24, .68, .22), (s * .23, .58, .21)], [.04, .03, .03], "wolf", 5, rough=.005)
        # Forepaws knotted on the chest.
        c.tube([(s * .23, 1.47, -.07), (s * .15, 1.41, -.19), (s * .03, 1.35, -.225), (-s * .05, 1.27, -.235), (-s * .06, 1.2, -.23)], [.05, .042, .032, .03, .034], "wolf" if s > 0 else "wolf_dark", 6, rough=.005)
    trunk(n, "jerkin_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    coat = ((1.48, .14, .105), (1.42, .228, .163), (1.28, .24, .19), (1.08, .224, .178), (.95, .24, .19), (.78, .262, .212))
    shell(t, coat, "jerkin", .02)
    t.tube(ring(.785, .264, .214, 14), .02, "wolf_light", 5, rough=.007)
    for i in range(4):
        t.box((.1, .014, .014), curve(coat, 0, 1.17 - .055 * i, .008), "shirt", (0, 0, .3 * (-1) ** i))
    belt(t, .99, "leather", "iron", .25, .2, .06)
    t.box((.045, .2, .035), (.255, .88, -.07), "leather", (.15, 0, .08), bevel=.008)
    t.rod((.247, .97, -.085), (.24, 1.07, -.1), .014, "bone", sides=6)
    # Hare hung by its feet from the left side.
    t.tube([(-.255, .97, -.08), (-.29, .86, -.09), (-.3, .74, -.085), (-.298, .66, -.085)], [.016, .042, .05, .026], "fur", 7, rough=.004)
    t.ball((.055, .07, .055), (-.298, .625, -.09), "fur")
    for d in (-1, 1):
        t.tube([(-.298, .605, -.09 + d * .014), (-.3, .53, -.09 + d * .026), (-.298, .48, -.085 + d * .022)], [.008, .014, 0], "hide", 4)
    b = part(m, n, "Quiver", "Body")
    lean = .42
    b.cyl(.052, .066, .5, (.07, 1.2, .3), "hide", (0, 0, -lean), 9)
    for d in (-.22, .22):
        b.cyl(.068, .07, .035, (.07 + d * sin(lean), 1.2 + d * cos(lean), .3), "leather", (0, 0, -lean), 9)
    for i in range(5):
        a = i * tau / 5
        x, z = .172 + .032 * cos(a), .3 + .032 * sin(a)
        far = .23 + .03 * noise(i)
        end = (x + far * sin(lean), 1.43 + far * cos(lean), z)
        b.rod((x, 1.43, z), end, .006, "wood_light", sides=4)
        b.box((.05, .085, .005), (end[0] - .02, end[1] - .045, z), "red" if i % 2 else "shirt", (0, a, -lean))
    # The bow lies the other way across.
    b.tube([(.36, .72, .33), (.24, .86, .37), (.09, 1.06, .385), (-.05, 1.25, .38), (-.17, 1.46, .37), (-.25, 1.64, .345), (-.35, 1.78, .33)], [.008, .016, .019, .021, .019, .016, .008], "wood", 6)
    b.rod((.355, .725, .33), (-.345, 1.775, .33), .0035, "shirt", sides=3)
    sleeves(m, n, "jerkin_dark", up=.084, fore=.068)
    for s, side in SIDES:
        a = part(m, n, "ArmWear_" + side, "Forearm_" + side)
        a.tube([(0, 0, -.06), (0, 0, -.23)], [.08, .064], "hide", 8)
        for z in (-.09, -.145, -.2):
            a.tube([(0, 0, z), (0, 0, z - .016)], [.082 - .1 * (-z - .08)] * 2, "leather", 8)
        x = s * .135
        leg_suit(n["Leg_" + side], s, "jerkin_dark", "shoe", .108, .084)
        g = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        g.tube([(x, .37, -.004), (x, .24, .002), (x, .09, .002)], [.096, .098, .088], "hide", 8)
        g.tube([(x, .4, -.004), (x, .345, -.004)], [.118, .112], "wolf_light", 8, rough=.009)
        for i in range(3):
            g.tube([(x, .3 - .07 * i, 0), (x, .28 - .07 * i, 0)], [.103 - .003 * i] * 2, "leather", 8)


@model
def gear_folk_innkeeper(m):
    """Innkeeper: round belly in a red waistcoat, long white apron, towel on the shoulder, tankard and keys."""
    n = person(m)
    m.color("brick", "7C4538", .9)
    m.color("brick_dark", "5A342B", .92)
    m.color("white", "A0988A", .92)
    m.color("white_dark", "807766", .95)
    m.color("trousers", "4C433A", .95)
    m.node("NoCape", n["Body"])
    trunk(n, "shirt")
    t = part(m, n, "Armor_Torso", "Torso")
    vest = ((1.48, .15, .11), (1.41, .232, .168), (1.28, .247, .205), (1.13, .255, .235), (1.0, .255, .232), (.86, .238, .19))
    t.sheet([ring(y, w, d, 14, open_front=gap) for (y, w, d), gap in zip(vest, (1.3, .9, .5, .16, .16, .3))], "brick", -.02)
    n["Torso"].lathe([(.16, .77), (.178, .84), (.18, .95)], (0, 0, .002), "trousers", 12, squash=.86)
    # Shirt in the opening, buttons that hold with difficulty.
    t.sheet([[curve(vest, x * w, y, -.006) for x in (-1, 0, 1)] for y, w in ((1.46, .1), (1.38, .11), (1.28, .09), (1.13, .05))], "shirt", -.012)
    for i in range(4):
        t.ball((.026, .026, .018), curve(vest, .022, 1.21 - .055 * i, .012), "gold")
    for s in (-1, 1):
        t.slab([(0, .05), (s * .05, .01), (s * .035, -.1), (0, -.13)], .014, curve(vest, s * .105, 1.4, .014), "brick_dark", (-.25, -s * .5, 0))
    t.tube(ring(1.02, .262, .24, 14), .022, "white_dark", 5)
    t.ball((.06, .05, .04), (.02, 1.02, .255), "white_dark")
    for s in (-1, 1):
        t.tube([(.02, 1.02, .26), (.02 + s * .05, .93, .27), (.02 + s * .06, .82, .265)], [.01, .026, .012], "white_dark", 4, flat=.4)
    # Tankard on the right hip, keys on the left.
    t.lathe([(.05, 0), (.053, .02), (.045, .035), (.046, .12), (.052, .135)], (.315, .82, -.05), "wood_light", 9)
    for y in (.845, .925):
        t.cyl(.052, .052, .014, (.315, y, -.05), "iron", sides=9)
    t.ball((.085, .035, .085), (.315, .96, -.05), "white")
    t.tube([(.36, .935, -.05), (.405, .92, -.05), (.405, .865, -.05), (.362, .85, -.05)], .01, "wood", 5)
    t.tube([(.3, .97, -.05), (.27, 1.03, -.04)], .01, "leather", 4)
    t.tube([(-.285, .955 + .045 * cos(a), -.03 + .045 * sin(a)) for a in (i * tau / 9 for i in range(10))], .008, "iron", 4)
    for i, z in enumerate((-.055, -.03, -.005)):
        t.rod((-.288, .915, z), (-.292, .8 - .02 * (i % 2), z * 1.3), .008, "gold" if i == 1 else "iron", sides=4)
        t.box((.01, .03, .028), (-.292, .815 - .02 * (i % 2), z * 1.3 - .012), "gold" if i == 1 else "iron")
    # Towel over the left shoulder.
    w = part(m, n, "Towel", "Body")
    w.sheet([[(x, y + (.012 if i % 2 else 0), z) for i, x in enumerate((-.235, -.19, -.145, -.1))] for y, z in ((1.12, -.255), (1.3, -.225), (1.42, -.185), (1.5, -.09), (1.52, .02), (1.47, .13), (1.33, .185), (1.18, .2))], "white", .02)
    for y, z in ((1.165, -.256), (1.2, -.249)):
        w.box((.14, .014, .01), (-.167, y, z), "brick")
    h = part(m, n, "HeadWear", "Head")
    h.tube([(.122 * cos(a), 1.765 + .02 * sin(a), -.002 + .13 * sin(a)) for a in (i * tau / 14 for i in range(15))], .02, "brick_dark", 6)
    h.ball((.33, .115, .34), (.022, 1.815, .012), "brick", (.1, 0, -.16), detail=2, rough=.005)
    h.ball((.03, .025, .03), (.032, 1.874, .015), "brick_dark")
    sleeves(m, n, "shirt", bare=True, up=.092)
    for s, side in SIDES:
        g = n["Leg_" + side]
        leg_suit(g, s, "trousers", "shoe")
        flap(g, s, "white", "white_dark", .35, .165)
        boots(m, n, s, side, "shoe", "trousers", .25)


if __name__ == "__main__":
    main()
