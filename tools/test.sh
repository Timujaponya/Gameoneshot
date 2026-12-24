#!/usr/bin/env bash
# Projeyi içe aktarır ve birim testleri çalıştırır. Test dosyaları ayrı süreçlerde, en çok ISCI (varsayılan 4) tanesi aynı anda.
#   tools/test.sh           hepsi
#   tools/test.sh dodge     adında "dodge" geçenler
set -euo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-godot}"
mkdir -p out
# Yeni klonda proje teması, yazı tipleri daha içe aktarılmadan yüklenir ve hata yazar; ilk tur dosyaları hazırlar, denetim ikincidedir.
if [ ! -d .godot/imported ]; then
	"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
fi
if ! "$GODOT" --headless --path . --import > out/import.log 2>&1; then
	cat out/import.log
	exit 1
fi
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" out/import.log; then
	echo "İçe aktarma hata verdi (out/import.log)"
	exit 1
fi
if [ $# -gt 0 ]; then
	exec "$GODOT" --headless --path . -s res://tests/run_tests.gd -- "$@"
fi
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
export logs
status=0
# Çıktı dosya dosya yazılır ki süreçlerin satırları karışmasın.
ls tests/unit/test_*.gd | xargs -P "${ISCI:-4}" -I{} bash -c '
	name="$(basename "$1" .gd)"
	"$GODOT" --headless --path . -s res://tests/run_tests.gd -- "$name::" > "$logs/$name" 2>&1 || { echo "$name" >> "$logs/failed"; }
	cat "$logs/$name"' _ {} || status=1
grep -hE "^[0-9]+ geçti" "$logs"/test_* | awk '{ passed += $1; failed += $3 } END { printf "TOPLAM: %d geçti, %d başarısız\n", passed, failed }'
if [ -e "$logs/failed" ]; then
	echo "Kalan dosyalar: $(tr '\n' ' ' < "$logs/failed")"
	status=1
fi
exit "$status"
