#!/usr/bin/env bash
# The one command to run before opening a PR (CI runs it too):
# asset, localisation and lint checks, the unit tests, then the networked checks
# (smoke test, session rules, quick playtests) side by side.
set -uo pipefail
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$TOOLS/lib.sh"

echo "== Asset conventions (tools/check_assets.sh)"
if ! "$TOOLS/check_assets.sh"; then
	echo "CHECK FAILED: assets"; exit 1
fi

echo "== Localisation (tools/i18n/extract.py --check)"
if ! "$(python_bin)" "$TOOLS/i18n/extract.py" --check; then
	echo "CHECK FAILED: localisation"; exit 1
fi

echo "== GDScript lint (tools/lint.sh)"
if ! "$TOOLS/lint.sh"; then
	echo "CHECK FAILED: lint"; exit 1
fi

echo "== Godot import"
unset HR_IMPORTED  # always import here, whatever the caller's environment says
if ! godot_import "$(godot_bin)"; then
	echo "CHECK FAILED: import"; exit 1
fi
export HR_IMPORTED=1  # the stages below skip their own import (tools/lib.sh)

echo "== Unit tests (tools/test.sh)"
if ! "$TOOLS/test.sh"; then
	echo "CHECK FAILED: unit tests"; exit 1
fi

# The networked stages run side by side: each has its own ports in this checkout's
# block (smoke +0, session lanes +1..+4, playtests +10 up) and mostly waits on game
# timers, so together they take about as long as the session check alone. Each
# one's output is printed in turn when all are done. Only on 12+ cores (else, and
# with CHECK_SERIAL=1, one after another, as before): on CI's 4 cores the load
# would make the timed multiplayer checks flaky.
if [[ "${CHECK_SERIAL:-}" == 1 ]] || (( $(cpu_count) < 12 )); then
	# One after another, output live, stop at the first failure (as before).
	echo "== Multiplayer smoke test (tools/smoke_test.sh)"
	"$TOOLS/smoke_test.sh" || { echo "CHECK FAILED: smoke test"; exit 1; }
	echo "== Session rules (tools/session_check.sh)"
	"$TOOLS/session_check.sh" || { echo "CHECK FAILED: session check"; exit 1; }
	echo "== Input-driven scenarios, quick set (tools/playtest.sh)"
	"$TOOLS/playtest.sh" new_game movement pause_settings punch || { echo "CHECK FAILED: playtest"; exit 1; }
else
	logs="$REPO_ROOT/.smoke/check"
	rm -rf "$logs"; mkdir -p "$logs"
	echo "== Smoke test, session rules and quick playtests side by side (logs: .smoke/check/)"
	"$TOOLS/smoke_test.sh" > "$logs/smoke.log" 2>&1 & smoke_pid=$!
	"$TOOLS/session_check.sh" > "$logs/session.log" 2>&1 & session_pid=$!
	"$TOOLS/playtest.sh" new_game movement pause_settings punch > "$logs/playtest.log" 2>&1 & playtest_pid=$!
	bad=""
	for name in smoke playtest session; do  # quickest first: each prints as it ends
		pid_var="${name}_pid"
		if wait "${!pid_var}"; then rc=0; else rc=$?; fi
		echo "== $name (exit $rc)"
		cat "$logs/$name.log"
		[[ $rc -eq 0 ]] || bad="$bad $name"
	done
	if [[ -n "$bad" ]]; then
		echo "CHECK FAILED:$bad"; exit 1
	fi
fi

echo "CHECK PASSED"
