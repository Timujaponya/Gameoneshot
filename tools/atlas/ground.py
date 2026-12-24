"""Zemini pişirir: yükseklik, biyom payı, risk bölgesi, su ve basılmışlık (yol) ızgaraları, data/world/ground.bin.
Oyun (src/core/world/ground_grid.gd) bu dosyadan başka bir şey bilmez: bölgelerin ve biyomların biçimi buradaki
fonksiyonlardan gelir, dilim ya da dikdörtgen varsayılmaz."""
import io, json, zlib
import numpy as np
from PIL import Image
import plans
from build import GRADE, LAKES, S, SEAT, SITED, STREAM, biome_share, height, to_line, zone_index
from carve import far, to_path
from sites import *

STEP = 2                        # yükseklik, biyom, bölge ve su ızgarası, m
EDGE = HALF[3] + 24             # sınırın dışında görünen yamaç da pişer (RegionView.RIM)
UNIT = 256                      # yükseklik adımı 1/256 m
WEAR = 6.0                      # basılmışlık bu uzaklıkta doyar (LookLand.DEPTH)
SHOULDER = {1: 9.0, 2: 7.0, 3: 5.0}  # yolun kenarından araziye geçiş, m; derin yarmada uzar
WATER_DROP, FORD = .35, .35     # su yüzü yatağın kıyısından, sığ geçit su yüzünden bu kadar alçak
WATER = ["Ağca Çayı"]           # suyu olan yataklar; ötekiler kurudur
ROAD_WIDTH = {1: 6.0, 2: 4.5, 3: 2.0}   # yol sınıfının eni, m
CAVES = {k: p for k, p in SITED.items() if "cave" in p.d}
KINDS_OF_GROUND = ["forest", "swamp", "steppe", "mountain", "volcanic"]   # payların sırası; ilki kalan paydır
TONES = {"forest": (74, 84, 56), "swamp": (66, 76, 66), "steppe": (128, 109, 74), "mountain": (112, 120, 122), "volcanic": (62, 54, 52)}


def resample(line, step=2.0):
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    to = np.linspace(0, along[-1], max(2, int(along[-1] / step) + 1))
    return np.stack([np.interp(to, along, line[:, 0]), np.interp(to, along, line[:, 1])], 1), to


def nearby(line, origin, step, side, reach):
    """Çizginin çevresindeki pencere: dilimi, çizgiye uzaklık ve en yakın yerin çizgideki kesirli sırası."""
    low = np.clip(np.floor((line.min(0) - reach - origin) / step).astype(int), 0, side)
    high = np.clip(np.ceil((line.max(0) + reach - origin) / step).astype(int) + 1, 0, side)
    best = np.full((high[1] - low[1], high[0] - low[0]), 1e9)
    near = np.zeros(best.shape)
    for i in range(len(line) - 1):
        a, d = line[i], line[i + 1] - line[i]
        lo = np.maximum(np.floor((np.minimum(a, a + d) - reach - origin) / step).astype(int), low)
        hi = np.minimum(np.ceil((np.maximum(a, a + d) + reach - origin) / step).astype(int) + 1, high)
        if (hi <= lo).any():
            continue
        x = origin + np.arange(lo[0], hi[0]) * step - a[0]
        z = (origin + np.arange(lo[1], hi[1]) * step - a[1])[:, None]
        t = np.clip((x * d[0] + z * d[1]) / max(1e-9, d @ d), 0, 1)
        far = np.hypot(x - t * d[0], z - t * d[1])
        part = np.s_[lo[1] - low[1]:hi[1] - low[1], lo[0] - low[0]:hi[0] - low[0]]
        closer = far < best[part]
        best[part] = np.where(closer, far, best[part])
        near[part] = np.where(closer, i + t, near[part])
    return np.s_[low[1]:high[1], low[0]:high[0]], best, near


