#!/usr/bin/env bash
# Oyunun bütün ekranlarını açıp görüntülerini kaydeder (varsayılan out/ui/). Ekransız Linux'ta xvfb ve mesa-vulkan-drivers ister.
#   tools/ui_shots.sh [klasör] [genişlikxyükseklik] [arayüz boyu 0.8-1.25]
#   UI_PART=crafts yalnızca zanaat ekranlarını ve göleti çeker (yarım dakika)
set -euo pipefail
cd "$(dirname "$0")/.."
size="${2:-1280x720}"
export UI_SHOTS="$PWD/${1:-out/ui}" UI_SCALE="${3:-1}"
mkdir -p "$UI_SHOTS"
# Godot görüntüleri oyunun dosyası sanıp içe aktarmasın.
touch "$UI_SHOTS/.gdignore"
rm -f "$UI_SHOTS"/[0-9][0-9]-*.jpg
timeout 170 xvfb-run -a -s "-screen 0 ${size}x24" "${GODOT:-godot}" --path . res://tools/ui_shots.tscn --resolution "$size" --audio-driver Dummy
