"""Ground, effect and decal textures by Claude (docs/ART_GUIDE.md). Needs numpy, scipy and pillow.
Run: python claude_textures.py [name ...]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[1]
MAKERS = {}


def texture(make):
    MAKERS[make.__name__] = make
    return make


def rgb(code):
    return np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)]) / 255


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cloud(size, scale, seed, stretch=(1, 1)):
    """Tileable soft noise, 0..1 with an even spread. scale: feature size in pixels."""
    noise = np.random.default_rng(seed).normal(size=(size, size))
    soft = ndimage.gaussian_filter(noise, (scale * stretch[0], scale * stretch[1]), mode="wrap")
    return np.argsort(np.argsort(soft, axis=None)).reshape(size, size) / size ** 2


def cells(size, count, seed, warp=0.0):
    """Tileable Voronoi: distance to nearest and second nearest point, and the cell's number."""
    rng = np.random.default_rng(seed)
    points = rng.random((count, 2)) * size
    ghosts = np.concatenate([points + [dx * size, dy * size] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    y, x = np.mgrid[:size, :size].astype(float)
    if warp:
        x = x + (cloud(size, 14, seed + 1) - .5) * warp
        y = y + (cloud(size, 14, seed + 2) - .5) * warp
    far, who = cKDTree(ghosts).query(np.stack([x, y], -1).reshape(-1, 2), k=2)
    return far[:, 0].reshape(size, size), far[:, 1].reshape(size, size), who[:, 0].reshape(size, size) % count


def save(name, color, alpha=None):
    color = np.broadcast_to(color, (*np.shape(alpha), 3)) if alpha is not None and np.ndim(color) == 1 else color
    data = color if alpha is None else np.concatenate([color, np.clip(alpha, 0, 1)[..., None]], -1)
    data = (np.clip(data, 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(data).save(OUT / (name + ".png"))
    tone = data[..., :3].reshape(-1, 3).mean(0) / 255
    print(f"TEX {name}: {data.shape[1]}x{data.shape[0]}, tone {tone.round(3).tolist()}, spread {data[..., :3].mean(-1).std() / 255:.3f}")


def stamp(size, count, seed, shape):
    """Draws count small wrapped strokes; returns 0..1 coverage. shape(draw, rng, x, y)."""
    big = 2
    image = Image.new("L", (size * big, size * big))
    draw = ImageDraw.Draw(image)
    rng = np.random.default_rng(seed)
    for _ in range(count):
        x, y = rng.random(2) * size
        state = rng.bit_generator.state
        for dx in (-size, 0, size):
            for dy in (-size, 0, size):
                rng.bit_generator.state = state
                shape(draw, rng, (x + dx) * big, (y + dy) * big)
    return np.asarray(image.resize((size, size), Image.LANCZOS)) / 255


def pebbles(size, count, seed, low, high):
    def one(draw, rng, x, y):
        r, wide, tint = rng.uniform(low, high) * 2, rng.uniform(.7, 1.3), rng.uniform(.55, 1)
        turn = rng.uniform(0, 3.14)
        points = []
        for a in np.linspace(0, 2 * np.pi, 8)[:-1]:
            k = rng.uniform(.85, 1.1) * r
            px, py = np.cos(a) * k * wide, np.sin(a) * k
            points.append((x + px * np.cos(turn) - py * np.sin(turn), y + px * np.sin(turn) + py * np.cos(turn)))
        draw.polygon(points, fill=int(255 * tint))
    return stamp(size, count, seed, one)


def tufts(size, count, seed, long, blades=7):
    def one(draw, rng, x, y):
        for _ in range(blades):
            a, r = rng.uniform(0, 2 * np.pi), rng.uniform(.5, 1) * long * 2
            tip = (x + np.cos(a) * r, y + np.sin(a) * r)
            w = r * .09
            side = (-np.sin(a) * w, np.cos(a) * w)
            draw.polygon([(x + side[0], y + side[1]), tip, (x - side[0], y - side[1])], fill=int(rng.uniform(110, 255)))
    return stamp(size, count, seed, one)


@texture
def tex_ground_snow_albedo():
    n = 1024
    drift = cloud(n, 46, 1, (.45, 1.6))
    fine = cloud(n, 9, 2, (.5, 1.5))
    color = mix(rgb("7E93A3") * .62, rgb("A9AEB0") * .62, step(.15, .85, drift))
    color = mix(color, rgb("D5D9DA") * .6, .55 * step(.6, .95, fine))
    ripple = step(.47, .5, drift) * (1 - step(.5, .56, drift))
    color = mix(color, rgb("5C7082") * .62, .35 * ripple)
    stones = pebbles(n, 26, 3, 5, 13)
    color = mix(color, rgb("55595A") * .8, .8 * step(.3, .5, stones))
    save("tex_ground_snow_albedo", color)


@texture
def tex_ground_steppe_albedo():
    n = 1024
    base = cloud(n, 40, 11)
    fine = cloud(n, 7, 12)
    color = mix(rgb("4A3F33"), rgb("5E4E36"), step(.2, .8, base))
    color = mix(color, rgb("6E5B3A"), .45 * step(.55, .9, fine))
    color = mix(color, rgb("3B3128"), .5 * step(.75, .95, cloud(n, 16, 13)))
    dry = tufts(n, 420, 14, 15)
    color = mix(color, rgb("7D693F"), .62 * dry * step(.25, .6, base))
    dark = tufts(n, 200, 15, 13)
    color = mix(color, rgb("463C26"), .7 * dark)
    stones = pebbles(n, 60, 16, 3, 9)
    color = mix(color, rgb("6B6555"), .8 * step(.3, .5, stones))
    save("tex_ground_steppe_albedo", color)


@texture
def tex_ground_volcanic_albedo():
    n = 1024
    near, second, who = cells(n, 70, 21, 46)
    edge = second - near
    tint = np.random.default_rng(22).random(70)[who]
    color = mix(rgb("2E2B2B"), rgb("423B39"), tint)
    color = mix(color, rgb("4B4545"), .6 * step(.5, .95, cloud(n, 22, 23)))
    color = mix(color, rgb("5A5250"), .5 * step(9, 16, edge) * (1 - step(16, 34, edge)))
    color = mix(color, rgb("171313"), 1 - step(3, 9, edge))
    ember = (1 - step(1, 5, edge)) * step(.8, .97, cloud(n, 40, 24))
    color = mix(color, rgb("7A3320"), .8 * ember)
    grit = pebbles(n, 160, 25, 2, 6)
    color = mix(color, rgb("5E5654"), .6 * step(.3, .5, grit))
    save("tex_ground_volcanic_albedo", color)


@texture
def tex_ground_swamp_albedo():
    n = 1024
    base = cloud(n, 38, 31)
    color = mix(rgb("33301F"), rgb("3E4634"), step(.2, .8, base))
    color = mix(color, rgb("4C5638"), .55 * step(.6, .92, cloud(n, 10, 32)))
    wet = cloud(n, 30, 33)
    color = mix(color, rgb("20282A"), .85 * step(.83, .87, wet))
    color = mix(color, rgb("56604A"), .45 * step(.795, .82, wet) * (1 - step(.83, .85, wet)))
    leaves = pebbles(n, 190, 34, 3, 8)
    color = mix(color, rgb("5A5230"), .65 * step(.3, .5, leaves) * (1 - step(.83, .87, wet)))
    moss = tufts(n, 260, 35, 10, 6)
    color = mix(color, rgb("5F6B3E"), .55 * moss * (1 - step(.8, .86, wet)))
    save("tex_ground_swamp_albedo", color)


@texture
def tex_charred_wood_albedo():
    n = 512
    grain = cloud(n, 6, 41, (7, .5))
    color = mix(rgb("120F0E"), rgb("2B2523"), grain)
    near, second, _ = cells(n, 90, 42, 20)
    crack = 1 - step(1.5, 5, second - near)
    color = mix(color, rgb("060505"), crack)
    color = mix(color, rgb("4B4545"), .55 * step(.86, .97, cloud(n, 12, 43)))
    ember = crack * step(.88, .98, cloud(n, 26, 44))
    color = mix(color, rgb("8A3A1C"), .7 * ember)
    save("tex_charred_wood_albedo", color)


def cracks(name, thick, thin_from, bare):
    n = 512
    near, second, _ = cells(n, 9, 51, 70)
    wide = (2 + 7 * cloud(n, 40, 52)) * thick
    alpha = 1 - step(wide * .5, wide, second - near)
    near, second, _ = cells(n, 34, 53, 50)
    thin = 1 - step(.8 * thick, 3 * thick, second - near)
    alpha = np.maximum(alpha, thin * step(thin_from, thin_from + .12, cloud(n, 34, 54)))
    save(name, rgb("0C0A09"), alpha * step(bare, bare + .2, cloud(n, 50, 55)))


@texture
def tex_crack_albedo():
    cracks("tex_crack_albedo", 1, .5, .1)


@texture
def tex_crack_deep_albedo():
    cracks("tex_crack_deep_albedo", 2.4, .15, -.2)


def polar(n):
    y, x = (np.mgrid[:n, :n] + .5) / n * 2 - 1
    return np.hypot(x, y), np.arctan2(y, x), x, y


@texture
def tex_ward_ring():
    n, big = 512, 2048
    image = Image.new("L", (big, big))
    draw = ImageDraw.Draw(image)
    c = big / 2

    def circle(r, w):
        draw.ellipse([c - r * c, c - r * c, c + r * c, c + r * c], outline=255, width=int(w * c))
    circle(.96, .02)
    circle(.74, .012)
    circle(.70, .008)
    strokes = [[(0, -1, 0, 1), (0, -1, .6, -.4)], [(-.5, -1, .5, 1), (.5, -1, -.5, 1)], [(0, -1, 0, 1), (-.6, 0, .6, 0), (-.6, 0, 0, -1)],
               [(-.5, 1, 0, -1), (0, -1, .5, 1), (-.3, .2, .3, .2)], [(-.5, -1, -.5, 1), (-.5, -1, .5, -.3), (.5, -.3, -.5, .3)],
               [(0, -1, .6, 0), (.6, 0, 0, 1), (0, 1, -.6, 0), (-.6, 0, 0, -1)]]
    for i in range(18):
        a = i / 18 * 2 * np.pi
        for x0, y0, x1, y1 in strokes[i % 6]:
            line = []
            for x, y in ((x0, y0), (x1, y1)):
                r, t = .85 - y * .065, a + x * .075
                line.append((c + np.cos(t) * r * c, c + np.sin(t) * r * c))
            draw.line(line, fill=255, width=26)
    for k in range(2):
        points = [(c + np.cos(a) * .7 * c, c + np.sin(a) * .7 * c) for a in np.arange(3) / 3 * 2 * np.pi + k * np.pi / 3]
        draw.line(points + points[:2], fill=170, width=12)
    alpha = np.asarray(image.resize((n, n), Image.LANCZOS)) / 255
    glow = ndimage.gaussian_filter(alpha, 6)
    save("tex_ward_ring", np.ones(3), np.maximum(alpha, glow * .9))


@texture
def tex_smoke_puff():
    n = 256
    r, _, x, y = polar(n)
    warp = (cloud(n, 16, 62) - .5) * .5 + (cloud(n, 6, 63) - .5) * .22
    body = step(1.0, .15, r + warp)
    alpha = body * step(1, .8, r) * (.6 + .4 * cloud(n, 12, 64))
    shade = .6 + .4 * step(.7, -.7, y + warp * 1.5)
    save("tex_smoke_puff", np.repeat(shade[..., None], 3, -1), ndimage.gaussian_filter(alpha, 1.5))


@texture
def tex_flame_sheet():
    """4 x 4 frames, left to right and top to bottom; the last frame leads into the first."""
    n, side = 256, 4
    sheet = np.zeros((n * side, n * side, 4))
    y, x = (np.mgrid[:n, :n] + .5) / n
    x = x * 2 - 1
    up = 1 - y
    size = 512
    coarse, fine = cloud(size, 26, 71, (1.7, 1)), cloud(size, 11, 72, (1.5, 1))
    rows, cols = np.mgrid[:n, :n]
    for f in range(side * side):
        shift = f * size // 16
        a = coarse[(rows + shift) % size, cols]
        b = fine[(rows + 2 * shift) % size, cols + 128]
        wave = (a - .5) * .75 + (b - .5) * .4
        body = .62 * np.sqrt(np.clip(1 - up, 0, 1)) * step(-.04, .16, up)
        heat = body - np.abs(x + (a - .5) * .5 * up) + wave * (.25 + .75 * up) * .75 - .12 * up
        heat *= step(1, .75, np.abs(x)) * step(1, .86, up)
        color = mix(np.broadcast_to(rgb("8E2A10"), (n, n, 3)), rgb("E0702C"), step(.02, .16, heat))
        color = mix(color, rgb("F2A94A"), step(.14, .32, heat))
        color = mix(color, rgb("FFE9A8"), step(.32, .52, heat))
        r, c = divmod(f, side)
        sheet[r * n:(r + 1) * n, c * n:(c + 1) * n] = np.concatenate([color, step(0, .09, heat)[..., None]], -1)
    save("tex_flame_sheet", sheet[..., :3], sheet[..., 3])


@texture
def tex_snowflake():
    n = 128
    r, a, _, _ = polar(n)
    arms = np.abs(np.cos(3 * a)) ** 14
    branch = step(.1, .0, np.abs(((r * 5) % 1) - .5) - .3) * np.abs(np.cos(3 * a)) ** 5
    alpha = np.maximum(step(.5, .0, r) * .9, np.maximum(arms, branch * .6) * step(.95, .3, r))
    save("tex_snowflake", np.ones(3), ndimage.gaussian_filter(alpha, 2.2))


@texture
def tex_ash_flake():
    n = 128
    r, a, x, y = polar(n)
    ragged = .62 + .16 * np.sin(3 * a + 1) + .1 * np.sin(7 * a) + .07 * np.sin(11 * a + 2)
    d = np.hypot(x * 1.25, y * .8) / ragged
    tone = .72 + .28 * cloud(n, 10, 81)
    save("tex_ash_flake", np.repeat(tone[..., None], 3, -1), step(1, .8, d) * (.75 + .25 * cloud(n, 7, 82)))


@texture
def tex_dust_puff():
    n = 128
    r, _, _, _ = polar(n)
    save("tex_dust_puff", np.ones(3), step(1, .1, r) * (.45 + .55 * cloud(n, 13, 91)))


@texture
def tex_tracks_atlas():
    """Five 128 px marks: foot, paw, blood, struggle, ash. Forward is up. White, shape in alpha."""
    n, big = 128, 4
    whole = Image.new("L", (n * 5, n))
    rng = np.random.default_rng(101)

    def ell(d, x, y, rx, ry, turn=0.0, tone=255):
        pts = [(rx * np.cos(t), ry * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 22)]
        d.polygon([((x + p * np.cos(turn) - q * np.sin(turn)) * n * big, (y + p * np.sin(turn) + q * np.cos(turn)) * n * big)
                   for p, q in pts], fill=tone)
    for slot in range(5):
        tile = Image.new("L", (n * big, n * big))
        d = ImageDraw.Draw(tile)
        if slot == 0:
            for s in (-1, 1):
                x, y = .5 + .14 * s, .5 + .2 * s
                ell(d, x, y - .06, .062, .1, .08 * s)
                ell(d, x - .005 * s, y + .1, .046, .05)
                for k in range(3):
                    d.line([((x - .05) * n * big, (y - .1 + k * .045) * n * big), ((x + .05) * n * big, (y - .1 + k * .045) * n * big)], fill=120, width=7)
        elif slot == 1:
            for s in (-1, 1):
                x, y = .5 + .16 * s, .5 + .2 * s
                ell(d, x, y + .04, .068, .055)
                for k in range(4):
                    t = (k - 1.5)
                    ell(d, x + t * .052, y - .06 + abs(t) * .024, .02, .034, t * .22)
                    tip = (x + t * .064, y - .135 + abs(t) * .03)
                    d.polygon([((tip[0] - .009) * n * big, (tip[1] + .035) * n * big), (tip[0] * n * big, tip[1] * n * big),
                               ((tip[0] + .009) * n * big, (tip[1] + .035) * n * big)], fill=230)
        elif slot == 2:
            ell(d, .48, .52, .17, .13, .5)
            ell(d, .58, .43, .1, .12)
            for _ in range(24):
                a, r = rng.uniform(0, 6.28), rng.uniform(.2, .43)
                size = .032 * (1 - r) + rng.uniform(0, .014)
                ell(d, .5 + np.cos(a) * r, .5 + np.sin(a) * r, size * 1.7, size, a)
        elif slot == 3:
            for _ in range(34):
                a, r, t = rng.uniform(0, 6.28), rng.uniform(.0, .38), rng.uniform(0, 3.14)
                ell(d, .5 + np.cos(a) * r, .5 + np.sin(a) * r, rng.uniform(.04, .1), .013, t, int(rng.uniform(110, 230)))
        else:
            for _ in range(60):
                a, r = rng.uniform(0, 6.28), abs(rng.normal(0, .17))
                ell(d, .5 + np.cos(a) * r, .5 + np.sin(a) * r, rng.uniform(.02, .07), rng.uniform(.02, .05), a, int(rng.uniform(90, 230)))
        whole.paste(tile.resize((n, n), Image.LANCZOS), (slot * n, 0))
    save("tex_tracks_atlas", np.ones(3), ndimage.gaussian_filter(np.asarray(whole) / 255, (.7, .7)))


if __name__ == "__main__":
    for name in sys.argv[1:] or MAKERS:
        MAKERS[name]()
