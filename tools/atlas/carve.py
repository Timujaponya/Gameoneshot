"""Serbest biçimli kapalı mekân: salonlar ve geçitler bir uzaklık alanında birleşir, duvar bu alanın kenarından çıkar."""
import math
import numpy as np

STEP = .5


def curve(points, step=1.5):
    """Noktalardan geçen yumuşak çizgi (Catmull-Rom)."""
    p = [np.array(q, float) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        n = max(1, int(np.linalg.norm(c - b) / step))
        for t in np.arange(n) / n:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return [tuple(map(float, q)) for q in out + [p[-2]]]


def sway(x, z, scale, seed):
    """Yumuşak, yinelenmeyen dalga; yaklaşık -1..1."""
    turn = np.random.default_rng(seed).random((6, 2)) * 2 * math.pi
    return sum(np.sin((x * math.cos(a) + z * math.sin(a)) / scale * (3 + i * .9) + b) / (1 + i * .25) for i, (a, b) in enumerate(turn)) / 2.6


def to_path(x, z, points):
    best = np.full(np.shape(x), 1e9)
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / max(1e-9, dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - t * dx, z - az - t * dz))
    return best


def far(shape, x, z):
    """Şeklin kenarına uzaklık; içeride eksi. ("oval", x, z, rx, rz, açı), ("poly", noktalar), ("way", en, noktalar)"""
    if shape[0] == "oval":
        _, cx, cz, rx, rz, deg = shape
        a = math.radians(deg)
        u, v = (x - cx) * math.cos(a) - (z - cz) * math.sin(a), (x - cx) * math.sin(a) + (z - cz) * math.cos(a)
        return (np.hypot(u / rx, v / rz) - 1) * min(rx, rz)
    if shape[0] == "way":
        return to_path(x, z, curve(shape[2])) - shape[1] / 2
    pts = list(shape[1]) + [shape[1][0]]
    inside = np.zeros(np.shape(x), bool)
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        inside ^= ((az > z) != (bz > z)) & (x < (bx - ax) * (z - az) / ((bz - az) or 1e-9) + ax)
    return np.where(inside, -1, 1) * to_path(x, z, pts)


def field(half, shapes, solids, rough, seed):
    """Zeminin uzaklık alanı: birleşik şekiller, pürüzlü kenar; solids içeride kalan kaya ve yapı öbekleri."""
    axis = np.arange(-half - 3, half + 3 + STEP, STEP)
    x, z = np.meshgrid(axis, axis)
    d = np.min([far(s, x, z) for s in shapes], axis=0)
    for s in solids:
        d = np.maximum(d, -far(s, x, z))
    return axis, d + rough * (.75 * sway(x, z, 26, seed) + .45 * sway(x, z, 11, seed + 1))


def rings(axis, d):
    """Alanın sıfır çizgileri (yürüyen kareler)."""
    links = {}
    n = len(axis)
    inside = d < 0
    mixed = np.argwhere((inside[:-1, :-1] != inside[1:, 1:]) | (inside[:-1, 1:] != inside[1:, :-1]) | (inside[:-1, :-1] != inside[:-1, 1:]))
    spot = {}

    def cut(j, i, jj, ii):
        key = (j, i, jj, ii)
        if key not in spot:
            t = d[j, i] / (d[j, i] - d[jj, ii])
            spot[key] = (axis[i] + (axis[ii] - axis[i]) * t, axis[j] + (axis[jj] - axis[j]) * t)
        return key
    for j, i in mixed:
        edge = [(j, i, j, i + 1), (j, i + 1, j + 1, i + 1), (j + 1, i, j + 1, i + 1), (j, i, j + 1, i)]
        hit = [cut(*e) for e in edge if inside[e[0], e[1]] != inside[e[2], e[3]]]
        if len(hit) == 4:
            hit = [hit[0], hit[1], hit[2], hit[3]] if inside[j, i] == (d[j:j + 2, i:i + 2].mean() < 0) else [hit[0], hit[3], hit[1], hit[2]]
        for a, b in zip(hit[::2], hit[1::2]):
            links.setdefault(a, []).append(b)
            links.setdefault(b, []).append(a)
    out, seen = [], set()
    for start in links:
        if start in seen:
            continue
        ring, at = [], start
        while at is not None:
            seen.add(at)
            ring.append(spot[at])
            at = next((k for k in links[at] if k not in seen), None)
        if len(ring) > 8:
            out.append(ring)
    return out


def thin(ring, tol):
    """Douglas-Peucker; kapalı halka iki yarıya bölünür."""
    def cutdown(p):
        if len(p) < 3:
            return p
        a, b = np.array(p[0]), np.array(p[-1])
        q = np.array(p)
        n = b - a
        off = np.abs((q[:, 0] - a[0]) * n[1] - (q[:, 1] - a[1]) * n[0]) / max(1e-9, math.hypot(*n)) if np.any(n) else np.hypot(*(q - a).T)
        k = int(off.argmax())
        return [p[0], p[-1]] if off[k] < tol else cutdown(p[:k + 1])[:-1] + cutdown(p[k:])
    m = len(ring) // 2
    return cutdown(ring[:m + 1])[:-1] + cutdown(ring[m:] + ring[:1])[:-1]
