"""Kits of the raiders (B18, B20): the swordsman, the archer and the chief who leads them.
Worn over chr_wanderer like claude_outfits. What they share says "foe" at first sight: red on the head, a stripe of red paint
across a covered face, torn hems. What differs is the outline: the swordsman has a bristle crest and a sack of loot, the
archer a peaked cowl and a sheaf of arrows over the right shoulder, the chief wide horns, a mane of fur and a torn cape.
The rules give the swordsman no armour on the arms and the archer none on arms and legs; what they wear there is part of the
limb or named ArmTop_*, never Armor_* or Shoulder_*, which the game would not put on."""
from math import cos, pi, sin, tau

from kit import BUILDERS, main, model, noise
from claude_foes import arm_suit, leg_suit, tattered, trunk
from claude_hirelings import on
from claude_outfits import SIDES, belt, part, rig, ring, shell

BUILDERS.clear()


def gang(m):
    n = rig(m)
    m.color("raid_red", "A03325", .92)
    m.color("raw_hide", "7A5C42", .85)
    m.color("old_hide", "57463A", .88)
    m.color("scrap", "77736E", .6, .3)
    m.color("scrap_dark", "595653", .65, .25)
    m.color("body_skin", "8C7361", .8)
    return n


def head(n, neck="body_skin"):
    """A bare head small enough for a cap and a mask."""
    h = n["Head"]
    h.tube([(0, 1.46, .015), (0, 1.56, .01)], [.1, .095], neck, 9)
    h.ball((.225, .3, .245), (0, 1.69, -.005), "body_skin", detail=2)
    h.box((.034, .055, .035), (0, 1.675, -.125), "body_skin", top=(.6, .4), bevel=.008)
    for s in (-1, 1):
        h.ball((.034, .018, .02), (s * .046, 1.706, -.114), "charcoal")


def arc(y, wide, deep, half, k=8, front=0):
    """Points on the front of the head at height y, half radians to each side."""
    return [(sin(a) * wide, y, -cos(a) * deep - front) for a in (-half + 2 * half * i / k for i in range(k + 1))]


def strips(leg, s, top, low, radius, mats, count=6, start=-.35, end=1.05, wide=.09, key=0):
    """Torn strips hung on one leg from the belt; start and end in half turns from straight ahead round the outside."""
    for i in range(count):
        a = pi * (start + (end - start) * i / (count - 1))
        drop = (top - low) * (.8 + .2 * noise(i, s, key))
        rows = []
        for k, (part_down, w) in enumerate(((0, 1), (.45, 1.08), (.85, .95), (1, .35))):
            r = radius * (1 + .3 * part_down) * (1 - .16 * max(0, -cos(a)))
            at = (s * (.1 + sin(a) * r), top - drop * part_down, -cos(a) * r * 1.1)
            rows.append([(at[0] + s * cos(a) * q * wide * w * .5, at[1] - .02 * q * (k == 3), at[2] + sin(a) * q * wide * w * .5) for q in (-1, 0, 1)])
        leg.sheet(rows if s > 0 else [r[::-1] for r in rows], mats[i % len(mats)], -.014)


def wraps(n, path, radii, turns, mat, wide=.022, sides=8):
    """Bandage rings along a straight limb."""
    a, b = path
    for i in range(turns):
        k = (i + .5) / turns
        at = [p + (q - p) * k for p, q in zip(a, b)]
        step = [(q - p) / turns * .36 for p, q in zip(a, b)]
        r = radii[0] + (radii[1] - radii[0]) * k + .003 * (i % 2)
        lean = .012 * (-1) ** i
        n.tube([[p - d for p, d in zip(at, step)], [p + d + (lean if j == 0 else 0) for j, (p, d) in enumerate(zip(at, step))]], [r, r], mat, sides)


def pelt(n, at, size, mats, count, lean, key=0, sides=4):
    """Fur as big clumps on an arc round the neck. at: (height, half width, half depth, forward); lean: how far they fall outward."""
    y, w, d, z0 = at
    span = pi * .78
    for i in range(count):
        a = -span + i * 2 * span / (count - 1)
        n.shard(size * (1 + .28 * noise(i, key)) * (.6 if cos(a) < -.3 else 1), size * .25, (w * sin(a), y + .02 * noise(i, key, 3), z0 + d * cos(a)), mats[i % len(mats)],
                (pi - lean * .75 * cos(a), 0, lean * sin(a)), sides, .7)


