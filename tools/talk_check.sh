#!/usr/bin/env bash
# Talk to anyone (#383): host + client headless over ENet on this checkout's
# port, playing the lobby encounter (spec §8 items 1-6):
#   a. conflicting stories: the client and the host tell the concierge different stories;
#   b. out of earshot: the client talks to the janitor while the host talks to the teller;
#   c. a group shout from the hall;
#   d. a silent action: the client lifts the Founder's Statue while the concierge faces away.
# Host: --dev-talk-host (scripts/talk/talk_lobby.gd). Client: --scenario=talk_lobby.
# Scripted brain by default; --llama uses the local llama-server (needs local_ai/).
# Prints a report (what each NPC perceived, what it chose, model requests per
# test, host/client line hashes per utt id) and exits non-zero on any failure.
# Logs go to .smoke/talk/.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)" || exit 1
godot_import "$GODOT_BIN" || exit 1

brain="scripted"
[[ "${1:-}" == "--llama" ]] && brain="llama"
out="$REPO_ROOT/.smoke/talk/$brain"
rm -rf "$out"
mkdir -p "$out"
port="$(check_port 5)"
host_log="$out/host.log"
client_log="$out/client.log"
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }

run_with_timeout 420 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --host --dev-talk-host \
	--talk-brain="$brain" --profile=talk_host --quit-after=400 > "$host_log" 2>&1 &
host_pid=$!
# Wait for the brain (llama-server warms up first).
for _ in $(seq 1 180); do
	grep -q "\[talk-lobby\] brain ready" "$host_log" 2>/dev/null && break
	grep -q "\[talk-lobby\] FAIL" "$host_log" 2>/dev/null && break
	sleep 1
done
grep -q "\[talk-lobby\] brain ready" "$host_log" || echo "WARN: the host's brain never said ready"
run_with_timeout 330 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --join --scenario=talk_lobby \
	--report="$out/client.json" --profile=talk_client > "$client_log" 2>&1
wait "$host_pid" 2>/dev/null

echo "=================== TALK CHECK REPORT (brain: $brain) ==================="
grep -h "\[talk\] brain\|\[talk-lobby\] brain" "$host_log" | sed 's/^/  /'

echo "--- What each NPC perceived (host memory writes) ---"
for npc in Concierge Janitor Teller Customer1; do
	echo "  $npc:"
	grep -h "\[talk\] mem npc=$npc " "$host_log" | sed -E 's/.*kind=([A-Z]+) about=([0-9]+) source=([^ ]+) overheard=([a-z]+) text=(.*)/    \1 about=\2 source=\3 overheard=\4 \5/' | cut -c1-170
done

echo "--- What each NPC chose (validated results) ---"
grep -h "\[talk\] result " "$host_log" | sed -E 's/.*result /  /' | cut -c1-200

echo "--- Model requests per test ---"
# Roots: from each accepted say. a = to the concierge, b = to the janitor or teller, c = group.
declare -A phase_of
while read -r line; do
	root="$(sed -E 's/.*root=([0-9]+).*/\1/' <<< "$line")"
	if grep -q "mode=group" <<< "$line"; then phase_of[$root]="c"
	elif grep -q "target=Concierge" <<< "$line"; then phase_of[$root]="a"
	elif grep -qE "target=(Janitor|Teller)" <<< "$line"; then phase_of[$root]="b"
	else phase_of[$root]="other"; fi
done < <(grep -h "\[talk\] say root=" "$host_log" | grep -v "nobody heard")
declare -A count_batched count_contra
while read -r line; do
	root="$(sed -E 's/.*root=([0-9]+).*/\1/' <<< "$line")"
	ph="${phase_of[$root]:-d (witnessed reactions)}"
	if grep -q "kind=contradiction" <<< "$line"; then
		count_contra[$ph]=$(( ${count_contra[$ph]:-0} + 1 ))
	else
		count_batched[$ph]=$(( ${count_batched[$ph]:-0} + 1 ))
	fi
done < <(grep -h "\[talk\] request id=" "$host_log")
for ph in a b c "d (witnessed reactions)" other; do
	echo "  test $ph: batched=${count_batched[$ph]:-0} contradiction=${count_contra[$ph]:-0}"
done
total="$(grep -c "\[talk\] request id=" "$host_log")"
echo "  total model requests: $total"
lat="$(grep -h "\[talk\] result " "$host_log" | sed -E 's/.*kind=([a-z]+) latency_ms=([0-9]+).*/\1 \2/')"
if [[ -n "$lat" ]]; then
	awk '{n[$1]++; s[$1]+=$2; if ($2>m[$1]) m[$1]=$2} END {for (k in n) printf "  latency %s: n=%d avg=%d ms max=%d ms\n", k, n[k], s[k]/n[k], m[k]}' <<< "$lat"
fi

