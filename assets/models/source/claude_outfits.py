"""Outfits laid over chr_wanderer (docs/ART_GUIDE.md, "Takim baglama"): same node names, parents and pivots.
A mesh replaces the body's mesh of the same name; a name the body does not have is added. NoCape hides the cape."""
from math import cos, pi, sin, tau

from kit import main, model, noise

SIDES = ((-1, "L"), (1, "R"))


def rig(m):
    root = m.node("Body")
    n = {"Body": root, "Head": m.node("Head", root), "Torso": m.node("Torso", root)}
    for s, side in SIDES:
        n["Leg_" + side] = m.node("Leg_" + side, root, (s * .135, .8, 0))
        n["Forearm_" + side] = m.node("Forearm_" + side)
        n["UpperArm_" + side] = m.node("UpperArm_" + side)
    return n


def part(m, n, name, parent):
    pivot = (0, 0, 0) if not parent.startswith("Leg") else ((-1 if parent.endswith("L") else 1) * .135, .8, 0)
    return m.node(name, n[parent], pivot)


def ring(y, wide, deep, k=10, front=0, back=0, open_front=0):
    """Points round the body at height y; open_front leaves that many radians free at the front."""
    span = tau - open_front
    out = []
    for i in range(k + 1):
        a = -pi / 2 + open_front / 2 + span * i / k
        z = sin(a) * deep
        out.append((cos(a) * wide, y, z + (front if z < 0 else back)))
    return out


def shell(n, rows, mat, thick=.02):
    """Closed coat through (y, half width, half depth) rows, top to bottom."""
    n.sheet([ring(*row) for row in rows], mat, -thick)


def apron(n, mat, trim, low, wide=.21, bib=1.36):
    rows = []
    for y, w, z in ((bib, .13, -.2), (1.15, .19, -.205), (.98, wide, -.19), (.8, wide + .02, -.195), (low, wide + .035, -.225)):
        rows.append([(w * k, y - .02 * abs(k), z + .1 * k * k) for k in (-1, -.5, 0, .5, 1)])
    n.sheet(rows, mat, -.018)
    n.tube([(-.13, bib - .01, -.12), (0, bib + .012, -.215), (.13, bib - .01, -.12)], .012, trim, 4)
    for s in (-1, 1):
        n.tube([(s * .12, bib, -.12), (s * .15, 1.53, -.02), (s * .06, 1.5, .13)], .014, trim, 4)


def belt(n, y, mat, buckle="gold", wide=.225, deep=.18, tall=.05):
    pts = ring(y, wide, deep, 12)
    n.sheet([[(x, y + tall / 2, z) for x, _, z in pts], [(x, y - tall / 2, z) for x, _, z in pts]], mat, -.018)
    n.box((.07, .06, .02), (0, y, -deep - .012), buckle, bevel=.008)


def cuirass(n, mat, trim, rib=True):
    shell(n, [(1.47, .15, .1), (1.42, .225, .17), (1.3, .245, .2), (1.16, .232, .19), (1.05, .225, .175)], mat, .02)
    n.sheet([ring(1.075, .235, .19, 12), ring(1.03, .243, .198, 12)], trim, -.02)
    n.sheet([ring(1.485, .13, .1, 12), ring(1.445, .19, .135, 12)], trim, -.02)
    if rib:
        n.box((.02, .32, .02), (0, 1.26, -.208), trim, (.05, 0, 0))


def pauldron(n, s, mat, trim, k=1.0):
    for i in range(3):
        n.ball((.23 * k - .03 * i, .11, .26 * k - .02 * i), (s * (.27 + .045 * i), 1.47 - .045 * i, 0), mat if i else trim, (0, 0, -s * .5), detail=1)


def bracer(n, mat, trim):
    n.tube([(0, 0, -.03), (0, 0, -.12), (0, 0, -.21)], [.088, .082, .07], mat, 8)
    for z in (-.035, -.2):
        n.tube([(0, 0, z), (0, 0, z - .022)], [.093 if z > -.1 else .078] * 2, trim, 8)


