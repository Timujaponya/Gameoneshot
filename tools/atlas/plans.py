"""Önemli alanların ölçülü kat planları. Birim metre, alanın ortası (0, 0), +X doğu, +Z güney.
Şehirler sokak ve elle konmuş yapılardan, aralarını dolduran evler sabit tohumdan çıkar. Kapalı mekânlar harf ızgarasıyla çizilir."""
import math, random
from collections import deque
from sites import BIOMES, SITES

SOLID = {"house", "wall", "palisade", "rock", "pillar", "station", "stall", "tent", "hut", "counter", "tower", "bed", "altar", "tree", "shed"}


class Plan:
    def __init__(self, key, title, half, text):
        self.d = {"id": key, "title": title, "half": half, "text": text, "boxes": [], "marks": [], "streets": [], "areas": []}
        self.keep = []          # (x, z, yarıçap): ev konmaz
        self.outer = None       # evlerin içinde kaldığı yarıçap

    # --- parçalar
    def box(self, kind, x, z, w, d, rot=0, h=3.4, label=""):
        self.d["boxes"].append({"kind": kind, "x": round(x, 2), "z": round(z, 2), "w": round(w, 2), "d": round(d, 2), "rot": round(rot, 1), "h": h, **({"label": label} if label else {})})

    def mark(self, kind, x, z, label="", reach=True):
        self.d["marks"].append({"kind": kind, "x": round(x, 2), "z": round(z, 2), "label": label, "reach": reach})

    def area(self, kind, x, z, w, d=None, label=""):
        """d yoksa w yarıçaptır."""
        self.d["areas"].append({"kind": kind, "x": x, "z": z, "w": w, "d": d, "label": label})

    def street(self, width, *points):
        self.d["streets"].append({"w": width, "points": [list(p) for p in points]})

    def room(self, x, z, w, d, doors="s", label="", kind="wall", gap=2.6, t=.5, h=3.6, floor="floor"):
        """Girilebilen yapı: dört duvar, kapı boşlukları; damı kamera girince gizlenir."""
        self.area(floor, x, z, w, d, label)
        for side in "nsew":
            long, flat = (w, side in "ns") if side in "ns" else (d, False)
            sx, sz = {"n": (0, -d / 2 + t / 2), "s": (0, d / 2 - t / 2), "e": (w / 2 - t / 2, 0), "w": (-w / 2 + t / 2, 0)}[side]
            if side not in doors:
                self.box(kind, x + sx, z + sz, long if flat else t, t if flat else long, 0, h)
                continue
            part = (long - gap) / 2
            for s in (-1, 1):
                off = s * (gap + part) / 2
                self.box(kind, x + sx + (off if flat else 0), z + sz + (0 if flat else off), part if flat else t, t if flat else part, 0, h)
            if self.outer:
                self.keep.append((x + sx * 1.35, z + sz * 1.35, 3.4))

    def ring(self, r, gates, kind="wall", t=2.2, h=5.0, seg=12):
        """Kapılarında (açı, genişlik) boşluk olan sur."""
        cuts = sorted((g % 360, w) for g, w in gates)
        for (g, w), (g2, w2) in zip(cuts, cuts[1:] + [(cuts[0][0] + 360, cuts[0][1])]):
            a0, a1 = math.radians(g) + (w / 2 + 1.8) / r, math.radians(g2) - (w2 / 2 + 1.8) / r
            n = max(1, round((a1 - a0) * r / seg))
            for i in range(n):
                a = a0 + (a1 - a0) * (i + .5) / n
                self.box(kind, math.cos(a) * r, math.sin(a) * r, (a1 - a0) * r / n + .5, t, -math.degrees(a) - 90, h)
        for g, w in gates:
            for s in (-1, 1):
                a = math.radians(g) + s * (w / 2 + 1.8) / r
                self.box("tower" if t > 1 else kind, math.cos(a) * r, math.sin(a) * r, 3.4 if t > 1 else 1, 3.4 if t > 1 else 1, -g, h + 2)

    def station(self, kind, x, z, label, w=1.8, d=1.0, rot=0):
        self.box("station", x, z, w, d, rot, 1.4)
        a = math.radians(rot)
        self.mark(kind, x + math.sin(a) * (d / 2 + 1), z + math.cos(a) * (d / 2 + 1), label)

    def fill(self, seed, sizes=((7, 6), (8, 6), (6, 5), (9, 7)), kind="house", limit=99, setback=.9):
        """Sokakların iki yanına ev dizer; sığmayanı atlar."""
        rnd = random.Random(seed)
        put = 0
        for st in list(self.d["streets"]):
            for (ax, az), (bx, bz) in zip(st["points"], st["points"][1:]):
                long = math.hypot(bx - ax, bz - az)
                ux, uz = (bx - ax) / long, (bz - az) / long
                for side in (-1, 1):
                    at = 1.0
                    while at < long and put < limit:
                        w, d = rnd.choice(sizes)
                        off = st["w"] / 2 + setback + d / 2 + rnd.random() * .8
                        x, z = ax + ux * (at + w / 2) - uz * side * off, az + uz * (at + w / 2) + ux * side * off
                        one = {"x": x, "z": z, "w": w, "d": d, "rot": -math.degrees(math.atan2(uz, ux)) + rnd.uniform(-3, 3)}
                        if self._free(one):
                            self.box(kind, x, z, w, d, one["rot"], 3.4 + rnd.randint(0, 2) * .9)
                            put += 1
                            at += w + 1.4
                        else:
                            at += 2.0

    def _free(self, one):
        far = math.hypot(one["w"], one["d"]) / 2
        if self.outer and math.hypot(one["x"], one["z"]) + far > self.outer:
            return False
        if any(math.hypot(one["x"] - x, one["z"] - z) < r + far * .8 for x, z, r in self.keep):
            return False
        for st in self.d["streets"]:
            for a, b in zip(st["points"], st["points"][1:]):
                long = math.dist(a, b)
                road = {"x": (a[0] + b[0]) / 2, "z": (a[1] + b[1]) / 2, "w": long, "d": st["w"], "rot": -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))}
                if crossed(one, road, .1):
                    return False
        for ar in self.d["areas"]:
            if ar["kind"] == "ground" or (ar["kind"] == "water" and not ar["d"]):
                continue
            if crossed(one, {"x": ar["x"], "z": ar["z"], "w": ar["w"] if ar["d"] else ar["w"] * 1.8, "d": ar["d"] or ar["w"] * 1.8, "rot": 0}, .8):
                return False
        return not any(crossed(one, b, 1.2) for b in self.d["boxes"])

    def grid(self, text, cell=3.0, wall="wall", h=4.4):
        """Harf ızgarası: # duvar, . zemin, ~ sığ su, boşluk dışarısı; harfler MARKS'ta."""
        rows = [r for r in text.strip("\n").split("\n")]
        wide = max(map(len, rows))
        rows = [r.ljust(wide) for r in rows]
        ox, oz = -wide * cell / 2 + cell / 2, -len(rows) * cell / 2 + cell / 2
        used = set()
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                x, z = ox + i * cell, oz + j * cell
                if ch not in "# ":
                    self.area("water" if ch == "~" else "floor", x, z, cell, cell)
                if ch in MARKS:
                    kind, label = MARKS[ch]
                    self.mark(kind, x, z, label)
                if ch == "p":
                    self.box("pillar", x, z, 1.3, 1.3, 20, 4.5)
                if ch != "#" or (i, j) in used:
                    continue
                w = 1
                while i + w < wide and row[i + w] == "#" and (i + w, j) not in used:
                    w += 1
                d = 1
                while j + d < len(rows) and all(rows[j + d][i + k] == "#" and (i + k, j + d) not in used for k in range(w)):
                    d += 1
                used.update((i + a, j + b) for a in range(w) for b in range(d))
                self.box(wall, x + (w - 1) * cell / 2, z + (d - 1) * cell / 2, w * cell, d * cell, 0, h)


