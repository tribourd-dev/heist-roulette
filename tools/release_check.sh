#!/usr/bin/env bash
# Plays the *exported* game, not the editor (release engineering): a host and a
# bot client connect and sync, then every scripted dev run (heist, stealth,
# tools, police assault, the tutorial; the full game also the jewelry store and
# every job) must succeed with no script errors, and the demo must refuse other
# targets. Run it after tools/export.sh. CI runs it on the Linux builds
# (release-check workflow).
#   tools/release_check.sh                      # this OS's full-game build
#   tools/release_check.sh build/linux-demo/HeistRouletteDemo.x86_64
#   tools/release_check.sh --window             # also a windowed run: screenshot + perf
# Logs and the screenshot go to .smoke/release/<build name>/. Each run uses its
# own port and a throwaway save (--profile=relcheck_*), deleted afterwards.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

window=0
exe=""
for a in "$@"; do
	case "$a" in
		--window) window=1 ;;
		*) exe="$a" ;;
	esac
done
if [ -z "$exe" ]; then
	case "$(uname -s)" in
		MINGW*|MSYS*|CYGWIN*) exe="build/windows/HeistRoulette.exe" ;;
		*) exe="build/linux/HeistRoulette.x86_64" ;;
	esac
fi
if [ ! -f "$exe" ]; then
	echo "RELEASE CHECK FAILED: no build at $exe (run tools/export.sh first)"; exit 1
fi
chmod +x "$exe" 2>/dev/null || true

# One folder per build, so checking the full game and then the demo keeps both.
build_name="$(basename "$exe")"
build_name="${build_name%.*}"
out="$REPO_ROOT/.smoke/release/$build_name"
rm -rf "$out"; mkdir -p "$out"
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }

# The exported game's own user data folder, for cleaning up the throwaway saves.
case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) userdir="$(cygpath -u "$APPDATA")/Godot/app_userdata/Heist Roulette" ;;
	Darwin) userdir="$HOME/Library/Application Support/Godot/app_userdata/Heist Roulette" ;;
	*) userdir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Heist Roulette" ;;
esac
trap 'rm -f "$userdir"/profile_relcheck_*.json' EXIT

no_errors() {  # no_errors NAME LOG
	if grep -qE "SCRIPT ERROR|Parse Error|USER ERROR" "$2"; then
		fail "$1: script errors (see $2)"; grep -m 5 -E "SCRIPT ERROR|Parse Error|USER ERROR" "$2"
	fi
}

# --- 1. Host + bot client connect and sync ------------------------------------------
run_with_timeout 40 "$exe" --headless -- --host --port=7861 --profile=relcheck_host --log --quit-after=24 \
	> "$out/host.log" 2>&1 &
host_pid=$!
# Wait until the host is up (its first --log line), at most 15 s: a cold CI
# runner can be slow to start.
for _ in $(seq 1 30); do
	grep -q '^\[pos\] me=1 ' "$out/host.log" 2>/dev/null && break
	sleep 0.5
done
run_with_timeout 25 "$exe" --headless -- --join --port=7861 --profile=relcheck_client --bot --start-at=25,12 --log --quit-after=10 \
	> "$out/client.log" 2>&1
client_rc=$?
host_rc=0
wait "$host_pid" 2>/dev/null || host_rc=$?
if [ "$host_rc" = 0 ] && [ "$client_rc" = 0 ]; then
	pass "host and client exited cleanly"
else
	fail "host exit $host_rc, client exit $client_rc"
fi
cid="$(grep -oE 'Connected! My id: [0-9]+' "$out/client.log" | head -n 1 | grep -oE '[0-9]+$' || true)"
if [ -n "$cid" ] && grep -q "Player $cid joined" "$out/host.log"; then
	pass "client connected (id $cid) and the host saw it join"
else
	fail "client and host never connected"
