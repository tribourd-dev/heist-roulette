#!/usr/bin/env bash
# Shared helpers for tools/*.sh. Source it, don't run it:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

GODOT_VERSION="4.7.2"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# True if $1 is an executable Godot reporting exactly $GODOT_VERSION.
is_godot_version() {
	local bin="$1"
	[[ -n "$bin" && -x "$bin" ]] || return 1
	"$bin" --version 2>/dev/null | grep -q "^${GODOT_VERSION//./\\.}\.stable"
}

# Print the path of a usable Godot $GODOT_VERSION binary, or fail.
# Lookup order: $GODOT, then the path saved in .godot-bin by setup.sh, then `godot` on PATH.
godot_bin() {
	local candidate
	if [[ -n "${GODOT:-}" ]] && is_godot_version "$GODOT"; then
		printf '%s\n' "$GODOT"; return 0
	fi
	if [[ -f "$REPO_ROOT/.godot-bin" ]]; then
		candidate="$(head -n 1 "$REPO_ROOT/.godot-bin")"
		if is_godot_version "$candidate"; then
			printf '%s\n' "$candidate"; return 0
		fi
	fi
	candidate="$(command -v godot 2>/dev/null || true)"
	if is_godot_version "$candidate"; then
		printf '%s\n' "$candidate"; return 0
	fi
	echo "Godot $GODOT_VERSION not found. Run tools/setup.sh" >&2
	return 1
}

# run_with_timeout SECONDS CMD... (macOS has no `timeout` unless coreutils is installed)
run_with_timeout() {
	local secs="$1"; shift
	if command -v timeout >/dev/null 2>&1; then
		timeout "$secs" "$@"
	elif command -v gtimeout >/dev/null 2>&1; then
		gtimeout "$secs" "$@"
	else
		"$@"
	fi
}
