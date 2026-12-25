"""Önemli alanların ölçülü kat planları. Birim metre, alanın ortası (0, 0), +X doğu, +Z güney.
Şehirlerde yerler elle konur, sonra loosen() bütün planı sabit tohumla eğip büker: sur, sokak ve yapılar düzgün durmaz.
Kapalı mekânlar salon ve geçitlerden oyulur (carve.py)."""
import heapq, math, random
import numpy as np
from carve import curve, far, field, rings, sway, thin
from collections import deque
from sites import SITES

# İş yerleri: planın adı -> (oyundaki tür, en, boy, yükseklik). Ölçüler oyundaki modellerindir.
WORKS = {"forge": ("forge", 1.5, 1, 1.4), "repair": ("forge", 1.5, 1, 1.4), "bench": ("bench", 1.8, .9, 1.35), "cauldron": ("cauldron", 1, 1, 1.3), "trade": ("merchant", 2.4, .9, 1.4),
         "terminal": ("terminal", 1, .6, 2.8), "gate": ("gate", 1.8, .5, 3.2), "board": ("board", 2, .4, 2.2), "law": ("guard", 1.8, .8, 1.2), "registry": ("registry", 1.6, .8, 1.1),
         "guide": ("guide", .9, .5, 1.5), "stable": ("stable", 4, 1.6, 2.8), "bank": ("depot", 1.3, .9, 1.5), "master": ("grandmaster", 1.6, 1, 1.1), "guild": ("lease", 1.6, 1, 1.5)}
# Sakinin mesleği ve yanında çalıştığı iş yeri; hancı ve köylü, mesleği yazılı işaretin yerindedir.
TRADES = {"elder": "board", "trader": "merchant", "smith": "forge", "healer": "cauldron", "hunter": "guide"}
SOLID = {"house", "wall", "palisade", "rock", "pillar", "station", "stall", "tent", "hut", "counter", "tower", "bed", "altar", "tree", "shed", "hearth", "well", "fire", "ruin", "grave", "wagon", "wreck"}


# loosen() tohumları: denetimden geçen ilk tohum (find_seeds bulur). Plan değişince yeniden aranır.
SEEDS = {"akcapinar": 21, "kulkapi": 11, "tozluhan": 9, "kizilkum": 2, "dortyol": 1, "buz_tahti": 2}