MARKS = {"E": ("entry", "Giriş"), "X": ("exit", "Öteki çıkış"), "c": ("foe", ""), "b": ("boss", ""), "t": ("secret", "Sır"), "o": ("ore", ""),
         "w": ("lever", "Mekanizma"), "k": ("cache", "Depo"), "r": ("rest", "Soluk yeri"), "2": ("boss", ""), "3": ("boss", "")}


def corners(b):
    a = math.radians(b["rot"])
    ux, uz = (math.cos(a), -math.sin(a)), (math.sin(a), math.cos(a))
    return [(b["x"] + sx * b["w"] / 2 * ux[0] + sz * b["d"] / 2 * uz[0], b["z"] + sx * b["w"] / 2 * ux[1] + sz * b["d"] / 2 * uz[1]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (ux, uz)


def crossed(a, b, gap=0.0):
    a = dict(a, w=a["w"] + gap * 2, d=a["d"] + gap * 2)
    (pa, xa), (pb, xb) = corners(a), corners(b)
    for ax in xa + xb:
        va, vb = [p[0] * ax[0] + p[1] * ax[1] for p in pa], [p[0] * ax[0] + p[1] * ax[1] for p in pb]
        if max(va) <= min(vb) or max(vb) <= min(va):
            return False
    return True


def at(deg, r):
    return math.cos(math.radians(deg)) * r, math.sin(math.radians(deg)) * r


# ------------------------------------------------------------------ şehir ve kasabalar
def akcapinar():
    p = Plan("akcapinar", "Akçapınar", 98, "Surun içinde dört mahalle vardır: kuzeyde Taht avlusu, doğuda çarşı, güneyde zanaat, batıda konutlar. Çarşı, han, banka, yargı evi ve lonca konaklarına yürüyerek girilir.")
    p.outer = 86.5
    p.area("ground", 0, 0, 88)
    p.ring(88, [(0, 9), (62, 7), (180, 7), (268, 7)])
    p.area("plaza", 0, 0, 17, None, "Ulu Meydan")
    p.street(8, (17, 0), (94, 0)); p.street(7, (0, 17), (12, 48), (41, 78)); p.street(7, (-17, 0), (-92, 0)); p.street(7, (0, -17), (-3, -92))
    # Taht avlusunun köşesi dışında iki halka sokak ve aralarındaki kısa bağlar.
    p.street(5, *[at(a, 60) for a in range(270, 541, 15)])
    p.street(4, *[at(a, 74.5) for a in range(270, 631, 12)])
    for a in (315, 32, 95, 148):
        p.street(4, at(a, 60), at(a, 74.5))
    # Taht avlusu
    p.room(-32, -36, 30, 24, "e", "Taht Avlusu", h=6, floor="court", gap=5)
    p.room(-37, -36, 14, 14, "e", "Taht Salonu")
    p.mark("npc", -36, -36, "Tahtın temsilcisi")
    p.mark("guard", -22, -36, "Kutsal muhafız")
    # Çarşı
    p.room(33, -17, 30, 17, "sw", "Kapalı Çarşı", gap=5, h=5)
    for i in range(5):
        p.box("stall", 23 + i * 5, -22.5, 3, 1.6); p.box("stall", 26.5 + i * 4.4, -12, 2.2, 1.4) if i in (0, 3, 4) else None
    p.mark("trade", 33, -17, "Tüccar Orhun ve pazar terminali")
    p.room(29, 13, 15, 10, "n", "Banka", h=5); p.box("counter", 29, 14, 8, 1, 0, 1.2); p.mark("bank", 29, 11, "Banka")
    p.room(-28, 15, 20, 14, "ne", "Akça Han", h=5); p.box("counter", -34, 15, 1, 6, 0, 1.2)
    for x, z in ((-29, 12), (-24, 17), (-29, 18)):
        p.box("counter", x, z, 1.8, 1.8, 0, .9)
    p.mark("npc", -31.5, 15, "Hancı: söylenti ve oda")
    p.room(17, -38, 13, 11, "s", "Yargı Evi", h=5); p.mark("law", 17, -38, "Yargıç ve nezarethane")
    # Zanaat
    p.area("court", -20, 36, 26, 16, "Zanaat Avlusu")
    for k, x, n in (("forge", -28, "Ocak"), ("bench", -21, "Tezgâh"), ("cauldron", -14, "Kazan")):
        p.station(k, x, 30.5, n, 2.2, 1.4)
    p.box("shed", -20, 42.5, 16, 2, 0, 3)
    for i, (x, z) in enumerate(((33, -37), (35, 32), (-47, 14))):
        p.room(x, z, 12, 10, "n" if z > 20 else "s", "Kiralık konak", h=4.6); p.mark("guild", x, z, "Kiralık lonca konağı")
    p.station("board", -9, 10.5, "Görev panosu", 3, .5, 180); p.station("gate", 0, -13, "Öz kapısı", 2.4, .6); p.station("guard", 10, 10, "Muhafız", 2, 1, 180); p.station("registry", 11, -9, "Lonca kâtibi", 2, 1)
    p.box("station", 0, 0, 1, 1, 30, 2.6); p.mark("bind", 0, 2.4, "Ruh taşı")
    p.mark("entry", 92, 0, "Dörtyol Kapısı"); p.mark("exit", *at(62, 92), "Çay Kapısı"); p.mark("exit", -92, 0, "Değirmen Kapısı"); p.mark("exit", *at(268, 92), "Dağ Kapısı")
    p.mark("stable", 67.4, 7.6, "Ahır (kapı içi)"); p.keep.append((67.4, 10, 5)); p.box("shed", 67.4, 11, 8, 3.4, 0, 3)
    p.keep.append((0, 0, 20))
    p.fill(7)
    return p


def kulkapi():
    p = Plan("kulkapi", "Külkapı", 66, "Vadinin tabanındaki taş kasaba. Üstü örtülü Demirciler Çarşısı boydan boya yürünür; ocak seslerini duyarak bulursun.")
    p.outer = 56
    p.area("ground", 0, 0, 58)
    p.ring(58, [(200, 7), (330, 7), (75, 7)], h=4.4)
    p.area("plaza", -4, 2, 12, None, "Meclis Meydanı")
    p.street(6, (-14, -2), (-56, -20)); p.street(6, (4, -6), (52, -30)); p.street(6, (0, 13), (15, 57)); p.street(4.5, *[at(a, 42) for a in range(0, 361, 20)])
    p.room(22, 6, 30, 11, "ew", "Demirciler Çarşısı", gap=5, h=5)
    for i, n in enumerate(("Ocak", "Örs", "Tezgâh")):
        p.station("forge" if i < 2 else "bench", 14 + i * 8, 2.4, n, 2.2, 1.2)
    for i in range(4):
        p.box("stall", 12 + i * 6.4, 10.2, 3, 1.2)
    p.room(-22, -23, 15, 12, "s", "Yargı Evi", h=4.6); p.mark("law", -22, -23, "Vadi Meclisi")
    p.room(-25, 13, 14, 11, "e", "Kül Ocağı (han)", h=4.6); p.box("counter", -29.5, 13, 1, 5, 0, 1.2); p.mark("npc", -26, 13, "Hancı")
    p.station("trade", -4, -8.5, "Tüccar Mera", 3, 1.2); p.station("terminal", 5, -3, "Pazar terminali", 1.2, .8, -90); p.station("board", -12.5, 7, "Görev panosu", 2.6, .5, 120)
    p.station("gate", -13, -6, "Öz kapısı", 2.2, .6, 60); p.station("cauldron", -5, 13.5, "Kazan", 1.4, 1.4, 180); p.station("registry", 3, 11, "Lonca kâtibi", 1.8, .9, 200)
    p.box("station", -4, 2, 1, 1, 30, 2.6); p.mark("bind", -4, 4.4, "Ruh taşı"); p.mark("guard", 9, -9, "Muhafız")
    p.keep.append((-4, 2, 14)); p.mark("stable", 43, -19.5, "Ahır"); p.box("shed", 45.5, -15, 7, 3, 30, 3)
    p.mark("entry", *at(200, 62), "Akçapınar Kapısı"); p.mark("exit", *at(330, 62), "Bozkır Kapısı"); p.mark("exit", *at(75, 62), "Vadi Kapısı")
    p.fill(11)
    return p


def tozluhan():
    p = Plan("tozluhan", "Tozluhan", 76, "Kent, ortasındaki kervansarayın çevresinde büyümüştür. Araba, kapıdan avluya kadar girer; çevresinde hayvan pazarı, Divan otağı ve depo sırası vardır.")
    p.outer = 65
    p.area("ground", 0, 0, 68)
    p.ring(68, [(180, 9), (355, 9), (95, 8)], h=3.8, t=1.6)
    # Kervansaray: dört kanat, geniş avlu
    p.area("court", 0, 0, 34, 28, "Kervansaray Avlusu")
    p.room(0, -20, 46, 10, "s", "Büyük Han", h=6, gap=5)
    p.box("counter", 14, -20, 1, 6, 0, 1.2); p.mark("npc", 8, -20, "Hancı ve kervanbaşı")
    for z in (-10, -1.5, 7, 14.5):
        p.room(-21, z, 8, 7, "e", "", h=4); p.room(21, z, 8, 7, "w", "", h=4) if z != -1.5 else None
    p.mark("bank", -21, 7, "Kiralık depo"); p.mark("npc", -21, -1.5, "Yolcu odası"); p.mark("guild", 21, -10, "Kiralık lonca odası")
    for s in (-1, 1):
        p.box("wall", s * 14.5, 19, 16, 1.2, 0, 4.4)
    p.street(9, (0, 20), (0, 40), (-6, 66)); p.street(8, (-66, 0), (-46, 4), (-32, 28), (0, 40)); p.street(8, (66, -5), (44, 2), (34, 28), (0, 40)); p.street(5, (-46, 4), (-42, -26), (-14, -44), (20, -44), (42, -26), (44, 2))
    p.area("plaza", 20, 50, 9, None, "Hayvan Pazarı")
    for x, z in ((13.5, 54), (18, 57), (23, 57), (27, 53)):
        p.box("stall", x, z, 3.4, 2.4, (20 - x) * 9, 1.2)
    p.area("court", -22, 47, 13, 12, "Divan Otağı"); p.box("tent", -22, 44.5, 10, 6, 0, 4); p.mark("law", -22, 49, "Bozkır Divanı")
    p.station("trade", 7, 5, "Tüccar Sefa", 3, 1.2, 180); p.station("terminal", 10, -8, "Pazar terminali", 1.2, .8); p.station("forge", -13, -8, "Ocak", 2, 1.3); p.station("bench", -7, -10, "Tezgâh"); p.station("cauldron", -13, 6, "Kazan", 1.4, 1.4)
    p.station("board", 9, 14.5, "Görev panosu", 2.6, .5, 180); p.station("gate", 14.5, 1, "Öz kapısı", 2.2, .6, -90); p.station("registry", -9, 14.5, "Lonca kâtibi", 1.8, .9, 180)
    p.box("station", 0, 0, 1, 1, 30, 2.6); p.mark("bind", 0, 2.4, "Ruh taşı"); p.mark("guard", 4, 24, "Muhafız"); p.mark("stable", 20, 50, "Ahır")
    p.mark("entry", -71, 0, "Dörtyol Kapısı"); p.mark("exit", 71, -6, "Tuz Kapısı"); p.mark("exit", -6, 71, "Vadi Kapısı")
    p.keep.append((0, 0, 24))
    p.fill(23, sizes=((8, 7), (7, 7), (10, 7), (6, 6)))
    return p


def kizilkum():
    p = Plan("kizilkum", "Kızılkum", 56, "Kumun yarı yarıya yuttuğu son kasaba. Gölgelik sokak kapıdan kuyuya iner; kuzeybatısı kum altında kalmış, terk edilmiştir.")
    p.outer = 45
    p.area("ground", 0, 0, 48)
    p.ring(48, [(215, 7), (40, 6)], t=1.4, h=3.4)
    p.street(8, *[at(a, r) for a, r in ((215, 50), (212, 34), (222, 16))]); p.street(6, (9, 8), (22, 18), at(40, 50)); p.street(4.5, (12, -4), (30, -10), (34, -26)); p.street(4.5, (-4, 12), (-8, 38)); p.street(4.5, (-20, -14), (-34, 6), (-28, 26))
    for x, z, q in ((-26, -30, 12), (-36, -14, 9), (-12, -38, 9)):
        p.area("sand", x, z, q)
    for x, z, w, a in ((-28, -31, 7, 20), (-24, -26, 5, 110), (-37, -15, 6, 60), (-13, -39, 6, -10)):
        p.box("wall", x, z, w, .6, a, 1.6)
    p.area("plaza", 0, 0, 12, None, "Kuyu Meydanı"); p.box("station", 0, 0, 2, 2, 20, 1); p.mark("npc", 0, 3, "Kuyu ve sucu")
    p.room(4, -24, 16, 12, "s", "Gölge Han", h=4.4); p.box("counter", 4, -27.5, 6, 1, 0, 1.2); p.mark("npc", 4, -24, "Hancı")
    p.station("trade", 9, 6, "Uzak yol tüccarı", 3, 1.2, 230); p.station("terminal", 9, -5.5, "Pazar terminali", 1.2, .8, -60); p.station("forge", -9, 5, "Ocak", 2, 1.3, 120); p.station("board", -4, 10, "Görev panosu", 2.4, .5, 160)
    p.station("gate", -7, -10, "Öz kapısı", 2.2, .6, 30); p.box("station", 4, 2, 1, 1, 30, 2.6); p.mark("bind", 6, 1, "Ruh taşı"); p.mark("guard", 2, -10, "Muhafız"); p.mark("bank", 11, 0, "Kiralık depo")
    p.box("shed", 22, 34, 7, 3, -30, 3); p.mark("stable", 25, 29, "Ahır"); p.keep.append((28, 30, 6)); p.keep.append((0, 0, 14))
    p.mark("entry", *at(215, 52), "Yelköy Kapısı"); p.mark("exit", *at(40, 52), "Vaha Kapısı")
    p.fill(31, sizes=((7, 7), (6, 6), (8, 6)))
    return p


# ------------------------------------------------------------------ köyler ve ortak alanlar
def degirmenli():
    p = Plan("degirmenli", "Değirmenli (köy örneği)", 36, "Köy; kuyu, ruh taşı, bir iş yeri ve üç dört sakindir. Terminali, bankası ve lonca kâtibi yoktur: alışveriş için kasabaya gidilir.")
    p.outer = 32
    p.area("ground", 0, 0, 60); p.area("water", -34, 0, 14, 90)
    p.street(5, (34, 14), (10, 6), (0, 0), (-8, -12), (-14, -30)); p.street(4, (0, 0), (-10, 12), (-14, 28)); p.street(3.5, (10, 6), (16, -12), (12, -28))
    p.area("field", 20, 25, 18, 9, "Arpa"); p.area("field", 24, -21, 9, 14, "Arpa")
    p.room(-22, 3, 9, 10, "e", "Değirmen", h=5); p.mark("npc", -22, 3, "Değirmenci"); p.box("shed", -27.6, 3, 1.4, 5, 0, 4)
    p.station("bench", 6, -4, "Tezgâh", rot=-60); p.box("station", 3, 4, 1.6, 1.6, 10, 1); p.mark("npc", 1, 7, "Kuyu ve muhtar"); p.box("station", -4, -1, 1, 1, 30, 2.6); p.mark("bind", -4, 1.4, "Ruh taşı")
    p.mark("entry", 34, 14, "Akçapınar yolu"); p.keep.append((0, 1, 8))
    p.fill(3, limit=8)
    return p


def kamisli():
    p = Plan("kamisli", "Kamışlı (kazıklı köy)", 34, "Evler 60 cm yüksek iskelelerdedir, aralarında tahta köprü vardır. Suya inen yavaşlar; bataklık yürüyeni yavaşlamaz.")
    p.outer = 31
    p.area("water", 0, 0, 33); 
    p.area("deck", 0, 0, 9); p.street(3.4, (33, 4), (9, 0), (-9, 0), (-28, -8)); p.street(3.2, (0, -9), (4, -28)); p.street(3.2, (0, 9), (-8, 28))
    p.station("bench", 5, -4, "Balık tezgâhı", rot=-40); p.box("station", 0, 0, 1, 1, 30, 2.6); p.mark("bind", 0, 2.4, "Ruh taşı"); p.mark("stable", -25, -7, "Bataklık yürüyeni"); p.mark("npc", -4, 5, "Sazcı")
    p.mark("entry", 33, 4, "Değirmenli yolu"); p.keep += [(0, 0, 9), (-26, -8, 4)]
    p.fill(5, sizes=((6, 5), (5, 5)), kind="hut", limit=9)
    return p


def obali():
    p = Plan("obali", "Obalı Yurdu (göçer oba)", 36, "On bir keçe çadır, ortada ulu ateş. Oba kışın Külkapı yakınına, yazın bu düzlüğe göçer; iki yer de haritada sabittir.")
    p.area("ground", 0, 0, 36); p.area("plaza", 0, 0, 8, None, "Ulu Ateş")
    p.box("station", 0, 0, 1.6, 1.6, 0, .6); p.mark("npc", 3, 3, "Oba beyi"); p.mark("trade", -5, 4, "Post ve keçe")
    for i in range(11):
        x, z = at(20 + i * 32, 18 if i % 2 else 26)
        p.box("tent", x, z, 6, 6, i * 32, 3)
    p.box("station", 6, -6, 1, 1, 30, 2.6); p.mark("bind", 6, -3.6, "Ruh taşı"); p.box("shed", -12, 29.5, 8, 2, 20, 2); p.mark("stable", -8, 26, "Keçi ve at ağılı"); p.mark("entry", 33, 2, "Külkapı yolu")
    return p


def dortyol():
    p = Plan("dortyol", "Dörtyol Hanı", 38, "Dört dilimden gelenin uğradığı yer. Tüccar, rehber, ahır, pano ve söylenti burada; banka ve lonca kâtibi yoktur. Muhafızı azdır, siyahın eşiğine beş dakika bile değildir.")
    p.area("ground", 0, 0, 34); p.area("court", -2, 3, 34, 26, "Han Avlusu")
    p.ring(33, [(180, 8), (325, 7), (80, 7)], kind="palisade", t=.5, h=2.6, seg=6)
    p.room(-2, -16.5, 34, 13, "s", "Han", h=6.4, gap=5); p.box("counter", 8, -18, 1, 7, 0, 1.2); p.mark("npc", 3, -17, "Hancı: söylenti")
    for x in (-15, -9, -3):
        p.box("counter", x, -18, 2, 2, 0, .9)
    p.mark("npc", -12, -14, "Paralı asker masası")
    p.box("shed", 21, 5, 5, 14, 0, 3.4); p.mark("stable", 16.5, 5, "Ahır")
    p.station("trade", -14, 6, "Tüccar", 3, 1.2, 90); p.station("guide", -14, -3, "Rehber", 1.2, .6, 90); p.station("board", -6, 14.5, "Görev panosu", 3, .5, 180); p.station("cauldron", 7, 13, "Ortak ocak", 1.6, 1.6, 180); p.station("repair", 9, -4, "Onarım örsü", 1.8, 1)
    p.box("station", -2, 4, 1, 1, 30, 2.6); p.mark("bind", -2, 6.4, "Ruh taşı")
    p.mark("entry", -37, 0, "Akçapınar yolu"); p.mark("exit", *at(325, 37), "Dehliz ve kül yolu"); p.mark("exit", *at(80, 37), "Külkapı yolu")
    return p


def sifa():
    p = Plan("sifa", "Şifa Avlusu", 30, "Şifacıların revaklı avlusu. Silah çekenle kimse konuşmaz; iksir tarifi, bitki bahçesi ve yaralı yatakları buradadır.")
    p.area("ground", 0, 0, 28); p.area("court", 0, 0, 26, 22, "Revaklı Avlu")
    p.room(0, -16, 26, 9, "s", "Hastane", h=4.6, gap=4)
    for i in range(5):
        p.box("bed", -9.5 + i * 4.7, -18, 1.2, 2.2, 0, .7)
    p.mark("npc", 0, -14, "Başşifacı")
    for i in range(6):
        p.box("pillar", -12.5, -9 + i * 3.8, .8, .8, 0, 3.6); p.box("pillar", 12.5, -9 + i * 3.8, .8, .8, 0, 3.6)
    p.area("field", 0, 6, 14, 6, "Şifa bahçesi"); p.station("cauldron", -7, -6, "Kazan", 1.5, 1.5); p.station("cauldron", 7, -6, "Kazan", 1.5, 1.5)
    p.box("station", 0, 0, 1, 1, 30, 2.6); p.mark("bind", 0, 2.2, "Ruh taşı"); p.mark("entry", 0, 26, "Akçapınar yolu")
    return p


def avcilar():
    p = Plan("avcilar", "Avcılar Ocağı", 28, "Uzun ateşli avcı konağı. Post alınır satılır, av haberi ve iz sürme ustası buradadır; dağda ısınılan en güvenilir çatıdır.")
    p.area("ground", 0, 0, 25)
    p.ring(24, [(100, 7), (250, 5)], kind="palisade", t=.5, h=2.8, seg=6)
    p.room(-1, -5, 30, 11, "se", "Uzun Konak", h=5.4, gap=3); p.box("station", -5, -5, 8, 1.4, 0, .6); p.mark("npc", 5, -5, "Ocakbaşı: av haberi"); p.mark("npc", -12, -6, "İz sürme ustası")
    p.station("trade", -9, 6, "Postçu", 3, 1.2); p.station("bench", 8, 6, "Deri tezgâhı"); p.box("station", 0, 10, 1, 1, 30, 2.6); p.mark("bind", 0, 12.4, "Ruh taşı")
    p.mark("entry", *at(100, 27), "Karakol yolu"); p.mark("exit", *at(250, 27), "Dağ yolu")
    return p


def demirkapi():
    p = Plan("demirkapi", "Demirkapı", 32, "İki uçurumun arasını kapatan kapı kalesi. Karakolu tutan geçidi görür; geçişi kimse yasaklayamaz, yandaki keçi yolu hep açıktır.")
    p.area("ground", 0, 0, 64, 64)
    for s in (-1, 1):
        for i, w in enumerate((13, 9, 8, 8, 9, 13)):
            p.box("rock", s * (23 + (13 - w) / 2 + (2.5 if s > 0 else 0)), -25 + i * 10, w, 10.4, 0, 14)
    for s in (-1, 1):
        p.box("rock", s * 31, 0, 5, 66, 0, 14)
    for z in (-14, 14):
        for s in (-1, 1):
            p.box("wall", s * 10.2, z, 12.6, 2.4, 0, 6)
    p.box("wall", 17.3, 0, 1.6, 30.4, 0, 6); p.mark("exit", 21, -4, "Keçi yolu (kaleyi dolanır)")
    p.box("wall", -17.3, 0, 1.6, 30.4, 0, 6)
    p.room(-10, -4, 10, 9, "e", "Koğuş", h=4); p.mark("bank", -10, -4, "Karakol deposu"); p.station("repair", 10, -10, "Örs ve ocak"); p.box("station", 9, 6, 1, 1, 30, 2.6); p.mark("bind", 9, 8.4, "Ruh taşı"); p.mark("npc", -4, 9, "Kapı beyi")
    p.mark("entry", 0, 29, "Donuk Karakol yolu"); p.mark("exit", 0, -29, "Kuzey geçidi")
    return p


# ------------------------------------------------------------------ zindan, mağara, kale (harf ızgarası)
def grid(key, title, text, art, cell=3.0, wall="wall", names=None, h=4.4):
    rows = [r for r in art.strip("\n").split("\n")]
    p = Plan(key, title, max(len(rows), max(map(len, rows))) * cell / 2 + 2, text)
    p.grid(art, cell, wall, h)
    for m in p.d["marks"]:
        for (kind, n), label in (names or {}).items():
            same = [k for k in p.d["marks"] if k["kind"] == kind]
            if m["kind"] == kind and n < len(same) and same[n] is m:
                m["label"] = label
    return p


BATIK = """
#####################
#.....#.......#.....#
#.c.p.#..p.p..#.p.t.#
#.....#...b...#.....#
#..#..#..p.p..#..#..#
#..#.....~~~.....#..#
#..####..~~~..####..#
#.....#..~~~..#.....#
###.###..~~~..###.###
#.......p~~~p.......#
#.~~~c...~~~...c~~~.#
#.~~~...p~~~p...~~~.#
###.###..~~~..###.###
#.....#..~~~..#.....#
#.c.r.#.......#.w.c.#
#.....###...###.....#
#.....#.......#.....#
####.##.......##.####
#......#.....#......#
#.........c.........#
#########.E.#########
"""
KACAKCI = """
################
######...#######
###.....c..#####
##..k.....######
##.......#######
####..##########
####...#########
#####...########
######...c..####
#####........###
####..c.......##
####......##..##
######.#####...#
######.######..#
#####..#######.X
#####..#########
#####E##########
"""
MADEN = """
####################
#oo...#####...o#####
#o.c......#.c..#####
#....##...#....#####
###.####.###.#######
###.####.....#######
#......#####.####.o#
#.oo.c.#...#.###..o#
#......#.t.#......c#
####.###...#.###...#
####.#####.#.#######
#......w......######
#.r....#.###.....###
#......#.####..c.###
####.###.####....o.#
####.....#########.X
####.#############.#
####E###############
"""
KARATAS = """
###################################
#.....#......#.......#......#.....#
#.....#......#...b...#......#..t..#
#.c...#..c...#..p.p..#...c..#.....#
#............#.......#............#
#.....#......###...###......#.....#
###.#####..#...........#..#####.###
#...#...#..#..p.....p..#..#...#...#
#...#...#..#...........#..#.c.#...#
#.......#.................#.......#
#...#...#..#..p.....p..#..#...#...#
###.#####..#...........#..#####.###
#..........#####.#######..........#
#.c........#...#.#...#.........c..#
#....###...#.k.#.#...#...###......#
#....#.#...#.....#...#...#.#......#
####.#.#...###.###.###...#.#...####
X......................c..........#
####.#.#...###.###.###...#.#...####
#....#.#...#...#.....#...#.#......#
#....###...#...#.#.r.#...###......#
#..c.......#.c.#.#...#.........c..#
#..........#####.#####............#
###.####.#......p......#.####.#####
#...#..#.#.............#.#..#.....#
#.t.#..#.#..p.......p..#.#..#..c..#
#...#....#......c......#....#.....#
#...#..#.#.............#.#..#.....#
###.####.#####.....#####.####.#####
#.............p...p...............#
#.....###...............###.......#
#.c...###......c........###....c..#
#...............E.................#
##############.....################
"""
DIPSIZ = """
###################################
#.........#...............#.......#
#..p...p..#..p.........p..#..k.t..#
#....b....#......3........#.......#
#..p...p..#..p.........p..###..####
#.........#...............#.......#
####...####...............#..c.c..#
####...####..p.........p..#.......#
####...#######..#####..#######.####
#........######.#####.#######...###
#..c..c..######.#####.#######...###
#.........................c.....###
#..c..c..######.#####.#######...###
#........#####...###...######.#####
###.##########...###...#####...####
###.####...###.w.###.w.###.......##
###.####.r........#........c...c.##
###......................##.......#
###.####...####.......####..p.p...#
###.###########.......####........#
#.......#######..p.p..####...2....#
#..c.c..#######.......####........#
#...............c...c......p.p....#
#..c.c..#######.......####........#
#.......#######.......#############
###############..p.p..#############
###############.......#############
################.....##############
################..E..##############
"""
HARAMI = """
   ##############X#####    
  ##...........##....###   
 ##...c........##..k..##   
 #......####.......c...##  
##......#..#...........c.# 
#...c...#..#....p.p......# 
#.......##.#.............# 
#..............#######...##
#...#####......#.....#....#
#...#...#..c...#..b..#..c.#
#...#.r.#......#.....#....#
##..#...#......##..###....#
 #..##.##.................#
 ##....................c.##
  #...c......##..##......# 
  ##.........#....#.....## 
   ###.......#....#...###  
     #####......######     
         ##p..p##          
          ##..##           
            E              
"""


def dungeons():
    return [
        grid("batik_tapinak", "Batık Tapınak", "Açık zindan. Ortadaki su yolu bossa en kısa yoldur ama suda yavaşlarsın; yan kanatlar kuru ve doludur. Batı kanadındaki odada soluklanılır.", BATIK, 3, "wall", {("boss", 0): "Mahzen bekçisi", ("lever", 0): "Suyu alçaltan kapak"}),
        grid("karatas", "Karataş", "Siyahın yıkık başkenti: açık zindan ve şehir savaşı alanı. İki girişi, dört ayrı mahallesi, ortasında saray yolu vardır. Bir kanattaki kavga öteki kanattan duyulur.", KARATAS, 4, "wall", {("boss", 0): "Karataş Naibi", ("cache", 0): "Hazine odası"}),
        grid("eski_maden", "Eski Maden", "Yürüyerek girilen maden. Dolambaçlı batı galerisi zengindir, doğu galerisi öteki çıkışa gider. Çökük, içeriden mekanizmayla açılır.", MADEN, 3.4, "rock", {("lever", 0): "Çöküğü açan palanga"}),
        grid("kacakci", "Kaçakçı İni", "İlk mağara: tek dönemeç, iki salon, bir arka çıkış. Peşindeki de girebilir; içeride köşeye sıkışmamak için arka çıkışı önceden öğren.", KACAKCI, 3, "rock", {("cache", 0): "Kaçak malı"}),
        grid("harami_kalesi", "Harami Kalesi", "Düşman kampının büyüğü. Güneydeki ana kapı dar bir geçittir; kuzeydeki gedik dar ve bekçisizdir. Reis, ortadaki kapalı konaktadır.", HARAMI, 3.4, "palisade", {("boss", 0): "Harami reisi", ("cache", 0): "Yağma deposu"}, 3.4),
        grid("dipsiz_kale", "Dipsiz Kale", "Raid alanı, 10 kişiye kadar. Üç bosslu; batı ve doğu kanadı istenen sırayla geçilir. İki kanattaki mekanizma birlikte tutulunca son salonun kapısı açılır. Ganimet havuzu kişi sayısıyla büyümez.", DIPSIZ, 3, "wall", {("boss", 0): "Mahzen Gözü", ("boss", 1): "Kale Beyi (son)", ("boss", 2): "Demir Nöbetçi", ("cache", 0): "Kale hazinesi"}),
    ]


# ------------------------------------------------------------------ boss alanları
def bosses():
    out = []
    p = Plan("tas_boga", "Taş Boğa Düzü", 34, "Boğa düz çizgide hücum eder; sütunun arkasına çeken onu sersemletir. Kırılan sütun geri gelmez, süren dövüşte siper azalır.")
    p.area("ground", 0, 0, 31); p.area("arena", 0, 0, 25)
    for i in range(9):
        x, z = at(i * 40 + 10, 12 if i % 2 else 20)
        p.box("pillar", x, z, 2.2, 2.2, i * 23, 4)
    for i in range(16):
        if i not in (3, 4, 12):
            p.box("rock", *at(i * 22.5, 30), 8, 4, -i * 22.5 - 90, 3)
    p.mark("boss", 0, 0, "Taş Boğa"); p.mark("entry", *at(79, 32), "Giriş"); p.mark("exit", *at(270, 32), "Kaçış"); out.append(p)

    p = Plan("buz_tahti", "Buz Tahtı", 36, "Donmuş çağlayanın önünde donmuş göl. Ortası açıktır ve soğutur; kenardaki iki ateş çukuru yakılırsa ısıtır ama yerini de belli eder.")
    p.area("ground", 0, 0, 33); p.area("ice", 0, 2, 22)
    for i in range(18):
        a = i * 20
        if a not in (80, 100, 200):
            p.box("rock", *at(a, 31), 11.5, 6, -a - 90, 9)
    p.box("altar", 0, -22, 6, 4, 0, 2.4)
    for x, z in ((-13, -8), (13, -8), (-10, 14), (10, 14)):
        p.box("pillar", x, z, 2.4, 2.4, 25, 4.4)
    p.mark("boss", 0, -14, "Kırağı Anası"); p.mark("fire", -20, 8, "Ateş çukuru"); p.mark("fire", 20, 8, "Ateş çukuru"); p.mark("entry", 0, 33, "Giriş"); p.mark("exit", *at(200, 33), "Keçi yolu"); out.append(p)

    p = Plan("uyuyan_ocak", "Uyuyan Ocak", 60, "Dünyanın en güçlü bossu, kraterde ve herkese açık. Yansıttığı Outer Domain 45 metrede başlar: gök kararır, pusula şaşar. İki giriş rakip grupları karşı karşıya getirir; lavın çevresindeki sütunlar ve kayalar siperdir.")
    p.area("ground", 0, 0, 56); p.area("domain", 0, 0, 45); p.area("lava", 0, -8, 17)
    for i in range(24):
        a = i * 15
        if a not in (60, 75, 210, 225):
            p.box("rock", *at(a, 53), 14.5, 8, -a - 90, 10)
    for i in range(7):
        p.box("pillar", *at(i * 51 + 8, 27), 3, 3, i * 31, 5)
    for x, z in ((-34, 6), (33, -10), (4, 38), (-8, -40)):
        p.box("rock", x, z, 7, 4, x, 3)
    p.mark("boss", 0, 8, "Uyuyan Ocak"); p.mark("entry", *at(67, 55), "Kara Sütun yolu"); p.mark("exit", *at(217, 55), "Kül Eşiği yolu"); p.mark("rest", 24, 34, "Siper ve soluk yeri"); out.append(p)

    p = Plan("kok_ana", "Kök Ana'nın Koyağı", 31, "Yeşilin tek bossu; tek oyuncunun ilk büyük dövüşü. Kökler sırayla kabarır, hangisinin vuracağı önceden görünür. Her yöne kaçılabilir.")
    p.area("ground", 0, 0, 28); p.area("arena", 0, 0, 20)
    p.box("tree", 0, -13, 6, 6, 20, 9)
    for i in range(10):
        p.box("rock", *at(i * 36 + 12, 25), 7, 2.4, -i * 36 - 90, 2)
    for x, z in ((-9, 4), (9, 4), (0, 13)):
        p.box("rock", x, z, 4, 1.4, x * 5, 1.4)
    p.mark("boss", 0, -4, "Kök Ana"); p.mark("entry", *at(102, 28), "Giriş"); out.append(p)
    return out


# ------------------------------------------------------------------ Inner Domain ve ev içleri
def domains():
    out = []
    base = [("vault", -5.2, -4.6, "Kişisel depo", 1.6, 1), ("bench", -1.2, -5.8, "Tezgâh", 1.8, .9), ("cauldron", 2.8, -5.4, "Kazan", 1, 1), ("forge", 6, -2.6, "Ocak", 1.5, 1), ("garden", -6, 1.4, "Ekim yatağı", 3.4, 1.4)]
    texts = [("domain_1", "Inner Domain: Kıvılcım", 8, "İlk giriş. Bugünkü 16 × 16 m oda: depo, tezgâh, kazan, ocak, ekim yatağı. Çevresi boşluktur."),
             ("domain_2", "Inner Domain: Avlu", 12, "Genel seviye 20. Aynı iş yerleri aralanır, çevresinde 24 × 24 m avlu: Anı Duvarı ve konuk çemberi eklenir."),
             ("domain_3", "Inner Domain: Saray", 16, "Genel seviye 40. 32 × 32 m: revak, seyir terası ve özün heykeli. Büyüyen yalnızca yer ve görünüştür; depo, yatak ve üretim hızı aynı kalır.")]
    for n, (key, title, half, text) in enumerate(texts):
        p = Plan(key, title, half + 2, text)
        p.area("void", 0, 0, half * 2 + 4, half * 2 + 4); p.area("domain_floor", 0, 0, half * 2, half * 2)
        for kind, x, z, label, w, d in base:
            x, z = x * (1, 1.35, 1.7)[n], z * (1, 1.35, 1.7)[n]
            p.box("station", x, z, w, d, 0, 1.4); p.mark(kind, x + (2.4 if kind == "garden" else 0), z + (0 if kind == "garden" else 1.4), label)
        p.mark("entry", 0, half - 1.6, "Eşik")
        if n >= 1:
            p.box("wall", 0, -half + .5, 14, .6, 0, 3); p.mark("memory", 0, -half + 2.2, "Anı Duvarı: ilk keşifler")
            p.area("plaza", 8, 6, 3, None, "Konuk çemberi"); p.mark("npc", 8, 6, "Davetliler")
        if n == 2:
            for i in range(7):
                for s in (-1, 1):
                    p.box("pillar", s * 12.5, -12 + i * 4, .8, .8, 0, 3.6)
            p.box("altar", -8, 8, 2, 2, 45, 3); p.mark("memory", -8, 10.4, "Özün heykeli"); p.area("deck", 0, 11, 9, 5, "Seyir terası")
        out.append(p)
    p = Plan("ev_icleri", "Girilebilen yapı tipleri", 17, "Dört tip yeter: ev, dükkân, han, konak. Hepsi 3 m ızgaraya oturur; kapı en az 2,6 m, iç geçiş en az 2 m. Oyuncu girince dam ve kameraya bakan duvar saydamlaşır.")
    p.area("ground", 0, 0, 34, 34)
    p.room(-10, -10, 9, 7, "s", "Ev", gap=2.6); p.box("bed", -13, -11.6, 1.2, 2.2, 0, .7); p.box("counter", -8, -11.8, 2, 1.2, 0, .9); p.mark("npc", -10, -9, "Sakin")
    p.room(6, -10, 12, 9, "s", "Dükkân", gap=2.6); p.box("counter", 6, -11, 6, 1, 0, 1.2); p.box("shed", 10.8, -10, 1, 5, 0, 2); p.mark("trade", 6, -9, "Tezgâhtar")
    p.room(-8, 7, 15, 12, "ne", "Han", gap=2.6); p.box("counter", -13.6, 7, 1, 6, 0, 1.2); p.mark("npc", -11.8, 7, "Hancı")
    for x, z in ((-8, 4), (-5, 9), (-9, 10)):
        p.box("counter", x, z, 1.8, 1.8, 0, .9)
    p.room(9, 7, 13, 12, "nw", "Lonca konağı", gap=2.6); p.box("wall", 11, 7, 9, .4, 0, 3.6); p.mark("guild", 10, 4, "Toplantı"); p.mark("bank", 10, 10, "Lonca deposu")
    p.mark("entry", 0, 0, "Sokak"); out.append(p)
    return out


def all_plans():
    out = [f() for f in (akcapinar, kulkapi, tozluhan, kizilkum, degirmenli, kamisli, obali, dortyol, sifa, avcilar, demirkapi)]
    out += dungeons() + bosses() + domains()
    seat = {s[0]: (s[4], s[5]) for s in SITES}
    for p in out:
        if p.d["id"] in seat:
            x, z = seat[p.d["id"]]
            p.d["biome"] = min(BIOMES, key=lambda k: min(math.dist((x, z), q) for q in BIOMES[k]))
    return [p.d for p in out]


CELL, BODY = .5, .45


def blocked(plan, body):
    n = int((plan["half"] + 6) * 2 / CELL)
    lo = -(plan["half"] + 6)
    shut = [[False] * n for _ in range(n)]
    for b in plan["boxes"]:
        a = math.radians(b["rot"])
        c, s = math.cos(a), math.sin(a)
        far = math.hypot(b["w"], b["d"]) / 2 + body
        for j in range(max(0, int((b["z"] - far - lo) / CELL)), min(n, int((b["z"] + far - lo) / CELL) + 2)):
            for i in range(max(0, int((b["x"] - far - lo) / CELL)), min(n, int((b["x"] + far - lo) / CELL) + 2)):
                x, z = lo + i * CELL - b["x"], lo + j * CELL - b["z"]
                u, v = x * c - z * s, x * s + z * c
                if math.hypot(max(0, abs(u) - b["w"] / 2), max(0, abs(v) - b["d"] / 2)) < body:
                    shut[j][i] = True
    return shut, n, lo


def reached(plan, body, inside):
    """Girişten yürüyerek varılan kareler. inside: ızgara planlarında yalnızca çizilmiş zeminde yürünür, dışarıdan dolanılmaz."""
    shut, n, lo = blocked(plan, body)
    ok = None
    if inside:
        ok = [[False] * n for _ in range(n)]
        for a in plan["areas"]:
            for j in range(int((a["z"] - a["d"] / 2 - lo) / CELL), int((a["z"] + a["d"] / 2 - lo) / CELL) + 1):
                for i in range(int((a["x"] - a["w"] / 2 - lo) / CELL), int((a["x"] + a["w"] / 2 - lo) / CELL) + 1):
                    ok[j][i] = True
    cell = lambda m: (round((m["z"] - lo) / CELL), round((m["x"] - lo) / CELL))
    start = cell(next(m for m in plan["marks"] if m["kind"] == "entry"))
    seen, todo = {start}, deque([start])
    while todo:
        j, i = todo.popleft()
        for to in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
            if 0 <= to[0] < n and 0 <= to[1] < n and to not in seen and not shut[to[0]][to[1]] and (ok is None or ok[to[0]][to[1]]):
                seen.add(to)
                todo.append(to)
    return seen, cell, shut


def check(plans):
    bad = []
    for p in plans:
        inside = bool(p["areas"]) and all(a["kind"] in ("floor", "water") and a["d"] for a in p["areas"]) and p["id"] not in ("kamisli",)
        seen, cell, shut = reached(p, BODY, inside)
        for m in p["marks"]:
            if cell(m) not in seen:
                bad.append(f"plan {p['title']}: {m['label'] or m['kind']} ({m['x']}, {m['z']}) yürüyerek varılamıyor")
        # Araba (2 m) ahıra ve meydana girebilmeli.
        if p["id"] in ("akcapinar", "kulkapi", "tozluhan", "kizilkum", "dortyol"):
            wide, cell, _ = reached(p, 1.3, False)
            for m in p["marks"]:
                if m["kind"] in ("stable", "exit") and cell(m) not in wide:
                    bad.append(f"plan {p['title']}: araba {m['label']} yerine giremiyor")
        solid = [b for b in p["boxes"] if b["kind"] in ("house", "hut", "station", "stall", "tent", "shed", "bed", "counter", "altar")]
        for i, a in enumerate(solid):
            for b in p["boxes"]:
                if b is not a and (b not in solid or solid.index(b) > i) and crossed(a, b, -.06):
                    bad.append(f"plan {p['title']}: {a['kind']} ({a['x']}, {a['z']}) ile {b['kind']} ({b['x']}, {b['z']}) iç içe")
    return bad
