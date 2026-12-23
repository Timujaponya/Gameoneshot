#!/usr/bin/env bash
# Projeyi içe aktarır ve birim testleri çalıştırır.
#   tools/test.sh           hepsi
#   tools/test.sh dodge     adında "dodge" geçenler
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
mkdir -p out
if ! "$godot" --headless --path . --import > out/import.log 2>&1; then
	cat out/import.log
	exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" out/import.log; then
	echo "İçe aktarma hata verdi (out/import.log)"
	exit 1
fi
"$godot" --headless --path . -s res://tests/run_tests.gd -- "$@"
