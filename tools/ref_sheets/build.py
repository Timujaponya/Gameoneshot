#!/usr/bin/env python3
"""Referans sayfalarını kurar (docs/reference/sheets/README.md): stüdyo ve oyun kareleri + assets.json + brief.json ->
html/ (PDF'e basılacak sayfa), pack/<ad>/ (gönderilecek klasör), site/ (hepsini gösteren sayfa). --zip paketleri sıkıştırır.
"""
import html
import json
import os
import shutil
import sys
import zipfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SHEETS = os.path.join(ROOT, "docs/reference/sheets")
TURNS = ["front", "side", "back", "three_quarter"]
SHOTS = TURNS + ["detail", "scale", "game_close", "game_play"]
# Sitedeki dörtlü resimde yeri: sütun, satır.
GRID = {"detail": (0, 0), "game_close": (1, 0), "game_play": (0, 1), "scale": (1, 1)}
CELL = (960, 720)
GROUPS = {"characters": "Characters", "bosses": "Bosses", "foes": "Common enemies", "mounts": "Mounts", "weapons": "Weapons", "buildings": "Buildings"}
# Savaşçı olmayanın teknik isteği başkadır.
OBJECTS = ["weapon", "prop", "kit"]
# Metinden 3B yapan araçların istek sınırı.
SHORT = 600


def esc(text):
    return html.escape(str(text))


def items(lines):
    return "<ul>" + "".join(f"<li>{esc(one)}</li>" for one in lines) + "</ul>"


def short_prompt(asset, brief):
    text = f"{asset['prompt']}. {brief['prompt_pose'][asset['rig']]} {brief['prompt_style']}"
    if len(text) > SHORT:
        sys.exit(f"{asset['id']}: istek metni {len(text)} harf, sınır {SHORT}")
    return text


def swatches(measure):
    """Yüzeyin en çok yerini tutan sekiz renk; ufak ama çarpıcı olan (ışıyan) da girer."""
    shown = measure["colors"][:8]
    shown += [one for one in measure["colors"][8:] if is_glowing(one)][:1]
    return shown


def is_glowing(color):
    return any(name.endswith("glow") for name in color["names"])


def surface(color):
    kind = "glowing" if is_glowing(color) else "metal" if color["metal"] > .2 else "matte"
    return f"{kind}, {'under 1%' if color['area'] < .01 else format(color['area'], '.0%')}"


def facts(asset, measure):
    if asset["rig"] in OBJECTS:
        size = f"{measure['width']:.2f} × {measure['height']:.2f} × {measure['depth']:.2f} m"
        model = f"{measure['triangles']:,} triangles" + (", textured (made with an AI generator)" if measure["textured"] else ", flat colours, no textures")
        rows = [("Size (wide × high × deep)", size)]
        if asset["rig"] == "weapon":
            rows = [("Size", f"{measure['height']:.2f} m long, {measure['width']:.2f} m wide, {measure['depth']:.2f} m thick")]
            if asset["id"] == "round_shield":
                rows = [("Size", size)]
        if asset["rig"] == "kit":
            rows.append(("Parts to deliver", f"{len(measure['parts'])} separate models"))
        rows.append(("Current model", model))
        rows.append(("Replaces", asset.get("file", f"the {len(measure['parts'])} parts listed")))
        return rows
    extra = ", with everything worn on the head and back" if asset["rig"] == "person" else ""
    rows = [("Height to deliver", f"{measure['file_height']:.2f} m{extra}")]
    if asset["rig"] == "quadruped":
        rows = [("Size to deliver", f"{measure['file_height']:.2f} m high, {measure['file_depth']:.2f} m long")]
    elif asset["rig"] == "mount":
        rows = [("Size to deliver", f"{measure['file_height']:.2f} m high, {measure['file_depth']:.2f} m long")]
    elif asset["rig"] == "person":
        rows.append(("Body height", "about 1.8 m to the top of the bare head, same as the player"))
    if measure["scale"] != 1:
        word = "enlarges" if measure["scale"] > 1 else "shrinks"
        rows.append(("Height in the game", f"{measure['height']:.2f} m: the game {word} it × {measure['scale']:g}"))
    rows.append(("Current model", f"{measure['triangles']:,} triangles, flat colours, no textures"))
    rows.append(("Replaces", asset["file"]))
    return rows


def rig_lines(asset, brief, measure):
    lines = brief["rig"][asset["rig"]] + asset.get("tech", [])
    if asset["rig"] in OBJECTS:
        return lines
    if measure["weapon"] == "claws" and asset["rig"] != "quadruped":
        lines.append(brief["claws"])
    return lines


