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
for lv in bank jewelry casino depot training grand_bank high_street; do
	# The Grand Bank (spec 2026-12-01 section 8, from stage 1) and High Street (#624): their ground ends at z 20, so park nearer.
	EXTRA=(); [[ $lv == grand_bank || $lv == high_street ]] && EXTRA=(--start-at=0,10)
	"$G" --headless --path "$ROOT" -- "${ARGS[@]}" "${EXTRA[@]}" --level=$lv --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/headless $lv: /" | tee -a "$OUT"
	port=$((port + 1))
done
# The Grand Bank on Hard (stage 3, #353): its full population, the budget's own case.
"$G" --headless --path "$ROOT" -- "${ARGS[@]}" --start-at=0,10 --difficulty=hard --level=grand_bank --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/headless grand_bank hard: /" | tee -a "$OUT"
port=$((port + 1))
if [ "${1:-}" != "--no-window" ]; then
	"$G" --path "$ROOT" --resolution 1280x720 -- --host --start-heist --seed=0 --saboteur=none --start-at=0,-3 --perf=10 --quit-after=14 --level=bank --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/window bank: /" | tee -a "$OUT"
	port=$((port + 1))
	# The Grand Bank's hall with its people (district visibility, NPC bodies).
	"$G" --path "$ROOT" --resolution 1280x720 -- --host --start-heist --seed=0 --saboteur=none --start-at=0,-3 --perf=10 --quit-after=14 --level=grand_bank --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/window grand_bank: /" | tee -a "$OUT"
	port=$((port + 1))
	# High Street's hall (#624).
	"$G" --path "$ROOT" --resolution 1280x720 -- --host --start-heist --seed=0 --saboteur=none --start-at=0,-3 --perf=10 --quit-after=14 --level=high_street --port=$port --profile=bench 2>&1 | grep "\[perf\]" | sed "s/^/window high_street: /" | tee -a "$OUT"
fi
echo "bench: wrote $OUT"