@model
def gear_raider(m):
    """Raider: leather cap with a red bristle crest, iron half mask, bare arms, hide vest with scrap plates, one shaggy
    shoulder and a sack of loot on the back."""
    n = gang(m)
    m.color("vest", "5F4734", .88)
    m.color("sack", "8B7A5C", .95)
    m.color("shag", "6E5A48", .95)
    m.color("shag_light", "8C755C", .95)
    m.node("NoCape", n["Body"])
    head(n)
    h = part(m, n, "Armor_Head", "Head")
    h.sheet([ring(y, w, d, 14, 0, b, gap) for y, w, d, b, gap in ((1.862, .03, .04, 0, .1), (1.845, .08, .095, 0, .1), (1.79, .122, .14, 0, .1), (1.735, .135, .15, 0, .1))], "old_hide", .016)
    h.sheet([ring(y, w, d, 14, 0, b, gap) for y, w, d, b, gap in ((1.74, .137, .15, 0, 2.0), (1.65, .14, .15, .005, 2.1), (1.55, .135, .14, .02, 2.3))], "old_hide", .016)
    h.tube(ring(1.742, .146, .162, 14), .014, "leather", 5)
    # Crest from the brow to the nape, two staggered rows.
    for i in range(13):
        a = -1.05 + 2.4 * i / 12
        side = (.018 - .009 * i / 12) * (-1) ** i
        h.shard(.2 + .035 * sin(i * 2.1) - .05 * abs(a - .1) / 1.6, .034, (side, 1.7 + .135 * cos(a), .15 * sin(a)), "raid_red", (a + .16, 0, -side * 9), 4, .55)
    h.tube([(0, 1.7 + .158 * cos(a), .165 * sin(a)) for a in (-1.15 + 2.6 * i / 9 for i in range(10))], .021, "leather", 5)
    # Half mask: nose to throat, hammered from one sheet, breath slits and the red stripe.
    h.sheet([arc(y, w, d, 1.25, 8, f) for y, w, d, f in ((1.683, .124, .13, .004), (1.62, .13, .14, .02), (1.555, .118, .135, .022), (1.505, .09, .115, .012))], "scrap", .016)
    h.box((.03, .13, .022), (0, 1.62, -.172), "scrap", (-.02, 0, 0), top=(.7, 1), bevel=.007)
    for s in (-1, 1):
        for i in range(3):
            x = s * (.032 + .02 * i)
            h.box((.008, .045, .012), (x, 1.578 + .004 * i, -.17 + .009 * i), "charcoal", (0, -s * .3, 0))
        h.ball((.022,) * 3, (s * .118, 1.655, -.075), "scrap_dark")
    h.sheet([[(x, 1.695 - .3 * (x + .1) + dy, z - .02) for x, _, z in arc(1.65, .128, .143, .62, 5, .012)] for dy in (0, -.03)], "raid_red", .012)
    # Chest: skin under an open vest.
    trunk(n, "body_skin")
    n["Torso"].sheet([ring(y, w, d, 14) for y, w, d in ((.97, .2, .155), (.87, .195, .15), (.78, .178, .138))], "old_hide", -.016)
    t = part(m, n, "Armor_Torso", "Torso")
    vest = ((1.49, .14, .105), (1.42, .232, .165), (1.29, .246, .192), (1.12, .23, .18), (.97, .238, .19))
    t.sheet([ring(y, w, d, 14, 0, 0, gap) for (y, w, d), gap in zip(vest, (1.5, 1.15, .8, .55, .5))], "vest", -.022)
    # Rolled edge of the vest and the lacing across the gap.
    for s in (-1, 1):
        edge = [(s * sin(g / 2) * w, y, -cos(g / 2) * d - .008) for (y, w, d), g in zip(vest, (1.5, 1.15, .8, .55, .5))]
        t.tube(edge, .017, "shag_light", 5, rough=.004)
    for i in range(3):
        y = 1.2 - .07 * i
        t.rod((-.07 + .006 * i, y, -.182), (.07 - .006 * i, y - .03 * (-1) ** i, -.182), .007, "leather", sides=4)
    # Three plates that never belonged together, riveted on the left breast and the belly.
    for x, y, w, tall, mat, tilt in ((-.155, 1.315, .15, .17, "scrap", .12), (.165, 1.24, .12, .12, "scrap_dark", -.16), (-.15, 1.13, .13, .13, "scrap_dark", -.1)):
        px, py, pz = on(vest, x, y, .012)
        turn = (.04, -x * 3.4, tilt)
        t.box((w, tall, .02), (px, py, pz), mat, turn, bevel=.008, top=(.9, 1))
        for q in (-1, 1):
            t.ball((.02, .02, .016), (px + q * w * .34, py + tall * .34 * q * (1 if tilt > 0 else -1), pz - .013 + abs(x) * q * .15 * (-1 if x < 0 else 1)), "scrap")
    # Red sash under the belt, its ends to the left.
    t.sheet([ring(y, w, d, 14) for y, w, d in ((1.06, .247, .196), (1.0, .256, .206), (.945, .252, .203))], "raid_red", -.02)
    belt(t, .985, "leather", "scrap", .264, .214, .05)
    t.box((.075, .065, .05), (-.14, 1.0, -.205), "raid_red", (0, .5, .3), bevel=.016)
    for f in (-1, 1):
        rows = [[(q * w, y - .03 * q * (y < .7), f * z) for q in (-1, 0, 1)] for y, w, z in ((1.0, .1, .19), (.85, .105, .175), (.66, .085, .195))]
        t.sheet(rows if f < 0 else [row[::-1] for row in rows], "old_hide", -.016)
    # The sack: a full belly, a tied neck, and the rope over the right shoulder.
    b = part(m, n, "Loot", "Body")
    b.lathe([(.05, -.21), (.135, -.185), (.185, -.09), (.18, .02), (.125, .12), (.05, .18), (.044, .205), (.078, .255), (.07, .268)], (.02, 1.13, .315), "sack", 10, (-.1, .3, -.22), .82, rough=.012)
    b.tube([(.063 + .052 * cos(a), 1.316 + .012 * cos(a), .3 + .052 * sin(a)) for a in (i * tau / 8 for i in range(9))], .013, "leather", 5)
    b.box((.1, .1, .02), (-.075, 1.09, .458), "raw_hide", (-.08, -.35, .2), bevel=.006)
    b.tube([(.075, 1.32, .26), (.135, 1.43, .19), (.17, 1.515, .06), (.165, 1.49, -.09), (.1, 1.39, -.165), (-.05, 1.2, -.206), (-.19, 1.05, -.165), (-.262, 1.01, .0), (-.18, 1.02, .19), (-.08, 1.04, .25)],
           .016, "leather", 5)
    # Someone's candlestick and a cup.
    b.lathe([(.05, 0), (.014, .02), (.012, .12), (.024, .135), (.012, .15), (.036, .18), (.03, .19)], (.075, 1.34, .305), "gold", 7, (.25, 0, -.42))
    b.lathe([(.012, 0), (.04, .035), (.046, .085), (.036, .085)], (.035, 1.36, .315), "scrap", 7, (.2, 0, .45))
    # Shaggy hide over the left shoulder, a nailed leather cap over the right.
    for s, side in SIDES:
        sh = part(m, n, "ArmTop_" + side, "Body")
        sh.ball((.2, .17, .2), (s * .255, 1.39, 0), "body_skin", (0, 0, -s * .6), detail=2)
        if s < 0:
            sh.ball((.27, .14, .29), (-.265, 1.465, 0), "shag", (0, 0, .5), detail=2)
            for row, (y, x, r, long) in enumerate(((1.5, .235, .1, .15), (1.455, .3, .125, .16), (1.4, .345, .13, .15))):
                for i in range(10):
                    a = -1.4 + 2.8 * i / 9 + .14 * (row % 2)
                    sh.shard(long * (1.05 + .35 * noise(i, row)), .034, (-.255 - (x - .2) * cos(a), y, r * 1.25 * sin(a)), ("shag", "shag_light", "shag")[(i + row) % 3],
                             (pi - .5 * sin(a), 0, (-1.0 + .22 * row) * cos(a)), 4, .75)
            for i in range(3):
                sh.lathe([(.022, 0), (.014, .06), (0, .115)], (-.215 - .062 * i, 1.525 - .03 * i, -.01), "bone", 5, (0, 0, .35 + .32 * i))
        else:
            sh.ball((.2, .09, .22), (.268, 1.462, 0), "old_hide", (0, 0, -.55), detail=2)
        arm_suit(n, side, "body_skin", "leather", .088, .07)
        f = n["Forearm_" + side]
        if s < 0:
            wraps(f, ((0, 0, -.05), (0, 0, -.26)), (.084, .068), 5, "raid_red")
        else:
            f.tube([(0, 0, -.12), (0, 0, -.235)], [.084, .072], "scrap_dark", 8)
            for z in (-.125, -.225):
                f.tube([(0, 0, z), (0, 0, z - .018)], [.09 if z > -.2 else .08] * 2, "scrap", 8)
        g = n["Leg_" + side]
        leg_suit(g, s, "old_hide", "leather", .11, .084)
        strips(g, s, 1.02, .6, .158, ("raw_hide", "shag", "raw_hide", "old_hide"), 6, wide=.105)
        x = s * .135
        p = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        p.tube([(x, .375, -.006), (x, .25, .0), (x, .09, .002)], [.099, .094, .092], "raw_hide", 8)
        for i in range(11):
            a = i * tau / 11
            p.shard(.115 + .03 * noise(i, s), .03, (x + .092 * sin(a), .4, .092 * cos(a)), ("shag", "shag_light")[i % 2], (pi - .16 * cos(a), 0, .16 * sin(a)), 4, .75)
        for y in (.24, .15):
            p.tube([(x, y, .001), (x, y - .024, .001)], [.101, .1], "leather", 8)
        if s > 0:
            p.box((.1, .17, .025), (x, .25, -.1), "scrap", (.04, 0, .06), top=(1.12, 1), bevel=.008)


