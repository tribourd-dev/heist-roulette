#!/usr/bin/env bash
# Run the GUT unit tests headless, split into parallel shards (#437).
#
# The test files are split into TEST_JOBS shards balanced by their measured
# times (tests/test_timings.tsv; file size for files not in it) and each shard
# runs in its own headless Godot with its own HR_TEST_PORT and its own user data
# dir (APPDATA / XDG_DATA_HOME), so ports and user:// saves can't collide.
#   TEST_JOBS=N              shards (default: half the cores, 1..9); 1 = one process, as before
#   TEST_TIMINGS_UPDATE=1    rewrite tests/test_timings.tsv from this run
# Exits non-zero if any shard fails, a test script fails to parse, no tests ran
# (GUT itself exits 0 then), or the number of tests run isn't the number of
# `func test_` in tests/unit (a file silently dropped). Logs: .smoke/unit/.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)"

# Import once, first, so class_name scripts and GUT's own classes are registered.
godot_import "$GODOT_BIN"

OUT="$REPO_ROOT/.smoke/unit"
rm -rf "$OUT"
mkdir -p "$OUT"
TIMINGS="$REPO_ROOT/tests/test_timings.tsv"
MAX_JOBS=9  # this checkout's port block has room for 9: check_port 1..9

# Godot wants native paths on Windows (C:/...), plain ones elsewhere.
native_path() {
	if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi
}

cores() {
	nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2
}