def sample(grid, p):
    """Oyunla aynı ara değer: kare, sağ üst - sol alt köşegeninden iki üçgene bölünür."""
    at = np.clip((np.asarray(p, float) + EDGE) / STEP, 0, grid.shape[0] - 1.001)
    i, j = np.floor(at[:, 0]).astype(int), np.floor(at[:, 1]).astype(int)
    u, v = at[:, 0] - i, at[:, 1] - j
    a, b, c, d = grid[j, i], grid[j, i + 1], grid[j + 1, i], grid[j + 1, i + 1]
    return np.where(u + v < 1, a + u * (b - a) + v * (c - a), d + (1 - u) * (c - d) + (1 - v) * (b - d))


def grade_roads(h, roads):
    """Kavşakta sonraki yolun omzu öncekinin kesitine basar; araba yolları düzelene dek birkaç kez geçilir."""
    lines = [resample(np.array(r["points"], float)[:, :2])[0] for r in roads]
    raw = [sample(h, line) for line in lines]
    for _ in range(4):
        level_roads(h, roads)
    for r, line, was in zip(roads, lines, raw):
        now = sample(h, line)
        r["cut"] = round(float(np.abs(now - was).max()), 1)
        r["steep"] = round(float((np.abs(np.diff(now)) / np.maximum(.1, np.hypot(*np.diff(line, axis=0).T))).max()), 2)


def level_roads(h, roads):
    """Yolları sınıf sırasıyla zemine işler: eğimi sınırı geçmeyen, araziye en yakın kesit. Sonraki yol öncekinin üstüne
    oturur, böylece kavşakta basamak kalmaz. Yolun kesiti roads içine yazılır."""
    for r in sorted(roads, key=lambda r: r["class"]):
        line, along = resample(np.array(r["points"], float)[:, :2])
        was = sample(h, line)
        gap = np.abs(along[:, None] - along[None]) * r["grade"]
        level = ((was[None] + gap).min(1) + (was[None] - gap).max(1)) / 2
        for name in WATER:
            width, bed, surface = STREAM[name]
            far, near = to_line(line[:, 0], line[:, 1], bed)
            wet = far < width * .56
            if wet.any():       # sığ geçit: yol suyun altından geçer
                ford = np.interp(near[wet], np.arange(len(surface)), surface) - WATER_DROP - FORD
                level = np.clip(level, (ford[None] - gap[:, wet]).max(1), (ford[None] + gap[:, wet]).min(1))
        half = ROAD_WIDTH[r["class"]] / 2 + 1
        cut = np.abs(level - was)
        shoulder = np.maximum(SHOULDER[r["class"]], 2.6 * cut)
        part, far, near = nearby(line, -EDGE, STEP, h.shape[0], half + shoulder.max())
        at = np.arange(len(line))
        t = np.clip((far - half) / np.interp(near, at, shoulder), 0, 1)
        h[part] += (np.interp(near, at, level) - h[part]) * (1 - t * t * (3 - 2 * t))
        r["width"] = ROAD_WIDTH[r["class"]]
    for r in roads:         # atlas.json'un yol noktaları, işlenmiş zeminin yüksekliğiyle
        points = np.array(r["points"], float)[:, :2]
        r["points"] = [[round(float(x), 1), round(float(z), 1), round(float(y), 1)] for (x, z), y in zip(points, sample(h, points))]


def cave_span(key, plan, x, z):
    """Mağara zemininin kenarına uzaklık; içeride eksi. Ağızlar dışarı doğru sürer ki tepe girişi kapatmasın."""
    u, v = x - S[key]["x"], z - S[key]["z"]
    edge = np.full(np.shape(u), 1e9)
    inside = np.zeros(np.shape(u), bool)
    for ring in plan.d["floor"]:
        edge = np.minimum(edge, to_path(u, v, ring + ring[:1]))
        inside ^= far(("poly", ring), u, v) < 0
    way = np.min([to_path(u, v, [m[2][0], tuple(np.array(m[2][0]) + (np.array(m[2][1]) - m[2][0]) * 4)]) - m[1] / 2 for m in plan.mouths], 0)
    return np.minimum(np.where(inside, -edge, edge), way)


