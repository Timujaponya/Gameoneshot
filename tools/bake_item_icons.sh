#!/usr/bin/env bash
# Çanta simgelerini eşya modellerinden yeniden çizer (assets/icons/item_*.png). Ekransız Linux'ta xvfb ve mesa-vulkan-drivers ister.
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1280x720x24" "${GODOT:-godot}" --path . res://tools/bake_item_icons.tscn --audio-driver Dummy
