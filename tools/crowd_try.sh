#!/usr/bin/env bash
# Kalabalık denemesi: kapı süreçli bir sunucu ve çok sayıda hafif oyuncu; istenirse ortasında bir kapı süreci öldürülür.
#   tools/crowd_try.sh [oyuncu] [süre sn] [kapı süreci; 0: tek süreç] [kapı]
# OLDUR=1 verilirse yarı yolda ikinci kapı kill -9 ile öldürülür; oyuncuları öteki kapıdan dönmelidir.
# Özet: "adım" sunucu adımının ortancası ve en yavaş yüzde birin sınırıdır; bütçe 16,7 ms. "boşluk" 150 ms'yi aşan sessizliklerdir.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
count="${1:-32}"
seconds="${2:-30}"
gates="${3:-2}"
port="${4:-24560}"
# Bir istemci süreci yaklaşık 32 oyuncunun şifrelemesine yeter.
crowd_count=$((count > 64 ? (count + 31) / 32 : 2))
logs="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$logs"' EXIT
"$godot" --headless --path . -- --server --world= --port="$port" --gates="$gates" --max-players="$count" \
	--per-address=$((count * 2)) --quit-after-s="$((seconds + 12))" > "$logs/server.txt" 2>&1 &
server=$!
# Kapılar açılmadan gelen kapalı kapıya çarpar.
ready="Sunucu hazır"
[ "$gates" -gt 0 ] && ready="Kapılar açık"
for _ in $(seq 100); do grep -q "$ready" "$logs/server.txt" && break; sleep 0.2; done
crowds=()
for i in $(seq "$crowd_count"); do
	"$godot" --headless --path . -s res://tests/crowd.gd -- --port="$port" --count="$((count / crowd_count))" --seconds="$seconds" --seed="$i" \
		> "$logs/crowd$i.txt" 2>&1 &
	crowds+=($!)
done
if [ "${OLDUR:-0}" = 1 ]; then
	sleep $((seconds / 2))
	pkill -9 -P "$server" -f -- "--port=$((port + 1)) --link"
fi
failed=0
for pid in "${crowds[@]}"; do wait "$pid" || failed=1; done
wait "$server" || failed=1
echo "$count oyuncu, $gates kapı süreci, $seconds sn"
grep -h "KALABALIK\|ÖZET\|yeniden açılıyor" "$logs"/*.txt
# Öldürülen kapıya bağlı istemcide mbedTLS "karşısı yok"u -0x6C00 (-27648) hatası olarak yazar; beklenen odur.
noise=" at exit\|Pages in use"
[ "${OLDUR:-0}" = 1 ] && noise="$noise\|0x6C00\|-27648"
if grep -h "ERROR" "$logs"/*.txt | grep -v -- "$noise"; then failed=1; fi
if pgrep -P "$server" > /dev/null; then echo "Kapı süreci açık kaldı"; failed=1; fi
exit "$failed"