class Plan:
    def __init__(self, key, title, half, text):
        self.d = {"id": key, "title": title, "half": half, "text": text, "boxes": [], "marks": [], "streets": [], "areas": [], "shapes": []}
        self.keep = []          # (x, z, yarıçap): ev konmaz
        self.outer = None       # evlerin içinde kaldığı yarıçap
        self.held = []          # (x, z, en, boy): içindekiler tek parça taşınır
        self.loose = None       # (dış çizginin oynaması, kayma m, yapıların dönmesi derece)
        self.ringed = False
        self.wall = []          # bükülmüş surun parçaları
        self.ground = None      # oyulmuş zemin: (eksen, uzaklık alanı)
        self.seed = SEEDS.get(key, 0)

    # --- parçalar
    def box(self, kind, x, z, w, d, rot=0, h=3.4, label=""):
        self.d["boxes"].append({"kind": kind, "x": round(x, 2), "z": round(z, 2), "w": round(w, 2), "d": round(d, 2), "rot": round(rot, 1), "h": h, **({"label": label} if label else {})})

    def mark(self, kind, x, z, label="", reach=True, trade=""):
        """trade: orada çalışan sakinin mesleği (people)."""
        self.d["marks"].append({"kind": kind, "x": round(x, 2), "z": round(z, 2), "label": label, "reach": reach, **({"trade": trade} if trade else {})})

    def area(self, kind, x, z, w, d=None, label=""):
        """d yoksa w yarıçaptır."""
        self.d["areas"].append({"kind": kind, "x": x, "z": z, "w": w, "d": d, "label": label})

    def street(self, width, *points):
        self.d["streets"].append({"w": width, "points": [list(p) for p in points]})

    def room(self, x, z, w, d, doors="s", label="", kind="wall", gap=2.6, t=.5, h=3.6, floor="floor", ring=None, use="house", hearth=None):
        """Girilebilen yapı: dış çizgisi serbest çokgendir, duvarı ve kapısı ondan çıkar. ring verilmezse w x d dikdörtgeni
        çarpıtılır. doors: kapılı yanlar ("ns") ya da kapıların dış çizgideki yerleri [(u, v)]. Oyun damı ve içerisini
        aynı çizgiden kurar (src/core/world/enclosure.gd); floor "floor" değilse üstü açıktır."""
        ring = [tuple(map(float, q)) for q in (ring or self._crooked(x, z, w, d, 0 if floor == "floor" else 1))]
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) < 0:
            ring.reverse()      # iç hep yürüyüşün aynı yanında
        side = {"n": (0, -d / 2), "s": (0, d / 2), "e": (w / 2, 0), "w": (-w / 2, 0)}
        spots = [side[q] for q in doors] if isinstance(doors, str) else doors
        self.area(floor, x, z, w, d, label)
        area = self.d["areas"][-1]
        area["ring"] = ring
        if floor == "floor":
            area["shell"] = {"kind": use, "h": h, "doors": []} | ({"hearth": hearth[:2]} if hearth else {})
            if hearth:      # (u, v, en, boy): içeriyi ısıtan ocak
                self.box("hearth", x + hearth[0], z + hearth[1], hearth[2], hearth[3], 0, .9)
        legs = [(a, b, math.dist(a, b)) for a, b in zip(ring, ring[1:] + ring[:1])]
        starts = [sum(leg[2] for leg in legs[:i]) for i in range(len(legs) + 1)]
        whole, holes = starts[-1], []
        for u, v in spots:
            near = []
            for (a, b, long), from_ in zip(legs, starts):
                k = min(1, max(0, ((u - a[0]) * (b[0] - a[0]) + (v - a[1]) * (b[1] - a[1])) / long ** 2))
                near.append((math.hypot(u - a[0] - k * (b[0] - a[0]), v - a[1] - k * (b[1] - a[1])), from_ + k * long))
            mid = min(near)[1]
            holes += [(mid - gap / 2 + turn, mid + gap / 2 + turn) for turn in (-whole, 0, whole)]
            ends = []
            for s in (mid - gap / 2, mid + gap / 2):
                s %= whole
                i = next(i for i in range(len(legs)) if s <= starts[i + 1])
                a, b, long = legs[i]
                ends.append((a[0] + (b[0] - a[0]) * (s - starts[i]) / long, a[1] + (b[1] - a[1]) * (s - starts[i]) / long))
            (ax, az), (bx, bz) = ends
            if "shell" in area:
                area["shell"]["doors"].append([(ax + bx) / 2, (az + bz) / 2, math.dist(*ends), -math.degrees(math.atan2(bz - az, bx - ax))])
            if self.outer:
                self.keep.append((x + u * 1.35, z + v * 1.35, 3.4))
        for (a, b, long), from_ in zip(legs, starts):
            cuts = sorted((max(0, p - from_), min(long, q - from_)) for p, q in holes if p < from_ + long and q > from_)
            at = 0
            for p, q in cuts + [(long, long)]:
                if p - at > .15:
                    ux, uz = (b[0] - a[0]) / long, (b[1] - a[1]) / long
                    mid, more = (at + p) / 2, t * .4 * ((at == 0) + (p == long)) / 2     # köşede komşu duvara taşar
                    self.box(kind, x + a[0] + ux * mid - uz * t / 2, z + a[1] + uz * mid + ux * t / 2, p - at + more, t, -math.degrees(math.atan2(uz, ux)), h)
                    self.d["boxes"][-1]["of"] = len(self.d["areas"]) - 1
                at = max(at, q)

    def _crooked(self, x, z, w, d, still):
        """Elle örülmüş dikdörtgen: köşeler içeri kaçar, uzun duvarlar hafif kırılır. Taşmaz, çevresindekiyle çakışmaz."""
        rnd = random.Random(f"{self.d['id']} {x} {z}")
        slip = lambda long: 0 if still else rnd.uniform(0, min(.55, long * .045))
        spots = [(sx * (w / 2 - slip(w)), sz * (d / 2 - slip(d))) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        out = []
        for a, b in zip(spots, spots[1:] + spots[:1]):
            out.append(a)
            if math.dist(a, b) > 6 and not still:
                k, deep = rnd.uniform(.3, .7), rnd.uniform(.12, .5)
                px, pz = a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k
                out.append((px - math.copysign(deep, px), pz) if abs(a[0] - b[0]) < abs(a[1] - b[1]) else (px, pz - math.copysign(deep, pz)))
        return out

    def turned(self, x, z, w, d, rot, doors, label="", marks=(), **more):
        """Dönük oda: kendi ekseninde kurulur, sonra yerine çevrilir."""
        box, area = len(self.d["boxes"]), len(self.d["areas"])
        self.room(0, 0, w, d, doors, label, **more)
        c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        turn = lambda u, v: (round(x + u * c + v * s, 2), round(z - u * s + v * c, 2))
        for b in self.d["boxes"][box:] + self.d["areas"][area:]:
            b["x"], b["z"] = turn(b["x"], b["z"])
            b["rot"] = round(b.get("rot", 0) + rot, 1)
        for kind, u, v, name in marks:
            self.mark(kind, *turn(u, v), name)

    def ring(self, r, gates, kind="wall", t=2.2, h=5.0, seg=7):
        """Kapılarında (açı, genişlik) boşluk olan sur."""
        self.ringed = True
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

    def station(self, kind, x, z, label, rot=0):
        """İş yeri; önü rot 0 iken güneye bakar. Oyun yerini ve yönünü kutudan alır."""
        work, w, d, h = WORKS[kind]
        self.box("station", x, z, w, d, rot, h, label)
        self.d["boxes"][-1]["station"] = work
        a = math.radians(rot)
        out = d / 2 + (2.2 if kind == "stable" else 1)       # ahıra araba yanaşır
        self.mark(kind, x + math.sin(a) * out, z + math.cos(a) * out, label)

    def stone(self, x, z):
        """Ruh taşı."""
        self.box("station", x, z, .8, .8, 30, 2.6)
        self.d["boxes"][-1]["station"] = "bind"

    def fill(self, seed, sizes=((7, 6), (8, 6), (6, 5), (9, 7)), kind="house", limit=99, setback=.9):
        """Sokakların iki yanına ev dizer; sığmayanı atlar."""
        self.loosen()
        rnd = random.Random(seed)
        put = 0
        for st in list(self.d["streets"]):
            line = [np.array(q) for q in st["points"]]
            along = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(line, line[1:])])])
            for side in (-1, 1):
                at = 1.0
                while at < along[-1] and put < limit:
                    w, d = rnd.choice(sizes)
                    w, d = w * rnd.uniform(.8, 1.2), d * rnd.uniform(.85, 1.2)
                    i = min(len(line) - 2, int(np.searchsorted(along, min(at + w / 2, along[-1] - .01))) - 1)
                    ux, uz = (line[i + 1] - line[i]) / (along[i + 1] - along[i])
                    ax, az = line[i] + np.array((ux, uz)) * (at + w / 2 - along[i])
                    off = st["w"] / 2 + setback + d / 2 + rnd.random() ** 2 * 2.6
                    one = {"x": ax - uz * side * off, "z": az + ux * side * off, "w": w, "d": d, "rot": -math.degrees(math.atan2(uz, ux)) + rnd.uniform(-9, 9)}
                    if not self._free(one):
                        at += 1.5
                        continue
                    tall = 3.4 + rnd.randint(0, 2) * .9
                    self.box(kind, one["x"], one["z"], w, d, one["rot"], tall)
                    put += 1
                    at += w + rnd.choice((.9, 1.4, 1.4, 3.2))
                    if kind == "house" and rnd.random() < .4:      # L biçimli ev: arkaya ek kanat
                        a = math.radians(one["rot"])
                        ew, ed, slide = w * .5, d * .7, rnd.choice((-1, 1)) * w * .25
                        out = side * (d + ed) / 2
                        wing = dict(one, x=one["x"] + math.cos(a) * slide + math.sin(a) * out, z=one["z"] - math.sin(a) * slide + math.cos(a) * out, w=ew, d=ed)
                        own = self.d["boxes"].pop()
                        fits = self._free(wing)
                        self.d["boxes"].append(own)
                        if fits:
                            self.box(kind, wing["x"], wing["z"], ew, ed, one["rot"], tall - .5)

    def _free(self, one):
        far = math.hypot(one["w"], one["d"]) / 2
        if self.outer and math.hypot(one["x"], one["z"]) + far > self.outer:
            return False
        if self.wall:
            a = math.atan2(one["z"], one["x"])
            rim = float(np.interp(a, [w[0] for w in self.wall], [w[1] for w in self.wall], period=2 * math.pi))
            if math.hypot(one["x"], one["z"]) + far > rim - 1.5:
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
            if crossed(one, {"x": ar["x"], "z": ar["z"], "w": ar["w"] if ar["d"] else ar["w"] * 1.8, "d": ar["d"] or ar["w"] * 1.8, "rot": ar.get("rot", 0)}, .8):
                return False
        return not any(crossed(one, b, 1.2) for b in self.d["boxes"])

    # --- serbest biçim
    def loosen(self):
        """Planı eğip büker. Bir odanın duvarları ve içindekiler birlikte, kasılmadan taşınır; sokak, sur ve kaya çizgiyi izler."""
        if not self.loose:
            return
        swing, drift, turn = self.loose
        self.loose = None
        rnd = random.Random(self.seed * 977 + 5)
        phase = [rnd.random() * 2 * math.pi for _ in range(3)]
        rim = max([math.hypot(b["x"], b["z"]) for b in self.d["boxes"] if b["kind"] in ("wall", "palisade", "rock", "tower", "ruin")] + [self.d["half"] * .8])

        def warp(x, z):
            a, r = math.atan2(z, x), math.hypot(x, z)
            lean = (math.sin(2 * a + phase[0]) + .8 * math.sin(3 * a + phase[1]) + .5 * math.sin(5 * a + phase[2])) / 2.3
            f = 1 + swing * (lean - .75) / 1.4 * min(1, r / rim) ** 1.5
            near = min(1, r / 14)
            return x * f + near * drift * float(sway(x, z, 60, self.seed + 70)), z * f + near * drift * float(sway(x, z, 60, self.seed + 71))

        def tilt(x, z):
            (ax, az), (bx, bz) = warp(x - 1, z), warp(x + 1, z)
            return -math.degrees(math.atan2(bz - az, bx - ax))
        rooms = sorted((i for i, a in enumerate(self.d["areas"]) if a["d"] and a["kind"] in ("floor", "court")), key=lambda i: -self.d["areas"][i]["w"] * self.d["areas"][i]["d"])
        moves = [(*q, *warp(q[0], q[1]), tilt(q[0], q[1]) + rnd.uniform(-turn, turn)) for q in self.held]
        home = {}       # alan -> onu taşıyan hareket
        for i in rooms:
            a = self.d["areas"][i]
            home[i] = next((m for m in moves if abs(a["x"] - m[0]) + a["w"] / 2 <= m[2] / 2 + .3 and abs(a["z"] - m[1]) + a["d"] / 2 <= m[3] / 2 + .3), None)
            if home[i] is None:
                home[i] = (a["x"], a["z"], a["w"], a["d"], *warp(a["x"], a["z"]), tilt(a["x"], a["z"]) + rnd.uniform(-turn, turn))
                moves.append(home[i])

        def carry(x, z, slack=.9, of=None):
            """Yerin taşınmış hâli ve dönüşü; oda içindeyse odayla birlikte."""
            for m in ([home[of]] if of is not None else moves):
                cx, cz, w, d, nx, nz, rot = m
                if of is not None or (abs(x - cx) <= w / 2 + slack and abs(z - cz) <= d / 2 + slack):
                    c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
                    return nx + (x - cx) * c + (z - cz) * s, nz - (x - cx) * s + (z - cz) * c, rot, True
            return *warp(x, z), tilt(x, z), False
        for b in self.d["boxes"]:
            x, z, rot, held = carry(b["x"], b["z"], of=b.get("of"))
            if not held and b["kind"] in ("wall", "palisade", "rock", "ruin") and b["w"] > 3:
                (ux, uz), _ = corners(b)[1]
                p, q = (warp(b["x"] + s * b["w"] / 2 * ux, b["z"] + s * b["w"] / 2 * uz) for s in (-1, 1))
                b.update(x=(p[0] + q[0]) / 2, z=(p[1] + q[1]) / 2, w=math.dist(p, q) + .3, rot=-math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])))
                if b["kind"] == "rock":
                    b.update(w=b["w"] * rnd.uniform(1, 1.12), d=b["d"] * rnd.uniform(.8, 1.35), rot=b["rot"] + rnd.uniform(-9, 9))
            else:
                b.update(x=x, z=z, rot=b["rot"] + rot + (0 if held else rnd.uniform(-turn, turn)))
            b.update({k: round(b[k], 2) for k in ("x", "z", "w", "d")}, rot=round((b["rot"] + 180) % 360 - 180, 1))
        for m in self.d["marks"]:
            x, z, _, _ = carry(m["x"], m["z"])
            m.update(x=round(x, 2), z=round(z, 2))
        for st in self.d["streets"]:
            st["points"] = [[round(v, 2) for v in warp(*q)] for q in curve(st["points"], 5)]
        self.keep = [(*carry(x, z)[:2], r) for x, z, r in self.keep]
        for i, a in enumerate(self.d["areas"]):
            x, z, rot, held = carry(a["x"], a["z"], 0, i if i in home else None)
            if not held:
                w, d = a["w"], a["d"]
                edge = [(math.cos(i * math.pi / 18) * w, math.sin(i * math.pi / 18) * w) for i in range(36)] if not d else \
                    [((-w / 2 + w * t / 6), -d / 2) for t in range(6)] + [(w / 2, -d / 2 + d * t / 6) for t in range(6)] + [(w / 2 - w * t / 6, d / 2) for t in range(6)] + [(-w / 2, d / 2 - d * t / 6) for t in range(6)]
                small, wave = (w * .2, w * .75) if a["kind"] == "ground" else (min(w, d or w) * .09, 14)
                a["points"] = [[round(v, 2) for v in warp(a["x"] + u + small * float(sway(a["x"] + u, a["z"] + v, wave, 5)), a["z"] + v + small * float(sway(a["x"] + u, a["z"] + v, wave, 6)))] for u, v in edge]
                rot = 0
            a.update(x=round(x, 2), z=round(z, 2), rot=round(rot + a.get("rot", 0), 1))
        self.wall = sorted((math.atan2(b["z"], b["x"]), math.hypot(b["x"], b["z"])) for b in self.d["boxes"] if b["kind"] in ("wall", "palisade", "tower") and math.hypot(b["x"], b["z"]) > self.outer * .7) if self.outer and self.ringed else []

    def settle(self):
        """Yapıların dış çizgisi, kapısı ve ocağı plan koordinatına geçer."""
        for a in self.d["areas"]:
            ring = a.pop("ring", None)
            if ring is None:
                continue
            rot = a.get("rot", 0)
            c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
            put = lambda u, v: [round(a["x"] + u * c + v * s, 2), round(a["z"] - u * s + v * c, 2)]
            a["points"] = [put(*q) for q in ring]
            if "shell" in a:
                a["shell"]["doors"] = [{**dict(zip("xz", put(u, v))), "w": round(w, 2), "rot": round((deg + rot + 180) % 360 - 180, 1)} for u, v, w, deg in a["shell"]["doors"]]
                if "hearth" in a["shell"]:
                    a["shell"]["hearth"] = put(*a["shell"]["hearth"])

    def cover(self, h):
        """Oyulmuş yeri damlı mağara yapar: ground.py çevresini yükseltip zeminini kazar, oyun h yüksekliğe dam koyar.
        Ağız, geçidin dış çizgiyi kestiği yerdir."""
        self.d["cave"], self.d["mouths"] = h, []
        ring = max(self.d["floor"], key=len)
        for _, wide, (a, b) in self.mouths:
            way = (b[0] - a[0], b[1] - a[1])
            hits = []
            for p, q in zip(ring, ring[1:] + ring[:1]):
                e = (q[0] - p[0], q[1] - p[1])
                det = way[0] * e[1] - way[1] * e[0]
                if abs(det) < 1e-9:
                    continue
                t = ((p[0] - a[0]) * e[1] - (p[1] - a[1]) * e[0]) / det
                k = ((p[0] - a[0]) * way[1] - (p[1] - a[1]) * way[0]) / det
                if 0 <= k <= 1:
                    hits.append(t)
            t = max(hits)
            self.d["mouths"].append({"x": round(a[0] + way[0] * t, 2), "z": round(a[1] + way[1] * t, 2), "w": round(wide + 3, 2),
                                     "rot": round(math.degrees(math.atan2(way[0], way[1])), 1)})

    def carve(self, shapes, solids=(), water=(), rough=.5, kind="wall", t=1.6, h=4.4, seed=1, tol=.35):
        """Zemini oyar, kenarına duvar ya da kaya dizer."""
        half = self.d["half"]
        mouths = []             # planın kenarına yakın biten geçit dışarı açılır
        for s in shapes:
            if s[0] == "way":
                for a, b in ((s[2][0], s[2][1]), (s[2][-1], s[2][-2])):
                    if max(abs(a[0]), abs(a[1])) > half - 2:
                        k = 9 / math.dist(a, b)
                        mouths.append(("way", s[1], [a, (a[0] + (a[0] - b[0]) * k, a[1] + (a[1] - b[1]) * k)]))
        self.mouths = mouths
        axis, d = field(half, list(shapes) + mouths, solids, rough, seed)
        d[[0, -1]], d[:, [0, -1]] = .5, .5      # alanın dışı kapalı; ağızdaki duvar aşağıda atlanır
        self.ground = (axis, d)
        rnd = random.Random(seed)
        at = lambda x, z: d[min(len(axis) - 1, max(0, round((z - axis[0]) / .5))), min(len(axis) - 1, max(0, round((x - axis[0]) / .5)))]
        self.d["floor"] = []
        for ring in rings(axis, d):
            ring = thin(ring, tol)
            self.d["floor"].append([[round(float(x), 2), round(float(z), 2)] for x, z in ring])
            for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
                long = math.hypot(bx - ax, bz - az)
                if long < .25:
                    continue
                nx, nz = -(bz - az) / long, (bx - ax) / long
                mx, mz = (ax + bx) / 2, (az + bz) / 2
                if at(mx + nx * .8, mz + nz * .8) < at(mx - nx * .8, mz - nz * .8):
                    nx, nz = -nx, -nz
                if max(abs(mx), abs(mz)) > half + 1.6:
                    continue        # açık ağız: giriş ve çıkış
                deep = t * (rnd.uniform(.8, 1.7) if kind == "rock" else 1)
                solid, step = False, deep       # duvar, ardındaki öteki salona taşmaz
                for q in np.arange(.25, deep + .5, .25):
                    deepness = at(mx + nx * q, mz + nz * q)
                    solid = solid or deepness > .3
                    if solid and deepness < 0:
                        step = q
                        break
                deep = max(.7, min(deep, step))
                self.box(kind, mx + nx * deep / 2, mz + nz * deep / 2, long + min(deep, 1) * .7, deep, -math.degrees(math.atan2(bz - az, bx - ax)), h)
        for shape in water:
            wet = np.maximum(field(self.d["half"], [shape], (), rough, seed + 9)[1], d)
            for ring in rings(axis, wet):
                self.d["shapes"].append({"kind": "water", "points": [[round(float(x), 2), round(float(z), 2)] for x, z in thin(ring, tol)]})

    def rubble(self, seed, spots, kind="wall", h=1.8):
        """Yıkık duvar parçaları: (x, z, yayılma, adet)."""
        rnd = random.Random(seed)
        for x, z, spread, count in spots:
            for _ in range(count):
                self.box(kind, x + rnd.uniform(-spread, spread), z + rnd.uniform(-spread, spread), rnd.uniform(2, 5), rnd.uniform(.6, 1.1), rnd.uniform(0, 180), h)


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