def faults(asset, brief):
    """Eski modelin kusurları: tasarım sanılıp kopyalanmasın."""
    return asset.get("faults", []) + brief["faults_object" if asset["rig"] in OBJECTS + ["mount"] else "faults"]


def animation(asset, brief):
    if asset["rig"] in OBJECTS:
        return brief["animation_object"]
    return brief["animation_quadruped" if asset["rig"] in ("quadruped", "mount") else "animation"]


def files(asset, brief):
    return brief.get("file_for", {}).get(asset["rig"], brief["file"])


def part_lines(measure):
    return [f"{one['name']}: {one['width']:.2f} × {one['height']:.2f} × {one['depth']:.2f} m, {one['triangles']:,} triangles"
            for one in measure.get("parts", [])]


def subject(asset):
    return {"mounts": "THE ANIMAL", "weapons": "THE WEAPON", "buildings": "THE BUILDING"}.get(asset["group"], "THE CHARACTER")


def full_brief(asset, brief, measure):
    """Sohbet edebilen AI'a ya da sanatçıya olduğu gibi yapıştırılacak metin."""
    def block(title, lines):
        return title + "\n" + "\n".join("- " + one for one in lines)

    colors = [f"{one['hex']} ({surface(one)} of the surface)" for one in swatches(measure)]
    parts = [block("PARTS (wide × high × deep)", part_lines(measure))] if asset["rig"] in ("kit", "prop") else []
    size = [f"{name}: {value}" for name, value in facts(asset, measure)[:-2]]
    return "\n\n".join([
        f"Create a new, better 3D model of \"{asset['title']}\" for our game. The attached pictures show our current simple model: "
        "use them as the design reference, not as the quality level.",
        "THE GAME\n" + brief["game"],
        subject(asset) + "\n" + asset["role"],
        block("WHAT IT LOOKS LIKE", asset["look"]),
        block("MUST STAY", asset["keep"]),
        block("PLEASE IMPROVE", asset["improve"]),
        block("IGNORE IN THE OLD MODEL", faults(asset, brief)),
        block("MAIN COLOURS (sRGB)", colors),
        block("STYLE", brief["style"]),
        block("SIZE", size),
        block("FILE", files(asset, brief)),
        block("RIG AND PARTS", rig_lines(asset, brief, measure)),
        "ANIMATION\n" + animation(asset, brief),
    ] + parts) + "\n"


CSS = """
@font-face{font-family:Title;src:url(FONTS/font_title.ttf)}
@font-face{font-family:Text;src:url(FONTS/font_text.ttf)}
@font-face{font-family:Strong;src:url(FONTS/font_strong.ttf)}
@page{size:297mm 210mm;margin:0}
*{box-sizing:border-box;margin:0;padding:0}
body{font:11.5pt/1.38 Text,sans-serif;color:#1e2124}
section{width:297mm;height:209.8mm;padding:11mm 14mm;break-after:page;overflow:hidden;display:flex;flex-direction:column;gap:5mm;position:relative}
h1{font:30pt/1 Title,serif}h2{font:15pt/1.1 Title,serif;margin-bottom:1.6mm;color:#6b3a26}
header{display:flex;justify-content:space-between;align-items:end;gap:10mm}
header p{color:#55595a}
ul{padding-left:4.6mm}li{margin-bottom:.9mm}
b{font-family:Strong}
.turn{flex:none;display:flex;gap:2mm;background:#b9bec2;height:118mm;justify-content:space-around;align-items:center;overflow:hidden}
.turn figure{height:100%;flex:1 1 0;min-width:0;position:relative;display:flex;justify-content:center;align-items:center}
.turn img{max-width:100%;max-height:100%}
figcaption{position:absolute;left:3mm;bottom:2mm;font:10pt Strong}
.cols{display:grid;grid-template-columns:1fr 1fr;gap:4mm 10mm}
.three{grid-template-columns:1fr 1fr 1fr}
dl{display:grid;grid-template-columns:auto 1fr;gap:1mm 5mm}dt{font-family:Strong}
.pic{width:100%;height:100%;object-fit:cover;display:block}
.sw{display:flex;gap:2.5mm}.sw div{flex:1;font-size:9.5pt;line-height:1.2}.sw i{display:block;height:11mm;margin-bottom:1.2mm;border:.2mm solid #0003}
.wide figure{height:67mm}
.box{background:#eceded;padding:4mm 5mm;font-size:10.5pt;line-height:1.35}
.tech{font-size:10.3pt;line-height:1.32}
"""


