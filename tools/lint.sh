#!/usr/bin/env bash
# GDScript lint (gdtoolkit 4.5.0, config in gdlintrc): parse errors, naming, unused
# arguments, suspicious code. Style rules (line length, member order) are off.
# Install once: pip install gdtoolkit==4.5.0   (or set GDLINT=/path/to/gdlint)
# If gdlint isn't installed locally this prints a notice and passes; CI always runs it.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/tools/lib.sh"
cd "$ROOT"
if [ -n "${GDLINT:-}" ]; then
	LINT=("$GDLINT")
elif command -v gdlint >/dev/null 2>&1; then
	LINT=(gdlint)
elif "$(python_bin)" -c "import gdtoolkit" >/dev/null 2>&1; then
	LINT=("$(python_bin)" -m gdtoolkit.linter)
else
	if [ -n "${CI:-}" ]; then echo "lint: gdtoolkit missing on CI"; exit 1; fi
	echo "lint: gdtoolkit not installed, skipped (pip install gdtoolkit==4.5.0)"
	exit 0
fi
"${LINT[@]}" scripts tests tools