def limb(line, wide):
    """Eğri bir kanadın dış çizgisi: ortasından geçen çizgi iki yana açılır."""
    mid = curve(line, 2.6)
    left, right = [], []
    for i, (x, z) in enumerate(mid):
        (ax, az), (bx, bz) = mid[max(0, i - 1)], mid[min(len(mid) - 1, i + 1)]
        long = math.dist((ax, az), (bx, bz)) / (wide / 2)
        left.append((round(x + (bz - az) / long, 2), round(z - (bx - ax) / long, 2)))
        right.append((round(x - (bz - az) / long, 2), round(z + (bx - ax) / long, 2)))
    return left + right[::-1]


def at(deg, r):
    return math.cos(math.radians(deg)) * r, math.sin(math.radians(deg)) * r


# ------------------------------------------------------------------ şehir ve kasabalar
def akcapinar():
    p = Plan("akcapinar", "Akçapınar", 98, "Surun içinde dört mahalle vardır: kuzeyde Taht avlusu, doğuda çarşı, güneyde zanaat, batıda konutlar. Çarşı, han, banka, yargı evi ve lonca konaklarına yürüyerek girilir.")
    p.loose = (.2, 5, 9)
    p.outer = 86.5
    p.area("ground", 0, 0, 88)
    p.ring(88, [(0, 9), (62, 7), (180, 7), (268, 7)])
    p.area("plaza", 0, 0, 17, None, "Ulu Meydan")
    p.street(8, (17, 0), (94, 0)); p.street(7, (0, 17), (12, 48), (41, 78)); p.street(7, (-17, 0), (-92, 0)); p.street(7, (0, -17), (-3, -92))
    # Taht avlusunun köşesi dışında iki kırık halka sokak; aralarını eğri geçitler bağlar.
    p.street(5, *[at(a, 60 + 6 * math.sin(a / 23)) for a in range(268, 541, 15)])
    p.street(4, *[at(a, 75) for a in range(278, 412, 12)]); p.street(3.5, *[at(a, 74 - (a - 440) * .05) for a in range(436, 536, 12)]); p.street(3.5, at(186, 62), at(200, 72), at(216, 70), at(228, 76))
    for a, b in ((312, 322), (30, 24), (92, 101), (150, 146)):
        p.street(3.5, at(a, 58), at(b, 75))
    p.street(3.5, (12, 48), (0, 58), (-6, 73)); p.street(3, (47, 5), (52, 14), (49, 28), at(28, 60))
    # Taht avlusu
    p.room(-32, -36, 30, 24, "e", "Taht Avlusu", h=6, floor="court", gap=5)
    p.room(-37, -36, 14, 14, "e", "Taht Salonu")
    p.box("altar", -40.5, -36, 2, 2.4, 0, 2); p.mark("npc", -36, -36, "Tahtın temsilcisi")
    p.mark("holy", -22, -33, "Kutsal muhafız")
    # Çarşı
    p.room(33, -17, 30, 17, "sw", "Kapalı Çarşı", gap=5, h=5, use="shop")
    for i in range(5):
        p.box("stall", 23 + i * 5, -22.5, 3, 1.6); p.box("stall", 26.5 + i * 4.4, -12, 2.2, 1.4) if i in (3, 4) else None
    p.station("trade", 33, -17.6, "Tüccar Orhun"); p.station("terminal", 24.4, -13.6, "Pazar terminali", 160)
    p.room(29, 13, 15, 10, "n", "Banka", h=5, use="shop"); p.box("counter", 29, 14.6, 8, 1, 0, 1.2); p.station("bank", 33.6, 11.6, "Banka", -90)
    p.room(-28, 15, 20, 14, "ne", "Akça Han", h=5, use="inn", hearth=(-6.4, -5.6, 2.4, 1)); p.box("counter", -34, 15, 1, 6, 0, 1.2)
    for x, z in ((-29, 12), (-24, 17), (-29, 18)):
        p.box("counter", x, z, 1.8, 1.8, 0, .9)
    p.mark("npc", -31.5, 15, "Hancı: söylenti ve oda", trade="innkeeper")
    p.room(17, -38, 13, 11, "s", "Yargı Evi", h=5, use="hall", hearth=(-4.8, -1, 1, 2)); p.station("law", 17, -40.4, "Yargıç ve nezarethane")
    # Zanaat
    p.area("court", -20, 36, 26, 16, "Zanaat Avlusu")
    for k, x, n in (("forge", -28, "Ocak"), ("bench", -21, "Tezgâh"), ("cauldron", -14, "Kazan")):
        p.station(k, x, 30.5, n)
    p.box("shed", -20, 42.5, 16, 2, 0, 3)
    for i, (x, z) in enumerate(((33, -37), (29, 28), (-42, -13))):
        p.room(x, z, 12, 10, "n" if z > 20 else "s", ("Çarşı konağı", "Zanaat konağı", "Batı konağı")[i], h=4.6, use="hall", hearth=(-4.4, 0, 1, 2)); p.station("guild", x + 1, z + (2.6 if z > 20 else -2.6), ("Çarşı konağı", "Zanaat konağı", "Batı konağı")[i], 180 if z > 20 else 0)
    p.station("board", -9, 10.5, "Görev panosu", 180); p.station("gate", 0, -13, "Öz kapısı"); p.mark("guard", 10, 11.5, "Muhafız"); p.station("guide", -11.5, -8.5, "Rehber", 45); p.station("registry", 11, -9, "Lonca kâtibi")
    p.box("well", 7.4, -6, 1.8, 1.8, 15, 1)
    for x, z, rot in ((5.4, 12.8, -157), (12.8, 6, -115), (-13.2, 5.4, 112), (-6.8, -12.4, 29)):
        p.box("stall", x, z, 2.8, 1.5, rot, 1.2)
    p.stone(0, 0); p.mark("bind", 0, 2.4, "Ruh taşı")
    p.mark("entry", 92, 0, "Dörtyol Kapısı"); p.mark("exit", *at(62, 92), "Çay Kapısı"); p.mark("exit", -92, 0, "Değirmen Kapısı"); p.mark("exit", *at(268, 92), "Dağ Kapısı")
    p.station("stable", 67.4, 10.4, "Ahır", 180); p.keep.append((67.4, 8, 6))
    p.mark("guard", 72, -2.4, "Kapı muhafızı"); p.mark("guard", *at(63, 72), "Kapı muhafızı"); p.mark("guard", -73, 1.6, "Kapı muhafızı"); p.mark("guard", *at(268, 74), "Kapı muhafızı")
    p.mark("watch", 60, 10, "Gözcü kulesinin yeri"); p.keep.append((60, 10, 4))
    p.keep.append((0, 0, 20))
    p.fill(7)
    return p


def kulkapi():
    p = Plan("kulkapi", "Külkapı", 66, "Vadinin tabanındaki taş kasaba. Üstü örtülü Demirciler Çarşısı boydan boya yürünür; ocak seslerini duyarak bulursun.")
    p.loose = (.24, 5, 10)
    p.outer = 56
    p.area("ground", 0, 0, 58)
    p.ring(58, [(200, 7), (330, 7), (75, 7)], h=4.4)
    p.area("plaza", -4, 2, 12, None, "Meclis Meydanı")
    p.street(6, (-14, -2), (-56, -20)); p.street(6, (4, -6), (52, -30)); p.street(6, (0, 13), (15, 57)); p.street(4.5, *[at(a, 49 - (a - 10) * .018) for a in range(10, 311, 20)]); p.street(3.2, at(110, 43), at(122, 28), (-13, 12))
    p.room(22, 6, 30, 11, "ew", "Demirciler Çarşısı", gap=5, h=5, use="shop")
    for i, n in enumerate(("Ocak", "Örs", "Tezgâh")):
        p.station("forge" if i < 2 else "bench", 14 + i * 8, 2.4, n)
    for i in range(4):
        p.box("stall", 12 + i * 6.4, 9.8, 3, 1.2)
    p.room(-15, -26, 15, 12, "s", "Yargı Evi", h=4.6, use="hall", hearth=(5.6, -1, 1, 2)); p.station("law", -15, -28.8, "Vadi Meclisi")
    p.room(-25, 13, 14, 11, "e", "Kül Ocağı", h=4.6, use="inn", hearth=(-1, -4.2, 2.4, 1)); p.box("counter", -29.5, 13, 1, 5, 0, 1.2); p.mark("npc", -26.6, 13, "Hancı", trade="innkeeper")
    p.station("trade", -4, -8.5, "Tüccar Mera"); p.station("terminal", 5, -3, "Pazar terminali", -90); p.station("board", -12.5, 7, "Görev panosu", 120)
    p.station("gate", -13, -6, "Öz kapısı", 60); p.station("cauldron", -5, 13.5, "Kazan", 180); p.station("registry", 3, 11, "Lonca kâtibi", 200)
    p.stone(-4, 2); p.mark("bind", -4, 4.4, "Ruh taşı"); p.mark("guard", 9, -11, "Muhafız"); p.station("guide", 8.5, 0, "Rehber", -90); p.mark("guard", *at(196, 50), "Kapı muhafızı"); p.mark("guard", *at(80, 50), "Kapı muhafızı")
    p.keep.append((-4, 2, 14)); p.station("stable", 44.2, -17.6, "Ahır", 210); p.keep.append((43, -19.5, 6)); p.mark("watch", 40, -30, "Gözcü kulesinin yeri"); p.keep.append((40, -30, 4))
    p.mark("entry", *at(200, 62), "Akçapınar Kapısı"); p.mark("exit", *at(330, 62), "Bozkır Kapısı"); p.mark("exit", *at(75, 62), "Vadi Kapısı")
    p.fill(11)
    return p


def tozluhan():
    p = Plan("tozluhan", "Tozluhan", 76, "Kent, ortasındaki kervansarayın çevresinde büyümüştür. Araba, kapıdan avluya kadar girer; çevresinde hayvan pazarı, Divan otağı ve depo sırası vardır.")
    p.loose = (.24, 5, 7)
    p.outer = 65
    p.area("ground", 0, 0, 68)
    p.ring(68, [(180, 9), (355, 9), (95, 8)], h=3.8, t=1.6)
    # Kervansaray: zamanla eklenmiş, birbirine tam oturmayan kanatlar; avlu hepsini taşır
    p.held = [(0, -3, 56, 48)]
    p.area("court", 0, 0, 33, 28, "Kervansaray Avlusu")
    p.turned(-2, -21.5, 41, 10, 3, "s", "Büyük Han", h=6, gap=5, use="inn", hearth=(-14, -3.8, 3, 1))
    p.box("counter", 10, -22, 1, 6, 3, 1.2); p.mark("npc", 7.6, -20.5, "Hancı ve kervanbaşı", trade="innkeeper")
    for x, z, w, d, rot, door, name, use in ((-22, -9.5, 8, 7, 7, "e", "Kiler", "house"), (-23, -.6, 9, 7, -4, "e", "Yolcu odası", "house"), (-21.6, 8.6, 8, 8, 6, "e", "Kiralık depo", "shop"),
                                             (23, -9.5, 9, 7.6, -8, "w", "Kervan konağı", "hall"), (22.4, 8, 8, 9, 5, "w", "Yolcu odası", "house")):
        p.turned(x, z, w, d, rot, door, name, h=4, use=use, **({"hearth": (-2.4 if x < 0 else 2.6, -2.2, 1, 1.4)} if name in ("Yolcu odası", "Kervan konağı") else {}))
    p.station("bank", -23.6, 8.8, "Kiralık depo", 90); p.station("guild", 24.6, -8.4, "Kervan konağı", -90)
    p.box("wall", -13.5, 18.4, 15, 1.2, -7, 4.4); p.box("wall", 11, 17.8, 9, 1.2, 12, 4.4); p.box("shed", 19.4, 16.2, 5, 2.6, -14, 3)
    p.box("wall", -21.4, 16, 6, 1.2, 84, 4.4); p.box("wall", 25, 15.6, 5.6, 1.2, 80, 4.4); p.box("tower", -5.4, 17.4, 2.8, 2.8, -7, 5.4); p.box("tower", 6, 18.8, 2.8, 2.8, 12, 5.4)
    p.street(9, (0, 20), (0, 40), (-6, 66)); p.street(8, (-66, 0), (-46, 4), (-32, 28), (0, 40)); p.street(8, (66, -5), (44, 2), (34, 28), (0, 40)); p.street(5, (-46, 4), (-42, -26), (-14, -44), (20, -44), (42, -26), (44, 2))
    p.area("plaza", 20, 50, 9, None, "Hayvan Pazarı")
    for x, z in ((13.5, 54), (18, 57), (23, 57), (27, 53)):
        p.box("stall", x, z, 3.4, 2.4, (20 - x) * 9, 1.2)
    p.area("court", -22, 47, 13, 12, "Divan Otağı"); p.box("tent", -22, 43.6, 10, 5, 0, 4); p.station("law", -22, 47.6, "Bozkır Divanı")
    p.station("trade", 7, 5, "Tüccar Sefa", 180); p.station("terminal", 10, -8, "Pazar terminali"); p.station("forge", -13, -8, "Ocak"); p.station("bench", -7, -10, "Tezgâh"); p.station("cauldron", -13, 6, "Kazan")
    p.station("board", 9, 14.5, "Görev panosu", 180); p.station("gate", 14.5, 1, "Öz kapısı", -90); p.station("registry", -9, 14.5, "Lonca kâtibi", 180)
    p.stone(0, 0); p.mark("bind", 0, 2.4, "Ruh taşı"); p.mark("guard", 4, 24, "Muhafız"); p.mark("guard", -58, -6, "Kapı muhafızı"); p.mark("guard", 59, 3, "Kapı muhafızı"); p.station("stable", 24, 46, "Ahır", 200); p.station("guide", 14.4, -5, "Rehber", -90); p.mark("watch", 48, -10, "Gözcü kulesinin yeri"); p.keep.append((48, -10, 4))
    p.mark("entry", -71, 0, "Dörtyol Kapısı"); p.mark("exit", 71, -6, "Tuz Kapısı"); p.mark("exit", -6, 71, "Vadi Kapısı")
    p.keep.append((0, 0, 24))
    p.fill(23, sizes=((8, 7), (7, 7), (10, 7), (6, 6)))
    return p


