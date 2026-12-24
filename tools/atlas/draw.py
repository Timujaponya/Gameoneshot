"""Atlasın çizimleri: kabartma haritası, atlas.json ve tarayıcıda açılan atlas sayfası."""
import base64, io, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from sites import *

PX = 1250      # kabartmanın kenarı, piksel (2 m)
SPAN = 1300    # çizilen yarı kenar; dünyanın dışındaki yamaç da görünür
TONES = {"forest": (74, 84, 56), "swamp": (66, 76, 66), "steppe": (128, 109, 74), "mountain": (98, 106, 108), "volcanic": (62, 54, 52)}


def noise(n, cells, seed):
    rnd = np.random.default_rng(seed).random((cells, cells)).astype("f4")
    return np.asarray(Image.fromarray(rnd).resize((n, n), Image.BICUBIC))


def relief():
    from build import S, biome_share, height, to_line, STREAM
    axis = (np.arange(PX) + .5) / PX * 2 * SPAN - SPAN
    gx, gz = np.meshgrid(axis, axis)
    grow = lambda v: np.asarray(Image.fromarray(v.astype("f4")).resize((PX, PX), Image.BICUBIC))
    half = gx[::2, ::2] + SPAN / PX, gz[::2, ::2] + SPAN / PX
    h = grow(height(*half))
    wob = (noise(PX, 26, 1) - .5) * 130 + (noise(PX, 90, 2) - .5) * 60
    share = {k: np.clip(grow(v), 0, None) for k, v in biome_share(*half).items()}
    total = sum(share.values())
    rgb = sum((share[k] / total)[..., None] * np.array(TONES[k], float) for k in share)
    grain = (noise(PX, 160, 3) - .5) * 14 + (noise(PX, 420, 4) - .5) * 12
    rgb += grain[..., None]
    snow = np.clip((h - 34 + (noise(PX, 70, 5) - .5) * 24) / 34, 0, 1) * (share["mountain"] / total)
    rgb = rgb * (1 - snow[..., None]) + np.array([206, 214, 217.0]) * snow[..., None]
    gy, gxx = np.gradient(h, 2 * SPAN / PX)
    light = np.clip(1 + (-(gxx * -.62) - (gy * -.62)) * -1.7, .4, 1.5)
    far = np.maximum(np.abs(gx), np.abs(gz)) - HALF[3]
    rgb *= light[..., None]
    river, near = to_line(gx, gz, STREAM["Ağca Çayı"][1])
    a = np.clip((9 * np.clip(near / 16, .2, 1) - river) / 5, 0, 1)[..., None]      # kaynağında incedir
    rgb = rgb * (1 - a) + np.array([70, 104, 114.0]) * a
    lava = to_line(gx + wob * .08, gz + wob * .08, STREAM["Köz Yatağı"][1])[0]
    a = np.clip((13 - lava) / 8, 0, 1)[..., None]
    rgb = rgb * (1 - a) + (np.array([44, 34, 32.0]) + np.clip(noise(PX, 420, 8) - .62, 0, 1)[..., None] * np.array([520, 190, 60.0])) * a
    for key, r, tone in (("ulu_gol", 55, (66, 98, 108)), ("kozgolu", 26, (168, 72, 34)), ("uyuyan_ocak", 22, (190, 84, 38)), ("tuz_tavasi", 50, (205, 196, 176)), ("aglayan", 9, (66, 98, 108)), ("setalti", 9, (90, 124, 134)), ("vaha", 8, (70, 110, 112)), ("kukurt", 10, (150, 158, 96))):
        x, z = S[key]["x"], S[key]["z"]
        a = np.clip((r - np.hypot(gx - x, gz - z) + (noise(PX, 60, 12) - .5) * r * 1.1) / 5, 0, 1)[..., None]
        rgb = rgb * (1 - a) + np.array(tone, float) * a
    edge = np.clip(far / 40, 0, 1)[..., None]
    rgb = rgb * (1 - edge) + np.array([24, 28, 26.0]) * edge
    img = Image.fromarray(np.clip(rgb, 0, 255).astype("u1"))
    # Ağaç ve kayalar: her biyomun kendi sıklığında, yerleşim ve yolların dışında.
    pen = ImageDraw.Draw(img, "RGBA")
    rnd = np.random.default_rng(9)
    kinds = list(share)
    which = np.argmax(np.stack([share[k] for k in kinds]), axis=0)
    clump = noise(PX, 60, 6)
    pts = rnd.integers(4, PX - 4, (30000, 2))
    pts = pts[np.argsort(pts[:, 1])]
    chance = {"forest": .95, "swamp": .3, "steppe": .06, "mountain": .5, "volcanic": .16}
    dark = {"forest": (38, 50, 34), "swamp": (44, 54, 44), "steppe": (98, 84, 50), "mountain": (52, 66, 64), "volcanic": (30, 27, 27)}
    lit = {"forest": (88, 102, 62), "swamp": (84, 94, 72), "steppe": (142, 126, 78), "mountain": (112, 130, 126), "volcanic": (70, 60, 57)}
    town = np.min([np.hypot(gx - s[4], gz - s[5]) - s[6] for s in SITES], axis=0) < 7
    for (px, py), roll in zip(pts, rnd.random(len(pts))):
        k = kinds[which[py, px]]
        if town[py, px] or far[py, px] > -6 or river[py, px] < 14 or lava[py, px] < 16 or roll > chance[k] * (clump[py, px] * 2 - .35) or h[py, px] > 74:
            continue
        r = 2 + roll * 1.6
        pen.ellipse((px - r + 1.6, py - r + 1.8, px + r + 1.6, py + r + 1.8), (12, 16, 14, 90))
        pen.ellipse((px - r, py - r, px + r, py + r), dark[k])
        pen.ellipse((px - r, py - r, px + r * .25, py + r * .25), lit[k])
    return img


