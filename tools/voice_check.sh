#!/usr/bin/env bash
# Headless voice-path check (#62/#127), over ENet with the dev test tone
# (--voice-test: a quiet beep instead of the microphone, raw PCM instead of
# Steam's codec). It proves routing, the jitter buffer, 3D playback and the
# latency log work without Steam. It can't judge real Steam Voice latency or
# clarity: that needs two machines on Steam (see docs/TESTING.md).
#
# Host + a player who joins at staging + a spectator who joins mid-heist:
#   - host and player hear each other (3D);
#   - the spectator hears both players;
#   - nobody but the spectator hears the spectator, and no player had to
#     refuse a spectator packet (the host never relays one to a player);
#   - no script errors, everyone exits cleanly.
# Logs go to .smoke/voice/. Exits 0 on pass, 1 on fail. Uses port 7795.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)" || exit 1
godot_import "$GODOT_BIN" || exit 1

out="$REPO_ROOT/.smoke/voice"
rm -rf "$out"
mkdir -p "$out"
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }
run() {  # run LOG ARGS... (each instance quits itself; timeout is a safety net)
	local log="$1"; shift
	run_with_timeout 35 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port=7795 --voice-test --log "$@" > "$log" 2>&1
}
client_id() { grep -oE 'Connected! My id: [0-9]+' "$1" | head -n 1 | grep -oE '[0-9]+$' || true; }
heard() { grep -qE "\[voice\] from $2: [0-9]+ packets/s" "$1"; }

run "$out/host.log" --host --start-heist-in=5 --saboteur=none --quit-after=18 &
host_pid=$!
sleep 2
run "$out/player.log" --join --quit-after=15 &
player_pid=$!
sleep 6  # the heist is running now: the next joiner spectates
run "$out/spectator.log" --join --quit-after=8 &
spec_pid=$!
rc_spec=0; wait "$spec_pid" || rc_spec=$?
rc_player=0; wait "$player_pid" || rc_player=$?
rc_host=0; wait "$host_pid" || rc_host=$?

pid="$(client_id "$out/player.log")"
sid="$(client_id "$out/spectator.log")"
[[ "$rc_host" -eq 0 && "$rc_player" -eq 0 && "$rc_spec" -eq 0 ]] \
	&& pass "everyone exited cleanly" || fail "exit codes host=$rc_host player=$rc_player spectator=$rc_spec"
grep -q "\[session\] spectating" "$out/spectator.log" && pass "late joiner spectates" || fail "late joiner didn't spectate"
[[ -n "$pid" ]] && heard "$out/host.log" "$pid" && pass "host hears the player" || fail "host didn't hear the player"
heard "$out/player.log" 1 && pass "player hears the host" || fail "player didn't hear the host"
grep -qE "\[voice\] from 1: .* 3d," "$out/player.log" && pass "player hears the host in 3D" || fail "player's playback isn't 3D"
heard "$out/spectator.log" 1 && [[ -n "$pid" ]] && heard "$out/spectator.log" "$pid" \
	&& pass "spectator hears both players" || fail "spectator didn't hear both players"
if [[ -n "$sid" ]] && ! heard "$out/host.log" "$sid" && ! heard "$out/player.log" "$sid"; then
	pass "players never hear the spectator"
else
	fail "a player heard the spectator (id ${sid:-?})"
fi
grep -q "\[voice\] refused" "$out/host.log" "$out/player.log" \
	&& fail "the host relayed spectator voice to a player" || pass "the host never relays spectator voice to players"
grep -q "\[voice\] sending" "$out/spectator.log" && pass "the spectator was talking (open mic)" || fail "the spectator never sent voice"
lat="$(grep -oE 'from 1: [0-9]+ packets/s, mouth-to-ear ~[0-9]+ ms' "$out/player.log" | tail -n 1 | grep -oE '~[0-9]+' | tr -d '~')"
[[ -n "$lat" ]] && pass "latency estimate logged (${lat} ms on one machine, test tone)" || fail "no latency estimate"
! grep -qE "SCRIPT ERROR|Parse Error" "$out"/*.log && pass "no script errors" || fail "script errors"

if [[ $failed -ne 0 ]]; then
	for f in "$out"/*.log; do echo "===== $(basename "$f") ====="; grep -E "\[voice\]|\[session\]|ERROR|Connected" "$f"; done
	echo "VOICE CHECK FAILED"
	exit 1
fi
echo "VOICE CHECK PASSED"