def kizilkum():
    p = Plan("kizilkum", "Kızılkum", 56, "Kumun yarı yarıya yuttuğu son kasaba. Gölgelik sokak kapıdan kuyuya iner; kuzeybatısı kum altında kalmış, terk edilmiştir.")
    p.loose = (.26, 4.5, 10)
    p.outer = 45
    p.area("ground", 0, 0, 48)
    p.ring(48, [(215, 7), (40, 6)], t=1.4, h=3.4)
    p.street(8, *[at(a, r) for a, r in ((215, 50), (212, 34), (222, 16))]); p.street(6, (9, 8), (22, 18), at(40, 50)); p.street(4.5, (12, -4), (30, -10), (34, -26)); p.street(4.5, (-4, 12), (-8, 38)); p.street(4.5, (-20, -14), (-34, 6), (-28, 26))
    for x, z, q in ((-26, -30, 12), (-36, -14, 9), (-12, -38, 9)):
        p.area("sand", x, z, q)
    for x, z, w, a in ((-28, -31, 7, 20), (-24, -26, 5, 110), (-37, -15, 6, 60), (-13, -39, 6, -10)):
        p.box("wall", x, z, w, .6, a, 1.6)
    p.area("plaza", 0, 0, 12, None, "Kuyu Meydanı"); p.box("well", 0, 0, 2, 2, 20, 1); p.mark("npc", 0, 3, "Kuyu ve sucu", trade="elder")
    p.room(4, -24, 16, 12, "s", "Gölge Han", h=4.4); p.box("counter", 4, -27.5, 6, 1, 0, 1.2); p.mark("npc", 4, -24, "Hancı", trade="innkeeper")
    p.station("trade", 9, 6, "Uzak yol tüccarı", 230); p.station("terminal", 9, -5.5, "Pazar terminali", -60); p.station("forge", -9, 5, "Ocak", 120); p.station("board", -4, 10, "Görev panosu", 160)
    p.station("gate", -7, -10, "Öz kapısı", 30); p.stone(4, 2); p.mark("bind", 6, 1, "Ruh taşı"); p.mark("guard", 2, -10, "Muhafız"); p.station("bank", 11.6, .6, "Kiralık depo", -90)
    p.station("stable", 22.6, 33, "Ahır", 150); p.keep.append((28, 30, 6)); p.keep.append((0, 0, 14))
    p.mark("entry", *at(215, 52), "Yelköy Kapısı"); p.mark("exit", *at(40, 52), "Vaha Kapısı")
    p.fill(31, sizes=((7, 7), (6, 6), (8, 6)))
    return p


# ------------------------------------------------------------------ köyler ve ortak alanlar
def degirmenli():
    p = Plan("degirmenli", "Değirmenli (köy örneği)", 36, "Köy; kuyu, ruh taşı, bir iş yeri ve üç dört sakindir. Terminali, bankası ve lonca kâtibi yoktur: alışveriş için kasabaya gidilir.")
    p.loose = (.05, 2.5, 8)
    p.outer = 32
    p.area("ground", 0, 0, 60); p.area("water", -34, 0, 14, 90)
    p.street(5, (34, 14), (10, 6), (0, 0), (-8, -12), (-14, -30)); p.street(4, (0, 0), (-10, 12), (-14, 28)); p.street(3.5, (10, 6), (16, -12), (12, -28))
    p.area("field", 20, 25, 18, 9, "Arpa"); p.area("field", 24, -21, 9, 14, "Arpa")
    p.room(-22, 3, 9, 10, "e", "Değirmen", h=5, hearth=(-2.6, 3, 1.4, 1)); p.mark("npc", -21, 3, "Değirmenci", trade="trader"); p.box("shed", -27.6, 3, 1.4, 5, 0, 4)
    p.station("bench", 6, -4, "Tezgâh", -60); p.box("well", 3, 4, 1.6, 1.6, 10, 1); p.mark("npc", 1, 7, "Kuyu ve muhtar", trade="elder"); p.mark("npc", 8.4, -5.4, "Avcı", trade="hunter"); p.stone(-4, -1); p.mark("bind", -4, 1.4, "Ruh taşı")
    p.mark("entry", 34, 14, "Akçapınar yolu"); p.keep.append((0, 1, 8))
    p.fill(3, limit=8)
    return p


def kamisli():
    p = Plan("kamisli", "Kamışlı (kazıklı köy)", 34, "Evler 60 cm yüksek iskelelerdedir, aralarında tahta köprü vardır. Suya inen yavaşlar; bataklık yürüyeni yavaşlamaz.")
    p.loose = (.12, 3, 12)
    p.outer = 31
    p.area("water", 0, 0, 33); 
    p.area("deck", 0, 0, 9); p.street(3.4, (33, 4), (9, 0), (-9, 0), (-28, -8)); p.street(3.2, (0, -9), (4, -28)); p.street(3.2, (0, 9), (-8, 28))
    p.station("bench", 5, -4, "Balık tezgâhı", -40); p.stone(0, 0); p.mark("bind", 0, 2.4, "Ruh taşı"); p.station("stable", -25.4, -9.4, "Bataklık yürüyeni"); p.mark("npc", -4, 5, "Sazcı")
    p.mark("entry", 33, 4, "Değirmenli yolu"); p.keep += [(0, 0, 9), (-26, -8, 4)]
    p.fill(5, sizes=((6, 5), (5, 5)), kind="hut", limit=9)
    return p


def obali():
    p = Plan("obali", "Obalı Yurdu (göçer oba)", 36, "On bir keçe çadır, ortada ulu ateş. Oba kışın Külkapı yakınına, yazın bu düzlüğe göçer; iki yer de haritada sabittir.")
    p.loose = (.12, 4, 14)
    p.area("ground", 0, 0, 36); p.area("plaza", 0, 0, 8, None, "Ulu Ateş")
    p.box("fire", 0, 0, 1.6, 1.6, 0, .5); p.mark("npc", 3, 3, "Oba beyi"); p.station("trade", -6, 5, "Post ve keçe", 60)
    for i, (x, z) in enumerate(((13, 13), (21, 18), (3, 20), (-13, 13), (-24, 15), (-18, -1), (-27, -7), (-12, -15), (-3, -25), (10, -20), (22, -13))):
        p.box("tent", x, z, 5 + i * 7 % 4 * .6, 5 + i * 7 % 4 * .6, i * 32, 3)
    p.stone(6, -6); p.mark("bind", 6, -3.6, "Ruh taşı"); p.station("stable", -10, 28.6, "Keçi ve at ağılı", 160); p.mark("entry", 33, 2, "Külkapı yolu")
    return p


def dortyol():
    p = Plan("dortyol", "Dörtyol Hanı", 38, "Dünyanın her yanından gelenin uğradığı yer. Tüccar, rehber, ahır, pano ve söylenti burada; banka ve lonca kâtibi yoktur. Muhafızı azdır, siyahın eşiğine beş dakika bile değildir.")
    p.loose = (.2, 3, 7)
    p.area("ground", 0, 0, 34); p.area("court", -2, 3, 34, 26, "Han Avlusu")
    p.ring(33, [(180, 8), (325, 7), (80, 7)], kind="palisade", t=.5, h=2.6, seg=6)
    p.room(-2, -16.5, 34, 13, [(1, 5)], "Han", h=5.2, gap=5, use="inn", hearth=(13.6, -.6, 1.4, 2.6),
           ring=limb([(-15.6, 1.1), (-7, -.5), (2, -1.0), (9, -.2), (15.8, 2.2)], 10.6)); p.box("counter", 8, -17, 1, 5.6, 0, 1.2); p.mark("npc", 6, -16.4, "Hancı: söylenti", trade="innkeeper")
    for x in (-15, -9, -3):
        p.box("counter", x, -18, 2, 2, 0, .9)
    p.box("counter", -6, -13.6, 2, 1.2, 8, .9); p.box("shed", 2.5, -21.2, 4, .9, 2, 2)
    p.mark("npc", -12, -14, "Paralı asker masası")
    p.station("stable", 21, 5, "Ahır", -90); p.box("shed", 22, -2.6, 4, 6, 0, 3); p.mark("guard", -21, 12, "Muhafız"); p.mark("guard", 13, -9, "Muhafız")
    p.station("trade", -14, 6, "Tüccar", 90); p.station("guide", -14, -3, "Rehber", 90); p.station("board", -6, 14.5, "Görev panosu", 180); p.station("cauldron", 7, 13, "Ortak ocak", 180); p.station("repair", 9, -4, "Onarım örsü")
    p.stone(-2, 4); p.mark("bind", -2, 6.4, "Ruh taşı")
    p.mark("entry", -37, 0, "Akçapınar yolu"); p.mark("exit", *at(325, 37), "Dehliz ve kül yolu"); p.mark("exit", *at(80, 37), "Külkapı yolu")
    return p


def sifa():
    p = Plan("sifa", "Şifa Avlusu", 30, "Şifacıların revaklı avlusu. Silah çekenle kimse konuşmaz; iksir tarifi, bitki bahçesi ve yaralı yatakları buradadır.")
    p.loose = (.16, 2.5, 6)
    p.area("ground", 0, 0, 28); p.area("court", 0, 0, 26, 22, "Revaklı Avlu")
    p.turned(-2, -17, 24, 9, -8, "s", "Hastane", h=4.6, gap=4)
    for x, z, rot in ((-10.2, -19.4, 4), (-7.4, -19.2, -12), (-1.6, -18.6, -8), (2, -18, 6), (6, -17.2, -20)):
        p.box("bed", x, z, 1.2, 2.2, rot, .7)
    p.mark("npc", -1, -15, "Başşifacı")
    for x, z in ((-12.4, -9), (-12.6, -5), (-12, -1.4), (-12.6, 6), (-11, 9.6), (12.4, -8.4), (11.8, -4.4), (12.6, 3), (12, 7), (9, 10), (-4, 10.6)):
        p.box("pillar", x, z, .8, .8, 0, 3.6)
    p.area("field", 0, 6, 14, 6, "Şifa bahçesi"); p.station("cauldron", -7, -6, "Kazan"); p.station("cauldron", 7, -6, "Kazan")
    p.stone(0, 0); p.mark("bind", 0, 2.2, "Ruh taşı"); p.mark("entry", 0, 26, "Akçapınar yolu")
    return p


