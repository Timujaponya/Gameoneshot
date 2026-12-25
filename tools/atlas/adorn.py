"""Meydan, avlu ve pazar süsleri (docs/WORLD.md "Meydan süsleri"). Plan eğilip büküldükten, yollar ve sakinlerin yürüyüşü bulunduktan
sonra konur; bu yüzden hiçbirini kapatmaz ve yerleşimin başka hiçbir parçasını yerinden oynatmaz. Süs katıdır (görünen her şeye
çarpılır), sayısı azdır ve aralarında dövüşülecek yer kalır. Modeli türüne ve yerleşimin biyomuna göre oyun seçer (HouseStyle.whole)."""
import math
from plans import BODY, corners, crossed, gates_of, reached, ways_in

# Tür -> (en, boy, yükseklik; 0,4 m'si gömülüdür, nereye konur). Ölçüler TownKit.WHOLE'dakilerle aynıdır.
KINDS = {"monument": (2.4, 2.4, 1.1, "open"), "planter": (1.6, 1.6, 1.3, "rim"), "seat": (2.0, .6, .9, "rim"), "lamp": (.5, .5, 3.4, "rim"), "flag": (.6, .6, 4.4, "rim"),
         "trough": (2.4, 1.0, 1.2, "rim"), "cargo": (2.0, 1.4, 1.5, "trade"), "cart": (2.8, 1.5, 1.6, "trade")}
TRADE = {"stall", "shed", "tent"}
CORE = (.9, .9, 3.4)       # anıtın basamağından yükselen gövde: alçak basamağın üstünden vuruş geçer
LEAN = TRADE | {"house", "wall", "palisade"}      # yük bunlara dayanabilir
# Alanın adı -> süsleri, önem sırasıyla: yer kalmazsa sondakiler konmaz. Adı olmayan alan türünün listesini alır.
SETS = {
    "Ulu Meydan": "monument planter lamp planter lamp flag planter lamp planter flag seat seat seat cargo cart cargo",
    "Zanaat Avlusu": "lamp cart cargo seat cargo",
    "Taht Avlusu": "flag flag lamp planter lamp planter",
    "Meclis Meydanı": "monument lamp planter lamp planter flag seat cargo cart seat",
    "Kervansaray Avlusu": "monument lamp trough lamp planter flag planter lamp seat cargo cart cargo seat flag",
    "Hayvan Pazarı": "trough lamp cargo trough flag",
    "Divan Otağı": "flag flag lamp",
    "Han Avlusu": "trough lamp cart lamp planter cargo flag seat planter cargo seat",
}
DEFAULT = {"plaza": "monument lamp planter lamp flag seat planter cargo cart", "court": "lamp flag lamp seat planter cargo", "bind": "lamp seat cargo planter lamp cart seat trough flag"}
BIND_CLEAR = 6.4        # ruh taşında uyananlar 3,2 m çevresindedir; araba taşın her yanından dolanabilir
OPEN = 9.0              # döşemesiz yerleşimin ortası, ruh taşından
PASS = 1.6              # iki şeyin arasından geçilen en dar yer
APART = 2.4             # süslerin arası
STEP = .5
CART = 2.7              # arabanın yarı eni 1,9 m; oyun yolunu 2 m'lik karelerde arar (Roads.CELL), bir kare de ona kalır


def strip(a, b, wide):
    """İki nokta arasındaki yolun kutusu."""
    return {"x": (a[0] + b[0]) / 2, "z": (a[1] + b[1]) / 2, "w": math.dist(a, b) + wide, "d": wide, "rot": -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))}


def spot(x, z, wide):
    return {"x": x, "z": z, "w": wide, "d": wide, "rot": 0}


def within(x, z, ring):
    odd = False
    for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
        if (az > z) != (bz > z) and x < ax + (z - az) * (bx - ax) / (bz - az):
            odd = not odd
    return odd


def to_edge(x, z, ring):
    least = 1e9
    for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
        ux, uz = bx - ax, bz - az
        k = min(1, max(0, ((x - ax) * ux + (z - az) * uz) / max(1e-9, ux * ux + uz * uz)))
        least = min(least, math.hypot(x - ax - k * ux, z - az - k * uz))
    return least


def outline(area):
    if "points" in area:
        return area["points"]
    if not area["d"]:
        return [(area["x"] + area["w"] * math.cos(k * math.pi / 12), area["z"] + area["w"] * math.sin(k * math.pi / 12)) for k in range(24)]
    return corners(area)[0]


