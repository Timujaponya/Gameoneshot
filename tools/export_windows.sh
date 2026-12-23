#!/usr/bin/env bash
# Windows için tek dosyalık build/windows/Gameoneshot.exe üretir.
# Önce: tools/install_godot.sh --templates
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/windows
"${GODOT:-godot}" --headless --path . --import > /dev/null
"${GODOT:-godot}" --headless --path . --export-release Windows
ls -l build/windows/Gameoneshot.exe
