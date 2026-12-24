#!/usr/bin/env bash
# Projeyi içe aktarır ve birim testleri çalıştırır. Test dosyaları ayrı süreçlerde, en çok ISCI (varsayılan 4) tanesi aynı anda.
#   tools/test.sh             hepsi, özet çıktı: yalnızca kalan dosyaların tam çıktısı ve toplam
#   tools/test.sh --verbose   hepsi, her dosyanın tam çıktısı (DETAY=1 de olur)
#   tools/test.sh dodge       adında "dodge" geçenler, tam çıktı
#   PARCA=2/4 tools/test.sh   dosyaların dörtte biri (CI dört makineye böyle bölüşür; dört parça birlikte bütün süittir)
# Özet modunda da her dosyanın tam çıktısı out/test.log içine yazılır.
set -euo pipefail
cd "$(dirname "$0")/.."
export DETAY="${DETAY:-0}"
if [ "${1:-}" = "--verbose" ]; then
	DETAY=1
	shift
fi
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
# Sıralı listede her N dosyada bir: yeni dosya kendiliğinden bir parçaya girer.
part="${PARCA:-1/1}"
if ! [[ "$part" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || ((BASH_REMATCH[1] > BASH_REMATCH[2])); then
	echo "PARCA biçimi sıra/toplam olmalı (örnek 2/4), gelen: $part"
	exit 2
fi
ls tests/unit/test_*.gd | awk -v i="${BASH_REMATCH[1]}" -v n="${BASH_REMATCH[2]}" '(NR - 1) % n == i - 1' | xargs -P "${ISCI:-4}" -I{} bash -c '
	name="$(basename "$1" .gd)"
	code=0
	"$GODOT" --headless --path . -s res://tests/run_tests.gd -- "$name::" > "$logs/$name" 2>&1 || code=$?
	# Toplam satırını yazamadan biten süreç, çıkış kodu 0 olsa da kalmış sayılır.
	if [ "$code" -ne 0 ] || ! grep -qE "^[0-9]+ geçti" "$logs/$name"; then
		echo "$name" >> "$logs/failed"
		[ "$DETAY" = 1 ] || echo "KALDI: $name (çıkış kodu $code), tam çıktısı sonda"
	fi
	if [ "$DETAY" = 1 ]; then cat "$logs/$name"; fi' _ {} || status=1
cat "$logs"/test_* > out/test.log
if [ -e "$logs/failed" ] && [ "$DETAY" != 1 ]; then
	while read -r name; do
		echo "===== $name ====="
		cat "$logs/$name"
	done < <(sort "$logs/failed")
fi
{ grep -hE "^[0-9]+ geçti" "$logs"/test_* || true; } | awk '{ passed += $1; failed += $3 } END { printf "TOPLAM: %d geçti, %d başarısız\n", passed, failed }'
if [ -e "$logs/failed" ]; then
	echo "Kalan dosyalar: $(sort "$logs/failed" | tr '\n' ' ')"
	status=1
fi
[ "$DETAY" = 1 ] || echo "Her dosyanın tam çıktısı: out/test.log"
exit "$status"
