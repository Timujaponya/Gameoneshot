#!/usr/bin/env bash
# Yeni gelen model ya da doku, yerine geçeceği dosyanın işini görür mü (docs/ART_GUIDE.md "Asset değiştirme").
#   tools/check_asset.sh ~/yeni.glb chr_wanderer   aday, yerine geçeceği model; dosyanın depoda olması gerekmez
#   tools/check_asset.sh --write [ad...]           yeni eklenen (ya da adı verilen) modellerin kaydını data/look/specs.json'a yazar
set -euo pipefail
args=()
for one in "$@"; do
	if [ -f "$one" ]; then one="$(realpath "$one")"; fi
	args+=("$one")
done
cd "$(dirname "$0")/.."
"${GODOT:-godot}" --no-header --headless --path . res://tools/check_asset.tscn -- "${args[@]}"