def avcilar():
    p = Plan("avcilar", "Avcılar Ocağı", 28, "Uzun ateşli avcı konağı. Post alınır satılır, av haberi ve iz sürme ustası buradadır; dağda ısınılan en güvenilir çatıdır.")
    p.loose = (.22, 2.5, 7)
    p.area("ground", 0, 0, 25)
    p.ring(24, [(100, 7), (250, 5)], kind="palisade", t=.5, h=2.8, seg=6)
    p.room(-1, -5, 30, 11, "se", "Uzun Konak", h=5.4, gap=3, use="inn", hearth=(-4, 0, 8, 1.4)); p.mark("npc", 5, -5, "Ocakbaşı: av haberi"); p.mark("npc", -12, -6, "İz sürme ustası")
    p.station("trade", -9, 6, "Postçu"); p.station("bench", 8, 6, "Deri tezgâhı"); p.stone(0, 10); p.mark("bind", 0, 12.4, "Ruh taşı")
    p.mark("entry", *at(100, 27), "Karakol yolu"); p.mark("exit", *at(250, 27), "Dağ yolu")
    return p


def demirkapi():
    p = Plan("demirkapi", "Demirkapı", 32, "İki uçurumun arasını kapatan kapı kalesi. Karakolu tutan geçidi görür; geçişi kimse yasaklayamaz, yandaki keçi yolu hep açıktır.")
    p.carve([("way", 32, [(4, 34), (-1, 14), (1, -10), (-4, -34)]), ("way", 5.4, [(11, 25), (23, 18), (25.5, 1), (22, -15), (7, -25)])], rough=1.5, kind="rock", t=3.4, h=14, seed=21, tol=.6)
    for ax, az, bx, bz in ((-19, 17, -5, 13.5), (3.4, 13, 17.6, 10), (-19, -11, -6.5, -15), (1.4, -15.4, 17.4, -11)):    # iki sur, ortalarında kapı
        p.box("wall", (ax + bx) / 2, (az + bz) / 2, math.dist((ax, az), (bx, bz)), 2.2, -math.degrees(math.atan2(bz - az, bx - ax)), 6)
    for x, z in ((-5, 13.5), (3.4, 13), (-6.5, -15), (1.4, -15.4)):
        p.box("tower", x, z, 3, 3, 14, 8)
    p.mark("exit", 25.4, 0, "Keçi yolu (kaleyi dolanır)")
    p.turned(-9, -2, 9, 8, 14, "e", "Koğuş", h=4); p.station("bank", -11, -2.4, "Karakol deposu", 104); p.station("repair", 9, -7, "Örs ve ocak", 20); p.stone(9, 6); p.mark("bind", 9, 8.4, "Ruh taşı"); p.mark("npc", -4, 9, "Kapı beyi")
    p.mark("entry", 0, 29, "Donuk Karakol yolu"); p.mark("exit", 0, -29, "Kuzey geçidi")
    return p


def donuk():
    p = Plan("donuk", "Donuk Karakol", 30, "İlk ileri karakol. Yalnızca onarım, depo ve Demir Ana'nın ocağı vardır; tüccarı, muhafızı ve yasası yoktur. Nöbet evinde ateş hep yanar.")
    p.loose = (.24, 2.5, 8)
    p.area("ground", 0, 0, 25)
    p.ring(22.5, [(20, 6), (200, 5)], kind="palisade", t=.4, h=2.4, seg=5)
    p.room(-7, -11.5, 12, 8, "s", "Nöbet evi", h=4.2, use="hall", hearth=(-4.4, -.4, 1, 2)); p.box("bed", -4, -13.6, 1.2, 2.2, 5, .7); p.box("bed", -7, -13.4, 1.2, 2.2, -8, .7); p.station("bank", -2.8, -11, "Karakol deposu", -90)
    p.station("repair", 8, -8.5, "Örs ve ocak", -20); p.station("master", 12.6, -3.4, "Demir Ana", -70); p.box("shed", 12.6, -9.8, 5, 3, -40, 3)
    p.box("tent", 9.5, 11, 4.6, 4.6, 20, 2.8); p.box("tent", -11.5, 9.4, 4.8, 4.8, -35, 2.8); p.box("rock", -15.4, -1, 3, 2, 15, 1.8); p.box("fire", 1.5, 10, 1.4, 1.4, 0, .5)
    p.stone(0, 1); p.mark("bind", 0, 3.4, "Ruh taşı")
    p.mark("entry", *at(20, 27), "Dörtyol yolu"); p.mark("exit", *at(200, 27), "Kırağı yolu")
    return p


# ------------------------------------------------------------------ açık arazideki yuvalar
def camps():
    out = []
    p = Plan("mezarlik", "Unutulmuş Mezarlık", 24, "Alçak ve yer yer yıkık duvarın içinde eğri büğrü mezar sıraları, ortada damı çökmüş türbe. Tek geniş girişi güneybatıdadır; kuzeydoğudaki gedikten kaçılır.")
    p.loose = (.3, 2.5, 14)
    p.area("ground", 0, 0, 20)
    p.ring(17.5, [(135, 6), (310, 3.4)], kind="ruin", t=.8, h=1.5, seg=4.4)
    rnd = random.Random(5)
    for x, z in ((-10, -8), (-6, -10.5), (-1.5, -11.5), (4, -11), (-12, -3), (-8, -3.5), (9, 3), (12.5, 1), (10, 7.5), (5.5, 9.5), (1, 12), (-5, 5), (13, -4)):
        p.box("grave", x, z, .8, .3, rnd.uniform(-35, 35), rnd.uniform(.9, 1.5))
    for x, z, w, a in ((3.4, -4.6, 5, 4), (6, -1.8, 4.4, 98), (.6, -2.4, 3, 84)):
        p.box("ruin", x, z, w, .8, a, 2.8)
    p.mark("foe", -4.5, 0, "Aç gulyabaniler"); p.mark("secret", 1, 13.6, "Güneydeki isimsiz mezarın taşı yerinden oynamış."); p.mark("entry", *at(135, 21), "Giriş"); p.mark("exit", *at(310, 21), "Gedik"); out.append(p)

    p = Plan("kesik_orman", "Kesik Orman", 22, "Kaçak oduncuların kampı: kesik kütüklerden örülmüş yarım siper, üç çadır, istif. Doğu yanı açıktır.")
    p.loose = (.3, 2.5, 14)
    p.area("ground", 0, 0, 18)
    for a in (150, 172, 196, 222, 244, 268, 292):
        p.box("palisade", *at(a, 14.5 + a % 3), 5.4, .4, -a - 90, 2.4)
    p.box("tent", -7.5, -6, 4.6, 4.6, 30, 2.8); p.box("tent", -1, -9.4, 4.2, 4.2, -15, 2.6); p.box("tent", -9.6, 2.4, 4.4, 4.4, 80, 2.7); p.box("shed", 5.4, -9, 5, 2.4, 20, 2.4); p.box("fire", 0, 0, 1.4, 1.4, 0, .5); p.box("rock", 9.6, 6.6, 3.2, 2, 40, 1.6)
    p.mark("foe", 0, 3.4, "Kaçak oduncular"); p.mark("entry", *at(10, 19), "Giriş"); p.mark("exit", *at(110, 19), "Kaçış"); out.append(p)

    p = Plan("donmus_kamp", "Donmuş Kamp", 22, "Donarak ölmüş kervan: yan yatmış arabalar, çökmüş çadırlar, sönmüş ateş. Arabalar siperdir.")
    p.loose = (.2, 3, 18)
    p.area("ground", 0, 0, 18)
    for x, z, a in ((-8, -5, 35), (6.5, -8, -60), (9, 5.4, 15)):
        p.box("wagon", x, z, 2, 3.4, a, 1.7)
    for x, z, a in ((-3, -10, 10), (-9.4, 5, 70), (1.6, 10.4, -30)):
        p.box("wreck", x, z, 3.6, 3.6, a, 1.6)
    p.box("fire", 0, 0, 1.4, 1.4, 0, .5); p.box("rock", 13, -3, 3.4, 2.4, 25, 2.2)
    p.mark("foe", -1.5, 3.6, "Donmuş gulyabaniler"); p.mark("entry", *at(60, 19), "Giriş"); p.mark("exit", *at(240, 19), "Kaçış"); out.append(p)
    return out


# ------------------------------------------------------------------ zindan, mağara, kale (oyulmuş zemin)
def marks(p, **spots):
    """foe=[(x, z, kaç yaratık)], boss=[(x, z, ad)] ... Sırrın adı, yer araştırılınca verilen ipucudur."""
    names = {"entry": "Giriş", "exit": "Öteki çıkış", "secret": "Sır", "rest": "Soluk yeri"}
    for kind, places in spots.items():
        for q in places:
            p.mark(kind, q[0], q[1], q[2] if len(q) > 2 and kind != "foe" else names.get(kind, ""))
            if kind == "foe" and len(q) > 2:
                p.d["marks"][-1]["count"] = q[2]


def pillars(p, size, *spots):
    for i, (x, z) in enumerate(spots):
        p.box("pillar", x, z, size * (1 + i % 3 * .15), size * (1 + i % 3 * .15), i * 37, 4.5)