def sheet(asset, brief, measure, shots):
    """Dört yatay A4: dört yandan, tarif, oyunda, teknik istek."""
    def pic(name, more=""):
        return f'<img src="{shots}/{name}.jpg" {more}>'

    def head(what):
        return f"<header><h1>{esc(asset['title'])}</h1><p>{esc(what)}</p></header>"

    turns = "".join(f"<figure>{pic(name)}<figcaption>{label}</figcaption></figure>"
                    for name, label in zip(TURNS, ["Front", "Side", "Back", "Three-quarter"]))
    if asset["rig"] in ("quadruped", "winged", "mount", "kit", "prop"):
        # Geniş model dörtlü sırada ufalır: iki sıra.
        turns_css = 'style="height:134mm;gap:0 2mm;display:grid;grid-template-columns:1fr 1fr;grid-template-rows:67mm 67mm"'
    else:
        turns_css = ""
    colors = "".join(
        f"<div><i style='background:{one['hex']}'></i><b>{one['hex']}</b><br>{surface(one)}</div>" for one in swatches(measure))
    rows = "".join(f"<dt>{esc(name)}</dt><dd>{esc(value)}</dd>" for name, value in facts(asset, measure))
    css = CSS.replace("FONTS", "file://" + os.path.join(ROOT, "assets/fonts"))
    more = ""
    if asset["rig"] in ("kit", "prop") and len(measure["parts"]) > 1:
        columns = "".join(f"<li>{esc(one)}</li>" for one in part_lines(measure))
        more = f"<section>{head('Parts')}<ul style='columns:2;column-gap:10mm;font-size:9.5pt;line-height:1.25'>{columns}</ul></section>"
    return f"""<!DOCTYPE html><html lang="en"><meta charset="utf-8"><title>{esc(asset['title'])}: reference sheet</title><style>{css}</style>
<section>{head('Reference sheet for a new 3D model')}<div class="turn{' wide' if turns_css else ''}" {turns_css}>{turns}</div>
<div class="cols"><p>{esc(asset['role'])} The pictures show our current simple model. Use it as the design reference, not as the quality level.</p>
<dl>{rows}</dl></div></section>
<section>{head('What it is')}<div style="display:grid;grid-template-columns:114mm 1fr;gap:9mm">
<div style="height:136mm">{pic('detail', 'class="pic"')}</div>
<div style="display:flex;flex-direction:column;gap:4mm"><div><h2>What it looks like</h2>{items(asset['look'])}</div>
<div class="cols"><div><h2>Must stay</h2>{items(asset['keep'])}</div><div><h2>Please improve</h2>{items(asset['improve'])}</div></div>
<div><h2>Ignore in the old model</h2>{items(faults(asset, brief))}</div></div></div>
<div class="sw">{colors}</div></section>
<section>{head('In the game')}<div style="display:grid;grid-template-columns:1fr 1fr;gap:4mm;height:98mm">
<div style="overflow:hidden">{pic('game_close', 'class="pic"')}</div><div style="overflow:hidden">{pic('game_play', 'class="pic"')}</div></div>
<div style="display:grid;grid-template-columns:86mm 1fr;gap:9mm;flex:1;min-height:0"><div style="height:69mm;background:#b9bec2;display:flex;justify-content:center">
{pic('scale', 'style="max-width:100%;max-height:100%;object-fit:contain"')}</div><div class="tech"><p style="margin-bottom:2.5mm">{esc(brief['game'])} Left: close view. Right: the angle of the high game camera, zoomed in, facing a player.
Below left: size next to a player.</p><h2>Style</h2>{items(brief['style'])}</div></div></section>
<section>{head('Technical request')}<div class="cols tech" style="align-items:start"><div><h2>File</h2>{items(files(asset, brief))}<h2 style="margin-top:3mm">Animation</h2><p>{esc(animation(asset, brief))}</p></div>
<div><h2>Rig and parts</h2>{items(rig_lines(asset, brief, measure))}</div></div>
<div class="box"><h2>Prompt for AI 3D generators</h2><p>{esc(short_prompt(asset, brief))}</p></div></section>{more}</html>"""


