#!/usr/bin/env bash
# Oyunun bütün ekranlarını açıp görüntülerini kaydeder (varsayılan out/ui/). Ekransız Linux'ta xvfb ve mesa-vulkan-drivers ister.
#   tools/ui_shots.sh [klasör] [genişlikxyükseklik] [arayüz boyu 0.8-1.25]
#   UI_PART=crafts yalnızca zanaat ekranlarını ve göleti çeker (yarım dakika); UI_PART=story Inner Domain'i ve kişisel hikâyeyi, UI_PART=halls yalnızca hikâyenin kapalı mekânlarını
#   UI_QUALITY=2 grafik kalitesini seçer (0-3)
# Sonda tekil görüntülerden 3x3 kolajlar yapılır (klasör/sheets/); Python ya da Pillow yoksa bu adım atlanır.
set -euo pipefail
cd "$(dirname "$0")/.."
size="${2:-1280x720}"
export UI_SHOTS="$PWD/${1:-out/ui}" UI_SCALE="${3:-1}"
mkdir -p "$UI_SHOTS"
# Godot görüntüleri oyunun dosyası sanıp içe aktarmasın.
touch "$UI_SHOTS/.gdignore"
rm -f "$UI_SHOTS"/[0-9][0-9]-*.jpg
rm -rf "$UI_SHOTS/sheets"
timeout 480 xvfb-run -a -s "-screen 0 ${size}x24" "${GODOT:-godot}" --path . res://tools/ui_shots.tscn --resolution "$size" --audio-driver Dummy

python=""
for candidate in python3 python; do
	if "$candidate" -c "import PIL" > /dev/null 2>&1; then
		python="$candidate"
		break
	fi
done
if [ -z "$python" ]; then
	echo "Kolaj atlandı: Python ve Pillow gerekir (pip install pillow). Tekil görüntüler $UI_SHOTS içinde."
else
	"$python" tools/contact_sheet.py "$UI_SHOTS" || echo "Kolaj yapılamadı; tekil görüntüler $UI_SHOTS içinde."
fi