@model
def gear_raider_archer(m):
    """Raider archer: peaked cowl of ash-grey cloth, red scarf over the face, ragged half cloak, a sheaf of red-fletched
    arrows over the right shoulder. Slim where the swordsman is broad."""
    n = gang(m)
    m.color("cowl", "6C6964", .95)
    m.color("cowl_dark", "4F4D4B", .95)
    m.color("tunic", "6A5B4D", .92)
    m.color("cloak", "6E4336", .95)
    m.color("binding", "8E8371", .95)
    head(n, "cowl_dark")
    h = part(m, n, "Armor_Head", "Head")
    # Cowl: an open front, a peak that falls back.
    h.sheet([ring(y, w, d, 14, f, b, gap) for y, w, d, f, b, gap in ((1.925, .018, .03, .03, .07, .5), (1.885, .06, .09, -.01, .06, .7), (1.81, .12, .148, -.022, .04, 1.05), (1.72, .152, .168, -.02, .02, 1.3),
             (1.62, .155, .165, -.012, .02, 1.3), (1.54, .165, .165, -.005, .02, 1.1), (1.47, .21, .175, 0, .02, .8))], "cowl", .02)
    h.tube([(0, 1.83, .03), (0, 1.91, .06), (0, 1.975, .125), (0, 1.965, .205), (.01, 1.9, .265), (.02, 1.82, .285)], [.1, .078, .054, .038, .022, 0], "cowl", 7)
    lip = []
    for y, w, d, f, gap in ((1.47, .21, .175, 0, .8), (1.54, .165, .165, -.005, 1.1), (1.62, .155, .165, -.012, 1.3), (1.72, .152, .168, -.02, 1.3), (1.81, .12, .148, -.022, 1.05), (1.885, .06, .09, -.01, .7)):
        lip.append((sin(gap / 2) * w, y, -cos(gap / 2) * d + f - .008))
    h.tube([*lip, (0, 1.918, -.045), *[(-x, y, z) for x, y, z in lip[::-1]]], .017, "cowl_dark", 5)
    # Scarf from the nose down, painted stripe, knot at the throat.
    h.sheet([arc(y, w, d, 1.3, 8, f) for y, w, d, f in ((1.688, .12, .128, .012), (1.63, .126, .136, .018), (1.56, .122, .132, .016), (1.49, .15, .15, .006))], "raid_red", .016)
    for y, lean in ((1.655, .008), (1.6, -.01)):
        h.tube([(x, y + lean * x * 8, z - .012) for x, _, z in arc(y, .124, .134, 1.15, 7, .016)], .011, "raid_red", 4)
    # Red band over the brow of the cowl, so the head reads from behind and above too.
    h.sheet([ring(y, w, d, 14, -.02, b, .98) for y, w, d, b in ((1.842, .101, .13, .056), (1.79, .13, .156, .042))], "raid_red", .026)
    h.tube([(.03, 1.81, .2), (.06, 1.7, .25), (.075, 1.57, .27), (.07, 1.45, .275)], [.028, .036, .034, 0], "raid_red", 5, flat=.35)
    trunk(n, "cowl_dark")
    t = part(m, n, "Armor_Torso", "Torso")
    coat = ((1.48, .135, .102), (1.42, .22, .157), (1.28, .23, .18), (1.1, .212, .168), (.97, .225, .18))
    shell(t, coat, "tunic", .02)
    # Hide breastband with a broken blade for a plate, and the strap of the quiver.
    t.sheet([[on(coat, x, y - .05 * k, .012) for x in (-.2, -.13, -.05, .05, .13, .2)] for y, k in ((1.33, 0), (1.22, 0), (1.1, .4))], "raw_hide", -.018)
    for i, x in enumerate((-.12, -.04, .04, .12)):
        px, py, pz = on(coat, x, 1.265, .026)
        t.box((.06, .1 + .02 * (i % 2), .016), (px, py, pz), "scrap_dark" if i % 2 else "scrap", (0, -x * 2.5, .05 * (-1) ** i), bevel=.006)
    t.tube([on(coat, .165, 1.43, .02), on(coat, .08, 1.35, .036), on(coat, -.09, 1.17, .036), on(coat, -.19, 1.05, .02), (-.245, 1.02, 0), on(coat, -.17, 1.06, .02, True), on(coat, .0, 1.22, .035, True), on(coat, .13, 1.39, .03, True), (.17, 1.49, .04), on(coat, .165, 1.43, .02)], .016, "leather", 4)
    belt(t, 1.0, "leather", "scrap", .238, .192, .05)
    t.sheet([ring(y, w, d, 12) for y, w, d in ((.965, .238, .19), (.93, .242, .194))], "raid_red", -.016)
    for s in (-1, 1):
        t.box((.075, .085, .045), (s * .17, .935, -.155), "raw_hide", (0, -s * .75, 0), bevel=.012)
    # Half cloak: long on the bow side, short where the arrows are drawn.
    c = part(m, n, "Cape", "Body")
    cols = (-1, -.74, -.5, -.25, 0, .25, .5, .74, 1)
    cloth = []
    for r, (y, w, z, drop) in enumerate(((1.5, .2, .14, 0), (1.38, .29, .19, .02), (1.2, .31, .23, .1), (1.02, .31, .255, .2), (.88, .3, .27, .26))):
        cloth.append([(w * k, y - drop * (.5 - .5 * k) - (.1 * abs(noise(i, 5)) + .05 * (i % 2) if r == 4 else 0),
                       z - .07 * k * k + .005 * r * (-1) ** i) for i, k in enumerate(cols)])
    c.sheet(cloth[:4], "cloak", .02)
    c.sheet([[(x, y, z + .002) for x, y, z in row] for row in cloth[3:]], "raid_red", .022)
    # Shoulder cape of the cowl in torn points, over both shoulders.
    mantle = part(m, n, "Mantle", "Body")
    for i in range(15):
        a = -pi * .86 + i * pi * 1.72 / 14
        x, z = sin(a), cos(a)
        top, low = 1.5, 1.3 - .05 * abs(noise(i, 2)) - .03 * (i % 2)
        mid = (.295 * x, 1.465, .17 * z)
        end = (.385 * x, low + .03 * abs(x), .235 * z)
        half = .062
        tx, tz = cos(a), -sin(a) * .7
        mantle.sheet([[(.15 * x + q * tx * half * .8, top, .11 * z + q * tz * half * .8) for q in (-1, 0, 1)],
                      [(mid[0] + q * tx * half * 1.05, mid[1], mid[2] + q * tz * half * 1.05) for q in (-1, 0, 1)],
                      [(end[0] + q * tx * half * .3, end[1], end[2] + q * tz * half * .3) for q in (-1, 0, 1)]], "cowl" if i % 2 else "cowl_dark", -.016)
    # Sheaf over the right shoulder, higher than the hunter's: red fletching beside the cowl.
    b = part(m, n, "Quiver", "Body")
    lean, x0, y0, z0 = -.3, .13, 1.18, .3
    axis = (-sin(lean), cos(lean))
    at = lambda d: (x0 + d * axis[0], y0 + d * axis[1], z0)
    b.cyl(.056, .076, .5, at(0), "raw_hide", (0, 0, lean), 9)
    for d, r in ((-.235, .066), (.0, .074), (.235, .084)):
        b.cyl(r, r, .034, at(d), "leather", (0, 0, lean), 9)
    for i in range(7):
        a = i * tau / 6
        r = .045 if i < 6 else 0
        far = .27 + .045 * noise(i, 4)
        dx, dz = r * cos(a), r * sin(a)
        s0 = at(.22)
        s1 = at(.22 + far)
        end = (s1[0] + dx * 1.9, s1[1], s1[2] + dz * 1.9)
        b.rod((s0[0] + dx, s0[1], s0[2] + dz), end, .007, "wood_light", sides=4)
        for turn in (0, pi / 2):
            b.box((.062, .1, .006), (end[0] - .035 * axis[0], end[1] - .05, end[2]), "raid_red" if i % 3 else "binding", (0, a + turn, lean), top=(.6, 1))
    for s, side in SIDES:
        part(m, n, "ArmTop_" + side, "Body").ball((.19, .16, .19), (s * .25, 1.385, 0), "tunic", (0, 0, -s * .6), detail=2)
        arm_suit(n, side, "tunic", "body_skin", .08, .064)
        f = n["Forearm_" + side]
        if s < 0:
            # Bracer of the bow arm: takes the string.
            f.tube([(0, 0, -.04), (0, 0, -.25)], [.08, .064], "raw_hide", 8)
            f.box((.05, .02, .17), (0, .07, -.145), "bone", (-.07, 0, 0), bevel=.006)
            for z in (-.07, -.2):
                f.tube([(0, 0, z), (0, 0, z - .016)], [.086 + .06 * (z + .07)] * 2, "leather", 8)
        else:
            wraps(f, ((0, 0, -.08), (0, 0, -.26)), (.072, .06), 4, "binding")
        g = n["Leg_" + side]
        leg_suit(g, s, "cowl_dark", "leather", .1, .076)
        strips(g, s, 1.01, .66, .146, ("tunic", "cowl", "tunic"), 6, wide=.1, key=3)
        x = s * .135
        wraps(g, ((x, .36, -.002), (x, .13, .002)), (.088, .076), 6, "binding")