def greave(n, s, mat, trim):
    x = s * .135
    n.tube([(x, .49, -.01), (x, .34, -.015), (x, .16, -.005)], [.105, .1, .082], mat, 8)
    n.ball((.13, .13, .1), (x, .5, -.09), trim)
    n.tube([(x, .19, -.005), (x, .15, -.005)], [.092, .092], trim, 8)


@model
def gear_guard(m):
    """Town guard: blue tabard over mail, kettle hat, badge."""
    n = rig(m)
    m.color("tabard", "2F4468", .9)
    m.color("mail", "4A4F54", .6, .6)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.23, 0), (.225, .02), (.165, .035), (.155, .1), (.1, .17), (0, .19)], (0, 1.715, 0), "iron", 12)
    h.lathe([(.158, 0), (.158, .03)], (0, 1.75, 0), "tabard", 12)
    h.tube([(-.155, 1.72, -.02), (-.125, 1.57, -.06), (0, 1.52, -.09), (.125, 1.57, -.06), (.155, 1.72, -.02)], .012, "leather", 4)
    t = part(m, n, "Armor_Torso", "Torso")
    shell(t, [(1.5, .14, .1), (1.43, .232, .165), (1.28, .248, .195), (1.1, .235, .185), (.93, .24, .19)], "mail", .018)
    for front in (-1, 1):
        rows = [[(x, y, front * (d + .012 * cos(x * 9))) for x in (-w, -w / 2, 0, w / 2, w)] for y, w, d in
                ((1.47, .12, .14), (1.3, .15, .212), (1.08, .155, .205), (.92, .165, .205), (.66, .19, .23))]
        t.sheet(rows if front < 0 else [r[::-1] for r in rows], "tabard", -.016)
    belt(t, 1.0, "leather", "steel", .248, .205)
    t.slab([(-.075, .06), (.075, .06), (.075, -.01), (0, -.1), (-.075, -.01)], .02, (0, 1.29, -.232), "gold")
    t.slab([(-.045, .035), (.045, .035), (.045, -.01), (0, -.065), (-.045, -.01)], .02, (0, 1.29, -.24), "tabard")
    t.lathe([(.05, 0), (.065, .02), (.02, .06), (0, .08)], (.23, .96, -.1), "gold", 8, (pi, 0, 0))
    for s, side in SIDES:
        pauldron(part(m, n, "Shoulder_" + side, "Body"), s, "iron", "iron_dark", .9)


@model
def gear_holy_guard(m):
    """Temple guard: pale plate, gilded sun, winged closed helm, white mantle."""
    n = rig(m)
    m.color("pale", "A9A493", .5, .45)
    m.color("mantle", "B9B19A", .9)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.14, 0), (.155, .06), (.158, .2), (.12, .31), (0, .37)], (0, 1.5, 0), "pale", 10)
    h.box((.03, .32, .05), (0, 1.69, -.15), "gold", bevel=.008)
    for s in (-1, 1):
        h.box((.075, .02, .03), (s * .055, 1.705, -.146), "charcoal", (0, -s * .35, 0))
        for i in range(3):
            h.box((.012, .1 + .055 * i, .045), (s * .165, 1.76 + .035 * i, .0 + .042 * i), "gold", (-.45, 0, -s * .15), top=(1, .3))
        for i in range(4):
            h.box((.01, .05, .012), (s * (.035 + .025 * i), 1.6, -.148 + .012 * i), "charcoal")
    h.lathe([(.02, 0), (0, .12)], (0, 1.85, 0), "gold", 6)
    t = part(m, n, "Armor_Torso", "Torso")
    cuirass(t, "pale", "gold")
    t.cyl(.07, .07, .02, (0, 1.32, -.212), "gold", (pi / 2 + .06, 0, 0), 12)
    for i in range(8):
        a = i * tau / 8
        t.lathe([(.016, 0), (0, .06)], (.07 * sin(a), 1.32 + .07 * cos(a), -.214), "gold", 4, (0, 0, -a), squash=.4)
    for i in range(6):
        a = -pi / 2 + (i - 2.5) * .55
        t.box((.11, .22, .022), (.225 * cos(a), .92, .19 * sin(a)), "pale", (.1, -a - pi / 2, 0), top=(.85, 1), bevel=.006)
    belt(t, 1.03, "leather", "gold", .238, .195)
    c = part(m, n, "Cape", "Body")
    c.sheet([[(w * k, y, z - .05 * k * k) for k in (-1, -.6, -.2, .2, .6, 1)] for y, w, z in
             ((1.5, .2, .15), (1.3, .29, .23), (1.0, .32, .27), (.7, .35, .3), (.42, .38, .34))], "mantle", .02)
    for s, side in SIDES:
        pauldron(part(m, n, "Shoulder_" + side, "Body"), s, "pale", "gold", 1.08)
        bracer(part(m, n, "Armor_Arms_" + side, "Forearm_" + side), "pale", "gold")
        greave(part(m, n, "Armor_Legs_" + side, "Leg_" + side), s, "pale", "gold")


