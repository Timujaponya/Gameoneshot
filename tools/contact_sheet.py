#!/usr/bin/env python3
"""Ekran görüntülerinden 3x3 kolaj sayfaları yapar: <klasör>/sheets/sheet_01.jpg ...

Hızlı tarama içindir; şüpheli ekran tekil dosyasından tam çözünürlükte açılır.
"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

COLUMNS = ROWS = 3
CELL_WIDTH = 640
LABEL_HEIGHT = 24
GAP = 6


def main() -> int:
    folder = sys.argv[1] if len(sys.argv) > 1 else "out/ui"
    shots = sorted(glob.glob(os.path.join(glob.escape(folder), "[0-9][0-9]-*.jpg")))
    if not shots:
        print(f"Kolaj: {folder} içinde görüntü yok")
        return 1
    with Image.open(shots[0]) as first:
        cell_height = round(CELL_WIDTH * first.height / first.width)
    out = os.path.join(folder, "sheets")
    os.makedirs(out, exist_ok=True)
    try:
        font = ImageFont.load_default(18)
    except TypeError:  # eski Pillow boyut almaz
        font = ImageFont.load_default()
    per_sheet = COLUMNS * ROWS
    for index in range(0, len(shots), per_sheet):
        sheet = Image.new(
            "RGB",
            (COLUMNS * CELL_WIDTH + (COLUMNS - 1) * GAP, ROWS * (cell_height + LABEL_HEIGHT) + (ROWS - 1) * GAP),
            (255, 0, 255),
        )
        draw = ImageDraw.Draw(sheet)
        for slot, path in enumerate(shots[index:index + per_sheet]):
            x = (slot % COLUMNS) * (CELL_WIDTH + GAP)
            y = (slot // COLUMNS) * (cell_height + LABEL_HEIGHT + GAP)
            draw.rectangle([x, y, x + CELL_WIDTH - 1, y + LABEL_HEIGHT - 1], fill=(0, 0, 0))
            draw.text((x + 6, y + 2), os.path.basename(path), fill=(255, 255, 255), font=font)
            with Image.open(path) as shot:
                sheet.paste(shot.convert("RGB").resize((CELL_WIDTH, cell_height), Image.LANCZOS), (x, y + LABEL_HEIGHT))
        sheet.save(os.path.join(out, f"sheet_{index // per_sheet + 1:02d}.jpg"), quality=90)
    print(f"Kolaj: {len(shots)} görüntü, {(len(shots) - 1) // per_sheet + 1} sayfa → {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
