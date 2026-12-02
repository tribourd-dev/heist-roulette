#!/usr/bin/env bash
# Exports release builds of every preset in export_presets.cfg into build/:
# the full game and the demo (#89), for Windows and Linux x86_64. The Windows
# full game also gets local_ai/ (offline NPC talk, #383) beside its .exe.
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
# The Windows full game ships the offline AI for talking to NPCs (#383) beside
# its .exe, pruned to what runs: llama-server, whisper-server and whisper-cli with the DLLs they
# import plus the ggml backends ggml loads at run time (ggml-cpu-*, ggml-vulkan),
# the two models and the licences. Without local_ai/ (CI) the game still runs:
# scripted NPC answers and subtitles. The demo and Linux builds never get it.
copy_local_ai() {
	local dest="$1/local_ai" src="$REPO_ROOT/local_ai"
	rm -rf "$dest"
	if [ ! -d "$src/bin" ]; then
		echo "   (no local_ai/: shipping without offline AI; run tools/fetch_local_ai.sh)"; return 0
	fi
	local f
	for d in llama-vulkan llama-cpu; do
		mkdir -p "$dest/bin/$d"
		for f in llama-server.exe llama-server-impl.dll llama.dll llama-common.dll mtmd.dll ggml.dll ggml-base.dll libomp.dll; do
			cp "$src/bin/$d/$f" "$dest/bin/$d/" || return 1
		done
		cp "$src/bin/$d"/ggml-cpu-*.dll "$dest/bin/$d/"
	done
	cp "$src/bin/llama-vulkan/ggml-vulkan.dll" "$dest/bin/llama-vulkan/" || return 1
	mkdir -p "$dest/bin/whisper"
	for f in whisper-cli.exe whisper-server.exe whisper.dll ggml.dll ggml-base.dll; do
		cp "$src/bin/whisper/$f" "$dest/bin/whisper/" || return 1
	done
	cp "$src/bin/whisper"/ggml-cpu-*.dll "$dest/bin/whisper/"
	mkdir -p "$dest/models" "$dest/licenses"
	cp "$src/models/Qwen3-4B-Q4_K_M.gguf" "$src/models/ggml-base.en.bin" "$dest/models/" || return 1
	# tiny.en: the default speech model when present (twice as fast, #383); base.en stays as the fallback.
	[ -f "$src/models/ggml-tiny.en.bin" ] && cp "$src/models/ggml-tiny.en.bin" "$dest/models/"
	cp "$REPO_ROOT"/third_party/licenses/* "$dest/licenses/"
	cp "$REPO_ROOT/THIRD_PARTY_NOTICES.md" "$dest/licenses/"
	echo "   local_ai: $(du -sh "$dest" | cut -f1) beside the exe"
}

failed=0
for p in "${presets[@]}"; do
	path="$(awk -v n="$p" '$0=="name=\""n"\"" {f=1} f && /^export_path=/ {gsub(/export_path=|"/,""); print; exit}' export_presets.cfg)"
	mkdir -p "$(dirname "$path")"
	echo "== $p -> $path"
	if ! "$GODOT" --headless --path . --export-release "$p" "$path" 2>&1 | tee "/tmp/export-$$.log" | grep -E "ERROR|error" ; then :; fi
	if [ ! -f "$path" ]; then
		echo "EXPORT FAILED: $p"; failed=1
	elif [ "$p" = "Windows" ]; then
		copy_local_ai "$(dirname "$path")" || failed=1
	fi
done
[ $failed = 0 ] && echo "EXPORT PASSED: ${presets[*]}"
exit $failed