@model
def gear_guide(m):
    """Road guide: wide hat, travelling cloak, pack with bedroll and lantern."""
    n = rig(m)
    m.color("felt", "4E5238", .95)
    m.color("cloak", "3F472F", .95)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.29, .02), (.27, .0), (.15, .02), (.145, .1), (.11, .17), (0, .165)], (0, 1.75, .01), "felt", 11, (.06, 0, 0), rough=.006)
    h.lathe([(.155, 0), (.152, .03)], (0, 1.775, .01), "leather", 11, (.06, 0, 0))
    h.tube([(.14, 1.8, .02), (.2, 1.9, .08), (.23, 1.99, .17)], [.008, .022, .002], "red", 4, flat=.4)
    c = part(m, n, "Cape", "Body")
    shell(c, [(1.53, .12, .1, 10, 0, 0, .7), (1.46, .25, .17, 10, 0, 0, .7), (1.3, .33, .22, 10, 0, 0, .9), (1.12, .36, .25, 10, 0, 0, 1.2), (.98, .37, .27, 10, 0, 0, 1.5)], "cloak", .02)
    c.ball((.05, .05, .03), (0, 1.48, -.13), "gold")
    p = part(m, n, "Pack", "Body")
    p.box((.34, .4, .19), (0, 1.2, .33), "hide", bevel=.045, rough=.006)
    p.box((.36, .13, .21), (0, 1.38, .33), "leather", bevel=.04)
    p.cyl(.075, .075, .48, (0, 1.51, .33), "canvas", (0, 0, pi / 2), 9)
    for s in (-1, 1):
        p.cyl(.082, .082, .035, (s * .14, 1.51, .33), "leather", (0, 0, pi / 2), 9)
        p.box((.03, .24, .02), (s * .1, 1.2, .43), "leather")
        p.box((.09, .16, .12), (s * .2, 1.13, .33), "hide", bevel=.02)
    p.cyl(.035, .035, .08, (.23, .99, .36), "amber", sides=6)
    for y in (.94, 1.045):
        p.cyl(.045, .045, .015, (.23, y, .36), "iron_dark", sides=6)
    p.rod((-.24, 1.0, .33), (-.24, 1.72, .33), .014, "wood_light")
    t = part(m, n, "Armor_Torso", "Torso")
    shell(t, [(1.46, .15, .11), (1.4, .228, .165), (1.25, .24, .185), (1.06, .23, .178)], "leather", .016)
    t.box((.05, .5, .02), (0, 1.24, -.196), "hide", (.0, 0, .75))
    belt(t, 1.0, "hide", "gold", .235, .185)


