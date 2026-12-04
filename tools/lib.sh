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
# Python 3 for the small helper scripts (python3 on Linux/macOS, python on Windows).
python_bin() {
	if command -v python3 >/dev/null 2>&1 && python3 -c "import sys; sys.exit(sys.version_info < (3, 8))" 2>/dev/null; then
		echo python3
	else
		echo python
	fi
}

godot_bin() {
	local candidate
	if [[ -n "${GODOT:-}" ]]; then
		if is_godot_version "$GODOT"; then
			printf '%s\n' "$GODOT"; return 0
		fi
		echo "Warning: ignoring GODOT=$GODOT (not Godot $GODOT_VERSION); trying .godot-bin and PATH" >&2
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

# cpu_count: logical cores (for how much the checks run side by side).
cpu_count() {
	nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2
}

# Headless import so class_name scripts are registered (needed after a pull that
# adds one, or in a fresh checkout/worktree). Prints a hint and fails on error.
godot_import() {
	local bin="$1"
	# Internal to tools/check.sh: it imports once, first, then sets this, so its
	# later stages skip the ~10 s re-import and stages running side by side never
	# import at once. Don't set it yourself.
	[[ "${HR_IMPORTED:-}" == 1 ]] && return 0
	if ! "$bin" --headless --path "$REPO_ROOT" --import >/dev/null 2>&1; then
		echo "Godot import failed. Run: \"$bin\" --headless --path \"$REPO_ROOT\" --import" >&2
		return 1
	fi
}

# run_with_timeout SECONDS CMD... : run CMD, kill it if it runs longer than SECONDS.
# Uses `timeout`/`gtimeout` when present; stock macOS has neither, so fall back to
# a portable bash watchdog.
run_with_timeout() {
	local secs="$1"; shift
	if command -v timeout >/dev/null 2>&1; then
		timeout "$secs" "$@"
	elif command -v gtimeout >/dev/null 2>&1; then
		gtimeout "$secs" "$@"
	else
		_run_with_timeout_portable "$secs" "$@"
	fi
}

_run_with_timeout_portable() {
	local secs="$1"; shift
	"$@" &
	local pid=$!
	( sleep "$secs"; kill "$pid" 2>/dev/null ) &
	local watchdog=$!
	local rc=0
	wait "$pid" || rc=$?
	kill "$watchdog" 2>/dev/null
	wait "$watchdog" 2>/dev/null
	return "$rc"
}

# check_port [OFFSET]: a port for this checkout's headless checks. Two worktrees
# running tools/check.sh at once used to fight over 7777 ("Couldn't create an
# ENet host"). HR_PORT pins the base; otherwise it comes from the checkout's
# path: one of 400 blocks of 40 ports in 20000-35999. Smoke = +0, session lanes
# +1..+4, unit-test shards +1..+9 (+2 with one shard), playtest scenarios +10 up.
# tools/check.sh runs the unit tests alone, before the others, so they can share.
check_port() {
	local base
	if [[ -n "${HR_PORT:-}" ]]; then
		base="$HR_PORT"
	else
		local sum
		sum="$(printf '%s' "$REPO_ROOT" | cksum | cut -d' ' -f1)"
		base=$((20000 + (sum % 400) * 40))
	fi
	echo $((base + ${1:-0}))
}
