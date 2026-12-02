#!/usr/bin/env bash
# Renders the NPC talk barks (#383) with best-tts-godot and commits-ready OGGs:
#   assets/audio/shared/talk_<voice>_<bark>.ogg  (Git LFS, ~-18 LUFS)
# plus .smoke/talk_barks/stt_test.wav (a spoken test sentence for --dev-stt-file).
# Needs a GPU (opens a window), addons/best-tts (tools/fetch_local_ai.sh) and ffmpeg.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"
G="$(godot_bin)"
out="$REPO_ROOT/.smoke/talk_barks"
rm -rf "$out"; mkdir -p "$out"; touch "$out/.gdignore"
"$G" --path . --script res://tools/render_talk_barks.gd -- "$out"
command -v ffmpeg >/dev/null || { echo "render_talk_barks: ffmpeg needed for the OGGs"; exit 1; }
n=0
for wav in "$out"/talk_*.wav; do
	ogg="assets/audio/shared/$(basename "${wav%.wav}").ogg"
	ffmpeg -hide_banner -loglevel error -y -i "$wav" -af "apad=pad_dur=0.6,loudnorm=I=-18:TP=-2:LRA=7,atrim=end=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$wav")" \
		-ar 24000 -ac 1 -c:a libvorbis -q:a 4 "$ogg"
	n=$((n + 1))
done
"$G" --headless --path . --import >/dev/null 2>&1 || true
echo "render_talk_barks: $n OGGs in assets/audio/shared/ (test sentence: $out/stt_test.wav)"
