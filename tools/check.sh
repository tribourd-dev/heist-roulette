#!/usr/bin/env bash
# The one command to run before opening a PR (CI runs it too):
# import + unit tests, then the headless multiplayer smoke test.
set -uo pipefail
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "== Unit tests (tools/test.sh)"
if ! "$TOOLS/test.sh"; then
	echo "CHECK FAILED: unit tests"; exit 1
fi

echo "== Multiplayer smoke test (tools/smoke_test.sh)"
if ! "$TOOLS/smoke_test.sh"; then
	echo "CHECK FAILED: smoke test"; exit 1
fi

echo "CHECK PASSED"
