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
# In parallel chunks: one gdlint is single-threaded and took ~35 s over the whole
# project; chunks across the cores take a few seconds. xargs exits non-zero if any
# chunk found a problem. Only the problems (and parse errors) are printed.
jobs="$(cpu_count)"
out="$(find scripts tests tools -name '*.gd' -print0 | LC_ALL=C sort -z 	| xargs -0 -P "$jobs" -n 40 "${LINT[@]}" 2>&1)"
rc=$?
grep -v '^Success: no problems found' <<<"$out" || true
if [ "$rc" -ne 0 ]; then
	echo "lint: problems found"
	exit 1
fi
echo "lint: no problems found"
