#!/usr/bin/env bash
# Checks everything under assets/ follows the asset conventions (docs/ROADMAP.md §4):
#   assets/<type>/<scope>/<snake_case_name>.<ext>
#   - <type>: one of the folders below, each with the file types it accepts
#   - <scope>: "shared" or a level id from scripts/levels/levels.gd
#   - Godot's .import / .uid sidecars are fine next to their asset
#   - binaries must be committed through Git LFS (a pointer in git, not the bytes)
# Fast and Godot-free; tools/check.sh runs it first. Exits non-zero on any problem.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

TYPES="models textures materials audio music fonts ui vfx"
# The file types each folder accepts (a function, not an associative array:
# macOS still ships bash 3.2).
exts_for() {
	case "$1" in
		models) echo "glb" ;;
		textures) echo "png jpg webp" ;;
		materials) echo "tres" ;;
		audio) echo "ogg wav" ;;
		music) echo "ogg" ;;
		fonts) echo "ttf otf woff2" ;;
		ui) echo "png svg" ;;
		vfx) echo "tres tscn png" ;;
		*) echo "" ;;
	esac
}
LFS_EXTS="glb png jpg webp ogg wav ttf otf woff2"

scopes="shared $(grep -oE '^\s*"[a-z_]+": preload' scripts/levels/levels.gd | grep -oE '"[a-z_]+"' | tr -d '"' | tr '\n' ' ')"
name_re='^[a-z0-9]+(_[a-z0-9]+)*\.[a-z0-9]+(\.import|\.uid)?$'

problems=0
fail() { echo "  $1"; problems=$((problems + 1)); }

# Tracked files plus new, not-yet-ignored ones, so it also works before `git add`.
files="$( (git ls-files assets; git ls-files --others --exclude-standard assets) | sort -u)"

while IFS= read -r f; do
	[[ -z "$f" ]] && continue
	base="$(basename "$f")"
	[[ "$base" == ".gitkeep" ]] && continue
	IFS=/ read -r _ type scope rest <<<"$f"
	allowed="$(exts_for "$type")"
	if [[ -z "$allowed" ]]; then
		fail "$f: unknown type folder '$type' (use: $TYPES)"; continue
	fi
	if [[ -z "${rest:-}" ]]; then
		fail "$f: put it in assets/$type/<shared|level id>/"; continue
	fi
	if [[ " $scopes " != *" $scope "* ]]; then
		fail "$f: '$scope' is not 'shared' or a level id ($scopes)"; continue
	fi
	if [[ "$rest" == */* ]]; then
		fail "$f: no subfolders below assets/$type/$scope/"; continue
	fi
	if ! [[ "$base" =~ $name_re ]]; then
		fail "$f: name must be snake_case, e.g. vault_door.glb"; continue
	fi
	ext="${base#*.}"; ext="${ext%%.*}"
	if [[ " $allowed " != *" $ext "* ]]; then
		fail "$f: .$ext doesn't belong in $type/ (allowed: $allowed)"; continue
	fi
	# Binaries: the committed blob must be an LFS pointer, not the file itself.
	if [[ "$base" != *.import && "$base" != *.uid && " $LFS_EXTS " == *" $ext "* ]]; then
		if git ls-files --error-unmatch "$f" >/dev/null 2>&1; then
			if ! git cat-file -p ":$f" 2>/dev/null | head -c 64 | grep -q "version https://git-lfs"; then
				fail "$f: committed without Git LFS (run 'git lfs install', then 'git rm --cached \"$f\" && git add \"$f\"')"
			fi
		fi
	fi
done <<<"$files"

if [[ $problems -gt 0 ]]; then
	echo "ASSET CHECK FAILED: $problems problem(s) (conventions: docs/ROADMAP.md §4)"
	exit 1
fi
echo "ASSET CHECK PASSED"