def risk_lines():
    """Risk bölgelerinin sınır çizgileri ve renkli örtüsü için kapalı halkalar."""
    from build import zone_index
    from carve import rings, thin
    axis = np.arange(-HALF[3] - 10, HALF[3] + 11, 10.0)
    zone = zone_index(*np.meshgrid(axis, axis))
    out = {}
    for i, name in enumerate(ZONES):
        d = np.where(zone == i, -1.0, 1.0)
        d = (d + np.roll(d, 1, 0) + np.roll(d, -1, 0) + np.roll(d, 1, 1) + np.roll(d, -1, 1)) / 5
        d[[0, -1]], d[:, [0, -1]] = 1, 1
        d[d == 0] = .01
        out[name] = [[[round(float(x)), round(float(z))] for x, z in thin(ring, 4)] for ring in rings(axis, d) if len(ring) > 24]
    return out


def write(root, atlas):
    out = root / "data/world"
    out.mkdir(parents=True, exist_ok=True)
    lines = ",\n".join(f'"{k}": ' + ("[\n" + ",\n".join(json.dumps(v, ensure_ascii=False, separators=(",", ":")) for v in part) + "\n]" if isinstance(part, list) else json.dumps(part, ensure_ascii=False)) for k, part in atlas.items())
    (out / "atlas.json").write_text("{\n" + lines + "\n}\n", encoding="utf-8")
    raw = io.BytesIO()
    relief().save(raw, "JPEG", quality=86)
    page = (root / "tools/atlas/page.html").read_text(encoding="utf-8")
    data = json.dumps({k: v for k, v in atlas.items() if k not in ("hills", "paint")} | {"kinds": KINDS, "span": SPAN, "risk": risk_lines()}, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    (root / "out").mkdir(exist_ok=True)
    (root / "out/atlas.html").write_text(page.replace("/*ATLAS*/null", data).replace("RELIEF", "data:image/jpeg;base64," + base64.b64encode(raw.getvalue()).decode()), encoding="utf-8")
    (root / "out/relief.jpg").write_bytes(raw.getvalue())