def dungeons():
    out = []
    p = Plan("batik_tapinak", "Batık Tapınak", 36, "Açık zindan. Kıvrılarak ilerleyen su yolu bossa en kısa yoldur ama suda yavaşlarsın; iki yandaki odalar kuru ve doludur. Batıdaki odada soluklanılır.")
    marks(p, entry=[(7, 33)], foe=[(-23, 17), (-25, -6), (-26, -25), (25, 10), (19, 18), (25, -2), (3, 3)], boss=[(-4, -24, "Mahzen bekçisi")], lever=[(28, 17, "Suyu alçaltan kapak")], secret=[(22, -24)], rest=[(-18, 12)])
    p.carve([("way", 7, [(7, 36), (7, 28), (5, 22)]), ("poly", [(-4, 19), (13, 16), (15, 27), (0, 29)]), ("way", 11, [(5, 20), (1, 8), (5, -5), (-2, -16)]), ("oval", -4, -23, 13, 8.5, 14),
             ("poly", [(-31, 11), (-17, 7), (-13, 17), (-27, 23)]), ("poly", [(-33, -9), (-20, -13), (-16, -1), (-29, 3)]), ("oval", -26, -25, 6, 5.5, 0), ("oval", 23, 14, 9.5, 7, 24),
             ("poly", [(15, -7), (29, -11), (33, 3), (20, 6)]), ("poly", [(16, -29), (28, -27), (27, -16), (15, -18)]),
             ("way", 3.2, [(-16, 13), (-8, 14), (0, 11)]), ("way", 3, [(-23, 9), (-26, 5), (-25, 0)]), ("way", 3.4, [(-19, -6), (-9, -8), (3, -3)]), ("way", 3, [(-26, -9), (-29, -16), (-26, -22)]), ("way", 3, [(-22, -26), (-17, -27), (-12, -25)]),
             ("way", 3.4, [(4, 14), (10, 11), (17, 13)]), ("way", 3, [(26, 9), (28, 6), (27, 1)]), ("way", 3, [(4, -5), (11, -2), (18, -3)]), ("way", 2.8, [(22, -8), (24, -13), (21, -19)]), ("way", 2.6, [(17, -23), (11, -26), (6, -24)])],
            water=[("way", 5, [(6, 26), (5, 20), (1, 8), (5, -5), (0, -14)]), ("oval", 25, 16, 5, 3.6, 20), ("oval", -29, -1, 4, 3, 0)], rough=.55, t=1.7, seed=3)
    pillars(p, 1.3, (-3.2, 13), (5.6, 10), (.6, 1.5), (8.6, -2), (-1.6, -9), (-9, -20), (2.5, -20), (-9, -27), (1, -28)); out.append(p)

    p = Plan("karatas", "Karataş", 74, "Siyahın yıkık başkenti: açık zindan ve şehir savaşı alanı. Eğri sokaklar çöken yapıların arasından dört mahalleye ve saraya çıkar; iki girişi vardır. Bir mahalledeki kavga ötekinden duyulur.")
    marks(p, entry=[(-9, 73)], exit=[(-73, -8)], foe=[(-44, -39), (-46, -35), (-54, 22), (-46, 35), (-29, 53), (45, 8), (50, 14), (37, 42), (34, -38), (42, -30), (2, 32), (-8, 4), (8, -4), (6, -24), (-30, 5)], boss=[(5, -48, "Karataş Naibi")], secret=[(60, -47)], cache=[(-23, -21, "Hazine odası")], rest=[(25, 25)])
    p.carve([("way", 10, [(-9, 77), (-8, 64), (-3, 50), (6, 36), (1, 14)]), ("oval", 0, 1, 18, 13, -14), ("way", 8, [(-1, -8), (3, -20), (7, -32), (5, -42)]), ("poly", [(-13, -57), (10, -61), (24, -50), (17, -36), (-9, -38)]),
             ("way", 7, [(-77, -8), (-62, -9), (-48, 1), (-32, 6), (-14, 3)]), ("oval", -42, -38, 14, 9.5, 28), ("poly", [(-61, 19), (-45, 13), (-36, 24), (-41, 42), (-56, 39)]), ("oval", -29, 53, 10, 7, -20),
             ("poly", [(34, 2), (53, -4), (62, 12), (50, 22), (37, 17)]), ("oval", 41, 45, 13, 9, 30), ("poly", [(26, -46), (42, -48), (50, -34), (39, -24), (27, -29)]), ("oval", 60, -47, 6, 5, 0), ("oval", -23, -21, 6, 4.6, 35), ("oval", 25, 25, 6, 5, 0),
             ("way", 5, [(-46, 16), (-42, 9), (-34, 6)]), ("way", 5, [(-47, 38), (-43, 49), (-33, 53)]), ("way", 5, [(-22, 54), (-14, 60), (-6, 57)]), ("way", 5, [(-46, -30), (-54, -19), (-55, -6)]), ("way", 4.5, [(-32, -44), (-22, -50), (-9, -47)]),
             ("way", 3.2, [(-20, -17), (-15, -12), (-9, -6)]), ("way", 6, [(14, -2), (26, 3), (38, 7)]), ("way", 5, [(46, 18), (54, 30), (46, 40)]), ("way", 5, [(31, 48), (17, 53), (6, 47), (-1, 46)]), ("way", 4, [(20, 24), (13, 17), (8, 10)]), ("way", 3.6, [(29, 28), (35, 33), (38, 40)]),
             ("way", 5, [(41, 0), (48, -12), (40, -27)]), ("way", 4.6, [(28, -40), (22, -43), (17, -46)]), ("way", 3, [(47, -40), (55, -40), (59, -44)])],
            solids=[("poly", [(-51, 25), (-46, 23), (-44, 30), (-50, 32)])], rough=.9, t=2.2, seed=5, h=5.4, tol=.45)
    pillars(p, 1.7, (-9, -4), (-4, 9), (9, 5), (11, -5), (-4, -44), (13, -42), (-3, -53), (13, -53)); p.rubble(4, ((-42, -38, 6, 4), (-52, 24, 5, 3), (41, 46, 6, 4), (50, 5, 5, 3), (34, -36, 5, 3))); out.append(p)

    p = Plan("eski_maden", "Eski Maden", 37, "Yürüyerek girilen maden. Damarı izleyerek kazılmış batı galerisi dolambaçlı ve zengindir, doğu galerisi öteki çıkışa gider. Çöken kestirme, içeriden palangayla açılır.")
    marks(p, entry=[(-17, 36)], exit=[(36, 11)], foe=[(-24, -3), (-24, -21), (-5, -17), (22, -19), (22, 11)], ore=[(-29, -6), (-28, 0), (-30, -24), (-23, -27), (-17, -21), (27, -22), (18, -20), (20, 14)], lever=[(-2, -13, "Çöküğü açan palanga")], secret=[(9, -14, "Çöken galerinin arkasında, tahtaların arasında bir oyuk var.")], rest=[(9, 23)])
    p.carve([("way", 4.6, [(-17, 40), (-18, 28), (-19, 19), (-12, 13), (-3, 10)]), ("oval", -1, 9, 5.5, 4, 20), ("way", 3.8, [(-17, 17), (-25, 13), (-28, 5), (-25, -3)]), ("oval", -25, -4, 7, 5.6, 35), ("way", 3.4, [(-25, -7), (-29, -13), (-25, -20)]), ("oval", -24, -22, 9.5, 6.5, -18),
             ("way", 3.4, [(-17, -23), (-11, -26), (-6, -18)]), ("oval", -4, -15, 5.6, 5, 0), ("way", 2.8, [(-1, -15), (4, -17), (9, -14)]), ("oval", 9, -14, 3.2, 2.8, 0),
             ("way", 3.8, [(2, 9), (11, 8), (13, -2), (14, -11), (20, -17)]), ("oval", 22, -19, 8.5, 6.6, 25), ("way", 3.4, [(25, -15), (30, -7), (26, 1), (23, 9)]), ("oval", 22, 12, 7, 6, -20), ("way", 4, [(24, 12), (31, 13), (40, 10)]), ("way", 3.2, [(2, 11), (3, 18), (9, 23)]), ("oval", 9, 23, 5, 3.8, 15)],
            rough=1.0, kind="rock", t=2.4, seed=8, tol=.45)
    p.cover(4.4)
    out.append(p)

    p = Plan("kor_dehliz", "Kör Dehliz", 25, "Yürüyerek girilen ilk zindan. İki ağızlıdır: güneybatıdaki geniş girişten salona, oradan dolanarak bekçinin odasına gidilir; doğudaki dar çıkış kaçanındır. Damı çökmüştür, gökyüzü görünür.")
    marks(p, entry=[(-11, 23)], exit=[(23, -14)], foe=[(4, 11, 3), (13, -9, 2), (-15, 9, 2)], boss=[(-11, -9, "Mahzen bekçisi")], rest=[(18, 14)], secret=[(1, -18, "Bekçinin odasının arkasındaki göçükten hava geliyor.")])
    p.carve([("way", 5, [(-11, 28), (-10, 20), (-5, 14), (1, 11)]), ("oval", 4, 11, 9.5, 6, -14), ("oval", -16, 9, 5.5, 4.6, 30), ("way", 3.2, [(-12, 11), (-8, 14), (-5, 14)]),
             ("way", 4, [(11, 9), (17, 3), (15, -4)]), ("way", 3, [(13, 13), (18, 14)]), ("oval", 18.6, 14.6, 3.4, 3, 0), ("oval", 13, -9.5, 7, 5.6, 25), ("way", 3.4, [(18, -11), (23, -14), (29, -16)]),
             ("way", 4, [(8, -7), (3, -3), (-4, -6)]), ("oval", -11.5, -9, 9, 7.6, -18), ("way", 3, [(-14, -3), (-18, 2), (-17, 6)]), ("way", 2.8, [(-6, -14), (-2, -17), (2, -18)]), ("oval", 2, -18.4, 3.2, 2.6, 0)], rough=.7, t=1.6, seed=23, tol=.4)
    pillars(p, 1.3, (2.4, 7.4), (8.8, 12.6), (-8, -12.4), (-14.6, -6), (-8.6, -4.6), (11, -12.4)); out.append(p)

    p = Plan("mahzen", "Kapalı mahzen", 16, "Özle açılan üç kapalı zindanın içi. Kapıdan girilen basık geçit iki salona ayrılır; ikisi de bekçinin odasına çıkar.")
    marks(p, entry=[(-11, 12)], foe=[(6, 9, 3), (8.4, -7, 4)], boss=[(-7.6, -7.4, "Bekçi")])
    p.carve([("oval", -11, 11.4, 3.6, 3.4, 0), ("way", 3.6, [(-9, 11), (-4, 9), (1, 9)]), ("oval", 6, 8.6, 7.4, 5, -10), ("way", 3.4, [(10, 5), (12, 1), (10, -3)]), ("oval", 8.2, -7.4, 6.4, 6, 20),
             ("way", 3.4, [(3, -8), (-1, -5), (-4, -7)]), ("oval", -7.8, -7.4, 6.6, 6, -25), ("way", 3, [(-10.5, 9), (-12, 4), (-9, -2)])], rough=.4, t=1.4, seed=29, tol=.35)
    pillars(p, 1.2, (5, 6.2), (9.6, 10.6), (6, -10), (10.6, -5), (-10.4, -9.6), (-5, -4.6)); out.append(p)

    # Kişisel hikâyenin mekânları: "tale" işareti izin yeridir, adını data/balance/story.json söyler. mouth: haritadaki ağzı.
    p = Plan("kor_kuyu_ici", "Kör Kuyu'nun içi", 16, "Kişisel hikâyenin ilk kapalı mekânı, en çok iki kişilik. Basamakların dibinden uyuyanların salonuna, oradan tapınağa açılan kapıya gidilir.")
    marks(p, entry=[(-10, 12)], foe=[(0, -6.4, 2), (7, -7, 2)], tale=[(7.4, 8.6, "Basamaklar"), (-11.6, -0.6, "Kapı")])
    p.carve([("oval", -10, 11.4, 3.6, 3.4, 0), ("way", 3, [(-8, 11), (-3, 11.6), (2, 9.4)]), ("oval", 6, 8.6, 5.2, 4.2, -15), ("way", 3.2, [(9, 5), (11.4, 1), (9, -3)]), ("oval", 3.4, -6.6, 8.6, 5.6, 8),
             ("way", 2.8, [(-4, -7), (-9, -6), (-11, -2)]), ("oval", -11.4, -0.8, 3.4, 3.2, 20)], rough=.5, t=1.4, seed=37, tol=.35)
    # Hikâyenin andığı parçalar; modeli data/look/halls.json seçer.
    p.box("steps", 10.2, 8.74, 1.6, 2.6, -92.8, 2.8); p.box("seal", -12.78, 2.02, 2, .4, 155.9, 3)
    pillars(p, 1.1, (-1.6, -9.4), (6, -3.8), (9.6, -9.2)); p.d["mouth"] = {"look": "well", "w": 2.2, "d": 2.2, "h": 1.2}; out.append(p)

    p = Plan("sonuk_tapinak_ici", "Sönük Tapınak'ın içi", 16, "Kişisel hikâyenin son kapalı mekânı, en çok iki kişilik. Sütunlu salonun ucunda sönmüş sunak, batısında adların odası, doğusunda kuyu kapısı.")
    marks(p, entry=[(0, 12)], foe=[(0.4, 1.6, 1), (-1.4, -4.6, 2)], boss=[(7.8, -3, "Basamaktaki")], tale=[(0, -9, "Sunak"), (-12.2, 3.6, "Adlar"), (12, -8, "Kuyu kapısı")])
    p.carve([("oval", 0, 11.6, 3.6, 3.2, 0), ("way", 4, [(0, 10), (0.4, 7), (0, 4)]), ("poly", [(-6, 6.4), (6.4, 5.6), (7, -4), (4.6, -9), (-5, -9.6), (-7.2, -3)]), ("oval", 0, -10.4, 5, 3.6, 0),
             ("way", 2.6, [(-5.6, 1), (-9, 1.6), (-11.6, 3.4)]), ("oval", -12, 3.8, 2.8, 3.4, 10), ("way", 3, [(5.6, -2), (9, -3.4), (11.4, -7)]), ("oval", 11.6, -7.6, 3.2, 3.6, -20)], rough=.3, t=1.4, seed=41, tol=.35)
    p.box("altar", 0, -11.4, 2.4, 1.6, 0, 1.4); p.box("names", -14.3, 3.32, 2.2, .7, 82.2, 2.9); p.box("seal", 14.16, -9.33, 2, .4, -58.4, 3)
    pillars(p, 1.1, (-3.8, 3.4), (3.9, 3), (-4.2, -1), (4, -1.2), (-3.6, -5.8), (3.4, -6)); p.d["mouth"] = {"look": "door", "w": 1.8, "d": .5, "h": 3.2}; out.append(p)

    p = Plan("kacakci", "Kaçakçı İni", 28, "İlk mağara: birbirine açılan üç salon ve bir arka çıkış. Peşindeki de girebilir; içeride köşeye sıkışmamak için arka çıkışı önceden öğren.")
    marks(p, entry=[(-9, 27)], exit=[(27, -5)], foe=[(3, 8), (-15, -8), (5, -17), (16, 1)], cache=[(11, -20, "Kaçak malı")])
    p.carve([("way", 4.4, [(-9, 31), (-11, 21), (-8, 14), (0, 9)]), ("oval", 3, 8, 8, 5, 22), ("way", 3.6, [(-2, 5), (-6, -1), (-13, -5)]), ("oval", -15, -9, 8, 6.4, -35), ("way", 3.4, [(-10, -13), (-5, -18), (3, -17)]), ("oval", 7, -17, 9, 5.4, 12),
             ("way", 3.4, [(8, 7), (15, 4), (17, -3), (24, -5), (31, -5)]), ("way", 3, [(12, -14), (17, -10), (18, -4)])], rough=1.0, kind="rock", t=2.4, seed=11, tol=.45)
    p.cover(4.4)
    out.append(p)

    p = Plan("harami_kalesi", "Harami Kalesi", 48, "Düşman kampının büyüğü. Kütük sur, tepenin biçimini izler. Güneydeki ana kapı dar bir geçittir; kuzeydeki gedik dar ve bekçisizdir. Reis, ortadaki kapalı konaktadır.")
    marks(p, entry=[(6, 46)], exit=[(23, -45)], foe=[(-31, -4), (-20, -22), (12, -27), (32, -8), (23, 7), (-24, 17), (4, 24)], cache=[(18, -19, "Yağma deposu")], rest=[(-26, 10)])
    p.carve([("oval", -12, -4, 29, 23, 16), ("oval", 17, -8, 23, 22, -30), ("oval", -8, 17, 24, 12, -12), ("oval", 8, 25, 13, 9, 0), ("way", 5, [(6, 50), (4, 40), (8, 30)]), ("way", 4.4, [(18, -26), (19, -36), (24, -49)])],
            rough=1.3, kind="palisade", t=.7, seed=13, h=3.4, tol=.5)
    p.turned(-1, 0, 17, 12, 17, "s", "Reisin konağı", (("boss", 0, -1, "Harami reisi"),)); p.turned(17, -19, 9, 7, -24, "w", "Depo"); p.turned(-26, 10, 7, 6, 62, "s", "")
    for i, (x, z) in enumerate(((-24, -14), (-31, 1), (-17, 13), (-9, 21), (-27, -9), (27, -2), (30, -14), (7, -22), (12, 20), (-8, -22))):
        p.box("tent", x, z, 4.4 + i % 3 * .7, 4.4 + i % 3 * .7, i * 41, 2.8)
    p.box("fire", 8, 14, 1.8, 1.8, 12, .5); out.append(p)

    p = Plan("dipsiz_kale", "Dipsiz Kale", 55, "Raid alanı, 10 kişiye kadar. Kayanın içine oyulmuş üç bosslu kale; batı ve doğu kolu istenen sırayla geçilir. İki koldaki mekanizma birlikte tutulunca son salonun kapısı açılır. Ganimet havuzu kişi sayısıyla büyümez.")
    marks(p, entry=[(5, 54)], foe=[(0, 38), (9, 36), (-37, 10), (-33, 3), (24, 22), (30, 20), (3, -10)], boss=[(-35, -29, "Mahzen Gözü"), (39, -7, "Demir Nöbetçi"), (4, -32, "Kale Beyi (son)")], lever=[(-25, -35, "Batı mekanizması"), (45, -14, "Doğu mekanizması")], cache=[(32, -41, "Kale hazinesi")], secret=[(-14, 28)], rest=[(-4, 11)])
    p.carve([("way", 7, [(5, 58), (6, 48), (4, 42)]), ("poly", [(-9, 33), (13, 29), (18, 41), (5, 46), (-6, 43)]), ("way", 5, [(3, 32), (-3, 25), (-1, 16)]), ("oval", -2, 11, 9.5, 6.6, 18), ("way", 3.8, [(-6, 38), (-13, 36), (-14, 28)]), ("oval", -14, 28, 4.6, 4, 0),
             ("way", 4, [(-9, 12), (-18, 18), (-25, 12), (-31, 8)]), ("oval", -36, 6, 9, 11, 22), ("way", 4, [(-39, -3), (-44, -12), (-38, -21)]), ("poly", [(-47, -27), (-36, -39), (-22, -37), (-23, -22), (-35, -18)]),
             ("way", 4, [(5, 12), (13, 9), (20, 17)]), ("oval", 26, 21, 9, 6.4, -15), ("way", 4, [(32, 18), (40, 13), (39, 3)]), ("oval", 39, -7, 11, 10, 30), ("way", 5.4, [(1, 7), (5, -2), (2, -12), (5, -21)]),
             ("oval", 4, -32, 19, 12, -14), ("oval", 32, -41, 6.5, 5, 20), ("way", 3, [(19, -33), (24, -37), (30, -41)])], rough=.8, t=2.2, seed=17, tol=.45)
    pillars(p, 1.8, (-8, -28), (-3, -38), (10, -39), (14, -28), (5, -25.5), (-40, -26), (-30, -26), (-34, -34), (33, -4), (44, -2), (37, -13), (-3, 38), (10, 41)); out.append(p)
    return out