def main():
    out = os.path.abspath(next((one for one in sys.argv[1:] if not one.startswith("--")), "out/ref"))
    with open(os.path.join(SHEETS, "assets.json"), encoding="utf-8") as file:
        assets = json.load(file)["assets"]
    with open(os.path.join(SHEETS, "brief.json"), encoding="utf-8") as file:
        brief = json.load(file)
    assets = [one for one in assets if os.path.exists(os.path.join(out, one["id"], "measure.json"))]
    if "--zip" in sys.argv:
        for asset in assets:
            pack(out, asset["id"])
        return
    site = os.path.join(out, "site")
    shutil.rmtree(site, ignore_errors=True)
    shutil.rmtree(os.path.join(out, "html"), ignore_errors=True)
    os.makedirs(os.path.join(out, "html"))
    cards = []
    for asset in assets:
        cards.append(build(asset, brief, out, site))
    with open(os.path.join(HERE, "site.html"), encoding="utf-8") as file:
        page = file.read()
    # "</script>" metinde geçse de sayfayı bozmasın.
    data = json.dumps({"groups": GROUPS, "assets": cards}, ensure_ascii=False).replace("</", "<\\/")
    with open(os.path.join(site, "index.html"), "w", encoding="utf-8") as file:
        file.write(page.replace("/*DATA*/null", data))
    print(f"{len(assets)} sayfa → {out}/html, {out}/pack, {out}/site")


def build(asset, brief, out, site):
    folder = os.path.join(out, asset["id"])
    with open(os.path.join(folder, "measure.json"), encoding="utf-8") as file:
        measure = json.load(file)
    pack_dir = os.path.join(out, "pack", asset["id"])
    shutil.rmtree(pack_dir, ignore_errors=True)
    os.makedirs(os.path.join(pack_dir, "pictures"))
    shots = os.path.join(out, "html", asset["id"])
    os.makedirs(shots)
    os.makedirs(site, exist_ok=True)
    strip = []
    # Dört kare tek dosyada: yayımlanan sayfanın dosya sayısı sınırlıdır.
    grid = Image.new("RGB", (CELL[0] * 2, CELL[1] * 2), "#b9bec2")
    for name in SHOTS:
        with Image.open(os.path.join(folder, name + ".png")) as shot:
            shot = shot.convert("RGB")
            shot.save(os.path.join(shots, name + ".jpg"), quality=90)
            # Resimden 3B yapan araçlara tek tek verilenler kayıpsız kalır.
            if name in TURNS:
                shutil.copy(os.path.join(folder, name + ".png"), os.path.join(pack_dir, "pictures"))
                strip.append(shot.resize((round(shot.width * 800 / shot.height), 800), Image.LANCZOS))
            else:
                shutil.copy(os.path.join(shots, name + ".jpg"), os.path.join(pack_dir, "pictures"))
                shot.thumbnail(CELL, Image.LANCZOS)
                column, row = GRID[name]
                grid.paste(shot, (CELL[0] * column + (CELL[0] - shot.width) // 2, CELL[1] * row + (CELL[1] - shot.height) // 2))
    turn = Image.new("RGB", (sum(one.width for one in strip), 800))
    x = 0
    for one in strip:
        turn.paste(one, (x, 0))
        x += one.width
    turn.save(os.path.join(site, asset["id"] + "-turnaround.jpg"), quality=84)
    grid.save(os.path.join(site, asset["id"] + "-pictures.jpg"), quality=84)
    shutil.copy(os.path.join(folder, "model.glb"), os.path.join(pack_dir, "current-model.glb"))
    if measure.get("parts") and asset["rig"] in ("kit", "prop"):
        os.makedirs(os.path.join(pack_dir, "parts"))
        for one in measure["parts"]:
            shutil.copy(os.path.join(ROOT, "assets/models", one["name"] + ".glb"), os.path.join(pack_dir, "parts"))
    with open(os.path.join(out, "html", asset["id"] + ".html"), "w", encoding="utf-8") as file:
        file.write(sheet(asset, brief, measure, asset["id"]))
    brief_text = full_brief(asset, brief, measure)
    with open(os.path.join(pack_dir, "prompt.txt"), "w", encoding="utf-8") as file:
        file.write("SHORT PROMPT, for AI 3D generators (use with front.png, side.png, back.png)\n\n" + short_prompt(asset, brief)
                   + "\n\n\nFULL BRIEF, for a 3D artist or a chat AI\n\n" + brief_text)
    return {"id": asset["id"], "group": asset["group"], "title": asset["title"], "tr": asset["tr"], "role": asset["role"], "look": asset["look"],
            "keep": asset["keep"], "improve": asset["improve"], "faults": faults(asset, brief), "facts": facts(asset, measure),
            "colors": [[one["hex"], surface(one)] for one in swatches(measure)],
            "short": short_prompt(asset, brief), "full": brief_text, "wide": turn.width, "tall": turn.height}


def pack(out, name):
    folder = os.path.join(out, "pack", name)
    with zipfile.ZipFile(folder + ".zip", "w", zipfile.ZIP_DEFLATED) as target:
        for root, _, files in os.walk(folder):
            for file in sorted(files):
                path = os.path.join(root, file)
                target.write(path, os.path.relpath(path, os.path.dirname(folder)))


if __name__ == "__main__":
    main()
