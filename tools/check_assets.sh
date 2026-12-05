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
# The file types each folder accepts, into $allowed (a function, not an
# associative array: macOS still ships bash 3.2; no subshell: each costs ~50 ms
# on Windows, and there are hundreds of files).
exts_for() {
	case "$1" in
		models) allowed="glb" ;;
		textures) allowed="png jpg webp" ;;
		materials) allowed="tres" ;;
		audio) allowed="ogg wav" ;;
		music) allowed="ogg" ;;
		fonts) allowed="ttf otf woff2" ;;
		ui) allowed="png svg" ;;
		vfx) allowed="tres tscn png" ;;
		*) allowed="" ;;
	esac
}
LFS_EXTS="glb png jpg webp ogg wav ttf otf woff2"

scopes="shared $(grep -oE '^\s*"[a-z_]+": preload' scripts/levels/levels.gd | grep -oE '"[a-z_]+"' | tr -d '"' | tr '\n' ' ')"
name_re='^[a-z0-9]+(_[a-z0-9]+)*\.[a-z0-9]+(\.import|\.uid)?$'

problems=0
fail() { echo "  $1"; problems=$((problems + 1)); }
binaries=""

# Reads `git ls-files --stage` lines; prints each path whose blob isn't an LFS
# pointer. Pointers are ~130 bytes, so a blob over 1 KiB isn't one; small blobs
# are read (one `git cat-file --batch`) and must start with the LFS header.
lfs_misses() {
	awk -F'	' '{ split($1, a, " "); print a[2] "	" $2 }' > "$tmp_stage" || return 1
	cut -f1 "$tmp_stage" | git cat-file --batch-check='%(objectname) %(objectsize)' > "$tmp_sizes" || return 1
	: > "$tmp_small"
	paste "$tmp_stage" "$tmp_sizes" | awk -F'	' '{ split($3, b, " "); if (b[2] + 0 > 1024) print $2; else print b[1] "	" $2 > "'"$tmp_small"'" }' || return 1
	[[ -s "$tmp_small" ]] || return 0
	# --batch prints "<sha> blob <size>", then the content and a newline per object,
	# or "<name> missing". Headers are found by shape and size, the content's
	# lines are skipped by count (no regex intervals: old mawk lacks them).
	cut -f1 "$tmp_small" | git cat-file --batch | LC_ALL=C awk -v list="$tmp_small" '
		BEGIN { while ((getline l < list) > 0) { split(l, p, "	"); paths[p[1]] = (p[1] in paths) ? paths[p[1]] "\n" p[2] : p[2] } }
		skip > 0 { skip -= length($0) + 1; next }
		NF == 2 && $2 == "missing" { if ($1 in paths) print paths[$1]; next }
		NF == 3 && $2 == "blob" && ($1 in paths) {
			sha = $1; size = $3 + 0; first = ""
			if (size > 0) { getline first; skip = size - length(first) - 1 }
			if (first !~ /^version https:\/\/git-lfs/ && !seen[sha]++) print paths[sha]
		}'
}
tmp_stage="$(mktemp)"; tmp_sizes="$(mktemp)"; tmp_small="$(mktemp)"; tmp_bins="$(mktemp)"
tmp_idx="$(mktemp)"; tmp_miss="$(mktemp)"
trap 'rm -f "$tmp_stage" "$tmp_sizes" "$tmp_small" "$tmp_bins" "$tmp_idx" "$tmp_miss"' EXIT

# Tracked files plus new, not-yet-ignored ones, so it also works before `git add`.
files="$( (git ls-files assets; git ls-files --others --exclude-standard assets) | sort -u)"

while IFS= read -r f; do
	[[ -z "$f" ]] && continue
	base="${f##*/}"
	[[ "$base" == ".gitkeep" ]] && continue
	IFS=/ read -r _ type scope rest <<<"$f"
	exts_for "$type"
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
	# Binaries: checked below, all at once.
	if [[ "$base" != *.import && "$base" != *.uid && " $LFS_EXTS " == *" $ext "* ]]; then
		binaries+="$f"$'
'
	fi
done <<<"$files"

# Binaries in the index must be LFS pointers (a small text blob starting
# "version https://git-lfs"), not the file itself. One git call for all of them;
# files not yet added aren't in the index and are skipped, as before.
printf '%s' "$binaries" > "$tmp_bins"
# The check itself must not fail quietly (a broken awk would pass everything).
if ! git ls-files --stage -- assets 		| awk -F'	' -v list="$tmp_bins" 'BEGIN { while ((getline l < list) > 0) want[l] = 1 } $2 in want' > "$tmp_idx" 		|| ! lfs_misses < "$tmp_idx" > "$tmp_miss"; then
	fail "the Git LFS check itself failed (git or awk error above)"
fi
while IFS= read -r f; do
	[[ -n "$f" ]] && fail "$f: committed without Git LFS (run 'git lfs install', then 'git rm --cached \"$f\" && git add \"$f\"')"
done < "$tmp_miss"

# The Godot AI editor add-on is a local developer tool (docs/GODOT_AI_SETUP.md). Enabling it in the
# editor writes lines into project.godot that would break CI and everyone without the add-on.
if grep -qE 'godot_ai|_mcp_game_helper' project.godot; then
	fail "project.godot mentions godot_ai / _mcp_game_helper: the Godot AI plugin was enabled in the editor. Undo it before committing: git checkout project.godot (docs/GODOT_AI_SETUP.md)"
fi

if [[ $problems -gt 0 ]]; then
	echo "ASSET CHECK FAILED: $problems problem(s) (conventions: docs/ROADMAP.md §4)"
	exit 1
fi
echo "ASSET CHECK PASSED"
