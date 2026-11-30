#!/usr/bin/env bash
# Run the GUT unit tests headless. Exits non-zero if any test fails, if a test
# script fails to parse, or if no tests ran at all (GUT itself exits 0 then).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)"
# Networked unit tests host on this checkout's own port (tests read HR_TEST_PORT).
export HR_TEST_PORT="${HR_TEST_PORT:-$(check_port 2)}"

# Import first so class_name scripts and GUT's own classes are registered.
godot_import "$GODOT_BIN"

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
status=0
"$GODOT_BIN" --headless --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gconfig=.gutconfig.json 2>&1 \
	| tee "$log" || status=$?

if [[ $status -ne 0 ]]; then
	echo "TESTS FAILED (GUT exit code $status)"; exit "$status"
fi
if grep -qE "Parse Error|Ignoring script|Nothing was run" "$log"; then
	echo "TESTS FAILED: a test script did not load, or no tests ran (see above)"; exit 1
fi
echo "TESTS PASSED"
