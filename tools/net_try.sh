#!/usr/bin/env bash
# Ayrı süreçlerde ekransız bir sunucu ve iki bot istemci çalıştırır, sonunda özetlerini yazar.
#   tools/net_try.sh [süre sn] [gidiş dönüş ms] [dalgalanma ms] [kayıp %] [kapı]
# Üç özetteki sayılar aynı olmalıdır (son yarım saniyedeki olaylar dışında).
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
seconds="${1:-30}"
port="${5:-24555}"
logs="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$logs"' EXIT
"$godot" --headless --path . -- --server --port="$port" --quit-after-s="$((seconds + 3))" > "$logs/server.txt" 2>&1 &
sleep 1
for i in 1 2; do
	"$godot" --headless --path . -- --connect=127.0.0.1 --port="$port" --bot \
		--lag="${2:-100}" --jitter="${3:-20}" --loss="${4:-2}" --quit-after-s="$seconds" > "$logs/client$i.txt" 2>&1 &
done
wait
echo "Hat: ${2:-100} ms gidiş dönüş, ${3:-20} ms dalgalanma, %${4:-2} kayıp, $seconds sn"
grep -h "ÖZET" "$logs"/*.txt
if grep -h "ERROR" "$logs"/*.txt | grep -v "still in use at exit"; then exit 1; fi
