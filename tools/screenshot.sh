#!/usr/bin/env bash
# Ekransız Linux'ta giriş sahnesini Vulkan (lavapipe) ile çizip out/ekran.png'ye kaydeder.
# Gerekenler: xvfb, mesa-vulkan-drivers. Kullanım: tools/screenshot.sh [çıktı.png]
set -euo pipefail
cd "$(dirname "$0")/.."
output="${1:-out/ekran.png}"
frames="$(mktemp -d)"
trap 'rm -rf "$frames"' EXIT
mkdir -p "$(dirname "$output")"
xvfb-run -a -s "-screen 0 1280x720x24" "${GODOT:-godot}" --path . \
	--audio-driver Dummy --write-movie "$frames/f.png" --fixed-fps 60 --quit-after 10
cp "$(ls "$frames"/f*.png | tail -1)" "$output"
echo "Kaydedildi: $output"