echo "--- Host vs client lines (per utt id) ---"
grep -h "\[talk\] recv utt=" "$host_log" | sed -E 's/.*recv //' | sort -t= -k2 -n > "$out/host_recv.txt"
grep -h "\[talk\] recv utt=" "$client_log" | sed -E 's/.*recv //' | sort -t= -k2 -n > "$out/client_recv.txt"
n_host="$(wc -l < "$out/host_recv.txt")"
n_client="$(wc -l < "$out/client_recv.txt")"
mismatch=0
while read -r line; do
	utt="$(cut -d' ' -f1 <<< "$line")"
	theirs="$(grep -h "^$utt " "$out/client_recv.txt" || true)"
	if [[ "$theirs" == "$line" ]]; then
		echo "  match   $line"
	else
		echo "  MISMATCH host: $line"
		echo "           client: ${theirs:-<missing>}"
		mismatch=1
	fi
done < "$out/host_recv.txt"
echo "  host lines=$n_host client lines=$n_client"

echo "--- Checks ---"
[[ "$n_host" -gt 0 && $mismatch -eq 0 && "$n_host" -eq "$n_client" ]] && pass "1. same result everywhere: $n_host lines, identical hashes on host and client" || fail "1. host and client lines differ"
con_peers="$(grep -h "\[talk\] mem npc=Concierge kind=CLAIM" "$host_log" | grep "overheard=false" | sed -E 's/.*source=([0-9]+).*/\1/' | sort -u | wc -l)"
[[ "$con_peers" -ge 2 ]] && pass "3. attribution: the concierge holds direct claims from $con_peers different players" || fail "3. the concierge holds claims from $con_peers player(s)"
grep -q "\[talk\] request id=[0-9]* kind=contradiction" "$host_log" && grep -qE "\[talk\] result id=[0-9]+ kind=contradiction .*npc=Concierge verdict=(different_stories|same_story)" "$host_log" \
	&& pass "3. the contradiction check ran for the concierge ($(grep -h "kind=contradiction .*verdict=" "$host_log" | sed -E 's/.*verdict=([a-z_]+).*/\1/' | head -n 1))" || fail "3. no contradiction check for the concierge"
grep -q "\[talk\] mem npc=Concierge kind=SEEN .*tell .* stories" "$host_log" && pass "3. the verdict is pinned in the concierge's memory" || fail "3. no verdict in the concierge's memory"
grep -q "\[talk\] mem npc=Janitor kind=CLAIM .*inspector" "$host_log" && pass "4. the janitor heard the client's floor inspector claim" || fail "4. the janitor never got the client's claim"
grep -q "\[talk\] mem npc=Teller kind=CLAIM .*parrot" "$host_log" && pass "4. the teller heard the host's parrot claim" || fail "4. the teller never got the host's claim"
! grep -q "\[talk\] mem npc=Teller kind=CLAIM .*inspector" "$host_log" && pass "4. the teller never heard the janitor's conversation" || fail "4. the teller heard the client's janitor claim"
! grep -q "\[talk\] mem npc=Janitor kind=CLAIM .*parrot" "$host_log" && pass "4. the janitor never heard the teller's conversation" || fail "4. the janitor heard the host's teller claim"
group_root="$(grep -h "\[talk\] say root=.*mode=group" "$host_log" | head -n 1 | sed -E 's/.*root=([0-9]+).*/\1/')"
if [[ -n "$group_root" ]]; then
	greq="$(grep -h "\[talk\] request id=[0-9]* kind=batched root=$group_root " "$host_log")"
	gn="$(grep -c . <<< "$greq")"
	gnpcs="$(sed -E 's/.*npcs=([^ ]+).*/\1/' <<< "$greq" | head -n 1 | tr ',' '\n' | grep -c .)"
	[[ "$gn" -eq 1 && "$gnpcs" -le 4 ]] && pass "5. group shout: exactly one batched request covering $gnpcs NPCs ($(sed -E 's/.*npcs=([^ ]+).*/\1/' <<< "$greq"))" || fail "5. group shout: $gn batched requests, $gnpcs NPCs"
else
	fail "5. no group shout reached the host"
fi
grep -q "\[talk\] mem npc=Janitor kind=SEEN .*Founder's Statue" "$host_log" && pass "2. the janitor saw the statue lifted" || fail "2. the janitor has no SEEN memory of the statue"
! grep -qE "\[talk\] mem npc=Concierge kind=SEEN .*(lift|carrying|put) the Founder's Statue" "$host_log" && pass "2. the concierge (facing away) saw nothing of it" || fail "2. the concierge saw the statue move"
deep="$(grep -h "\[talk\] request id=" "$host_log" | grep -c "depth=[2-9]")"
[[ "$deep" -eq 0 ]] && pass "6. no model request at depth 2 or more" || fail "6. $deep requests at depth >= 2"
grep -q '"status": "pass"' "$out/client.json" 2>/dev/null && pass "client scenario talk_lobby passed" || fail "client scenario talk_lobby failed (see $client_log)"
grep -q "\[talk-lobby\] done" "$host_log" && pass "host script finished" || fail "host script didn't finish (see $host_log)"
! grep -qE "SCRIPT ERROR|Parse Error" "$host_log" "$client_log" && pass "no script errors" || fail "script errors"

if [[ $failed -ne 0 ]]; then
	echo "TALK CHECK FAILED (logs: $out)"
	exit 1
fi
echo "TALK CHECK PASSED"
