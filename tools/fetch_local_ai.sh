#!/usr/bin/env bash
## Fetches the optional offline speech input for talking to NPCs (hold Y to
## speak) at pinned versions, verifies each SHA-256, and links it into the checkout:
##   local_ai/   whisper.cpp (whisper-cli, whisper-server) and the whisper
##               tiny.en + base.en weights (~220 MB; gitignored; the game uses
##               tiny.en, base.en is the fallback for long recordings)
## NPCs answer with pre-recorded lines (scripts/talk/talk_lines.gd), so nothing
## else is needed. --live also fetches the old live-AI experiment, used only
## with --talk-brain=llama (dev): llama.cpp + the Qwen3-4B weights and the
## best-tts-godot Kokoro voice addon (addons/best-tts/, gitignored), ~5 GB.
## Downloads land in a cache outside the repo (HR_AI_CACHE, default
## $LOCALAPPDATA/HeistRoulette/ai-cache), so worktrees share one copy.
## Safe to re-run. The game runs without any of this: typed talk only.
## Usage: tools/fetch_local_ai.sh [--live] [--check]   (--check: verify only, exit 1 if missing)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root="$(pwd)"

if [[ -n "${HR_AI_CACHE:-}" ]]; then
	cache="$HR_AI_CACHE"
elif [[ -n "${LOCALAPPDATA:-}" ]]; then
	cache="$(cygpath -u "$LOCALAPPDATA" 2>/dev/null || echo "$LOCALAPPDATA")/HeistRoulette/ai-cache"
else
	cache="$HOME/.cache/heist-roulette/ai"
fi
check_only=false
live=false
for a in "$@"; do
	[[ "$a" == "--check" ]] && check_only=true
	[[ "$a" == "--live" ]] && live=true
done

# name | url | sha256 | unpack (zip or file)
LLAMA_TAG="b12900"
WHISPER_TAG="b5907"
BEST_TTS_REPO="https://github.com/studio-ransom/best-tts-godot.git"
BEST_TTS_SHA="47dee581ac62b332d0a842d0d478937df637d781"
LIVE_FILES=(
	"llama-vulkan|https://github.com/ggml-org/llama.cpp/releases/download/${LLAMA_TAG}/llama-${LLAMA_TAG}-bin-win-vulkan-x64.zip|7434b12aca65439475cf5c91d7cc48d08c3e4ee13ca804aaab0dc21aae9e4585|zip"
	"llama-cpu|https://github.com/ggml-org/llama.cpp/releases/download/${LLAMA_TAG}/llama-${LLAMA_TAG}-bin-win-cpu-x64.zip|a42bf47b04636cc41a7bde6f3c8da2ce42435d8d8f5403123dc172aaf64316cc|zip"
	"models/Qwen3-4B-Q4_K_M.gguf|https://huggingface.co/Qwen/Qwen3-4B-GGUF/resolve/main/Qwen3-4B-Q4_K_M.gguf|7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5|file"
)
FILES=(
	"whisper|https://github.com/ggml-org/whisper.cpp/releases/download/${WHISPER_TAG}/whisper-bin-x64.zip|ecca07b277d943e9b9f4712856a144b857271a6b333104e511e1988e80db582b|zip"
	"models/ggml-base.en.bin|https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin|a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002|file"
	"models/ggml-tiny.en.bin|https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.en.bin|921e4cf8686fdd993dcd081a5da5b6c365bfde1162e72b08d75ac75289920b1f|file"
)

sha_of() { sha256sum "$1" | cut -d' ' -f1; }

$live && FILES+=("${LIVE_FILES[@]}")
mkdir -p "$cache/downloads" "$cache/models"
missing=0
for entry in "${FILES[@]}"; do
	IFS='|' read -r name url sha kind <<<"$entry"
	if [[ "$kind" == "zip" ]]; then
		dl="$cache/downloads/$(basename "$url")"
		dest="$cache/$name"
	else
		dl="$cache/$name"
		dest="$dl"
	fi
	if [[ -f "$dl" && "$(sha_of "$dl")" == "$sha" ]]; then
		:
	elif $check_only; then
		echo "missing: $name"; missing=1; continue
	else
		echo "downloading $name"
		curl -fL --retry 3 -o "$dl.part" "$url"
		got="$(sha_of "$dl.part")"
		if [[ "$got" != "$sha" ]]; then
			rm -f "$dl.part"
			echo "SHA-256 mismatch for $name (got $got)" >&2; exit 1
		fi
		mv "$dl.part" "$dl"
	fi
	if [[ "$kind" == "zip" && ! -d "$dest" ]]; then
		mkdir -p "$dest.tmp" && unzip -q -o "$dl" -d "$dest.tmp" && mv "$dest.tmp" "$dest"
	fi
done

# best-tts-godot (no releases yet: pinned commit); --live only
tts="$cache/best-tts-godot"
if $live && [[ ! -d "$tts/.git" ]]; then
	if $check_only; then echo "missing: best-tts-godot"; missing=1
	else git clone -q "$BEST_TTS_REPO" "$tts"; fi
fi
if $live && [[ -d "$tts/.git" ]]; then
	if [[ "$(git -C "$tts" rev-parse HEAD)" != "$BEST_TTS_SHA" ]]; then
		$check_only && { echo "best-tts-godot not at the pinned commit"; missing=1; } \
			|| { git -C "$tts" fetch -q origin "$BEST_TTS_SHA"; git -C "$tts" -c advice.detachedHead=false checkout -q "$BEST_TTS_SHA"; }
	fi
fi
$check_only && { [[ $missing == 0 ]] && echo "local AI: all present in $cache"; exit $missing; }

# Lay out local_ai/ in the checkout (copies: Windows symlinks need admin).
la="$root/local_ai"
mkdir -p "$la/bin/whisper" "$la/models"
touch "$la/.gdignore"
copy_dir() { # copy a release folder's contents (some zips nest one folder)
	local src="$1" dst="$2"
	local inner; inner="$(find "$src" -name '*.exe' -print -quit | xargs -r dirname)"
	cp -ru "${inner:-$src}/." "$dst/"
}
copy_dir "$cache/whisper" "$la/bin/whisper"
models=(ggml-base.en.bin ggml-tiny.en.bin)
if $live; then
	mkdir -p "$la/bin/llama-vulkan" "$la/bin/llama-cpu"
	copy_dir "$cache/llama-vulkan" "$la/bin/llama-vulkan"
	copy_dir "$cache/llama-cpu" "$la/bin/llama-cpu"
	models+=(Qwen3-4B-Q4_K_M.gguf)
fi
for m in "${models[@]}"; do
	[[ -f "$la/models/$m" && "$(stat -c%s "$la/models/$m")" == "$(stat -c%s "$cache/models/$m")" ]] \
		|| cp "$cache/models/$m" "$la/models/$m"
done
if ! $live; then
	echo "speech input ready: $la (cache $cache)"
	exit 0
fi
# Keep the addon's own folder name: its scripts load res://addons/<name>/...
addon_src="$(find "$tts/addons" -mindepth 1 -maxdepth 1 -type d -print -quit)"
addon_name="$(basename "$addon_src")"
mkdir -p "$root/addons/$addon_name"
cp -ru "$addon_src/." "$root/addons/$addon_name/"
echo "local AI ready (live experiment): $la and addons/$addon_name (cache $cache)"
