#!/usr/bin/env bash
# Repeatable performance benchmark (Phase 9): every target, headless (the host
# simulation), plus the bank in a window (rendering) when a display is there.
# Same conditions every time: seed 0, Normal, no saboteur, the player parked
# on the street, 10 s after a 2 s warm-up. Prints the [perf] lines per level and
# writes .smoke/bench.txt. Compare against docs/PERFORMANCE.md.
# Usage: tools/bench.sh [--no-window]
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/lib.sh"
G="$(godot_bin)" || { echo "bench: no Godot $GODOT_VERSION"; exit 1; }
OUT="$ROOT/.smoke/bench.txt"
mkdir -p "$ROOT/.smoke"
: > "$OUT"
ARGS=(--host --start-heist --seed=0 --saboteur=none --start-at=0,40 --perf=10 --quit-after=14)
port=7930
for lv in bank jewelry casino depot training; do
	"$G" --headless --path "$ROOT" -- "${ARGS[@]}" --level=$lv --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/headless $lv: /" | tee -a "$OUT"
	port=$((port + 1))
done
if [ "${1:-}" != "--no-window" ]; then
	"$G" --path "$ROOT" --resolution 1280x720 -- --host --start-heist --seed=0 --saboteur=none --start-at=0,-3 --perf=10 --quit-after=14 --level=bank --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/window bank: /" | tee -a "$OUT"
fi
echo "bench: wrote $OUT"
