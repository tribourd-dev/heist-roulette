#!/usr/bin/env bash
# Exports release builds of every preset in export_presets.cfg into build/:
# the full game and the demo (#89), for Windows and Linux x86_64.
# Needs the export templates (tools/install_export_templates.sh). Usage:
#   tools/export.sh            # all presets
#   tools/export.sh "Windows Demo"
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"
GODOT="$(godot_bin)"
presets=("$@")
if [ ${#presets[@]} -eq 0 ]; then
	presets=("Windows" "Linux" "Windows Demo" "Linux Demo")
fi
failed=0
for p in "${presets[@]}"; do
	path="$(awk -v n="$p" '$0=="name=\""n"\"" {f=1} f && /^export_path=/ {gsub(/export_path=|"/,""); print; exit}' export_presets.cfg)"
	mkdir -p "$(dirname "$path")"
	echo "== $p -> $path"
	if ! "$GODOT" --headless --path . --export-release "$p" "$path" 2>&1 | tee "/tmp/export-$$.log" | grep -E "ERROR|error" ; then :; fi
	if [ ! -f "$path" ]; then
		echo "EXPORT FAILED: $p"; failed=1
	fi
done
[ $failed = 0 ] && echo "EXPORT PASSED: ${presets[*]}"
exit $failed