@model
def gear_crew(m):
    """Siege crew: leather apron, shoulder cloth, tool belt, cap and goggles."""
    n = rig(m)
    m.color("sash", "8A5A24", .9)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.15, 0), (.158, .05), (.13, .13), (0, .17)], (0, 1.71, .0), "leather", 10, rough=.004)
    h.box((.2, .015, .1), (0, 1.725, -.18), "leather", (.15, 0, 0), bevel=.006)
    for s in (-1, 1):
        h.lathe([(.036, 0), (.036, .03), (.026, .034)], (s * .048, 1.785, -.142), "gold", 9, (-pi / 2 + .2, 0, 0))
        h.cyl(.026, .026, .01, (s * .048, 1.79, -.172), "ice", (-pi / 2 + .2, 0, 0), 9)
    t = part(m, n, "Armor_Torso", "Torso")
    apron(t, "leather", "hide", .56)
    belt(t, .98, "hide", "iron", .24, .2, .06)
    t.box((.1, .13, .06), (-.23, .93, -.07), "leather", (0, .5, 0), bevel=.012)
    t.rod((.24, 1.02, -.06), (.25, .74, -.08), .014, "wood_light")
    t.box((.05, .05, .13), (.24, 1.03, -.06), "steel", bevel=.008)
    t.box((.015, .2, .035), (.17, .9, -.19), "steel")
    t.tube([(-.2, 1.5, .12), (-.12, 1.52, -.05), (.02, 1.36, -.2), (.2, 1.12, -.17), (.24, 1.02, .02), (.1, 1.2, .19), (-.12, 1.42, .18), (-.2, 1.5, .12)], .042, "sash", 5, flat=.5)
    for s, side in SIDES:
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, -.04), (0, 0, -.21), (0, 0, -.32)], [.085, .068, .078], "hide", 7)


@model
def gear_worker_apron(m):
    """Labourer: headscarf, canvas apron with a pocket, rolled sleeves."""
    n = rig(m)
    m.color("scarf", "7A5A3A", .95)
    m.node("NoCape", n["Body"])
    h = part(m, n, "Scarf", "Head")
    h.lathe([(.148, 0), (.156, .05), (.125, .12), (0, .155)], (0, 1.72, .005), "scarf", 9, rough=.007)
    h.ball((.07, .05, .06), (0, 1.72, .165), "scarf", rough=.008)
    h.tube([(.01, 1.72, .17), (.05, 1.62, .2), (.06, 1.55, .19)], [.025, .03, .006], "scarf", 4, flat=.4)
    t = part(m, n, "Armor_Torso", "Torso")
    apron(t, "canvas", "hide", .5)
    t.box((.22, .13, .02), (0, .93, -.222), "cloth", bevel=.006)
    t.tube([(.1, .98, -.23), (.12, 1.09, -.24)], .012, "wood_light", 5)
    belt(t, 1.02, "hide", "wood_dark", .236, .2, .03)
    for s, side in SIDES:
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, -.0), (0, 0, -.06)], [.09, .086], "canvas", 8)
        a.tube([(0, 0, -.3), (0, 0, -.35)], [.06, .055], "hide", 7)


