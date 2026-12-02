#!/usr/bin/env bash
# Rebuilds the toon character kit (see build_toon_kit.py). BLENDER=/path/to/blender overrides the binary.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
BLENDER="${BLENDER:-$(command -v blender || echo /d/Blender/blender.exe)}"
"$BLENDER" -b --factory-startup --python tools/blender/build_toon_kit.py -- "$@" 2>&1 \
	| grep -vE "^(Blender [0-9]|Read prefs|Info:|INFO|$)|DeprecationWarning|use_nodes = True|glTF|Draco|^[0-9:. ]+\|| Fra:|^Saved:|Time: |^Append frame" || true