# ------------------------------------------------------------------ boss alanları
def bosses():
    out = []
    p = Plan("tas_boga", "Taş Boğa Düzü", 34, "Boğa düz çizgide hücum eder; sütunun arkasına çeken onu sersemletir. Kırılan sütun geri gelmez, süren dövüşte siper azalır.")
    p.loose = (.26, 3, 25)
    p.area("ground", 0, 0, 31); p.area("arena", 0, 0, 25)
    for i in range(9):
        x, z = at(i * 40 + 10, 12 if i % 2 else 20)
        p.box("pillar", x, z, 2.2, 2.2, i * 23, 4)
    for i in range(16):
        if i not in (3, 4, 12):
            p.box("rock", *at(i * 22.5, 30), 8, 4, -i * 22.5 - 90, 3)
    p.mark("boss", 0, 0, "Taş Boğa"); p.mark("entry", *at(79, 32), "Giriş"); p.mark("exit", *at(270, 32), "Kaçış"); out.append(p)

    for key, title, text, r, gates, cols, hint in (
            ("bekci", "Bekçi'nin Yıkıntısı", "Yıkık avlu: eğri duvar yer yer yerle birdir, devrik sütunlar siperdir. Bekçi ağır vurur; sütunun arkasına çekilen soluklanır.", 17, [(135, 8), (15, 4.6)],
             ((-7, -5), (1, -9), (8.4, -4), (7, 6), (-1.6, 8.6), (-9.4, 3.6)), "Avlunun kuzey ucunda toprak yeni kazılmış."),
            ("kor_avlusu", "Kor Avlusu", "Kor Bekçi'nin yanık avlusu. İki kırık iç duvar dövüşü böler: kısa yoldan kaçılır, uzun yoldan nefes alınır.", 18, [(140, 7), (300, 4.6)],
             ((-9, -4), (9.6, -6), (9, 7), (-6, 9.4)), "Kuzey duvarının önündeki taşların altı hâlâ sıcak.")):
        p = Plan(key, title, 25, text)
        p.loose = (.3, 2.5, 22)
        p.area("ground", 0, 0, 20); p.area("arena", 0, 0, 15)
        p.ring(r, gates, kind="ruin", t=.9, h=3, seg=4.6)
        rnd = random.Random(key)
        for b in p.d["boxes"]:
            b["h"] = round(rnd.uniform(1.4, 4), 1)
        for i, (x, z) in enumerate(cols):
            p.box("pillar", x, z, 1.3, 1.3, i * 31, 4.5)
        if key == "kor_avlusu":
            p.box("ruin", -2.6, -6.4, 6, .9, 24, 2.6); p.box("ruin", 4.4, 5.6, 5, .9, -40, 2.2)
        p.mark("boss", 0, 0, title); p.mark("secret", .6, -13, hint); p.mark("entry", *at(gates[0][0], 21), "Giriş"); p.mark("exit", *at(gates[1][0], 21), "Gedik"); out.append(p)

    p = Plan("buz_tahti", "Buz Tahtı", 36, "Donmuş çağlayanın önünde donmuş göl. Ortası açıktır ve soğutur; kenardaki iki ateş çukuru yakılırsa ısıtır ama yerini de belli eder.")
    p.loose = (.26, 3, 20)
    p.area("ground", 0, 0, 33); p.area("ice", 0, 2, 22)
    for i in range(18):
        a = i * 20
        if a not in (80, 100, 200):
            p.box("rock", *at(a, 31), 11.5, 6, -a - 90, 9)
    p.box("altar", 0, -22, 6, 4, 0, 2.4)
    for x, z in ((-14, -5), (11, -10), (-7, 15), (15, 11)):
        p.box("pillar", x, z, 2.4, 2.4, 25, 4.4)
    p.mark("boss", 0, -14, "Kırağı Anası"); p.mark("fire", -20, 8, "Ateş çukuru"); p.mark("fire", 20, 8, "Ateş çukuru"); p.mark("entry", 0, 33, "Giriş"); p.mark("exit", *at(200, 33), "Keçi yolu"); out.append(p)

    p = Plan("uyuyan_ocak", "Uyuyan Ocak", 60, "Dünyanın en güçlü bossu, kraterde ve herkese açık. Yansıttığı Outer Domain 45 metrede başlar: gök kararır, pusula şaşar. İki giriş rakip grupları karşı karşıya getirir; lavın çevresindeki sütunlar ve kayalar siperdir.")
    p.loose = (.24, 4, 25)
    p.area("ground", 0, 0, 50); p.area("domain", 0, 0, 45); p.area("lava", 0, -8, 17)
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
    p.loose = (.24, 3, 25)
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
        if n:
            p.loose = (.12, 1, 6)
        for kind, x, z, label, w, d in base:
            x, z = x * (1, 1.35, 1.7)[n], z * (1, 1.35, 1.7)[n]
            p.box("station", x, z, w, d, 0, 1.4); p.mark(kind, x + (2.4 if kind == "garden" else 0), z + (0 if kind == "garden" else 1.4), label)
        p.mark("entry", 0, half - 1.6, "Eşik")
        if n >= 1:
            p.box("wall", -4.6, -half + 1.6, 8, .6, 0, 3); p.mark("memory", -4.6, -half + 3, "Anı Duvarı: ilk keşifler")
            p.area("plaza", 8, 6, 3, None, "Konuk çemberi"); p.mark("npc", 8, 6, "Davetliler")
        if n == 2:
            for i in range(7):
                for s in (-1, 1):
                    if (i * 3 + s) % 5:      # revakın eksik sütunları
                        p.box("pillar", s * 12.7 + i % 3 * s * .6, -12 + i * 4 + s * .8, .8, .8, 0, 3.6)
            p.box("altar", -8, 8, 2, 2, 45, 3); p.mark("memory", -8, 10.4, "Özün heykeli"); p.area("deck", 0, 11, 9, 5, "Seyir terası")
        out.append(p)
    p = Plan("ev_icleri", "Girilebilen yapı tipleri", 17, "Dört tip: ev, dükkân, han, konak. Dış çizgileri serbesttir: çarpık, L, eğri kanatlı ya da yuvarlak uçlu olur. Kapı en az 2,6 m, iç geçiş en az 2 m. Oyuncu girince dam ve kameraya bakan duvar saydamlaşır.")
    p.area("ground", 0, 0, 34, 34)
    p.room(-10, -10.4, 9, 7, [(-1.2, 3.5)], "Ev", hearth=(3.4, -.8, 1, 1.6), ring=[(-4.3, -3.2), (1.2, -3.6), (4.4, -3.1), (4.6, 1.2), (.9, 1.5), (.7, 3.4), (-3, 3.6), (-4.6, 1.4)])
    p.box("bed", -13.1, -11.6, 1.2, 2.2, 6, .7); p.box("counter", -9.6, -12, 2, 1.2, 0, .9); p.mark("npc", -10.8, -9.2, "Sakin")
    p.room(6, -10, 12, 9, [(-1.6, 4.3)], "Dükkân", use="shop", ring=[(-5.6, -4.2), (.5, -4.5), (5.3, -3.9), (5.8, .5), (5.2, 2.6), (3.9, 3.9), (1.8, 4.4), (-5, 4.1), (-5.9, .2)])
    p.box("counter", 5, -10.8, 6, 1, 0, 1.2); p.box("shed", 10.4, -11.4, 1, 3.6, 4, 2); p.mark("npc", 5, -9.2, "Tezgâhtar")
    p.room(-8, 8, 15, 12, [(-2.6, -5.5), (6.5, -.5)], "Han", use="inn", h=4, hearth=(-6, -1.8, 1, 2.2), ring=limb([(-7, -2.6), (-2, -2.4), (2.6, -.3), (4, 5.6)], 6.2))
    p.box("counter", -9.4, 7.4, 3, .9, 0, 1.2); p.mark("npc", -9.4, 6, "Hancı"); p.box("counter", -5.2, 6.4, 1.5, 1.5, 20, .9); p.box("counter", -3.4, 10.4, 1.4, 1.4, -10, .9); p.box("bed", -6, 12.2, 1.2, 2.2, 12, .7)
    p.room(9, 8, 13, 12, [(-2, -5)], "Lonca konağı", use="hall", h=4.4, hearth=(-4.6, 2.4, 1, 2), ring=[(-6, -4.6), (1.5, -5.2), (4.4, -4.4), (6, -2), (6.3, 1), (5.2, 3.8), (2.6, 5.4), (-1.5, 5.6), (-4.8, 4.9), (-6.2, 2.2), (-5.4, -1)])
    p.box("wall", 11.6, 8.6, 6.2, .4, -8, 4.4); p.mark("npc", 11, 5.6, "Toplantı"); p.mark("cache", 10.6, 11, "Lonca deposu")
    p.mark("entry", 0, 0, "Sokak"); out.append(p)
    return out


