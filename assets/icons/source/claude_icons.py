"""Yetenek simgeleri (Claude üretti): 64 px, saydam zemin, koyu dış çizgi.

Çalıştırma: python claude_icons.py [yetenek ...]. Koordinatlar 64'lük karede, y aşağı.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent
K = 8
INK = "#14171a"
STEEL, STEEL_D, WOOD, LEATHER, BONE = "#c3cbd1", "#6f7981", "#8a6642", "#5a4030", "#ddd3ba"
FIRE, FIRE_L, FIRE_D = "#e0702c", "#ffd27a", "#a8321c"
ICE, ICE_L, ICE_D = "#7fb4d4", "#e2f2fa", "#41718f"
LIFE, LIFE_L, LIFE_D = "#7fb869", "#d9efb5", "#3f7244"
VENOM, VENOM_L, VENOM_D = "#93a83a", "#d9e27a", "#55641f"
SHADE, SHADE_L, SHADE_D = "#7a6a9c", "#c4b5e0", "#41365c"
GOLD, GOLD_L, GOLD_D = "#d1a845", "#fbe6a2", "#8a6a24"
BLOOD, BLOOD_L, BLOOD_D = "#b83428", "#ec8068", "#6e1c18"
STONE, STONE_L, STONE_D = "#878c8c", "#b9bdb9", "#555a5c"
WIND, SPIRIT, SPIRIT_L = "#c4d6d0", "#79c2bd", "#d8f6ee"


class Icon:
    def __init__(self):
        self.image = Image.new("RGBA", (64 * K, 64 * K))
        self.pen = ImageDraw.Draw(self.image)

    def poly(self, color, *points):
        self.pen.polygon([(x * K, y * K) for x, y in points], fill=color)

    def dot(self, color, x, y, r, ry=None):
        ry = ry or r
        self.pen.ellipse([(x - r) * K, (y - ry) * K, (x + r) * K, (y + ry) * K], fill=color)

    def ring(self, color, x, y, r, width, ry=None, start=0, end=360):
        ry = ry or r
        self.pen.arc([(x - r) * K, (y - ry) * K, (x + r) * K, (y + ry) * K], start, end, fill=color, width=round(width * K))

    def line(self, color, width, *points):
        self.pen.line([(x * K, y * K) for x, y in points], fill=color, width=round(width * K), joint="curve")
        for x, y in points:
            self.dot(color, x, y, width / 2)

    def crescent(self, color, x, y, r, start, end, thick):
        """Kesik izi: uçlara doğru incelen yay. Açılar derece, 0 sağda, saat yönünde."""
        outer, inner = [], []
        for i in range(33):
            t = i / 32
            a = math.radians(start + (end - start) * t)
            w = thick * math.sin(math.pi * t) ** 0.7
            outer.append((x + r * math.cos(a), y + r * math.sin(a)))
            inner.append((x + (r - w) * math.cos(a), y + (r - w) * math.sin(a)))
        self.poly(color, *outer, *inner[::-1])

    def flame(self, x, y, h, colors=(FIRE_D, FIRE, FIRE_L)):
        """Tabanı (x, y) olan alev."""
        for color, s in zip(colors, (1.0, 0.72, 0.4)):
            g = h * s
            self.poly(color, (x, y), (x - .26 * g, y - .06 * g), (x - .36 * g, y - .3 * g), (x - .24 * g, y - .56 * g),
                      (x - .16 * g, y - .42 * g), (x + .02 * g, y - g), (x + .14 * g, y - .62 * g), (x + .24 * g, y - .7 * g),
                      (x + .36 * g, y - .32 * g), (x + .25 * g, y - .06 * g))

    def star(self, color, x, y, r, inner, points, turn=0.0):
        self.poly(color, *[(x + (r if i % 2 == 0 else inner) * math.sin(math.pi * i / points + turn),
                            y - (r if i % 2 == 0 else inner) * math.cos(math.pi * i / points + turn)) for i in range(points * 2)])

    def arrow(self, x0, y0, x1, y1, shaft=WOOD, tip=STEEL, width=3.0, head=9.0, feather=BLOOD):
        a = math.atan2(y1 - y0, x1 - x0)
        c, s = math.cos(a), math.sin(a)

        def at(u, v):
            return x1 + u * c - v * s, y1 + u * s + v * c
        length = math.hypot(x1 - x0, y1 - y0)
        self.line(shaft, width, at(-length, 0), at(-head * .8, 0))
        self.poly(tip, at(0, 0), at(-head, -head * .48), at(-head * .7, 0), at(-head, head * .48))
        if feather:
            for side in (-1, 1):
                self.poly(feather, at(-length - 1, side * 4.5), at(-length + 8, side * 4.2), at(-length + 11, side * .8), at(-length + 2, side * .8))

    def blade(self, x, y, angle, length, width=6.0, color=STEEL, shade=STEEL_D, guard=GOLD):
        """Kabzanın dibi (x, y); açı derece, 0 yukarı."""
        a = math.radians(angle)

        def at(u, v):
            return x + u * math.cos(a) + v * math.sin(a), y + u * math.sin(a) - v * math.cos(a)
        h = length * .24
        self.line(LEATHER, width * .55, at(0, 1), at(0, h))
        w = width / 2
        self.poly(color, at(-w, h), at(-w * .85, length * .86), at(0, length), at(0, h))
        self.poly(shade, at(w, h), at(w * .85, length * .86), at(0, length), at(0, h))
        self.line(guard, width * .45, at(-width * 1.15, h), at(width * 1.15, h))
        self.dot(guard, *at(0, 0), width * .42)

    def shield(self, x, y, r, color, light, rim=STEEL):
        def body(q):
            return [(x - q, y - q), (x, y - q * 1.18), (x + q, y - q), (x + q * .94, y + q * .2), (x + q * .55, y + q * .85),
                    (x, y + q * 1.25), (x - q * .55, y + q * .85), (x - q * .94, y + q * .2)]
        self.poly(rim, *body(r))
        self.poly(color, *body(r * .8))
        left = body(r * .8)
        self.poly(light, left[0], left[1], left[5], left[6], left[7])

    def skull(self, x, y, r, color=BONE, eyes=INK):
        self.dot(color, x, y - r * .15, r, r * .9)
        self.poly(color, (x - r * .55, y + r * .4), (x + r * .55, y + r * .4), (x + r * .45, y + r * 1.15), (x - r * .45, y + r * 1.15))
        for side in (-1, 1):
            self.dot(eyes, x + side * r * .4, y, r * .27, r * .3)
            self.line(eyes, r * .1, (x + side * r * .16, y + r * .75), (x + side * r * .16, y + r * 1.1))
        self.poly(eyes, (x, y + r * .25), (x - r * .14, y + r * .52), (x + r * .14, y + r * .52))

    def save(self, key):
        alpha = self.image.getchannel("A")
        # Koyu dış çizgi simgeyi her zeminde ayırır.
        small = alpha.resize((256, 256), Image.LANCZOS).filter(ImageFilter.MaxFilter(11)).resize(alpha.size, Image.LANCZOS)
        base = Image.new("RGBA", self.image.size, INK)
        base.putalpha(small)
        base.alpha_composite(self.image)
        base.resize((64, 64), Image.LANCZOS).save(OUT / f"icon_{key}.png")


def earthsplitter(i):
    i.poly(STONE_D, (4, 50), (14, 44), (30, 47), (48, 43), (60, 50), (52, 60), (12, 60))
    i.poly(STONE, (6, 48), (18, 38), (24, 47), (16, 54))
    i.poly(STONE_L, (58, 47), (46, 35), (39, 47), (48, 53))
    i.poly(FIRE, (32, 44), (27, 50), (31, 53), (27, 60), (35, 60), (36, 52), (33, 49), (37, 44))
    i.blade(32, 3, 180, 44, 9)


def charge(i):
    for y, x in ((20, 4), (32, 2), (44, 6)):
        i.line(WIND, 3, (x, y), (x + 15, y))
    i.poly(LEATHER, (22, 14), (36, 10), (42, 32), (36, 54), (22, 50), (28, 32))
    i.poly(STEEL_D, (34, 10), (60, 32), (34, 54), (43, 32))
    i.poly(STEEL, (34, 10), (60, 32), (43, 32))


def javelin(i):
    i.arrow(8, 56, 57, 7, width=4, head=17, feather=None)
    i.line(BLOOD, 5, (37, 27), (42, 22))
    i.line(GOLD, 4.5, (20, 44), (26, 38))


def gale_leap(i):
    for y, r, w in ((18, 9, 34), (33, 8, 42), (48, 6, 28)):
        i.line(WIND, 4, (6, y), (6 + w, y))
        i.ring(WIND, 6 + w, y - r + 2, r, 4, start=-150, end=90)
    i.poly(LIFE_L, (4, 52), (20, 42), (17, 50), (26, 51), (17, 53), (20, 62))


def flame_stream(i):
    for color, s in ((FIRE_D, 1), (FIRE, .72), (FIRE_L, .4)):
        i.poly(color, (6, 58), *[(6 + s * x - (1 - s) * 0, 58 - s * y) for x, y in ((8, 26), (18, 24), (20, 44), (31, 38), (40, 53), (43, 40), (53, 42), (45, 30), (49, 19), (36, 19), (28, 7))])


def ice_lance(i):
    i.poly(ICE_D, (58, 6), (40, 34), (10, 56), (30, 24))
    i.poly(ICE, (58, 6), (30, 24), (10, 56), (32, 32))
    i.poly(ICE_L, (58, 6), (30, 24), (24, 36))
    for x, y, r in ((50, 44, 6), (18, 18, 6), (56, 30, 3.5)):
        i.star(ICE_L, x, y, r, r * .35, 4)


def heart(i, x, y, r, color, light):
    i.dot(color, x - r * .48, y - r * .3, r * .56)
    i.dot(color, x + r * .48, y - r * .3, r * .56)
    i.poly(color, (x - r * .98, y - r * .06), (x + r * .98, y - r * .06), (x, y + r))
    i.dot(light, x - r * .5, y - r * .4, r * .22)


def life_tether(i):
    pts = [(12 + t * 40, 52 - t * 40 + 7 * math.sin(t * math.pi * 4)) for t in [k / 40 for k in range(41)]]
    i.line(LIFE, 4, *pts)
    heart(i, 16, 48, 13, LIFE, LIFE_L)
    heart(i, 48, 16, 13, BLOOD, BLOOD_L)


def life_wave(i):
    i.ring(LIFE_D, 32, 32, 29, 4)
    i.ring(LIFE, 32, 32, 21, 4)
    i.poly(LIFE_L, *[(32 + x, 32 + y) for x, y in ((-4, -13), (4, -13), (4, -4), (13, -4), (13, 4), (4, 4), (4, 13), (-4, 13), (-4, 4), (-13, 4), (-13, -4), (-4, -4))])


def runner(i, x, color, s=1.0, y=32):
    def p(*q):
        return [(x + a * s, y + b * s) for a, b in q]
    i.dot(color, x + 5 * s, y - 20 * s, 6 * s)
    i.poly(color, *p((-6, -14), (8, -13), (7, 6), (-4, 6)))
    i.line(color, 5 * s, *p((-3, 4), (-9, 14), (-18, 18)))
    i.line(color, 5 * s, *p((3, 4), (12, 11), (9, 25)))
    i.line(color, 4 * s, *p((5, -10), (14, -2), (20, -7)))
    i.line(color, 4 * s, *p((-3, -10), (-12, -3)))


def shadow_step(i):
    runner(i, 20, SHADE_D, .95)
    runner(i, 30, SHADE, .95)
    runner(i, 41, SHADE_L, .95)


def drop(i, x, y, r, color, light):
    i.poly(color, (x, y - r * 2.1), (x - r * .9, y - r * .4), (x + r * .9, y - r * .4))
    i.dot(color, x, y, r)
    i.dot(light, x - r * .35, y + r * .1, r * .28)


def venom_cut(i):
    i.blade(10, 54, 45, 58, 10, VENOM, VENOM_D, STEEL_D)
    drop(i, 50, 40, 5.5, VENOM_L, "#ffffff")
    drop(i, 38, 55, 5, VENOM_L, "#ffffff")


def ghost(i, x, y, s, color, light, eyes):
    q = [(x - 15 * s, y + 24 * s), (x - 14 * s, y - 6 * s)]
    q += [(x - 14 * s * math.cos(math.radians(a)), y - 6 * s - 17 * s * math.sin(math.radians(a))) for a in range(0, 181, 12)]
    q += [(x + 15 * s, y + 24 * s), (x + 8 * s, y + 17 * s), (x + 3 * s, y + 27 * s), (x - 3 * s, y + 17 * s), (x - 8 * s, y + 25 * s)]
    i.poly(color, *q)
    i.poly(light, *q[1:10], (x - 4 * s, y + 8 * s))
    for side in (-1, 1):
        i.dot(eyes, x + side * 5.5 * s, y - 7 * s, 3 * s, 4 * s)


def call_wraith(i):
    ghost(i, 32, 31, 1.15, SPIRIT, SPIRIT_L, INK)


def spirit_volley(i):
    for x, y in ((40, 12), (52, 30), (56, 52)):
        i.poly(SPIRIT, (x - 34, y + 3), (x - 4, y - 7), (x - 2, y + 7))
        i.dot(SPIRIT, x, y, 7)
        i.dot(SPIRIT_L, x + 1, y - 1, 4)


def turret(i):
    for x in (12, 32, 52):
        i.line(WOOD, 5, (32, 34), (x, 60))
    i.line(LEATHER, 7, (18, 44), (50, 20))
    i.ring(STEEL_D, 28, 40, 26, 4.5, start=-88, end=16)
    i.line(BONE, 1.6, (29, 14), (24, 39), (54, 47))
    i.arrow(20, 42, 60, 10, width=3, head=11, feather=None)
    i.dot(STEEL, 32, 34, 5)


def pot(i, x, y, r, color, light):
    i.dot(color, x, y, r)
    i.dot(light, x - r * .4, y - r * .3, r * .26, r * .36)
    i.poly(LEATHER, (x - r * .4, y - r * 1.25), (x + r * .4, y - r * 1.25), (x + r * .45, y - r * .85), (x - r * .45, y - r * .85))


def firebomb(i):
    i.flame(36, 26, 24)
    pot(i, 32, 42, 18, "#7a4a30", "#b97a52")
    i.line(FIRE_L, 3, (20, 42), (27, 47), (33, 41), (40, 47), (45, 42))


def riposte(i):
    i.blade(10, 58, 38, 60, 7)
    i.blade(54, 58, -38, 60, 7, STEEL_D, "#4d555c", BLOOD)
    i.star(GOLD_L, 32, 29, 13, 4, 4)


def snare(i):
    i.ring(STEEL_D, 32, 40, 26, 6, ry=16)
    for k in range(9):
        a = math.radians(180 + k * 22.5)
        x, y = 32 + 23 * math.cos(a), 40 + 13 * math.sin(a)
        i.poly(STEEL, (x - 4, y + 1), (x + 4, y + 1), (x - (x - 32) * .18, y - 13))
    for k in range(1, 8):
        a = math.radians(k * 22.5)
        x, y = 32 + 23 * math.cos(a), 40 + 13 * math.sin(a)
        i.poly(STEEL, (x - 4, y + 2), (x + 4, y + 2), (x - (x - 32) * .18, y - 11))
    i.dot(BLOOD, 32, 41, 6, 4)




def thunderfall(i):
    i.dot(STEEL_D, 20, 15, 11)
    i.dot(STEEL_D, 44, 15, 11)
    i.dot(STONE_L, 32, 11, 11)
    i.poly(STEEL_D, (16, 15), (48, 15), (50, 25), (14, 25))
    i.poly(GOLD, (36, 18), (18, 40), (30, 40), (22, 62), (47, 33), (34, 33), (43, 18))
    i.poly(GOLD_L, (37, 20), (23, 38), (33, 38), (28, 51), (41, 35), (30, 35), (40, 20))


def sanctuary(i):
    i.ring(GOLD_D, 32, 47, 28, 5, ry=13)
    i.ring(GOLD_L, 32, 47, 28, 2.5, ry=13)
    for x in (14, 23, 32, 41, 50):
        i.poly(GOLD if x != 32 else GOLD_L, (x - 2, 44), (x + 2, 44), (x + 1, 26 - 6 * (x == 32)), (x - 1, 26 - 6 * (x == 32)))
    i.star(GOLD_L, 32, 15, 13, 4, 4)


def smoke(i):
    for x, y, r, c in ((18, 44, 14, STONE_D), (45, 45, 14, STONE_D), (32, 40, 16, STONE), (22, 25, 12, STONE), (42, 24, 12, STONE_L), (32, 13, 9, STONE_L)):
        i.dot(c, x, y, r)
    i.ring(STONE_D, 36, 34, 9, 2.5, start=150, end=330)
    i.ring(STONE_D, 24, 44, 8, 2.5, start=160, end=340)


def raise_dead(i):
    i.poly("#4a3f33", (3, 52), (16, 45), (48, 45), (61, 52), (54, 61), (10, 61))
    i.line(BONE, 7, (32, 52), (32, 34))
    for x0, x1, y1 in ((25, 17, 17), (30, 27, 8), (35, 37, 8), (39, 47, 15)):
        i.line(BONE, 5, (x0, 31), ((x0 + x1) / 2, (31 + y1) / 2 + 1), (x1, y1))
    i.dot(BONE, 32, 32, 9, 7)
    i.line(BONE, 5, (38, 36), (50, 30))
    i.dot(VENOM_L, 32, 32, 4)


def landmine(i):
    i.poly("#4a3f33", (2, 48), (62, 48), (54, 60), (10, 60))
    i.dot(STEEL_D, 32, 42, 21, 13)
    i.dot(STEEL, 32, 38, 21, 11)
    i.dot(STEEL_D, 32, 36, 9, 5)
    i.dot(FIRE, 32, 33, 6, 5)
    for a in (-50, -25, 0, 25, 50):
        r = math.radians(a)
        i.line(FIRE_L, 3, (32 + 17 * math.sin(r), 30 - 14 * math.cos(r)), (32 + 28 * math.sin(r), 30 - 24 * math.cos(r)))


def frenzy(i):
    i.crescent(BLOOD_D, 32, 32, 29, 130, 330, 10)
    i.crescent(BLOOD, 32, 32, 29, 250, 450, 10)
    i.crescent(BLOOD_L, 32, 32, 29, 10, 210, 8)
    drop(i, 32, 37, 8, BLOOD, BLOOD_L)


def shield_call(i):
    i.shield(32, 32, 19, "#3d5f86", "#5e86b0")
    for side in (-1, 1):
        for r in (26, 31):
            i.ring(GOLD_L, 32, 30, r, 2.6, start=-28 if side > 0 else 152, end=28 if side > 0 else 208)


def piercing_shot(i):
    i.shield(38, 32, 17, LEATHER, WOOD)
    i.arrow(3, 32, 62, 32, width=3.6, head=16)
    i.star(GOLD_L, 38, 32, 10, 3, 4)
    i.line(WOOD, 3.6, (32, 32), (44, 32))


def call_hound(i):
    i.poly("#5d544b", (12, 8), (24, 18), (40, 18), (52, 8), (53, 32), (42, 46), (38, 58), (26, 58), (22, 46), (11, 32))
    i.poly("#8b7e70", (24, 18), (40, 18), (38, 40), (37, 55), (27, 55), (26, 40))
    for side in (-1, 1):
        i.poly(GOLD_L, (32 + side * 7, 31), (32 + side * 15, 27), (32 + side * 13, 33))
    i.poly(INK, (27, 49), (37, 49), (32, 56))
    i.poly("#2f2a27", (15, 14), (21, 20), (16, 27))
    i.poly("#2f2a27", (49, 14), (43, 20), (48, 27))


def fire_wall(i):
    i.flame(14, 56, 36)
    i.flame(50, 56, 36)
    i.flame(32, 58, 52)
    i.line(FIRE_D, 4, (6, 58), (58, 58))


def snow(i, x, y, r, color, width):
    for k in range(6):
        a = math.radians(k * 60)
        c, s = math.sin(a), -math.cos(a)
        i.line(color, width, (x, y), (x + r * c, y + r * s))
        for side in (-1, 1):
            b = a + side * .8
            m = r * .58
            i.line(color, width * .8, (x + m * c, y + m * s), (x + m * c + r * .32 * math.sin(b), y + m * s - r * .32 * math.cos(b)))


def frost_nova(i):
    i.ring(ICE_D, 32, 32, 29, 3)
    snow(i, 32, 32, 25, ICE_L, 3.6)
    i.dot(ICE, 32, 32, 5)


def renewal(i):
    for k in range(8):
        a = math.radians(k * 45)
        i.poly(LIFE if k % 2 else LIFE_L, (32 + 30 * math.sin(a), 32 - 30 * math.cos(a)), (32 + 18 * math.sin(a - .3), 32 - 18 * math.cos(a - .3)),
               (32 + 14 * math.sin(a), 32 - 14 * math.cos(a)), (32 + 18 * math.sin(a + .3), 32 - 18 * math.cos(a + .3)))
    heart(i, 32, 33, 13, GOLD, GOLD_L)


def plague_bolt(i):
    i.poly(VENOM_D, (2, 60), (18, 26), (34, 46))
    i.dot(VENOM, 38, 26, 22)
    i.skull(38, 23, 13, VENOM_L)
    for x, y, r in ((10, 38, 3), (22, 56, 4), (8, 50, 2.5)):
        i.dot(VENOM, x, y, r)


def lips(i):
    i.poly(BLOOD, (8, 34), (22, 24), (32, 28), (42, 24), (56, 34), (42, 47), (22, 47))
    i.poly(BLOOD_D, (12, 34), (32, 32), (52, 34), (32, 38))


def hush(i):
    lips(i)
    for x in (18, 32, 46):
        i.line(BONE, 2.6, (x - 3, 23), (x + 3, 48))
    i.crescent(STEEL, 26, 38, 34, -75, 25, 6)


def shadow_gate(i):
    i.dot(SHADE_D, 32, 55, 27, 7)
    i.ring(SHADE, 32, 55, 25, 2, ry=6)
    i.dot(SHADE, 32, 32, 15, 25)
    i.dot("#191424", 32, 33, 10.5, 20)
    runner(i, 31, SHADE_L, .55, 36)


def call_herald(i):
    i.ring(GOLD, 32, 13, 11, 3.5, ry=6)
    for side in (-1, 1):
        for k, (dx, dy) in enumerate(((29, 14), (28, 27), (23, 39), (16, 48))):
            i.poly(("#f3efe2", "#d5d3cb")[k % 2], (32 + side * 5, 30 + k * 3), (32 + side * dx, dy), (32 + side * (dx - 5), dy + 7), (32 + side * 5, 38 + k * 4))
    i.poly(GOLD_L, (32, 23), (39, 35), (35, 58), (29, 58), (25, 35))


def call_demon(i):
    for side in (-1, 1):
        i.poly(BONE, (32 + side * 11, 22), (32 + side * 25, 18), (32 + side * 23, 3), (32 + side * 31, 16), (32 + side * 27, 28), (32 + side * 14, 32))
    i.poly(BLOOD, (16, 20), (48, 20), (51, 36), (42, 54), (32, 61), (22, 54), (13, 36))
    i.poly(BLOOD_L, (16, 20), (32, 20), (30, 30), (15, 33))
    for side in (-1, 1):
        i.poly(FIRE_L, (32 + side * 4, 38), (32 + side * 15, 31), (32 + side * 13, 39))
        i.poly(BONE, (32 + side * 5, 48), (32 + side * 10, 46), (32 + side * 9, 39.5 + 4))
        i.poly(BONE, (32 + side * 4, 49), (32 + side * 10, 47), (32 + side * 8, 57))
    i.line(INK, 2.4, (22, 48), (32, 50), (42, 48))


def barricade(i):
    i.line(LEATHER, 6, (5, 46), (59, 38))
    for x, lean in ((14, -5), (32, 0), (50, 5)):
        i.poly(WOOD, (x - 5, 60), (x + 5, 60), (x + 5 + lean, 16), (x + lean, 5), (x - 5 + lean, 16))
        i.poly("#b58c5c", (x - 5, 60), (x - 1, 60), (x - 1 + lean, 16), (x + lean, 5), (x - 5 + lean, 16))
    i.line(BONE, 4.5, (6, 36), (58, 28))


def elixir_flask(i):
    i.poly("#a9c4c4", (26, 8), (38, 8), (38, 24), (55, 52), (50, 60), (14, 60), (9, 52), (26, 24))
    i.poly(LIFE, (20, 36), (44, 36), (52, 52), (48, 57), (16, 57), (12, 52))
    i.poly(LIFE_L, (20, 36), (44, 36), (46, 41), (18, 41))
    i.poly(WOOD, (25, 3), (39, 3), (38, 11), (26, 11))
    for x, y, r in ((26, 49, 3), (37, 46, 2.4), (33, 53, 2)):
        i.dot(LIFE_L, x, y, r)


def whirl(i):
    i.crescent(STEEL_D, 32, 34, 29, 20, 330, 9)
    i.crescent(STEEL, 32, 34, 29, 60, 325, 6)
    i.blade(27, 45, 42, 44, 7)


def reap(i):
    i.crescent(BLOOD_D, 32, 38, 30, 185, 375, 14)
    i.crescent(STEEL, 32, 38, 30, 195, 370, 7)
    i.blade(20, 60, 32, 46, 9)


def arrow_fan(i):
    i.arrow(20, 58, 9, 11, head=12)
    i.arrow(44, 58, 55, 11, head=12)
    i.arrow(32, 60, 32, 4, head=13)


def pinning_bolt(i):
    i.poly(STONE_D, (4, 50), (60, 50), (52, 61), (12, 61))
    i.poly(STONE_L, (4, 50), (60, 50), (56, 55), (8, 55))
    i.arrow(32, 6, 32, 53, shaft=STEEL_D, width=6, head=15, feather=GOLD)
    i.star(GOLD_L, 32, 50, 9, 3, 6)


def shield_bash(i):
    i.shield(24, 32, 20, LEATHER, WOOD)
    i.dot(STEEL, 24, 31, 5)
    i.star(GOLD_L, 52, 32, 11, 4, 6)
    for a, b in ((14, 8), (50, 56)):
        i.line(GOLD, 3, (47, a), (52, b))


def break_free(i):
    i.ring(STEEL_D, 14, 44, 10, 5)
    i.ring(STEEL_D, 50, 20, 10, 5)
    i.line(STEEL, 5, (21, 37), (27, 31))
    i.line(STEEL, 5, (43, 27), (37, 33))
    i.star(GOLD_L, 32, 32, 15, 4.5, 6)


SKIP = {"Icon", "heart", "runner", "drop", "ghost", "pot", "snow", "lips", "Path"}

if __name__ == "__main__":
    import inspect
    icons = {n: f for n, f in list(globals().items()) if inspect.isfunction(f) and n not in SKIP}
    for name in sys.argv[1:] or icons:
        icon = Icon()
        icons[name](icon)
        icon.save(name)
        print("ICON", name)