def adorn(p):
    plan = p.d
    bind = next((b for b in plan["boxes"] if b.get("station") == "bind"), None)
    if bind is None or plan["id"].startswith("domain") or "cave" in plan:
        return
    squares = [(a, outline(a)) for a in plan["areas"] if a["kind"] in ("plaza", "court") and "shell" not in a]
    if not any(within(bind["x"], bind["z"], ring) for _, ring in squares):
        round_ = {"kind": "bind", "label": "", "x": bind["x"], "z": bind["z"], "w": OPEN, "d": None}
        squares.insert(0, (round_, outline(round_)))
    inside = [a["points"] for a in plan["areas"] if "shell" in a]
    seen, cell, _ = reached(p, BODY)
    # Boş kalması gerekenler: kapıdan gelen yol, sokaklar, sakinlerin yürüyüşü, iş yerlerinin ve kapıların önü, uyanılan yer.
    keep = [spot(bind["x"], bind["z"], BIND_CLEAR * 2)]
    keep += [spot(m["x"], m["z"], 9 if m["kind"] == "watch" else 4) for m in plan["marks"]]
    keep += [strip(a, b, 3.6) for way in plan["ways"] for a, b in zip(way, way[1:])]
    keep += [spot(b["x"], b["z"], 11) for b in plan["boxes"] if b["kind"] == "fire"]       # ateşin çevresinde toplanılır
    if plan["ways"]:        # surlu yerde arabanın geçebildiği en geniş yol; kapıdan gelen yoldan ayrı düşebilir
        for gate in gates_of(plan):
            way = ways_in(p, [gate], (CART, 2.4, 1.9, 1.5, 1.2, .7))[0]
            keep += [strip(a, b, CART * 2) for a, b in zip(way, way[1:])]
    ahead = lambda q, far, deg: (q["x"] + math.sin(math.radians(deg)) * far, q["z"] + math.cos(math.radians(deg)) * far)
    keep += [strip(ahead(q, -6, q["rot"]), ahead(q, 6, q["rot"]), q["w"] + .8) for a in plan["areas"] if "shell" in a for q in a["shell"]["doors"]]
    keep += [strip((b["x"], b["z"]), ahead(b, 4, b["rot"]), b["w"] + 1) for b in plan["boxes"] if b.get("station") not in (None, "bind")]
    keep += [strip(a, b, s["w"]) for s in plan["streets"] for a, b in zip(s["points"], s["points"][1:])]
    for one in plan.get("people", []):
        keep += [strip(one["home"], one["work"], 1.8), strip(one["work"], one["square"], 1.8), spot(*one["square"], 2.6), spot(*one["work"], 2.4)]
    made = []
    for area, ring in squares:
        own = []
        cx, cz = (bind["x"], bind["z"]) if within(bind["x"], bind["z"], ring) else (area["x"], area["z"])
        low, high = [min(q[k] for q in ring) for k in (0, 1)], [max(q[k] for q in ring) for k in (0, 1)]
        grid = [(low[0] + i * STEP, low[1] + j * STEP) for i in range(int((high[0] - low[0]) / STEP) + 1) for j in range(int((high[1] - low[1]) / STEP) + 1)]
        grid = [q for q in grid if within(*q, ring) and cell({"x": q[0], "z": q[1]}) in seen and not any(within(*q, r) for r in inside)
                and not any(crossed(spot(*q, .3), k) for k in keep)]
        near = {q: [b for b in plan["boxes"] if math.hypot(b["x"] - q[0], b["z"] - q[1]) < 4 + (b["w"] + b["d"]) / 2] for q in grid}
        gap = {q: min([12] + [math.hypot(b["x"] - q[0], b["z"] - q[1]) - (b["w"] + b["d"]) / 4 for b in near[q]]) for q in grid}
        rim = {q: abs(to_edge(*q, ring) - 1.8) for q in grid}
        sellers = [b for b in plan["boxes"] if b["kind"] in TRADE or b.get("station") in ("merchant", "stable")]
        shop = {q: min([12] + [math.hypot(b["x"] - q[0], b["z"] - q[1]) - (b["w"] + b["d"]) / 4 for b in sellers]) for q in grid}
        for kind in SETS.get(area["label"], DEFAULT[area["kind"]]).split():
            w, d, h, taste = KINDS[kind]
            alike = [b for b in own if b["kind"] == kind]
            same = lambda q: min([12] + [math.hypot(q[0] - b["x"], q[1] - b["z"]) for b in alike])
            cost = {"open": lambda q: abs(math.hypot(q[0] - cx, q[1] - cz) - 8.5) - 1.5 * min(5, gap[q]),
                    "rim": lambda q: rim[q] - .8 * same(q),
                    "trade": lambda q: shop[q] + .3 * rim[q] - .5 * min(9, same(q))}[taste]
            for x, z in sorted(grid, key=cost):
                turns = [math.degrees(math.atan2(cx - x, cz - z))]
                if taste == "trade":
                    turns += [b["rot"] + t for b in near[x, z] if b["kind"] in LEAN for t in (0, 90)]
                tries = [{"kind": kind, "x": round(x, 2), "z": round(z, 2), "w": w, "d": d, "rot": round((rot + 180) % 360 - 180, 1), "h": h} for rot in turns]
                one = next((one for one in tries if fits(one, near[x, z], keep, made)), None)
                if one:
                    own.append(one)
                    made.append(one)
                    break
    plan["boxes"] += made + [{**b, "kind": "core", **dict(zip("wdh", CORE))} for b in made if b["kind"] == "monument"]


def fits(one, near, keep, made):
    if any(crossed(one, k) for k in keep) or any(crossed(one, b, APART) for b in made):
        return False
    lean = 0
    for b in near:
        if crossed(one, b, PASS):
            if KINDS[one["kind"]][3] != "trade" or b["kind"] not in LEAN or crossed(one, b, .06):
                return False
            lean += 1
    return lean < 2
