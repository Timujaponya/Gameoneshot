#!/usr/bin/env bash
# Aşama 4 denemesi: kayıtlı dünyada iki üretici bot oynar, sunucu birden öldürülür (kill -9), aynı kayıtla yeniden açılır
# ve oyuncular eşyaları ile paralarına döner.
#   tools/economy_try.sh [ilk bölüm sn] [ikinci bölüm sn] [kapı]
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
port="${3:-24556}"
world="deneme-$$"
logs="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$logs"' EXIT

server() {
	"$godot" --headless --path . -- --server --world="$world" --port="$port" "$@" > "$logs/server.txt" 2>&1 &
	server_pid=$!
	sleep 2
}

players() {
	local wait_for=()
	for i in 1 2; do
		"$godot" --headless --path . -- --connect=127.0.0.1 --port="$port" --bot=trader --profile="$world-$i" \
			--lag=100 --jitter=20 --loss=2 --quit-after-s="$1" > "$logs/client$i.txt" 2>&1 &
		wait_for+=($!)
	done
	wait "${wait_for[@]}"
	grep -h "ÖZET" "$logs"/client*.txt
}

server
echo "== Birinci açılış"
players "${1:-440}"
# Kayıt aralığı dolsun, sonra elektrik kesilmiş gibi öldür.
sleep 21
kill -9 "$server_pid"
wait "$server_pid" 2>/dev/null || true
server --quit-after-s="$((${2:-20} + 6))"
echo "== kill -9 sonrası ikinci açılış"
players "${2:-20}"
wait "$server_pid"
grep -h -i -E "kayıt|ÖZET" "$logs/server.txt" || true
if grep -h "ERROR" "$logs"/*.txt | grep -v " at exit"; then exit 1; fi
