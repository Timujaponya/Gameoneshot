#!/usr/bin/env bash
# Windows için tek dosyalık build/windows/Gameoneshot.exe üretir.
#   tools/export_windows.sh <sürüm, ör. 0.24>
# Sürüm ana menüde yazan sürümdür: project.godot'a işlenir, paketle birlikte commit edilir.
# Önce: tools/install_godot.sh --templates
set -euo pipefail
cd "$(dirname "$0")/.."
if ! [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
	echo "Sürüm ver: tools/export_windows.sh 0.24 (şimdiki: $(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot))" >&2
	exit 1
fi
sed -i "s/^config\/version=.*/config\/version=\"$1\"/" project.godot
mkdir -p build/windows
"${GODOT:-godot}" --headless --path . --import > /dev/null
"${GODOT:-godot}" --headless --path . --export-release Windows
ls -l build/windows/Gameoneshot.exe