@model
def gear_grandmaster(m):
    """Demir Ana, the legendary smith: scorched apron, one great pauldron, grey braid, hammer on the belt."""
    n = rig(m)
    m.color("braid", "8F8B84", .9)
    m.color("glow", "F08A34", .4)
    m.node("NoCape", n["Body"])
    h = part(m, n, "Hair", "Head")
    h.lathe([(.14, 0), (.158, .07), (.135, .17), (.07, .225), (0, .235)], (0, 1.665, .02), "braid", 10, (.35, 0, 0), rough=.006)
    for i in range(7):
        h.ball((.075 - .004 * i, .08, .06), (.02 * sin(i * 2), 1.62 - .072 * i, .17 + .012 * sin(i * .8)), "braid", (0, 0, .4 * (-1) ** i))
    h.cyl(.03, .03, .03, (0, 1.13, .175), "gold", sides=7)
    h.tube(ring(1.755, .15, .15, 12), .011, "leather", 4)
    t = part(m, n, "Armor_Torso", "Torso")
    apron(t, "leather", "iron_dark", .42, .23, 1.4)
    for i in range(6):
        t.box((.03 + .02 * noise(i), .04, .012), (.13 * noise(i, 1), .62 + .1 * i, -.232), "char", (0, 0, noise(i, 2)))
    belt(t, 1.0, "hide", "gold", .246, .21, .075)
    t.rod((-.25, 1.04, -.05), (-.27, .64, -.07), .017, "wood_dark")
    t.box((.09, .08, .19), (-.25, 1.06, -.05), "iron", bevel=.014)
    t.box((.02, .02, .12), (-.297, 1.06, -.05), "glow")
    shell(t, [(1.49, .14, .1), (1.44, .22, .15), (1.4, .24, .165)], "iron_dark", .02)
    big = part(m, n, "Shoulder_R", "Body")
    for i in range(4):
        big.ball((.32 - .03 * i, .15, .34 - .03 * i), (.27 + .055 * i, 1.53 - .075 * i, 0), "iron" if i % 2 else "iron_dark", (0, 0, -.55), detail=1)
    big.slab([(-.05, 0), (0, .08), (.05, 0), (0, -.08)], .02, (.3, 1.57, -.165), "gold")
    small = part(m, n, "Shoulder_L", "Body")
    small.ball((.17, .1, .19), (-.26, 1.46, 0), "leather", (0, 0, .4))
    for s, side in SIDES:
        bracer(part(m, n, "Armor_Arms_" + side, "Forearm_" + side), "leather", "iron_dark")


@model
def gear_fur(m):
    """Fur hood and vest worn by players in the cold (B10)."""
    n = rig(m)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.12, 0), (.165, .08), (.168, .2), (.12, .31), (0, .35)], (0, 1.52, .03), "leather", 10, rough=.006)
    for i in range(16):
        a = i * tau / 16
        h.shard(.085 + .02 * noise(i), .034, (.128 * sin(a), 1.665 + .155 * cos(a), -.115), "fur" if i % 2 else "hide", (-.35 * cos(a) - .7, 0, -a), 4)
    for s in (-1, 1):
        h.ball((.07, .12, .13), (s * .15, 1.62, .02), "fur", rough=.014)
    h.ball((.14, .1, .1), (0, 1.8, .13), "fur", rough=.014)
    t = part(m, n, "Armor_Torso", "Torso")
    shell(t, [(1.46, .16, .11), (1.41, .235, .172), (1.25, .25, .195), (1.05, .245, .19), (.9, .26, .205)], "leather", .02)
    for y, w, d, k in ((1.46, .17, .13, 16), (.89, .262, .207, 20)):
        for i in range(k):
            a = i * tau / k
            t.shard(.11 + .02 * noise(i), .042, (w * cos(a), y, d * sin(a)), "fur" if i % 3 else "hide", (pi - .5 * sin(a) * -1, 0, .5 * cos(a)), 4)
    for i in range(5):
        t.shard(.1, .035, (.03 * noise(i), 1.4 - i * .1, -.2), "fur", (pi - .2, 0, .5 * noise(i, 1)), 4)
        if i < 4:
            t.box((.09, .016, .015), (.0, 1.34 - i * .1, -.215), "wood_light", (0, 0, .12 * noise(i)))
    belt(t, 1.02, "hide", "iron", .255, .2)