def dig_caves(h, gx, gz):
    """Mağaranın çevresini dam boyunca yükseltir, içini yerin düzlüğünde bırakır: yarık kazılmış, üstü örtülmüş olur.
    Yamaç duvar kayalarının ardında, zeminden bir kare (2 m) ötede başlar; yoksa ara değer içeriyi de eğer."""
    rise = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    for key, plan in CAVES.items():
        half, seat = plan.d["half"], float(SEAT[key])
        away = np.hypot(gx - S[key]["x"], gz - S[key]["z"])
        near = away < half + 26
        span = cave_span(key, plan, gx[near], gz[near])
        want = seat + (plan.d["cave"] + .5) * rise(2, 4.8, span) * (1 - rise(8, 22, span))
        h[near] += (want - h[near]) * (1 - rise(half + 2, half + 24, away[near]))


def paint_wear(roads):
    side = EDGE * 2             # 1 m; değer karenin ortasındadır
    wear = np.full((side, side), -WEAR)
    lines = [(resample(np.array(r["points"], float)[:, :2])[0], r["width"] / 2) for r in roads] + [(STREAM[n][1], STREAM[n][0] * .56) for n in WATER]
    for line, half in lines:
        part, gap, _ = nearby(line, .5 - EDGE, 1, side, half + WEAR)
        wear[part] = np.maximum(wear[part], half - gap)
    for x, z, r, _ in LAKES:
        part, gap, _ = nearby(np.array([[x, z]] * 2, float), .5 - EDGE, 1, side, r + WEAR)
        wear[part] = np.maximum(wear[part], r - 1 - gap)
    axis = np.arange(side) + .5 - EDGE
    for key, plan in CAVES.items():
        half = plan.d["half"] + 3
        i, j = (np.abs(axis - S[key][k]) < half for k in "xz")
        x, z = np.meshgrid(axis[i], axis[j])
        wear[np.ix_(j, i)] = np.maximum(wear[np.ix_(j, i)], 1 - cave_span(key, plan, x, z))
    for key, plan in SITED.items():     # sokak, meydan, avlu ve damsız zindanın zemini
        d = plan.d
        half = d["half"] + 10
        i, j = (np.abs(axis - S[key][k]) < half for k in "xz")
        x, z = np.meshgrid(axis[i] - S[key]["x"], axis[j] - S[key]["z"])
        bare = np.full(x.shape, -WEAR)
        for st in d["streets"]:
            bare = np.maximum(bare, st["w"] / 2 - .4 - to_path(x, z, st["points"]))
        for a in d["areas"]:
            if a["kind"] in ("plaza", "court", "arena"):
                ring = a.get("points") or plans.corners(a)[0]
                bare = np.maximum(bare, (-.2 if a["kind"] != "arena" else -2.5) - far(("poly", ring), x, z))
        if "floor" in d and "cave" not in d:
            inside = np.zeros(x.shape, bool)
            edge = np.full(x.shape, 1e9)
            for ring in d["floor"]:
                edge = np.minimum(edge, to_path(x, z, ring + ring[:1]))
                inside ^= far(("poly", ring), x, z) < 0
            bare = np.maximum(bare, np.where(inside, edge, -edge))
        wear[np.ix_(j, i)] = np.maximum(wear[np.ix_(j, i)], bare)
    return np.round((np.clip(wear, -WEAR, WEAR) + WEAR) / (2 * WEAR) * 255).astype("u1")


def paint_water(gx, gz):
    water = np.zeros(gx.shape)
    for name in WATER:
        width, line, _ = STREAM[name]
        water = np.maximum(water, np.clip((width * .56 - to_line(gx, gz, line)[0]) / STEP + .5, 0, 1))
    for x, z, r, _ in LAKES:
        water = np.maximum(water, np.clip((r - np.hypot(gx - x, gz - z)) / STEP + .5, 0, 1))
    return np.round(water * 255).astype("u1")


