#!/usr/bin/env bash
# Linux için Godot'yu indirir, SHA-512 özetini doğrular ve "godot" adıyla kurar.
#   tools/install_godot.sh              yalnızca motor
#   tools/install_godot.sh --templates  Windows dışa aktarma şablonları da (~1,3 GB indirme)
# Kurulum yeri: GODOT_HOME (varsayılan ~/.local/godot); bağlantı: GODOT_BIN_DIR (varsayılan ~/.local/bin)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/godot_version.env"

home_dir="${GODOT_HOME:-$HOME/.local/godot}"
bin_dir="${GODOT_BIN_DIR:-$HOME/.local/bin}"
binary="Godot_v${GODOT_VERSION}_linux.x86_64"
url="$GODOT_BASE_URL/$GODOT_VERSION"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fetch() {
	curl -fsSL --retry 3 -o "$work/$1" "$url/$1"
	(cd "$work" && grep " $1\$" SHA512-SUMS.txt | sha512sum -c --quiet -)
}

curl -fsSL --retry 3 -o "$work/SHA512-SUMS.txt" "$url/SHA512-SUMS.txt"

if [[ ! -x "$home_dir/$binary" ]]; then
	fetch "$binary.zip"
	mkdir -p "$home_dir"
	unzip -qo "$work/$binary.zip" -d "$home_dir"
fi
mkdir -p "$bin_dir"
ln -sf "$home_dir/$binary" "$bin_dir/godot"

if [[ "${1:-}" == "--templates" ]]; then
	templates="$HOME/.local/share/godot/export_templates/${GODOT_VERSION/-/.}"
	if [[ ! -f "$templates/windows_release_x86_64.exe" ]]; then
		archive="Godot_v${GODOT_VERSION}_export_templates.tpz"
		fetch "$archive"
		mkdir -p "$templates"
		unzip -qoj "$work/$archive" 'templates/windows_*_x86_64*' templates/version.txt -d "$templates"
	fi
fi
"$bin_dir/godot" --version