@model
def gear_dummy(m):
    """Training dummy: sack head, straw body in burlap, wooden limbs."""
    n = rig(m)
    m.color("burlap", "8A7450", .95)
    m.node("NoCape", n["Body"])
    h = n["Head"]
    h.lathe([(.05, 0), (.13, .06), (.145, .17), (.11, .27), (.04, .31), (.055, .35), (0, .34)], (0, 1.5, 0), "burlap", 10, rough=.008)
    h.cyl(.062, .062, .025, (0, 1.565, 0), "red", sides=9)
    h.cyl(.048, .048, .022, (0, 1.815, 0), "hide", sides=8)
    for s in (-1, 1):
        for k in (-1, 1):
            h.box((.055, .013, .012), (s * .05, 1.71, -.138), "charcoal", (0, 0, k * pi / 4))
    for i in range(5):
        h.box((.01, .035, .012), (-.05 + .025 * i, 1.635, -.133), "charcoal")
    h.box((.11, .009, .012), (0, 1.635, -.132), "charcoal")
    t = n["Torso"]
    t.lathe([(.12, 0), (.19, .06), (.17, .25), (.225, .5), (.2, .66), (.09, .74)], (0, .8, 0), "burlap", 10, squash=.8, rough=.01)
    for y, r in ((.98, .19), (1.2, .213), (1.4, .222)):
        t.tube([(r * cos(i * tau / 12), y, r * .8 * sin(i * tau / 12)) for i in range(13)], .014, "hide", 4)
    for i, (k, mat) in enumerate(((.11, "red"), (.075, "bone"), (.038, "red"))):
        t.cyl(k, k, .012, (0, 1.29, -.182 - .006 * i), mat, (pi / 2 - .12, 0, 0), 12)
    for i in range(18):
        a = i * 2.4
        low = i % 2
        t.shard(.12, .012, (.15 * cos(a), .84 if low else 1.51, .11 * sin(a)), "straw", ((pi if low else 0) + .6 * sin(a), 0, -.6 * cos(a) * (-1 if low else 1)), 4)
    for s, side in SIDES:
        x = s * .135
        leg = n["Leg_" + side]
        leg.tube([(x, .86, 0), (x, .06, 0)], [.062, .052], "wood", 7, rough=.004)
        leg.box((.15, .07, .27), (x, .035, -.04), "wood_dark", bevel=.015)
        leg.cyl(.068, .068, .05, (x, .46, 0), "hide", sides=7)
        n["UpperArm_" + side].tube([(0, 0, .02), (0, 0, -.35)], [.055, .05], "wood", 7, rough=.003)
        n["UpperArm_" + side].cyl(.062, .062, .04, (0, 0, -.05), "hide", (pi / 2, 0, 0), 7)
        n["Forearm_" + side].tube([(0, 0, .02), (0, 0, -.33)], [.048, .042], "wood_light", 7, rough=.003)
        n["Forearm_" + side].box((.075, .06, .08), (0, 0, -.33), "wood_dark", bevel=.012)


