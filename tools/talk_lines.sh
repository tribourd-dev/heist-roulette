#!/usr/bin/env bash
# NPC voice lines (pre-recorded talk): which clips of docs/audio/npc-voice-lines.csv
# exist under assets/audio/shared/ (talk_*.ogg) and which are missing. Warns only, always exits 0.
#   tools/talk_lines.sh           counts per voice
#   tools/talk_lines.sh --list    also names every missing clip
#   tools/talk_lines.sh --write   regenerate the CSV from scripts/talk/talk_lines.gd first
# The unit test test_talk_lines.gd fails if the CSV and the table drift apart.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)" || exit 1
"$GODOT_BIN" --headless --path "$REPO_ROOT" res://tools/talk_lines.tscn -- "$@" 2>&1 | grep -v "^Godot Engine" | grep -v "^$"
exit 0