@model
def gear_raid_chief(m):
    """Raid chief: closed iron helm with wide bull horns, a mane of fur, a torn red cape, a spiked left shoulder and
    the helm crests of beaten guards on the belt."""
    n = gang(m)
    m.color("mane", "75614F", .97)
    m.color("mane_dark", "55463B", .97)
    m.color("mane_light", "9A8368", .97)
    m.color("horn", "B3A588", .7)
    m.color("horn_dark", "5A4A3C", .8)
    m.color("cape_red", "8E2C22", .94)
    n["Head"].tube([(0, 1.46, .015), (0, 1.56, .01), (0, 1.7, 0), (0, 1.8, 0)], [.1, .09, .105, .07], "old_hide", 8)
    h = part(m, n, "Armor_Head", "Head")
    h.lathe([(.14, 0), (.158, .06), (.162, .18), (.14, .27), (.08, .335), (0, .352)], (0, 1.52, 0), "scrap", 12)
    # Face: a heavier plate, two hard eye slits under a brow, teeth punched along the jaw.
    h.sheet([arc(y, w, d, 1.05, 8, f) for y, w, d, f in ((1.745, .162, .166, .008), (1.66, .166, .172, .016), (1.57, .156, .17, .022), (1.485, .11, .145, .026))], "scrap_dark", .016)
    h.tube([(x, y, z) for (x, _, z), y in zip(arc(1.75, .172, .184, 1.2, 8), (1.775, 1.768, 1.758, 1.745, 1.735, 1.745, 1.758, 1.768, 1.775))], .02, "scrap", 5)
    for s in (-1, 1):
        h.box((.068, .024, .03), (s * .056, 1.712, -.172), "charcoal", (0, -s * .38, s * .16))
        for i in range(4):
            h.box((.013, .045, .02), (s * (.014 + .028 * i), 1.555 + .004 * i, -.19 + .0085 * i * i * .7), "charcoal", (0, -s * .18 * i, 0), top=(.5, 1))
    h.box((.028, .1, .026), (0, 1.675, -.188), "scrap", top=(.7, 1), bevel=.007)
    # The gang's stripe, brow to jaw across the left eye.
    h.sheet([[(x + dx, y, z) for dx in (-.021, 0, .021)] for x, y, z in ((-.052, 1.852, -.072), (-.075, 1.8, -.122), (-.098, 1.755, -.166), (-.104, 1.7, -.157), (-.09, 1.62, -.17), (-.07, 1.55, -.178), (-.055, 1.5, -.158))], "raid_red", .012)
    # Horns: out, then up and forward. Banded at the root, dark tips.
    for s in (-1, 1):
        path = [(s * .13, 1.79, .01), (s * .22, 1.805, .015), (s * .32, 1.83, .005), (s * .4, 1.9, -.03), (s * .435, 2.0, -.075), (s * .425, 2.1, -.12)]
        h.tube(path[:5], [.056, .057, .05, .04, .027], "horn", 8)
        h.tube(path[4:], [.027, 0], "horn_dark", 8)
        h.tube([(s * .135, 1.79, .01), (s * .175, 1.797, .012)], [.068, .066], "scrap_dark", 8)
        for i, r in ((1, .06), (2, .053)):
            p, q = path[i], path[i + 1]
            h.tube([[a + (b - a) * k for a, b in zip(p, q)] for k in (.3, .5)], [r, r], "horn_dark", 8)
    trunk(n, "old_hide")
    t = part(m, n, "Armor_Torso", "Torso")
    plate = ((1.49, .15, .11), (1.42, .24, .178), (1.3, .26, .212), (1.15, .25, .205), (1.02, .246, .198))
    shell(t, plate, "scrap_dark", .022)
    # Patched breastplate: overlapping scrap with rivets.
    for x, y, w, tall, mat, tilt in ((-.115, 1.335, .2, .17, "scrap", .07), (.12, 1.3, .19, .2, "scrap", -.09), (-.06, 1.175, .2, .13, "raw_hide", -.05), (.13, 1.13, .17, .12, "scrap", .1)):
        form = [[on(plate, x + (q * w / 2) + tilt * -v * tall, y + v * tall / 2 + tilt * q * w / 2, .014) for q in (-1, -.35, .35, 1)] for v in (1, 0, -1)]
        t.sheet(form, mat, -.02)
        for q, v in ((-.78, .7), (.78, .7), (-.78, -.7), (.78, -.7)):
            px, py, pz = on(plate, x + q * w / 2 - tilt * v * tall, y + v * tall / 2 + tilt * q * w / 2, .02)
            t.ball((.022, .022, .016), (px, py, pz), "scrap_dark" if mat == "scrap" else "scrap")
    t.sheet([ring(y, w, d, 14) for y, w, d in ((1.055, .262, .213), (.99, .27, .222), (.93, .266, .218))], "raid_red", -.02)
    belt(t, .985, "leather", "gold", .278, .23, .06)
    t.lathe([(.052, -.008), (.052, .01), (.03, .02), (0, .022)], (0, .985, -.236), "gold", 9, (-pi / 2, 0, 0))
    # Trophies: the brim and crown of a guard's helm on the right hip, a string of teeth on the left.
    t.lathe([(.128, 0), (.126, .012), (.08, .024), (.074, .07), (.046, .108), (0, .12)], (.285, .85, -.055), "scrap", 10, (.1, 0, -1.2))
    t.box((.13, .05, .02), (.41, .895, -.045), "raid_red", (.1, 0, -1.2 + pi / 2), top=(.8, 1))
    t.rod((.268, .97, -.05), (.295, .9, -.05), .009, "leather", sides=4)
    cord = [(-.05, .955, -.236), (-.12, .895, -.235), (-.2, .885, -.19), (-.262, .945, -.1)]
    t.tube(cord, .008, "leather", 4)
    for i in range(6):
        k = .4 + i * .44
        a, b = cord[int(k)], cord[int(k) + 1]
        px, py, pz = [p + (q - p) * (k % 1) for p, q in zip(a, b)]
        t.lathe([(.014, 0), (0, .058)], (px, py + .004, pz - .006), "bone", 4, (pi, 0, .15 * (-1) ** i))
    c = part(m, n, "Cape", "Body")
    tattered(c, ((1.52, .24, .15), (1.28, .34, .25), (.92, .38, .31), (.55, .41, .35), (.3, .43, .38)), "cape_red", .2, 6, .025)
    # The mane: three rows, the longest outside.
    f = part(m, n, "Mane", "Body")
    pelt(f, (1.5, .3, .19, .025), .2, ("mane", "mane_dark", "mane_light"), 25, 1.0, 1)
    pelt(f, (1.525, .235, .165, .025), .18, ("mane_light", "mane"), 21, .95, 2)
    pelt(f, (1.535, .165, .135, .02), .13, ("mane", "mane_dark"), 17, .9, 3)
    for s, side in SIDES:
        sh = part(m, n, "Shoulder_" + side, "Body")
        big = s < 0
        for i, mat in enumerate(("scrap", "scrap_dark", "scrap") if big else ("old_hide", "scrap_dark", "old_hide")):
            k = 1.32 if big else 1.12
            sh.ball((.24 * k - .03 * i, .12, .27 * k - .02 * i), (s * (.285 + .05 * i), 1.465 - .05 * i, 0), mat, (0, 0, -s * .5), detail=2 if i == 0 else 1)
        if big:
            for i, (x, y, z, tilt) in enumerate(((-.313, 1.489, -.075, .75), (-.328, 1.494, .035, .75), (-.405, 1.44, -.03, 1.25))):
                sh.lathe([(.034, 0), (.022, .07), (0, .16)], (x, y, z), "scrap", 5, (0, 0, tilt))
        arm_suit(n, side, "old_hide", "leather", .1, .08)
        a = part(m, n, "Armor_Arms_" + side, "Forearm_" + side)
        a.tube([(0, 0, .0), (0, 0, -.1), (0, 0, -.24)], [.1, .098, .078], "raw_hide", 8)
        for z, r in ((-.02, .108), (-.12, .104), (-.215, .09)):
            a.tube([(0, 0, z), (0, 0, z - .03)], [r, r - .003], "scrap_dark", 8)
        a.box((.09, .03, .1), (0, .045, -.31), "scrap", bevel=.01)
        g = n["Leg_" + side]
        leg_suit(g, s, "old_hide", "leather", .118, .09)
        strips(g, s, 1.01, .54, .172, ("raw_hide", "mane_dark", "raw_hide", "mane"), 7, wide=.115, key=5)
        x = s * .135
        p = part(m, n, "Armor_Legs_" + side, "Leg_" + side)
        p.tube([(x, .4, -.008), (x, .28, -.004), (x, .1, .0)], [.106, .106, .095], "raw_hide", 8)
        p.box((.12, .26, .03), (x, .25, -.108), "scrap", (.05, 0, 0), top=(1.12, 1), bevel=.01)
        p.ball((.16, .15, .11), (x, .44, -.07), "scrap_dark")
        for y in (.33, .16):
            p.tube([(x, y, -.004), (x, y - .026, -.004)], [.113, .112], "leather", 8)
        for i in range(8):
            q = i * tau / 8
            if cos(q) > -.6:
                p.shard(.11, .042, (x + .1 * sin(q), .425, .1 * cos(q)), ("mane", "mane_light")[i % 2], (pi - .16 * cos(q), 0, .16 * sin(q)), 4)


if __name__ == "__main__":
    main()
