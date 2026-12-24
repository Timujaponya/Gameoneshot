#!/usr/bin/env python3
"""docs/GDD.md başındaki "Bölüm → satır" dizinini yeniden yazar. Belgenin metnine dokunmaz.

GDD değişirse: python3 tools/gdd_index.py (tests/unit/test_docs.gd eskiyen dizini yakalar).
"""
import pathlib
import re

PATH = pathlib.Path(__file__).resolve().parent.parent / "docs" / "GDD.md"
BEGIN = "<!-- dizin:başla (tools/gdd_index.py üretir) -->"
END = "<!-- dizin:bitti -->"
NUMBER = r"(4\.1-|(?<![\d.])(?:9|1[0-2])\.)(\d{1,2})(?![\d.]\d|\d)"


def decisions(text: str) -> str:
    """Metinde geçen karar numaraları, ardışık olanlar aralık hâlinde."""
    found = set()
    for match in re.finditer(NUMBER + r"(?:\s*–\s*" + NUMBER + r")?", text):
        prefix, low, end_prefix, high = match.groups()
        found.add((prefix, int(low)))
        if end_prefix == prefix:
            found.update((prefix, n) for n in range(int(low), int(high) + 1))
        elif end_prefix:
            found.add((end_prefix, int(high)))
    order = sorted(found, key=lambda item: (float(item[0].rstrip("-.")), item[1]))
    runs = []
    for prefix, number in order:
        if runs and runs[-1][0] == prefix and runs[-1][2] == number - 1:
            runs[-1][2] = number
        else:
            runs.append([prefix, number, number])
    return ", ".join(f"{p}{a}" if a == b else f"{p}{a}–{p}{b}" for p, a, b in runs)


def main() -> None:
    lines = PATH.read_text(encoding="utf-8").split("\n")
    if BEGIN in lines:
        start, stop = lines.index(BEGIN), lines.index(END)
        del lines[start:stop + 2]  # arkasındaki boş satır da
    insert = next(i for i, line in enumerate(lines) if line.startswith("## "))
    heads = [i for i, line in enumerate(lines) if re.match(r"##+ ", line)]
    spans = []
    for position, head in enumerate(heads):
        level = len(lines[head].split()[0])
        stop = next((h for h in heads[position + 1:] if len(lines[h].split()[0]) <= level), len(lines))
        while not lines[stop - 1].strip():
            stop -= 1
        # Numaralar en alttaki başlığa yazılır; üst bölüm yalnızca kendi giriş metnininkileri taşır.
        own = heads[position + 1] if position + 1 < len(heads) else len(lines)
        spans.append((level, head, stop, decisions("\n".join(lines[head:own]))))
    head_rows = [
        BEGIN,
        "**Dizin.** Kuralı satır aralığıyla oku (`Read` offset/limit); karar numarası “Kararlar” sütununda aranır",
        "(o numaranın geçtiği her bölüm yazılıdır).",
        "",
        "| Bölüm | Satır | Kararlar |",
        "|---|---|---|",
    ]
    size = len(head_rows) + len(spans) + 2  # satırlar, bitiş işareti, boş satır
    rows = []
    for level, head, stop, numbers in spans:
        title = lines[head].lstrip("# ").replace("|", "/")
        indent = "↳ " if level > 2 else ""
        rows.append(f"| {indent}{title} | {head + size + 1}–{stop + size} | {numbers} |")
    lines[insert:insert] = head_rows + rows + [END, ""]
    PATH.write_text("\n".join(lines), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
