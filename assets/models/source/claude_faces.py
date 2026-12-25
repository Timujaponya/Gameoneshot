"""Heads, hair and beards of the character sheet (B8). Zero is Face.CENTER, the face looks along -Z.
Colours come from code by material name: skin, skin_dark, skin_light, lip, white, iris, hair, hair_dark.
Nodes the code moves: Jaw (width), Nose (size), Brow_L, Brow_R (height)."""
from math import cos, pi, sin, tau

from kit import main, model, noise

LEVELS = (-.02, .02, .055, .09, .115, .128)
SKULL = ((.085, -.099, .085), (.091, -.098, .1), (.092, -.094, .106), (.08, -.078, .1), (.054, -.048, .072), (.018, -.015, .03))
JAW = ((-.125, .034, -.09, -.035), (-.1, .053, -.1, .01), (-.065, .068, -.1, .05), (-.02, .08, -.097, .075), (.01, .08, -.09, .08))


def paints(m):
    for name, code in (("skin", "A58570"), ("skin_dark", "80604E"), ("skin_light", "B09078"), ("lip", "7A4A40"),
                       ("white", "C7BFB3"), ("iris", "5A4630"), ("hair", "3A271B"), ("hair_dark", "2B1D14")):
        m.color(name, code, .8)


def loft(n, rings, mat, sides=14):
    """rings: (y, half width, front z, back z), low to high; both ends are closed."""
    verts, faces = [], []
    for y, w, front, back in rings:
        mid, half = (front + back) / 2, (back - front) / 2
        for i in range(sides):
            a = (i + .5) * tau / sides
            c, s = cos(a), sin(a)
            verts.append((w * abs(c) ** .82 * (1 if c > 0 else -1), y, mid + half * abs(s) ** .82 * (1 if s > 0 else -1)))
    for r in range(len(rings) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append([r * sides + i, (r + 1) * sides + i, (r + 1) * sides + j, r * sides + j])
    faces.append(list(range(sides)))
    faces.append(list(range((len(rings) - 1) * sides, len(rings) * sides))[::-1])
    n.add(verts, faces, mat)


def head(m, wide, tall, chin, cheek):
    paints(m)
    n = m.node("Skull")
    loft(n, [(y * tall, w * wide, f, b) for y, (w, f, b) in zip(LEVELS, SKULL)], "skin")
    n.tube([(0, -.2, .02), (0, -.06, .015)], [.062, .052], "skin_dark", 9)
    j = m.node("Jaw", n, (0, 0, 0))
    loft(j, [(y * tall, w * wide * (chin if y < -.05 else (1 + chin) / 2), f, b) for y, w, f, b in JAW], "skin")
    j.box((.042, .007, .012), (0, -.066 * tall, -.1), "lip", bevel=.002)
    j.box((.034, .006, .01), (0, -.073 * tall, -.0985), "lip", bevel=.002)
    j.box((.03, .016, .012), (0, -.105 * tall, -.095), "skin_light", bevel=.004)
    for s in (-1, 1):
        n.box((.044, .02, .012), (s * .035, .013, -.094), "skin_dark", (0, -s * .25, 0), bevel=.004)
        n.ball((.03, .0165, .014), (s * .035, .0125, -.0985), "white")
        n.ball((.0135, .0145, .008), (s * .0355, .0125, -.1052), "iris")
        n.box((.036, .006, .014), (s * .035, .0225, -.1), "skin", (0, -s * .25, -s * .08))
        n.tube([(s * .087 * wide, -.02, .012), (s * .098 * wide, .004, .02), (s * .092 * wide, .026, .014)], [.008, .014, .007], "skin_dark", 5, flat=1.6)
        brow = m.node("Brow_L" if s < 0 else "Brow_R", n, (0, 0, 0))
        brow.box((.044, .0095, .014), (s * .036, .039, -.099), "hair_dark", (0, -s * .28, -s * .1), top=(.9, .8), bevel=.002)
        if cheek:
            n.ball((.03, .013, .03), (s * .062 * wide, -.012, -.078), "skin_light")
            j.ball((.012, .05, .03), (s * .068 * wide, -.05, -.062), "skin_dark")
        else:
            n.ball((.036, .024, .03), (s * .053 * wide, -.018, -.08), "skin_light")
    nose = m.node("Nose", n, (0, 0, -.095))
    verts = [(-.008, .024, -.098), (.008, .024, -.098), (.0105, -.026, -.127), (-.0105, -.026, -.127), (-.0195, -.034, -.094), (.0195, -.034, -.094), (-.012, .024, -.085), (.012, .024, -.085)]
    nose.add(verts, [(0, 3, 2, 1), (0, 6, 4, 3), (1, 2, 5, 7), (3, 4, 5, 2), (6, 7, 5, 4), (0, 1, 7, 6)][:], "skin_light")


@model
def chr_head_square(m):
    head(m, 1.0, 1.0, 1.0, False)


@model
def chr_head_round(m):
    head(m, 1.075, .95, 1.02, False)


@model
def chr_head_long(m):
    head(m, .94, 1.08, .86, False)


@model
def chr_head_gaunt(m):
    head(m, .96, 1.03, .8, True)


def scalp(n, over, mat="hair", front=.052, back=-.06, side=-.0, rough=0.0):
    """Cap over the skull; the lower edge sits at front, side and back heights."""
    sides, rings = 16, 6
    verts, faces = [], []
    for r in range(rings):
        t = r / (rings - 1)
        for i in range(sides):
            a = i * tau / sides
            c, s = cos(a), sin(a)
            low = side + (front - side) * max(0, -s) ** .7 + (back - side) * max(0, s) ** 1.2
            top = .128 + over
            y = low + (top - low) * sin(t * pi / 2) ** .9
            k = max(0, 1 - max(0, (y - .03) / (top - .03)) ** 2.3) ** .5
            k *= 1 - .16 * max(0, -(y + .01) / .06)
            x = (.093 + over) * k * abs(c) ** .85 * (1 if c > 0 else -1)
            z = .004 + (.101 + over) * k * abs(s) ** .85 * (1 if s > 0 else -1) + .003
            wob = rough * noise(i, r)
            verts.append((x * (1 + wob), y, z * (1 + wob)))
    for r in range(rings - 1):
        for i in range(sides):
            j = (i + 1) % sides
            faces.append([r * sides + i, (r + 1) * sides + i, (r + 1) * sides + j, r * sides + j])
    inner = len(verts)
    for i in range(sides):
        x, y, z = verts[i]
        verts.append((x * .8, y + .006, z * .8))
    for i in range(sides):
        j = (i + 1) % sides
        faces.append([i, j, inner + j, inner + i])
    n.add(verts, faces, mat)


def lock(n, path, wide, mat="hair"):
    n.tube(path, [wide * k for k in ([.8, 1, .15] if len(path) == 3 else [.7, 1, .9, .12])], mat, 5, flat=.6)


@model
def chr_hair_short(m):
    paints(m)
    n = m.node()
    scalp(n, .012, front=.06, rough=.05)
    for i in range(9):
        x = -.07 + i * .0175
        lock(n, [(x * .8, .125, -.045), (x, .1, -.098), (x * 1.08 + .012, .06 + .012 * noise(i), -.108)], .017, "hair" if i % 2 else "hair_dark")
    for i in range(10):
        a = i * tau / 10
        lock(n, [(.02 * cos(a), .142, .01 + .02 * sin(a)), (.06 * cos(a), .13, .01 + .065 * sin(a)), (.092 * cos(a), .1, .01 + .1 * sin(a))], .02, "hair" if i % 2 else "hair_dark")


@model
def chr_hair_shaved(m):
    paints(m)
    scalp(m.node(), .007, "hair_dark", front=.062, side=.012, back=-.05)


@model
def chr_hair_long(m):
    paints(m)
    n = m.node()
    scalp(n, .014, front=.066, side=-.04, back=-.1, rough=.03)
    for s in (-1, 1):
        lock(n, [(s * .008, .144, -.03), (s * .055, .118, -.095), (s * .097, .03, -.075), (s * .1, -.13, -.055)], .022)
        for i in range(5):
            a = .15 + i * .32
            x, z = s * .103 * cos(a), .005 + .112 * sin(a)
            lock(n, [(x * .8, .08, z * .8), (x, -.01, z), (x * 1.05, -.13, z * 1.05), (x * .95, -.235 - .02 * noise(i, s), z * 1.1)], .03, "hair" if i % 2 else "hair_dark")
    lock(n, [(0, .1, .1), (0, -.02, .118), (.005, -.14, .125), (0, -.26, .12)], .034)


@model
def chr_hair_bun(m):
    paints(m)
    n = m.node()
    scalp(n, .009, front=.066, side=-.005, back=-.055)
    for i in range(9):
        a = -.2 + i * (pi + .4) / 8
        x, z = .1 * cos(a), -.1 * sin(a) + .02
        n.tube([(x * .95, .07 - .02 * abs(cos(a)), z * .98), (x * .72, .118, z * .55 + .02), (x * .15, .135, .07)], [.006, .008, .005], "hair_dark", 4)
    n.ball((.085, .08, .085), (0, .145, .085), "hair", detail=2, rough=.002)
    n.tube([(.035 * cos(i * tau / 9), .118 + .012 * sin(i * tau / 9), .068 + .035 * sin(i * tau / 9)) for i in range(10)], .009, "hair_dark", 4)


@model
def chr_hair_crest(m):
    paints(m)
    n = m.node()
    scalp(n, .007, "hair_dark", front=.062, side=.012, back=-.05)
    for i in range(9):
        a = -.75 + i * .34
        base = (0, .02 + cos(a) * .118, sin(a) * .108)
        tip = (.008 * noise(i), .02 + cos(a + .22) * (.2 - .006 * i), sin(a + .22) * (.185 - .004 * i))
        n.tube([base, tuple((p + q) / 2 for p, q in zip(base, tip)), tip], [.026, .024, .003], "hair" if i % 2 else "hair_dark", 5, flat=.8)


@model
def chr_hair_braid(m):
    paints(m)
    n = m.node()
    scalp(n, .011, front=.066, side=-.015, back=-.06)
    # Two flat plaits start at the brow, lie on the skull over the ears and meet in the hanging braid.
    for s in (-1, 1):
        for i in range(12):
            k = i / 11
            a = pi * (k - .5)
            y = .098 - .02 * k - .1 * k ** 2.4
            low = max(0, 1 - max(0, (y - .03) / .109) ** 2.3) ** .5
            x, z = .106 * low * cos(a) ** .85, .004 + .114 * low * abs(sin(a)) ** .85 * (1 if a > 0 else -1)
            n.ball((.03, .026, .032), (s * max(x, .008), y, z), "hair_dark" if i % 2 else "hair", (0, s * a, .5 * (-1) ** i))
    for i in range(9):
        s = -1 if i % 2 else 1
        k = 1 - .055 * i
        n.ball((.042 * k, .046, .034 * k), (s * .011 * k, -.02 - i * .034, .124 + .008 * sin(i * .6)), "hair" if i % 2 else "hair_dark", (0, 0, s * .55))
    n.cyl(.014, .014, .016, (0, -.325, .125), "hair_dark", sides=6)
    n.lathe([(.015, 0), (0, .05)], (0, -.33, .125), "hair", 5, (pi, 0, 0))


def beard(n, over, mat, low, top=-.045):
    """Shell round the jaw from ear to ear."""
    rows = []
    for k, y in enumerate((top + .03, top - .005, -.08, -.112, low)):
        w, front, back = ((.086, -.07, .03), (.083, -.1, .035), (.066, -.102, .02), (.045, -.098, -.005), (.02, -.075, -.04))[k]
        row = []
        for i in range(9):
            a = pi * i / 8
            lift = .0 if k else .018 * abs(cos(a)) - .025 * (1 - abs(cos(a)))
            row.append(((w + over) * cos(a), y + lift, (back if abs(cos(a)) > .95 else 0) + (front - over) * sin(a) ** .8))
        rows.append(row)
    n.sheet(rows, mat, -.006)


def moustache(n, long=.0, mat="hair"):
    for s in (-1, 1):
        n.tube([(s * .002, -.049, -.111), (s * .02, -.054, -.111), (s * .036, -.064 - long * .3, -.102), (s * .04, -.075 - long, -.097)], [.007, .0085, .006, .001], mat, 5)


@model
def chr_beard_stubble(m):
    paints(m)
    beard(m.node(), .0015, "hair_dark", -.128, -.05)


@model
def chr_beard_short(m):
    paints(m)
    n = m.node()
    beard(n, .007, "hair", -.14)
    moustache(n)


@model
def chr_beard_long(m):
    paints(m)
    n = m.node()
    beard(n, .009, "hair", -.145)
    moustache(n, .02)
    for i in range(7):
        x = -.048 + i * .016
        z = -.098 + abs(x) * .5
        lock(n, [(x, -.09, z), (x * 1.05, -.15, z - .012), (x * .8, -.2, z - .012), (x * .35, -.255 + abs(x) * .8, z - .002)], .017, "hair" if i % 2 else "hair_dark")


@model
def chr_beard_moustache(m):
    paints(m)
    moustache(m.node(), .025)


@model
def chr_beard_goatee(m):
    paints(m)
    n = m.node()
    moustache(n)
    for i in range(5):
        x = -.02 + i * .01
        lock(n, [(x, -.088, -.1), (x * 1.1, -.12, -.108), (x * .3, -.17 + abs(x), -.1)], .012, "hair" if i % 2 else "hair_dark")


if __name__ == "__main__":
    main()
