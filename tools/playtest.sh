#!/usr/bin/env bash
# Input-driven end-to-end scenarios (Phase 3), headless, in parallel.
# Each one plays the real game through normal controls and writes a JSON report:
#   .smoke/reports/<scenario>.json  (+ .log)
# Usage: tools/playtest.sh [scenario ...]     default: every scenario
#        PLAYTEST_ARGS="--difficulty=hard" tools/playtest.sh bank_heist
#        PLAYTEST_SEEDS="0 1 2 3 4" tools/playtest.sh bank_grab   each scenario on each
#            layout seed (reports <scenario>@<seed>.json), and a pass rate per scenario (#380)
# Prints PASS/FAIL per scenario and "PLAYTEST PASSED" or "PLAYTEST FAILED".
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/lib.sh"
G="$(godot_bin)" || { echo "playtest: no Godot $GODOT_VERSION (run tools/setup.sh)"; exit 1; }
OUT="$ROOT/.smoke/reports"
mkdir -p "$OUT"

ALL=(new_game movement pause_settings crowd_read npc_life bank_stealth jewelry_heist loud_fail random_input level_soak held_items holdup_lines heist_start_hud bank_grab guard_catch hot_drill slip_trip lemon_tools slapstick lineup)
if [ $# -gt 0 ]; then SCEN=("$@"); else SCEN=("${ALL[@]}"); fi
# Seed 0 (the original layout), no saboteur: comparable runs. Override with PLAYTEST_ARGS.
EXTRA=(--seed=0 --saboteur=none --night=none ${PLAYTEST_ARGS:-})

port="$(check_port 10)"  # this checkout's own block, so parallel worktrees don't clash
pids=()
dogs=()
# Runs: "scenario" (its usual layout), or "scenario@seed" with PLAYTEST_SEEDS.
RUNS=()
for s in "${SCEN[@]}"; do
	if [ -n "${PLAYTEST_SEEDS:-}" ]; then
		for sd in $PLAYTEST_SEEDS; do RUNS+=("$s@$sd"); done
	else
		RUNS+=("$s")
	fi
done
for run in "${RUNS[@]}"; do
	s="${run%@*}"
	rm -f "$OUT/$run.json"
	# Per-scenario layout: crowd_read needs a non-calm customer (seed 3: nervous);
	# npc_life needs NPC-to-NPC chats, which seed 0 turns off (seed 12: the bank guards meet).
	more=()
	case "$s" in crowd_read) more=(--seed=3) ;; npc_life) more=(--seed=12) ;; temperament_tells) more=(--seed=2) ;; esac
	if [ "$run" != "$s" ]; then more=(--seed="${run#*@}"); fi  # PLAYTEST_SEEDS: this run's layout
	"$G" --headless --path "$ROOT" -- --scenario="$s" --report="$OUT/$run.json" \
		--port=$port --profile="playtest_${run/@/_}" "${EXTRA[@]}" "${more[@]}" > "$OUT/$run.log" 2>&1 &
	pid=$!
	pids+=("$pid")
	# Watchdog: Git Bash's `timeout` doesn't stop Godot, so kill it ourselves.
	# Polls once a second, so it ends with the run (no stray sleep left behind).
	( for _ in $(seq 300); do sleep 1; kill -0 "$pid" 2>/dev/null || exit 0; done; kill "$pid" 2>/dev/null ) >/dev/null 2>&1 &
	dogs+=("$!")
	port=$((port + 1))
done
for pid in "${pids[@]}"; do wait "$pid" 2>/dev/null; done
for d in "${dogs[@]}"; do kill "$d" 2>/dev/null; done

fail=0
declare -A passed=()
declare -A ran=()
for run in "${RUNS[@]}"; do
	s="${run%@*}"
	if [ -f "$OUT/$run.json" ]; then
		line="$("$(python_bin)" - "$OUT/$run.json" <<'PY'
import json, sys
r = json.load(open(sys.argv[1], encoding="utf-8"))
bad = [c["check"] for c in r["checks"] if not c["pass"]]
print("%s %s (%d checks, %d errors, %.0f s)%s" % (r["status"].upper(), r["scenario"], len(r["checks"]),
	len(r["errors"]), r["duration_s"], ("  failed: " + "; ".join(bad)) if bad else ""))
PY
)"
	else
		line="FAIL $run (no report: crashed or killed; see $OUT/$run.log)"
	fi
	[ "$run" != "$s" ] && line="${line/ $s / $run }"
	echo "$line"
	ran[$s]=$(( ${ran[$s]:-0} + 1 ))
	case "$line" in PASS*) passed[$s]=$(( ${passed[$s]:-0} + 1 )) ;; *) fail=1 ;; esac
done
if [ -n "${PLAYTEST_SEEDS:-}" ]; then
	for s in "${SCEN[@]}"; do echo "RATE $s: ${passed[$s]:-0}/${ran[$s]:-0} layouts passed"; done
fi
if [ $fail -eq 0 ]; then echo "PLAYTEST PASSED"; else echo "PLAYTEST FAILED"; exit 1; fi