def shares(gx, gz):
    """Biyom payları, build.biome_share ne verirse: sınırın biçimi ve karışma eni orada belirlenir. Dört kanal; kalanı ormandır."""
    part = biome_share(gx, gz)
    out = np.stack([np.floor(part[k] * 255 + .5) for k in KINDS_OF_GROUND[1:]], -1).astype(int)
    over = np.maximum(out.sum(-1) - 255, 0)     # yuvarlama toplamı aşırmasın
    np.put_along_axis(out, out.argmax(-1)[..., None], out.max(-1)[..., None] - over[..., None], -1)
    return out.astype("u1")


def picture(h, share, water, wear):
    """Oyun içi haritanın kuşbakışı resmi."""
    part = share / 255.0
    part = np.concatenate([1 - part.sum(-1, keepdims=True), part], -1)
    rgb = part @ np.array([TONES[k] for k in KINDS_OF_GROUND], float)
    dz, dx = np.gradient(h, STEP)
    rgb *= np.clip(1 + (dx + dz) * 1.05, .45, 1.5)[..., None]
    road = np.asarray(Image.fromarray(wear).resize(h.shape[::-1], Image.BILINEAR)) / 255.0
    road = np.clip((road - .4) * 8 + .5, 0, 1)[..., None] * .9      # gerçek eninden biraz geniş: küçülünce okunsun
    rgb = rgb * (1 - road) + np.array([190, 166, 122.0]) * road
    wet = water[..., None] / 255.0
    rgb = rgb * (1 - wet) + np.array([70, 104, 114.0]) * wet
    out = io.BytesIO()
    Image.fromarray(np.clip(rgb, 0, 255).astype("u1")).save(out, "JPEG", quality=88)
    return out.getvalue()


def seal(grid):
    """10.000 noktanın yüksekliğinden tam sayı mühür; oyun aynısını bulmalıdır (tests/unit/test_ground.gd)."""
    i = np.arange(10000, dtype=np.int64)
    p = np.stack([(i * 7919 % 20001) / 8 - HALF[3], (i * 104729 % 20001) / 8 - HALF[3]], 1)
    return int((np.round(sample(grid.astype(float), p) * 16).astype(np.int64) * (i % 97 + 1)).sum())


def bake(roads):
    side = EDGE * 2 // STEP + 1
    axis = np.arange(side) * float(STEP) - EDGE
    gx, gz = np.meshgrid(axis, axis)
    h = height(gx, gz)
    dig_caves(h, gx, gz)
    grade_roads(h, roads)
    if np.abs(h).max() * UNIT > 32767:
        raise SystemExit("yükseklik 16 bite sığmıyor: %.0f m" % np.abs(h).max())
    tall = np.round(h * UNIT).astype("<i2")
    share, water, wear = shares(gx, gz), paint_water(gx, gz), paint_wear(roads)
    slope = np.hypot(*np.gradient(h, STEP))[12:-12, 12:-12]
    print("zemin: %.0f..%.0f m, eğim ortancası %.2f, %%99'u %.2f, en dik %.2f" % (h.min(), h.max(), np.median(slope), np.quantile(slope, .99), slope.max()))
    return {"half": HALF[3], "edge": EDGE, "step": STEP, "unit": UNIT, "biomes": KINDS_OF_GROUND, "zones": ZONES, "seal": seal(tall)}, {
        "height": tall.tobytes(), "share": share.tobytes(), "zone": zone_index(gx, gz).astype("u1").tobytes(), "water": water.tobytes(),
        "wear": wear.tobytes(), "picture": picture(h, share, water, wear)}


def write(path, head, blocks):
    """"YZMN", başlığın uzunluğu (u32), JSON başlık, zlib blokları."""
    packed = {k: zlib.compress(v, 9) for k, v in blocks.items()}
    text = json.dumps(head | {"blocks": [[k, len(packed[k]), len(blocks[k])] for k in blocks]}, separators=(",", ":")).encode()
    path.write_bytes(b"YZMN" + len(text).to_bytes(4, "little") + text + b"".join(packed.values()))
    print("ground.bin: %.1f MB (%s)" % (path.stat().st_size / 1e6, ", ".join("%s %.0f KB" % (k, len(v) / 1e3) for k, v in packed.items())))
