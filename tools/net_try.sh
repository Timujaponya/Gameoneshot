#!/usr/bin/env bash
# Ayrı süreçlerde ekransız bir sunucu ve iki bot istemci çalıştırır, sonunda özetlerini yazar.
#   tools/net_try.sh [süre sn] [gidiş dönüş ms] [dalgalanma ms] [kayıp %] [kapı]
# HARITA=atlas (oyunun haritası), world ya da vale verilirse o harita, yoksa küçük dövüş alanı. Dövüş alanında üç özetteki sayılar aynı olmalıdır
# (son yarım saniyedeki olaylar dışında); ötekilerde istemci yalnızca çevresindekileri görür.
# HAVA="--weather=storm --season=winter" sunucuya havayı ve mevsimi söyler (yalnızca world ve vale'de hava vardır).
# KAPILAR=2 sunucuyu iki kapı süreciyle açar (kapı numarası ve bir fazlası kullanılır).
# SINIF="mage rogue" iki istemcinin sınıflarını seçer; botlar yeteneklerini kullanır.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
seconds="${1:-30}"
port="${5:-24555}"
logs="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$logs"' EXIT
"$godot" --headless --path . -- --server --world= --map="${HARITA:-training}" --port="$port" --gates="${KAPILAR:-0}" --quit-after-s="$((seconds + 10))" ${HAVA:-} > "$logs/server.txt" 2>&1 &
sleep 1
read -r -a classes <<< "${SINIF:-}"
for i in 1 2; do
	"$godot" --headless --path . -- --connect=127.0.0.1 --port="$port" --profile= --bot --class="${classes[$((i - 1))]:-}" \
		--lag="${2:-100}" --jitter="${3:-20}" --loss="${4:-2}" --quit-after-s="$seconds" > "$logs/client$i.txt" 2>&1 &
done
wait
echo "Hat: ${2:-100} ms gidiş dönüş, ${3:-20} ms dalgalanma, %${4:-2} kayıp, $seconds sn"
grep -h "ÖZET" "$logs"/*.txt
# Godot kapanırken bırakılmamış betikleri "at exit" diye bildirir; oyunla ilgisi yok.
if grep -h "ERROR" "$logs"/*.txt | grep -v " at exit"; then exit 1; fi