@model
def gear_crypt_keeper(m):
    """Keeper of the crypt: bones under corroded plate and grave cloth."""
    n = rig(m)
    m.color("old_iron", "4C5448", .75, .4)
    m.color("shroud", "2E3A30", .95)
    m.color("glow", "6FE0A8", .3)
    m.color("bones", "A8A083", .85)
    h = n["Head"]
    h.ball((.23, .23, .26), (0, 1.72, .01), "bones", rough=.004)
    h.box((.15, .09, .12), (0, 1.615, -.07), "bones", top=(1.2, 1), bevel=.015)
    h.box((.13, .045, .1), (0, 1.56, -.07), "bones", bevel=.012)
    for i in range(5):
        h.box((.012, .035, .012), (-.04 + .02 * i, 1.588, -.128), "charcoal")
    for s in (-1, 1):
        h.ball((.066, .06, .05), (s * .05, 1.7, -.108), "charcoal")
        h.ball((.024, .024, .02), (s * .05, 1.7, -.126), "glow")
    h.lathe([(.016, 0), (0, .035)], (0, 1.645, -.128), "charcoal", 3)
    h.tube([(0, 1.5, .02), (0, 1.6, .03)], [.035, .035], "bones", 6)
    helm = part(m, n, "Armor_Head", "Head")
    helm.lathe([(.158, 0), (.162, .05), (.13, .14), (0, .18)], (0, 1.735, .01), "old_iron", 10, rough=.004)
    helm.lathe([(.17, 0), (.17, .03)], (0, 1.735, .01), "gold", 10)
    for i in range(7):
        a = i * tau / 7 - pi / 2
        helm.lathe([(.022, 0), (0, .13 if i else .19)], (.162 * cos(a), 1.76, .01 + .162 * sin(a)), "gold", 4, (.15 * sin(a), -a, -.15 * cos(a)), squash=.5)
    t = n["Torso"]
    t.tube([(0, .8, .03), (0, 1.15, .06), (0, 1.52, .02)], [.045, .04, .035], "bones", 6)
    for i in range(6):
        y, w = 1.42 - i * .062, .19 - .011 * abs(i - 2)
        for s in (-1, 1):
            t.tube([(0, y + .03, .08), (s * w, y + .015, .05), (s * w * .95, y - .02, -.07), (s * .03, y - .035, -.13)], [.017, .017, .016, .013], "bones", 5)
    t.box((.045, .3, .025), (0, 1.28, -.13), "bones")
    t.ball((.33, .15, .2), (0, .86, 0), "bones", rough=.01)
    t.ball((.13, .17, .11), (0, 1.27, -.01), "glow", rough=.01)
    for f in (-1, 1):
        t.sheet([[(k * w, y - .05 * abs(noise(k, y)) * (y < .6), f * (.13 + .05 * (1 - y))) for k in (-1, -.5, 0, .5, 1)][::-f] for y, w in ((.93, .17), (.7, .19), (.42, .2))], "shroud", .014)
    a = part(m, n, "Armor_Torso", "Torso")
    a.sheet([[(x, y, z) for x, y, z in ring(yy, w, d, 10, 0, 0, 1.1)] for yy, w, d in ((1.48, .15, .1), (1.42, .235, .17), (1.25, .25, .195), (1.12, .24, .185))], "old_iron", -.02)
    for s in (-1, 1):
        a.tube([(s * .1, 1.46, -.12), (s * .13, 1.3, -.19), (s * .115, 1.12, -.185)], .016, "gold", 4)
    belt(a, .96, "leather", "gold", .2, .16)
    for s, side in SIDES:
        x = s * .135
        leg = n["Leg_" + side]
        leg.tube([(x, .84, 0), (x, .48, -.01)], [.042, .034], "bones", 6)
        leg.ball((.09, .09, .09), (x, .46, -.015), "bones", rough=.006)
        leg.tube([(x, .45, 0), (x, .07, .01)], [.035, .028], "bones", 6)
        leg.box((.09, .05, .22), (x, .03, -.04), "bones", top=(.7, .7), bevel=.012)
        greave(part(m, n, "Armor_Legs_" + side, "Leg_" + side), s, "old_iron", "gold")
        up, fore = n["UpperArm_" + side], n["Forearm_" + side]
        up.tube([(0, 0, .02), (0, 0, -.34)], [.038, .03], "bones", 6)
        fore.ball((.07, .07, .07), (0, 0, 0), "bones")
        for k in (-1, 1):
            fore.tube([(k * .018, 0, 0), (k * .02, 0, -.27)], [.018, .015], "bones", 5)
        for k in range(4):
            fore.tube([((k - 1.5) * .018, 0, -.27), ((k - 1.5) * .02, -.01, -.36)], [.012, .008], "bones", 4)
        sh = part(m, n, "Shoulder_" + side, "Body")
        pauldron(sh, s, "old_iron", "gold", 1.05)
        for k in range(2):
            sh.lathe([(.028, 0), (0, .15)], (s * (.28 + .08 * k), 1.52 - .04 * k, 0), "old_iron", 5, (0, 0, -s * (.25 + .4 * k)))
        bracer(part(m, n, "Armor_Arms_" + side, "Forearm_" + side), "old_iron", "gold")
    c = part(m, n, "Cape", "Body")
    c.sheet([[(w * k, y - .12 * abs(noise(k, 3)) * (y < .5), z - .05 * k * k) for k in (-1, -.6, -.2, .2, .6, 1)] for y, w, z in
             ((1.5, .22, .15), (1.25, .29, .24), (.9, .31, .27), (.45, .34, .32))], "shroud", .02)


if __name__ == "__main__":
    main()