fi
moves=0
[ -n "$cid" ] && moves="$(grep -oE "player=$cid at \([-0-9.]+, [-0-9.]+\)" "$out/host.log" | sort -u | wc -l | tr -d ' ')"
if [ "$moves" -ge 2 ]; then
	pass "client movement reached the host ($moves positions)"
else
	fail "client movement never reached the host"
fi
no_errors host "$out/host.log"
no_errors client "$out/client.log"

# --- 2. Every scripted run reaches its success line ----------------------------------
# name | flags (each sets --quit-after: the dev runs don't quit by themselves) | regex that means success
dev=160
runs=(
	"heist|--dev-heist-run --quit-after=$dev|END \(ESCAPED"
	"stealth|--dev-stealth-run --quit-after=$dev|silent=true tied=true line_cut=true alarm=false"
	"tools_bank|--dev-tools-run --quit-after=$dev|vault opened by drill=true, by teller=true"
	"assault|--dev-assault-run --quit-after=$dev|escaped_near_van=true caught_deep=true"
	"tutorial|--dev-tutorial-run --quit-after=$dev|\[dev-tutorial\] done: finished=true"
)
# The demo (#89) is the bank only: it must refuse other targets, even from a dev
# flag (Heist.set_level checks Levels.has). The full game must load them.
case "$build_name" in
	*Demo*)
		runs+=("demo_refuses_casino|--level=casino --log --quit-after=6|level=bank")
		;;
	*)
		runs+=("tools_jewelry|--dev-tools-run --level=jewelry --quit-after=$dev|safe opened by drill=true, by manager=true")
		runs+=("job|--dev-job-run --quit-after=$dev|\[dev-job\] done: ([1-9][0-9]*)/\1 jobs completed")
		runs+=("loads_casino|--level=casino --log --quit-after=6|level=casino")
		;;
esac
port=7870
running=0
for r in "${runs[@]}"; do
	IFS='|' read -r name flags want <<< "$r"
	# shellcheck disable=SC2086
	run_with_timeout $((dev + 15)) "$exe" --headless -- --host --port=$port --profile="relcheck_$name" $flags \
		> "$out/$name.log" 2>&1 &
	port=$((port + 1))
	running=$((running + 1))
	# Three at a time: the runs are timing-sensitive on a busy machine.
	if [ $running -ge 3 ]; then wait; running=0; fi
done
wait
for r in "${runs[@]}"; do
	IFS='|' read -r name flags want <<< "$r"
	if grep -qE "$want" "$out/$name.log"; then
		pass "$name: $(grep -oE "$want" "$out/$name.log" | head -n 1)"
	else
		fail "$name never printed /$want/ (see $out/$name.log)"; tail -n 5 "$out/$name.log"
	fi
	no_errors "$name" "$out/$name.log"
done
if [ -f "$out/demo_refuses_casino.log" ] && grep -q "level=casino" "$out/demo_refuses_casino.log"; then
	fail "the demo loaded the casino"
fi

# --- 3. Optional: a windowed run (rendering, screenshot, frame times) ---------------
if [ $window = 1 ]; then
	shot="$out/release_bank.png"
	command -v cygpath > /dev/null && shot="$(cygpath -w "$shot")"
	run_with_timeout 60 "$exe" -- --host --port=7890 --profile=relcheck_window --start-heist --seed=0 \
		--perf=10 --shot="$shot" --quit-after=16 > "$out/window.log" 2>&1
	rc=$?
	if [ $rc = 0 ]; then pass "windowed run exited cleanly"; else fail "windowed run exit $rc"; fi
	if [ -s "$out/release_bank.png" ]; then pass "screenshot saved"; else fail "no screenshot"; fi
	grep '^\[perf\]' "$out/window.log"
	no_errors window "$out/window.log"
fi

if [ $failed != 0 ]; then
	echo "RELEASE CHECK FAILED ($exe)"; exit 1
fi
echo "RELEASE CHECK PASSED ($exe)"
