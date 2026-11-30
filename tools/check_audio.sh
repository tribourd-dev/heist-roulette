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

# The music phases whose _1/_2/_3 layers are frequency bands of one loop (listed
# explicitly, so real composed stems under the same names keep their own check).
BAND_SETS="assets/music/shared/casing assets/music/shared/alarm"
is_band() {
	local s
	for s in $BAND_SETS; do
		case "$1" in "${s}"_[123].ogg) return 0 ;; esac
	done
	return 1
}

target_for() {  # integrated LUFS target and tolerance by folder
	# Layered stems that are frequency bands of one loop (docs/audio-credits.md):
	# a band alone is checked for peaks only; the set is measured summed (see below).
	if is_band "$1"; then echo ""; return; fi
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
# Band sets: the three bands played together must hit the music target.
for s in $BAND_SETS; do
	[ -f "${s}_1.ogg" ] && [ -f "${s}_2.ogg" ] && [ -f "${s}_3.ogg" ] || continue
	out=$(ffmpeg -hide_banner -nostats -i "${s}_1.ogg" -i "${s}_2.ogg" -i "${s}_3.ogg" 		-filter_complex "amix=inputs=3:normalize=0,loudnorm=print_format=summary" -f null - 2>&1)
	lufs=$(echo "$out" | awk '/Input Integrated/ {print $3}')
	msg="${s}_1+2+3 (summed): ${lufs} LUFS"
	if awk -v l="$lufs" 'BEGIN { x = l + 20; if (x < 0) x = -x; exit !(x > 2) }'; then
		msg="$msg  WARNING: target -20 LUFS (±2)"; warn=1
	fi
	echo "$msg"
done
[ $warn -eq 0 ] && echo "check_audio: all files within targets"
exit 0