CITIES = (akcapinar, kulkapi, tozluhan, kizilkum, degirmenli, kamisli, obali, dortyol, sifa, avcilar, demirkapi, donuk)


def all_plans(biome_share):
    out = [f() for f in CITIES] + camps() + dungeons() + bosses() + domains()
    seat = {s[0]: (s[4], s[5]) for s in SITES}
    for p in out:
        p.loosen()
        p.settle()
        p.d["ways"] = ways_in(p)
        folk = people(p)
        if folk:
            p.d["people"] = folk
        if p.d["id"] in seat:
            x, z = seat[p.d["id"]]
            share = biome_share(x, z)
            p.d["biome"] = max(share, key=share.get)
    return out


def doorstep(p, away=12):
    """Mağaranın girişinin önü, planın ortasına göre."""
    x, z = next((m["x"], m["z"]) for m in p.d["marks"] if m["kind"] == "entry")
    a, b = min((m[2] for m in p.mouths), key=lambda way: math.dist(way[0], (x, z)))
    k = away / math.dist(a, b)
    return b[0] + (b[0] - a[0]) * k * .5, b[1] + (b[1] - a[1]) * k * .5


def find_seeds(only=None):
    """loosen() için denetimden geçen ilk tohumları bulur; çıktı SEEDS'e yazılır."""
    for make in only or [lambda f=f: [f()] for f in CITIES] + [camps, bosses]:
        for seed in range(60):
            left = [p.d["id"] for p in make() if p.d["id"] not in SEEDS]
            if not left:
                break
            SEEDS.update((k, seed) for k in left)
            for p in make():
                p.loosen()
                if p.d["id"] in left and check([p]):
                    del SEEDS[p.d["id"]]
    return SEEDS


CELL, BODY = .5, .45


def blocked(plan, body):
    """Gövdenin merkezinin giremediği kareler."""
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


def reached(p, body):
    """Girişten yürüyerek varılan kareler. Oyulmuş planda yalnızca zeminde yürünür, dışarıdan dolanılmaz."""
    plan = p.d
    shut, n, lo = blocked(plan, body)
    ok = None
    if p.ground:
        axis, d = p.ground
        near = [min(len(axis) - 1, max(0, round((lo + i * CELL - axis[0]) / .5))) for i in range(n)]
        ok = (d[np.ix_(near, near)] < .3).tolist()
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


def spread(start, shut):
    """Kareden yürüyerek varılan her karenin uzaklığı ve bir önceki karesi (sekiz yönlü)."""
    came, far, todo = {start: None}, {start: 0}, [(0, start)]
    n = len(shut)
    while todo:
        gone, (j, i) = heapq.heappop(todo)
        if gone > far[(j, i)]:
            continue
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            to = (j + dj, i + di)
            if not (0 <= to[0] < n and 0 <= to[1] < n) or shut[to[0]][to[1]] or shut[j][to[1]] or shut[to[0]][i]:
                continue
            if gone + math.hypot(dj, di) < far.get(to, 1e9):
                far[to], came[to] = gone + math.hypot(dj, di), (j, i)
                heapq.heappush(todo, (far[to], to))
    return came


def gates_of(plan):
    return [m for m in plan["marks"] if m["kind"] in ("entry", "exit")]


def ways_in(p, gates=None, bodies=(1.9, 1.5, 1.2, .7)):
    """Her kapıdan ruh taşına giden yol; araba geçer. İlk nokta kapının dışı, sonuncusu taşın önüdür."""
    plan = p.d
    bind = next((m for m in plan["marks"] if m["kind"] == "bind"), None)
    gates = gates or gates_of(plan)
    if bind is None or not gates:
        return [[[m["x"], m["z"]]] for m in gates]
    for body in bodies:       # taşın çevresi dardır; geniş yol yoksa daralt
        shut, n, lo = blocked(plan, body)
        cell = lambda m: (round((m["z"] - lo) / CELL), round((m["x"] - lo) / CELL))
        free = [(j, i) for j in range(n) for i in range(n) if not shut[j][i]]
        start = min(free, key=lambda c: math.dist(c, cell(bind)))
        came = spread(start, shut)
        ends = [min(came, key=lambda c: math.dist(c, cell(g))) for g in gates]
        if all(math.dist(e, cell(g)) * CELL < 2.5 for e, g in zip(ends, gates)) and math.dist(start, cell(bind)) * CELL < 6:
            break
    clear = lambda a, b: all(not shut[round(a[0] + (b[0] - a[0]) * k / 60)][round(a[1] + (b[1] - a[1]) * k / 60)] for k in range(61))
    out = []
    for at in ends:
        line = []
        while at is not None:
            line.append(at)
            at = came[at]
        bent = [line[0]]
        while bent[-1] != line[-1]:         # ip gibi gerilir: aradaki kareler atlanır, dönüşler kalır
            i = line.index(bent[-1])
            bent.append(next(line[k] for k in range(min(len(line) - 1, i + 24), i, -1) if k == i + 1 or clear(line[i], line[k])))
        out.append([[round(lo + i * CELL, 1), round(lo + j * CELL, 1)] for j, i in bent])
    return out


def people(p):
    """Sakinlerin işi, evi ve meydandaki yeri. Kişi düz yürür; bu yüzden üç yer birbirini görecek biçimde seçilir."""
    plan = p.d
    shut, n, lo = blocked(plan, .5)
    cell = lambda q: (round((q[1] - lo) / CELL), round((q[0] - lo) / CELL))
    free = lambda q: 0 <= min(cell(q)) and max(cell(q)) < n and not shut[cell(q)[0]][cell(q)[1]]

    def clear(a, b):
        steps = max(1, int(math.dist(a, b) / .25))
        return all(free((a[0] + (b[0] - a[0]) * k / steps, a[1] + (b[1] - a[1]) * k / steps)) for k in range(steps + 1))
    bind = next((m for m in plan["marks"] if m["kind"] == "bind"), None)
    if bind is None:
        return []
    posts = []
    for trade, work in TRADES.items():
        b = next((b for b in plan["boxes"] if b.get("station") == work), None)
        if b is None or any(m.get("trade") == trade for m in plan["marks"]):
            continue
        a = math.radians(b["rot"])
        spots = [(b["x"] + math.sin(a) * out + math.cos(a) * side, b["z"] + math.cos(a) * out - math.sin(a) * side) for out in (.9, 1.3) for side in (2, -2, 2.4, -2.4)]
        posts.append((trade, next((q for q in spots if free(q)), spots[0]), b["rot"] + 180))
    posts += [(m["trade"], (m["x"], m["z"]), None) for m in plan["marks"] if m.get("trade")]
    homes = []
    for b in plan["boxes"]:
        if b["kind"] in ("house", "hut", "tent"):
            (ux, uz) = corners(b)[1]
            homes += [(b["x"] + v[0] * s * (long / 2 + .8), b["z"] + v[1] * s * (long / 2 + .8)) for v, long in ((ux, b["w"]), (uz, b["d"])) for s in (-1, 1)]
    for a in plan["areas"]:        # ev bulunmayan yerde girilebilen yapının köşesi
        if "shell" in a:
            homes += [(a["x"] + (x - a["x"]) * .72, a["z"] + (z - a["z"]) * .72) for x, z in a["points"]]
    homes = [q for q in homes if free(q)]
    ring = [(bind["x"] + math.cos(k * .26) * r, bind["z"] + math.sin(k * .26) * r) for r in (4.6, 6, 8, 10) for k in range(24)]
    out, taken = [], []
    for trade, work, face in posts:
        near = sorted(homes, key=lambda q: math.dist(q, work))[:60]
        squares = sorted((q for q in ring if free(q) and all(math.dist(q, t) > 1.6 for t in taken)), key=lambda q: math.dist(q, work))[:40]
        inner = [(work[0] + math.cos(k * .52) * r, work[1] + math.sin(k * .52) * r) for r in (3, 4.5) for k in range(12)]
        seen = [q for q in squares if clear(work, q)] or [q for q in inner if free(q) and clear(work, q)] or squares
        square = seen[0]
        home = next((q for q in near if clear(q, work) and clear(q, square)), None) or next((q for q in near if clear(q, work)), None) or next((q for q in inner if free(q) and clear(work, q)), work)
        taken.append(square)
        if face is None:
            face = math.degrees(math.atan2(work[0] - square[0], work[1] - square[1]))
        put = lambda q: [round(q[0], 2), round(q[1], 2)]
        out.append({"trade": trade, "work": put(work), "home": put(home), "square": put(square), "yaw": round((face + 180) % 360 - 180, 1), "straight": clear(home, work) and clear(work, square)})
    return out


def check(plans):
    bad = []
    for whole in plans:
        p = whole.d
        seen, cell, shut = reached(whole, BODY)
        for m in p["marks"]:
            if cell(m) not in seen:
                bad.append(f"plan {p['title']}: {m['label'] or m['kind']} ({m['x']}, {m['z']}) yürüyerek varılamıyor")
        for b in p["boxes"]:
            if b["kind"] in ("wall", "house", "hut", "tent") and b["h"] < 7:
                for st in p["streets"]:
                    for (ax, az), (bx, bz) in zip(st["points"], st["points"][1:]):
                        if crossed(b, {"x": (ax + bx) / 2, "z": (az + bz) / 2, "w": math.hypot(bx - ax, bz - az), "d": st["w"], "rot": -math.degrees(math.atan2(bz - az, bx - ax))}, -.7):
                            bad.append(f"plan {p['title']}: {b['kind']} ({b['x']}, {b['z']}) yolun üstünde")
                            break
        # Araba (2 m) ahıra ve meydana girebilmeli.
        if p["id"] in ("akcapinar", "kulkapi", "tozluhan", "kizilkum", "dortyol"):
            wide, cell, _ = reached(whole, 1.3)
            for m in p["marks"]:
                if m["kind"] in ("stable", "exit") and cell(m) not in wide:
                    bad.append(f"plan {p['title']}: araba {m['label']} yerine giremiyor")
        solid = [b for b in p["boxes"] if b["kind"] in ("house", "hut", "station", "stall", "tent", "shed", "bed", "counter", "altar", "well", "fire", "wagon", "wreck",
                                                             "monument", "planter", "seat", "lamp", "flag", "trough", "cargo", "cart")]
        for i, a in enumerate(solid):
            for b in p["boxes"]:
                if b is not a and b["kind"] != "core" and (b not in solid or solid.index(b) > i) and crossed(a, b, -.06):
                    bad.append(f"plan {p['title']}: {a['kind']} ({a['x']}, {a['z']}) ile {b['kind']} ({b['x']}, {b['z']}) iç içe")
    return bad
