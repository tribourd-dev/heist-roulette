#!/usr/bin/env bash
# The one command to run before opening a PR (CI runs it too):
# import + unit tests, the headless multiplayer smoke test, then the session-rule checks.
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

echo "== Unit tests (tools/test.sh)"
if ! "$TOOLS/test.sh"; then
	echo "CHECK FAILED: unit tests"; exit 1
fi

echo "== Multiplayer smoke test (tools/smoke_test.sh)"
if ! "$TOOLS/smoke_test.sh"; then
	echo "CHECK FAILED: smoke test"; exit 1
fi

echo "== Session rules: spectators, client drop (tools/session_check.sh)"
if ! "$TOOLS/session_check.sh"; then
	echo "CHECK FAILED: session check"; exit 1
fi

echo "== Input-driven scenarios, quick set (tools/playtest.sh)"
if ! "$TOOLS/playtest.sh" new_game movement pause_settings punch; then
	echo "CHECK FAILED: playtest"; exit 1
fi

echo "CHECK PASSED"
