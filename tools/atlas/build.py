#!/usr/bin/env python3
"""Dünya atlasını kurar: yolları bulur, kuralları denetler, data/world/ içine
atlas.json ile ground.bin'i (zemin, ground.py) ve out/atlas.html'i yazar.
Kullanım: python3 tools/atlas/build.py [--check]   (numpy ve Pillow ister)"""
import heapq, json, math, sys
from pathlib import Path
import numpy as np
from sites import *
import plans

sys.modules.setdefault("build", sys.modules[__name__])     # ground ve draw bu modülü ikinci kez kurmasın

ROOT = Path(__file__).resolve().parents[2]
CELL = 10                       # yol aramasının ızgarası, m
WALK, HORSE, WAGON = 3.4, 5.6, 2.9   # m/sn: combat.json yürüme, travel.json at ve dolu katır arabası
S = {s[0]: dict(zip(["id", "name", "kind", "zone", "x", "z", "r", "stage", "note", "foes"], s)) for s in SITES}
GRADE = {1: .2, 2: .26, 3: .45}      # yol sınıfının en dik eğimi; araba 1 ve 2'de rahat yürür
MAX_CUT = 5.0
errors = []


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ripple(x, z, scale, seed):
    """Eğim gürültüsü (Perlin), yaklaşık -1..1. Tohumu ve ızgarasının açısı sabittir."""
    turn = np.random.default_rng(seed).random((128, 128)) * 2 * np.pi
    c, s = np.cos(seed * 1.3), np.sin(seed * 1.3)
    u, v = (x * c - z * s) / scale + 64.37, (x * s + z * c) / scale + 64.71
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - i, v - j

    def pull(di, dj):
        a = turn[(j + dj) % 128, (i + di) % 128]
        return np.cos(a) * (fu - di) + np.sin(a) * (fv - dj)
    wu, wv = (t * t * t * (t * (t * 6 - 15) + 10) for t in (fu, fv))
    return 1.5 * ((pull(0, 0) * (1 - wu) + pull(1, 0) * wu) * (1 - wv) + (pull(0, 1) * (1 - wu) + pull(1, 1) * wu) * wv)


