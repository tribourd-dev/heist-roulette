#!/usr/bin/env bash
# Measures the loudness of audio files against the audio spec's targets
# (docs/superpowers/specs/2026-11-29-audio-direction-design.md, "Loudness targets").
# Needs ffmpeg on PATH; warns only (never fails the build), since judging a mix
# still needs ears.
#
#   tools/check_audio.sh                 # every file under assets/audio and assets/music
#   tools/check_audio.sh path/to/a.ogg   # just these
set -uo pipefail
cd "$(dirname "$0")/.."

if ! command -v ffmpeg >/dev/null 2>&1; then
	echo "check_audio: ffmpeg not found, skipping loudness check"
	exit 0
fi

target_for() {  # integrated LUFS target and tolerance by folder
	# A layered stem split into frequency bands (<phase>_1/_2/_3.ogg next to each
	# other, see docs/audio-credits.md): the bands are levelled together as the full
	# mix, so each band alone is checked for peaks only.
	if [[ "$1" =~ ^(assets/music/.+)_[0-9]\.ogg$ ]] && [ -f "${BASH_REMATCH[1]}_2.ogg" ]; then
		echo ""; return
	fi
	case "$1" in
		assets/music/*) echo "-20 2" ;;
		*/barks/*) echo "-18 2" ;;
		*/ui/*) echo "-24 3" ;;
		*) echo "" ;;  # one-shots: peaks only
	esac
}

files=("$@")
if [ ${#files[@]} -eq 0 ]; then
	mapfile -t files < <(find assets/audio assets/music -type f \( -name '*.ogg' -o -name '*.wav' \) 2>/dev/null | sort)
fi
if [ ${#files[@]} -eq 0 ]; then
	echo "check_audio: no audio files yet"
	exit 0
fi

warn=0
for f in "${files[@]}"; do
	out=$(ffmpeg -hide_banner -nostats -i "$f" -af loudnorm=print_format=summary -f null - 2>&1)
	lufs=$(echo "$out" | awk '/Input Integrated/ {print $3}')
	peak=$(echo "$out" | awk '/Input True Peak/ {print $4}')
	if [ -z "$peak" ] || [ "$peak" = "-inf" ]; then  # clips under ~0.4 s: plain sample peak
		peak=$(ffmpeg -hide_banner -nostats -i "$f" -af volumedetect -f null - 2>&1 | awk '/max_volume/ {print $5}')
	fi
	t=$(target_for "$f")
	msg="$f: ${lufs} LUFS, true peak ${peak} dBTP"
	if awk -v p="$peak" 'BEGIN { exit !(p > -1.0) }'; then
		msg="$msg  WARNING: true peak above -1 dBTP"; warn=1
	fi
	if [ -n "$t" ]; then
		read -r goal tol <<< "$t"
		if awk -v l="$lufs" -v g="$goal" -v d="$tol" 'BEGIN { x = l - g; if (x < 0) x = -x; exit !(x > d) }'; then
			msg="$msg  WARNING: target ${goal} LUFS (±${tol})"; warn=1
		fi
	fi
	echo "$msg"
done
[ $warn -eq 0 ] && echo "check_audio: all files within targets"
exit 0