cd "$REPO_ROOT"
mapfile -t FILES < <(find tests/unit -name 'test_*.gd' | LC_ALL=C sort)
if [[ ${#FILES[@]} -eq 0 ]]; then
	echo "TESTS FAILED: no test files in tests/unit"; exit 1
fi
# What must run: every top-level `func test_` (GUT runs each once; no inner
# Test classes or parameterised tests in this suite).
EXPECTED="$(cat "${FILES[@]}" | grep -cE '^func test_' || true)"

jobs="${TEST_JOBS:-}"
if [[ -z "$jobs" ]]; then
	jobs=$(( $(cores) / 2 ))
fi
if ! [[ "$jobs" =~ ^[0-9]+$ ]] || (( jobs < 1 )); then jobs=1; fi
if (( jobs > MAX_JOBS )); then
	echo "TEST_JOBS=$jobs: capped at $MAX_JOBS (this checkout's port block)"; jobs=$MAX_JOBS
fi
if (( jobs > ${#FILES[@]} )); then jobs=${#FILES[@]}; fi

# Plan the shards: longest first, each file to the least-loaded shard. Files
# not in the timing table are estimated from their size at the table's rate.
plan="$OUT/plan.tsv"
{
	for f in "${FILES[@]}"; do printf 'F\tres://%s\t%s\n' "$f" "$(wc -c < "$f" | tr -d ' ')"; done
	[[ -f "$TIMINGS" ]] && sed 's/^/T\t/' "$TIMINGS"
} | awk -F'\t' -v n="$jobs" '
	$1 == "T" { t[$2] = $3; next }
	$1 == "F" { path[++nf] = $2; size[$2] = $3 }
	END {
		for (i = 1; i <= nf; i++) if (path[i] in t) { ks += t[path[i]]; kb += size[path[i]] }
		rate = (kb > 0 && ks > 0) ? ks / kb : 0.0001
		for (i = 1; i <= nf; i++) { p = path[i]; est[i] = (p in t) ? t[p] : size[p] * rate }
		# selection sort by estimate, descending (a few hundred files)
		for (i = 1; i <= nf; i++) order[i] = i
		for (i = 1; i <= nf; i++) for (j = i + 1; j <= nf; j++)
			if (est[order[j]] > est[order[i]]) { x = order[i]; order[i] = order[j]; order[j] = x }
		for (s = 0; s < n; s++) load[s] = 0
		for (k = 1; k <= nf; k++) {
			i = order[k]; best = 0
			for (s = 1; s < n; s++) if (load[s] < load[best]) best = s
			load[best] += est[i]
			printf "%d\t%s\t%.1f\n", best, path[i], est[i]
		}
	}' > "$plan"

if [[ -n "${HR_TEST_PORT:-}" ]]; then
	port_of() { echo $(( HR_TEST_PORT + $1 )); }
elif (( jobs == 1 )); then
	port_of() { check_port 2; }  # as before
else
	# Clear of smoke (+0) and the playtests (+10 up). The session check's lanes use
	# +1..+4 too, but check.sh runs its stages one after another.
	port_of() { check_port $(( 1 + $1 )); }
fi

pids=()
cleanup() {
	for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
}
trap cleanup INT TERM

start=$(date +%s)
echo "Unit tests: ${#FILES[@]} files, $EXPECTED tests, $jobs shard(s)"
for (( s = 0; s < jobs; s++ )); do
	list="$(awk -F'\t' -v s="$s" '$1 == s { printf "%s%s", sep, $2; sep = "," }' "$plan")"
	data="$OUT/data_$s"
	mkdir -p "$data"
	(
		export HR_TEST_PORT="$(port_of "$s")"
		export HR_TEST_TIMINGS="$(native_path "$OUT/timings_$s.tsv")"
		# Own user:// per shard: Godot reads APPDATA on Windows, XDG_DATA_HOME on Linux.
		if (( jobs > 1 )); then
			export APPDATA="$(native_path "$data")"
			export XDG_DATA_HOME="$data"
		fi
		rc=0
		"$GODOT_BIN" --headless --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gconfig= \
			-gtest="$list" -glog=1 -gexit -gpre_run_script=res://tests/timing_hook.gd \
			> "$OUT/shard_$s.log" 2>&1 || rc=$?
		echo "$rc" > "$OUT/shard_$s.rc"
	) &
	pids+=($!)
	if (( jobs == 1 )); then
		# One process: stream its output, as before.
		tail -f "$OUT/shard_0.log" --pid="${pids[0]}" 2>/dev/null &
		tailer=$!
	fi
done
for p in "${pids[@]}"; do wait "$p" || true; done
[[ -n "${tailer:-}" ]] && { wait "$tailer" 2>/dev/null || true; }
wall=$(( $(date +%s) - start ))

strip() { sed 's/\x1b\[[0-9;]*m//g' "$1"; }
total=0
passing=0
failed=()
for (( s = 0; s < jobs; s++ )); do
	log="$OUT/shard_$s.log"
	rc="$(cat "$OUT/shard_$s.rc" 2>/dev/null || echo 99)"
	files_in=$(awk -F'\t' -v s="$s" '$1 == s' "$plan" | wc -l | tr -d ' ')
	tests="$(strip "$log" | awk '/^Tests[ \t]/ { n = $2 } END { print n + 0 }')"
	pass="$(strip "$log" | awk '/^Passing Tests[ \t]/ { n = $3 } END { print n + 0 }')"
	took="$(strip "$log" | awk '/^Time[ \t]/ { t = $2 } END { print t }')"
	total=$(( total + tests )); passing=$(( passing + pass ))
	why=""
	if [[ "$rc" != 0 ]]; then why="GUT exit code $rc"
	elif grep -qE "Parse Error|Ignoring script|Nothing was run" "$log"; then why="a test script did not load, or no tests ran"
	elif (( tests == 0 )); then why="no tests ran"
	fi
	echo "  shard $s: $files_in files, $pass/$tests passed, ${took:-?} ${why:+ FAILED: $why}"
	[[ -n "$why" ]] && failed+=("$s")
done

# Timings: the slowest files of this run (and the table, when asked).
cat "$OUT"/timings_*.tsv 2>/dev/null | sed 's/\r$//' | LC_ALL=C sort -t$'\t' -k2,2 -g -r > "$OUT/timings.tsv" || true
if [[ "${TEST_TIMINGS_UPDATE:-}" == 1 && -s "$OUT/timings.tsv" ]]; then
	LC_ALL=C sort "$OUT/timings.tsv" > "$TIMINGS"
	echo "Updated $TIMINGS"
fi

for s in "${failed[@]}"; do
	echo; echo "===== shard $s log ($OUT/shard_$s.log) ====="
	(( jobs > 1 )) && cat "$OUT/shard_$s.log"
done
echo "Unit tests: $passing/$total passed in ${wall}s, $jobs shard(s) (expected $EXPECTED tests). Slowest files:"
head -5 "$OUT/timings.tsv" 2>/dev/null | awk -F'\t' '{ printf "  %7.1fs  %s\n", $2, $1 }'
if (( ${#failed[@]} > 0 )); then
	echo "TESTS FAILED: shard(s) ${failed[*]}"; exit 1
fi
if (( total != EXPECTED )); then
	echo "TESTS FAILED: $total tests ran, but tests/unit has $EXPECTED top-level func test_ (a file was dropped?)"; exit 1
fi
echo "TESTS PASSED"
