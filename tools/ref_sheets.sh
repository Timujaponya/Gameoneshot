#!/usr/bin/env bash
# Referans sayfaları (docs/reference/sheets/README.md): oyundaki modelin kareleri, ölçüsü, tarifi ve istek metni.
#   tools/ref_sheets.sh [klasör]      ONLY=warden,ghoul süzer; SKIP_SHOTS=1 yalnızca sayfaları yeniden kurar; ISCI=3 süreç sayısı
# Ekransız Linux'ta xvfb ve mesa-vulkan-drivers; sayfalar için Pillow, node ve Playwright ister.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-out/ref}"
jobs="${ISCI:-3}"
mkdir -p "$out"
touch "$out/.gdignore"
if [ -z "${SKIP_SHOTS:-}" ]; then
	# Oyun içi kareler, kadrajı stüdyonun yazdığı ölçüden alır.
	for scene in studio ingame; do
		pids=()
		for part in $(seq "$jobs"); do
			xvfb-run -a "${GODOT:-godot}" --path . --resolution 1280x960 --audio-driver Dummy "res://tools/ref_sheets/$scene.tscn" -- \
				"--out=$out" "--part=$part/$jobs" "--only=${ONLY:-}" > "$out/$scene-$part.log" 2>&1 &
			pids+=($!)
		done
		for pid in "${pids[@]}"; do
			wait "$pid"
		done
		if grep -h -A3 "SCRIPT ERROR\|Yazılamadı" "$out/$scene"-*.log; then
			exit 1
		fi
	done
fi
python3 tools/ref_sheets/build.py "$out"
node tools/ref_sheets/print.js "$out"
python3 tools/ref_sheets/build.py "$out" --zip
