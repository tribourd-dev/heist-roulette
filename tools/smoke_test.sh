#!/usr/bin/env bash
# Headless multiplayer smoke test: start a host and a bot client, then check
# from their logs that they connected, that the client's movement reached the
# host, and that no script errors happened. Exits 0 on pass, 1 on fail.
# Logs are kept in .smoke/ (host.log, client.log).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)" || exit 1
godot_import "$GODOT_BIN" || exit 1

port="$(check_port 0)"  # this checkout's own port, so parallel worktrees don't clash
out="$REPO_ROOT/.smoke"
mkdir -p "$out"
host_log="$out/host.log"
client_log="$out/client.log"
# Only its own logs: .smoke/ also holds the unit, session and playtest logs, and
# tools/check.sh runs this beside the session check and the playtests.
rm -f "$host_log" "$client_log"

# Each instance quits itself (--quit-after); the outer timeout is only a safety net.
run_with_timeout 40 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --host --port="$port" --log --quit-after=14 \
	> "$host_log" 2>&1 &
host_pid=$!
sleep 2

# If the host couldn't bind the port, another game is running. Don't start the
# bot client: it would join that game instead.
if grep -q "Couldn't create an ENet host" "$host_log"; then
	kill "$host_pid" 2>/dev/null
	wait "$host_pid" 2>/dev/null
	echo "FAIL host could not bind port $port. Is another check using it? (set HR_PORT to pick another)"
	echo "===== host.log ====="; cat "$host_log"
	echo "SMOKE TEST FAILED"
	exit 1
fi

# The bot spawns on the street east of the bank (--start-at=25,12) and circles
# there, out of every guard's sight. Inside the bank a guard catches it within
# ~2 s and it stops moving, which would make the movement check a race.
# If the level changes, pick another spot no guard or camera can see.
run_with_timeout 40 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --join --port="$port" --bot --start-at=25,12 --log --quit-after=10 \
	> "$client_log" 2>&1
client_rc=$?
host_rc=0
wait "$host_pid" 2>/dev/null || host_rc=$?

failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }

# Both instances quit themselves with code 0. 124 = killed by the safety-net
# timeout (hung), >128 = died from a signal (crashed), anything else = error.
describe_exit() {
	case "$1" in
		124) echo "timed out (hung at shutdown?)" ;;
		*) if [[ "$1" -gt 128 ]]; then echo "died from signal $(($1 - 128))"; else echo "exit code $1"; fi ;;
	esac
}
for who in host client; do
	rc_var="${who}_rc"
	if [[ "${!rc_var}" -eq 0 ]]; then
		pass "$who exited cleanly"
	else
		fail "$who exited badly: $(describe_exit "${!rc_var}")"
	fi
done

client_id="$(grep -oE 'Connected! My id: [0-9]+' "$client_log" | head -n 1 | grep -oE '[0-9]+$' || true)"
if [[ -n "$client_id" ]]; then
	pass "client connected (id $client_id)"
else
	fail "client never logged 'Connected!'"
fi

if [[ -n "$client_id" ]] && grep -q "Player $client_id joined" "$host_log"; then
	pass "host saw the client join"
else
	fail "host never logged 'Player <client id> joined'"
fi

# #30 guard: the client logs where it spawned (before --start-at moves it). It
# must be a van spawn point, not the world origin.
spawn_at="$(grep -oE "\[spawn\] ${client_id:-x} at \([-0-9.]+, [-0-9.]+\)" "$client_log" | head -n 1 | sed 's/.* at //')"
if [[ -n "$spawn_at" && "$spawn_at" != "(0.00, 0.00)" ]]; then
	pass "client spawned at a spawn point $spawn_at"
else
	fail "client did not spawn at a spawn point (got '${spawn_at:-no [spawn] line}')"
fi

positions=0
if [[ -n "$client_id" ]]; then
	positions="$(grep -oE "player=$client_id at \([-0-9.]+, [-0-9.]+\)" "$host_log" | sort -u | wc -l | tr -d ' ')"
fi
if [[ "$positions" -ge 2 ]]; then
	pass "client movement replicated to host ($positions distinct positions)"
else
	fail "host saw fewer than 2 distinct client positions ($positions)"
fi

if grep -qE "SCRIPT ERROR|Parse Error" "$host_log" "$client_log"; then
	fail "script errors in logs"
else
	pass "no script errors"
fi

if [[ $failed -ne 0 ]]; then
	echo "===== host.log ====="; cat "$host_log"
	echo "===== client.log ====="; cat "$client_log"
	echo "SMOKE TEST FAILED"
	exit 1
fi
echo "SMOKE TEST PASSED"