def painted(text, key):
    """Boyalı haritanın her türü için 0-1 örtüsü (satır, sütun); haritanın dışı kenar karesiyle sürer."""
    rows = np.array([list(r) for r in text.split()])
    if rows.shape != (2 * HALF[3] // PAINT,) * 2 or not set(rows.flat) <= set(key):
        sys.exit("boyalı harita 20 x 20 kare olmalı ve yalnızca anahtardaki harfleri kullanmalı")
    return {name: np.pad((rows == ch).astype(float), 4, mode="edge") for ch, name in key.items()}


def soften(mask, x, z):
    """Örtünün yumuşak değeri: kareler arasında eğrisel (ikinci derece B-spline) geçiş."""
    u, v = (x + HALF[3]) / PAINT + 3.5, (z + HALF[3]) / PAINT + 3.5
    u, v = np.clip(u, 1, mask.shape[1] - 2.01), np.clip(v, 1, mask.shape[0] - 2.01)
    i, j = np.rint(u).astype(int), np.rint(v).astype(int)
    fu, fv = u - i, v - j
    side = lambda f: (.5 * (.5 - f) ** 2, .75 - f * f, .5 * (.5 + f) ** 2)
    return sum(a * b * mask[j + dj, i + di] for dj, b in zip((-1, 0, 1), side(fv)) for di, a in zip((-1, 0, 1), side(fu)))


BIOME_MASK, RISK_MASK = painted(BIOME_MAP, BIOME_KEY), painted(RISK_MAP, RISK_KEY)


def zone_index(x, z):
    """0 yeşil, 1 sarı, 2 kırmızı, 3 siyah. Sınır tektir ve kıvrılır; risk arazinin biyomundan bağımsızdır."""
    wx, wz = x + 34 * ripple(x, z, 190, 30), z + 34 * ripple(x, z, 190, 31)
    return np.argmax(np.stack([soften(RISK_MASK[k], wx, wz) for k in ZONES]), axis=0)


def biome_share(x, z):
    """Biyomların payı. Sınır büyük kıvrımlarla dolaşır; geçiş kuşağında biri ötekinin içine öbek öbek sokulur."""
    wx = x + 60 * ripple(x, z, 260, 32) + 26 * ripple(x, z, 90, 33)
    wz = z + 60 * ripple(x, z, 260, 34) + 26 * ripple(x, z, 90, 35)
    raw = {k: soften(m, wx, wz) for k, m in BIOME_MASK.items()}
    patch = {k: v * np.exp(1.1 * ripple(x, z, 60, 40 + i)) for i, (k, v) in enumerate(raw.items())}
    share = {k: v ** 3 for k, v in patch.items()}
    total = sum(share.values())
    return {k: v / total for k, v in share.items()}


def land(x, z):
    """Atlasın arazisi: biyoma göre pürüz ve elle konmuş geniş yükseltiler (düzlükler ve yataklar hariç).
    Oyunun bugünkü dalga formülü burada kullanılmaz: 115 metrede bir yinelenir ve büyük haritada çizgi çizgi görünür."""
    b = biome_share(x, z)
    # Sırtlar gürültünün sıfır çizgileridir; eğri büğrü olsunlar diye yer önce biraz kaydırılır.
    wx, wz = x + 34 * ripple(x, z, 170, 20), z + 34 * ripple(x, z, 170, 21)
    crest = lambda scale, seed: np.clip(1 - 1.7 * np.sqrt(ripple(wx, wz, scale, seed) ** 2 + .004), 0, 1) ** 1.6
    h = ripple(x, z, 230, 1) * (4.5 - 3.6 * b["swamp"]) + ripple(x, z, 84, 2) * (1.9 - 1.3 * b["swamp"]) + ripple(x, z, 31, 3) * .4
    h = h + b["mountain"] * (27 * crest(300, 4) + 9 * crest(120, 5)) + b["volcanic"] * (12 * crest(240, 6) + 4 * crest(90, 7))
    h = h + b["steppe"] * 4.5 * np.tanh(ripple(x, z, 210, 8) * 7)
    h = h + 30 * soften(BIOME_MASK["mountain"], x, z) + 9 * soften(BIOME_MASK["volcanic"], x, z) - 3 * soften(BIOME_MASK["swamp"], x, z)
    for cx, cz, r, rise in HILLS:
        h = h + rise * (1 - smooth(0, r, np.hypot(x - cx, z - cz)))
    return h


def curve(points, step=12.0):
    """Catmull-Rom ile yumuşatılmış çizgi."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.linalg.norm(p[i + 1] - p[i]) / step))
        for k in range(n):
            t = k / n
            out.append(.5 * ((2 * p[i]) + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                             + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-2]])


def to_line(x, z, line):
    """Noktaların kırık çizgiye uzaklığı ve en yakın yerin çizgideki sırası (kesirli)."""
    if np.ndim(x) == 2 and x.shape[0] > 400:   # büyük ızgarada kabaca bul, yalnızca yakındaki noktaları kesin hesapla
        far, near = to_line(x[::8, ::8], z[::8, ::8], line)
        grow = lambda v: np.repeat(np.repeat(v, 8, 0), 8, 1)[:x.shape[0], :x.shape[1]].copy()
        far, near = grow(far), grow(near)
        close = far < 110
        far[close], near[close] = to_line(x[close], z[close], line)
        return far, near
    best, near = np.full(np.shape(x), 1e9), np.zeros(np.shape(x))
    for i in range(len(line) - 1):
        a, d = line[i], line[i + 1] - line[i]
        t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / max(1e-9, d @ d), 0, 1)
        far = np.hypot(x - a[0] - t * d[0], z - a[1] - t * d[1])
        near = np.where(far < best, i + t, near)
        best = np.minimum(best, far)
    return best, near


STREAM = {}
for name, (width, pts) in STREAMS.items():
    line = curve(pts)
    level = land(line[:, 0], line[:, 1])
    # Su geri akmaz: seviye kaynaktan ağza yalnızca iner.
    STREAM[name] = (width, line, np.minimum.accumulate(level) - .3)


SEAT = {k: float(land(s["x"], s["z"])) for k, s in S.items()}     # yerin ortasındaki yükseklik
PLANS = plans.all_plans(lambda x, z: biome_share(np.array(float(x)), np.array(float(z))))
SITED = {p.d["id"]: p for p in PLANS if p.d["id"] in S}     # haritada yeri olan planlar
# Göller ve göletler: (x, z, yarıçap, aşama)
LAKES = [(s["x"], s["z"], s["r"], s["stage"]) for s in S.values() if s["kind"] == "lake"] + [(S[k]["x"] + dx, S[k]["z"] + dz, r, S[k]["stage"]) for k, (dx, dz, r) in PONDS.items()]


def height(x, z):
    h = land(x, z)
    for s in S.values():
        if s["kind"] not in ("nature", "lookout", "camp") or s["id"] in SITED or s["id"] in PONDS:
            far = np.hypot(x - s["x"], z - s["z"]) - s["r"]
            h = np.where(far < 24, SEAT[s["id"]] + (h - SEAT[s["id"]]) * smooth(0, 24, far), h)
    for cx, cz, r, _ in LAKES:
        h = h - 1.4 * (1 - smooth(.7 * r, r, np.hypot(x - cx, z - cz)))
    for width, line, level in STREAM.values():
        far, near = to_line(x, z, line)
        bed = np.interp(near, np.arange(len(level)), level) - 1.2 * (1 - smooth(width * .3, width * .7, far))
        h = np.where(far < width + 26, bed + (h - bed) * smooth(width * .6, width + 26, far), h)
    return h


def lay_roads():
    """Yamaca, suya ve yuvalara bedel biçen A*; önceden döşenmiş yolu izlemek ucuzdur, böylece yollar birleşir."""
    n = 2 * HALF[3] // CELL + 1
    axis = np.arange(n) * CELL - HALF[3]
    gx, gz = np.meshgrid(axis, axis)
    h = height(gx, gz)
    # Yol yapının içinden geçmez: surlu yere en yakın kapısından girer ve sokağından ruh taşına varır; zindan, kamp ve
    # mağara girişinde biter. Birden çok yolu olan yuvada hepsi aynı girişte buluşur.
    ways = {k: [[(s["x"], s["z"])]] for k, s in S.items()}
    walls = np.zeros((n, n))
    for k, p in SITED.items():
        x, z = S[k]["x"], S[k]["z"]
        found = p.d["ways"] or [[(0, 0)]]
        if p.d.get("cave"):
            found = [[plans.doorstep(p)]]
        elif len(found[0]) == 1:
            found = found[:1]
        ways[k] = [[(x + u, z + v) for u, v in way] for way in found]
        walls[np.hypot(gx - x, gz - z) < min(math.hypot(*way[0]) for way in found) - 4] = 60
    slope = np.hypot(np.gradient(h, CELL, axis=0), np.gradient(h, CELL, axis=1))
    cost = 1 + 14 * np.clip(slope - .06, 0, None) + 90 * np.clip(slope - .24, 0, None)
    cost += walls
    river = to_line(gx, gz, STREAM["Ağca Çayı"][1])[0]
    cost += np.where(river < 14, 9, 0)
    avoid = {}
    for s in S.values():
        if s["kind"] in ("camp", "fort", "boss", "dungeon", "raid", "cave", "mine", "lake"):
            avoid[s["id"]] = np.where(np.hypot(gx - s["x"], gz - s["z"]) < s["r"] + 30, 12, 0)
    paved = np.ones((n, n))
    out = []
    for grade, a, b in sorted(ROADS, key=lambda r: r[0]):
        c = cost + sum(v for k, v in avoid.items() if k not in (a, b) or k in SITED)
        c = c * paved
        cells = lambda s: {(round((way[0][1] + HALF[3]) / CELL), round((way[0][0] + HALF[3]) / CELL)): way for way in ways[s]}
        starts, goals = cells(a), cells(b)
        seen, came, heap = {c: 0 for c in starts}, {}, [(0, c) for c in starts]
        away = lambda c: min(math.dist(c, goal) for goal in goals)
        while heap:
            f, at = heapq.heappop(heap)
            if at in goals:
                break
            for dz, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                to = (at[0] + dz, at[1] + dx)
                if not (3 <= to[0] < n - 3 and 3 <= to[1] < n - 3):
                    continue
                g = seen[at] + math.hypot(dz, dx) * (c[to] + c[at]) / 2
                if g < seen.get(to, 1e18):
                    seen[to], came[to] = g, at
                    heapq.heappush(heap, (g + .45 * away(to), to))
        path = [at]
        while path[-1] in came:
            path.append(came[path[-1]])
        path.reverse()
        for p in path:
            paved[p] = min(paved[p], .45)
        pts = [(p[1] * CELL - HALF[3], p[0] * CELL - HALF[3]) for p in path]
        way_out, way_in = starts[path[0]], goals[path[-1]]
        pts[0], pts[-1] = way_out[0], way_in[0]
        line = np.array(pts, float)
        for _ in range(3):
            line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
        line = np.concatenate([np.array(way_out[:0:-1], float).reshape(-1, 2), line, np.array(way_in[1:], float).reshape(-1, 2)])
        length = float(np.hypot(*np.diff(line, axis=0).T).sum())
        near = to_line(line[:, 0], line[:, 1], STREAM["Ağca Çayı"][1])[0]
        wet = [i for i in range(1, len(line) - 1) if near[i] < 7 and near[i] <= near[i - 1] and near[i] < near[i + 1]]
        out.append({"class": grade, "from": a, "to": b, "length": round(length), "grade": GRADE[grade],
                    "stage": max(S[a]["stage"], S[b]["stage"]), "points": [[round(float(x), 1), round(float(z), 1)] for x, z in line],
                    "crossings": [[round(float(v), 1) for v in line[i]] for i in wet]})
    return out


def travel(roads):
    links = {}
    for r in roads:
        links.setdefault(r["from"], []).append((r["to"], r["length"]))
        links.setdefault(r["to"], []).append((r["from"], r["length"]))

    def far(a, b):
        best, heap = {a: 0}, [(0, a)]
        while heap:
            d, at = heapq.heappop(heap)
            if at == b:
                return d
            for to, w in links.get(at, []):
                if d + w < best.get(to, 1e9):
                    best[to] = d + w
                    heapq.heappush(heap, (d + w, to))
        return None
    return far


def check(roads):
    say = errors.append
    kinds = {}
    for s in S.values():
        kinds.setdefault((s["zone"], s["kind"]), []).append(s["name"])
        if ZONES[int(zone_index(np.array(float(s["x"])), np.array(float(s["z"]))))] != s["zone"]:
            say(f"{s['name']}: dilimi {s['zone']} değil")
        if max(abs(s["x"]), abs(s["z"])) + s["r"] > HALF[s["stage"]] - 8:
            say(f"{s['name']}: {s['stage']}. aşamanın sınırına taşıyor")
        if s["stage"] > 1 and max(abs(s["x"]), abs(s["z"])) + s["r"] <= HALF[s["stage"] - 1] - 8:
            say(f"{s['name']}: bir önceki aşamaya sığıyor")
        for width, line, _ in STREAM.values():
            gap = float(to_line(np.array(float(s["x"])), np.array(float(s["z"])), line)[0])
            if gap < s["r"] + width * .5 and s["id"] not in ("kozgolu", "uyuyan_ocak", "karatas"):
                say(f"{s['name']}: yatağın içinde ({gap:.0f} m)")
    all_sites = list(S.values())
    for i, a in enumerate(all_sites):
        for b in all_sites[i + 1:]:
            gap = math.dist((a["x"], a["z"]), (b["x"], b["z"])) - a["r"] - b["r"]
            home = {"city", "town", "village", "outpost", "hub"}
            wild = {"camp", "fort", "boss", "dungeon", "raid", "cave", "mine"}
            least = 60 if (a["kind"] in home and b["kind"] in wild) or (b["kind"] in home and a["kind"] in wild) else 12
            if gap < least:
                say(f"{a['name']} - {b['name']}: arası {gap:.0f} m, en az {least}")
    # B17 Harita iskeleti
    count = lambda z, k: len(kinds.get((z, k), []))
    if count("green", "city") != 1 or not 2 <= count("yellow", "town") <= 3 or not 3 <= count("red", "outpost") <= 4:
        say("yerleşim sayıları B17 Harita iskeleti'ne uymuyor")
    if any(count("black", k) for k in ("city", "town", "village", "outpost", "hub", "stone")):
        say("siyahta yerleşim var (B17)")
    for r in roads:
        if r["steep"] > r["grade"] + .08 and r["class"] < 3:
            say(f"yol {r['from']}-{r['to']}: eğimi {r['steep']:.2f}, araba için en çok {r['grade'] + .06:.2f}")
        if r["cut"] > MAX_CUT:
            say(f"yol {r['from']}-{r['to']}: {r['cut']} m yarma, en çok {MAX_CUT}")
        for s in all_sites:
            if s["kind"] in ("camp", "fort", "boss") and s["id"] not in (r["from"], r["to"]) and r["class"] < 3:
                gap = float(to_line(np.array([s["x"]]), np.array([s["z"]]), np.array(r["points"])[:, :2])[0][0]) - s["r"]
                if gap < 24:
                    say(f"yol {r['from']}-{r['to']}: {s['name']} yuvasına {gap:.0f} m")
    # Kaynaşma: hiçbir biyom ya da risk tek köşede toplanmaz; her risk birden çok biyomda, her biyom birden çok riskte bulunur.
    axis = np.arange(-HALF[3] + 5, HALF[3], 10.0)
    gx, gz = np.meshgrid(axis, axis)
    share = biome_share(gx, gz)
    risk, land_of = zone_index(gx, gz), np.argmax(np.stack([share[k] for k in BIOME_MASK]), axis=0)
    corner = (gx > 0) * 1 + (gz > 0) * 2
    mix = {}
    for title, grid, names, other, others in (("risk", risk, ZONES, land_of, list(BIOME_MASK)), ("biome", land_of, list(BIOME_MASK), risk, ZONES)):
        for i, name in enumerate(names):
            here = grid == i
            most = max((here & (corner == c)).sum() for c in range(4)) / here.sum()
            part = {o: round(float((here & (other == j)).sum() / here.sum()), 2) for j, o in enumerate(others)}
            mix[name] = {"area": round(float(here.mean()), 2), "corner": round(float(most), 2), "in": part}
            if most > .6:
                say(f"{name}: alanının %{most * 100:.0f}'i tek köşede, en çok %60")
            if max(part.values()) > .7 or sum(v >= .05 for v in part.values()) < 3:
                say(f"{name}: tek bir {'biyoma' if title == 'risk' else 'riske'} bağlı kalmış {part}")
    # Yoğunluk: açılan alanın her noktası bir yere en çok bu kadar uzaktadır.
    dens = {}
    for stage, half in HALF.items():
        axis = np.arange(-half + 30, half - 29, 20.0)
        gx, gz = np.meshgrid(axis, axis)
        gap = np.min([np.hypot(gx - s["x"], gz - s["z"]) - s["r"] for s in all_sites if s["stage"] <= stage], axis=0)
        i = np.unravel_index(gap.argmax(), gap.shape)
        dens[stage] = {"mean": round(float(np.clip(gap, 0, None).mean())), "worst": round(float(gap.max())), "at": [float(gx[i]), float(gz[i])],
                       "sites": sum(s["stage"] <= stage for s in all_sites), "km2": round((2 * half) ** 2 / 1e6, 2)}
        if gap.max() > 225:
            say(f"{stage}. aşama: {gx[i]:.0f},{gz[i]:.0f} çevresinde {gap.max():.0f} m boşluk")
    return dens, mix


if __name__ == "__main__":
    import ground
    roads = lay_roads()
    head, blocks = ground.bake(roads)
    dens, mix = check(roads)
    import adorn, draw
    drawn = PLANS
    for p in drawn:
        adorn.adorn(p)
    errors += plans.check(drawn)
    far = travel(roads)
    for e in errors:
        print("HATA", e)
    print(json.dumps(dens, ensure_ascii=False))
    print(json.dumps(mix, ensure_ascii=False))
    trips = []
    for a, b in [("akcapinar", "dortyol"), ("akcapinar", "kulkapi"), ("akcapinar", "tozluhan"), ("akcapinar", "kizilkum"), ("akcapinar", "son_ates"), ("tozluhan", "tasocagi"), ("dortyol", "uyuyan_ocak"), ("kulkapi", "bekci")]:
        d = far(a, b)
        trips.append({"from": a, "to": b, "m": d, "walk_min": round(d / WALK / 60, 1), "horse_min": round(d / HORSE / 60, 1), "wagon_min": round(d / WAGON / 60, 1)})
        print(S[a]["name"], "->", S[b]["name"], trips[-1])
    if errors:
        sys.exit(1)
    print("denetim temiz:", len(S), "yer,", len(roads), "yol,", len(drawn), "plan")
    if "--check" not in sys.argv:
        atlas = {"_not": "tools/atlas/build.py üretir; elle değiştirme.", "half": HALF, "paint": {"cell": PAINT, "biome": BIOME_MAP.split(), "risk": RISK_MAP.split(), "biome_key": BIOME_KEY, "risk_key": RISK_KEY}, "hills": HILLS,
                 "streams": [{"name": n, "width": w, "water": n in ground.WATER, "points": [[round(float(p[0]), 1), round(float(p[1]), 1), round(float(l) - ground.WATER_DROP, 2)] for p, l in zip(line, lv)]} for n, (w, line, lv) in STREAM.items()],
                 "ponds": [dict(zip(("x", "z", "r", "stage"), lake)) for lake in LAKES], "sites": list(S.values()), "roads": roads, "trips": trips, "density": dens, "mix": mix, "plans": [p.d for p in drawn]}
        draw.write(ROOT, atlas)
        ground.write(ROOT / "data/world/ground.bin", head, blocks)
