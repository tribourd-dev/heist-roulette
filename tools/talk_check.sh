#!/usr/bin/env bash
# Talk to anyone (#383): host + client headless over ENet on this checkout's
# port, playing the lobby encounter (spec §8 items 1-6):
#   a. conflicting stories: the client and the host tell the concierge different stories;
#   b. out of earshot: the client talks to the janitor while the host talks to the teller;
#   c. a group shout from the hall;
#   d. a silent action: the client lifts the Founder's Statue while the concierge faces away.
# Then spoken orders at gunpoint (second run, --dev-orders-host + --scenario=talk_orders):
#   the client aims the pistol down sights and says "Get on the floor!" to Customer1,
#   "Go stand over there." at a floor point, "Get down!" twice to a bold Customer2
#   (refuses once), something unsure for the brain, then "Everybody down!".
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
orders_only=0
for a in "$@"; do
	[[ "$a" == "--llama" ]] && brain="llama"
	[[ "$a" == "--orders-only" ]] && orders_only=1  # just the spoken orders run
done
out="$REPO_ROOT/.smoke/talk/$brain"
rm -rf "$out"
mkdir -p "$out"
port="$(check_port 5)"
host_log="$out/host.log"
client_log="$out/client.log"
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }

if [[ $orders_only -eq 0 ]]; then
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

fi

# --- Spoken orders at gunpoint --------------------------------------------------------
oport="$(check_port 6)"
ohost="$out/orders_host.log"
oclient="$out/orders_client.log"
run_with_timeout 450 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$oport" --host --dev-orders-host 	--talk-brain="$brain" --profile=talk_host --quit-after=440 > "$ohost" 2>&1 &
ohost_pid=$!
for _ in $(seq 1 180); do
	grep -q "\[orders-host\] brain ready\|\[orders-host\] FAIL" "$ohost" 2>/dev/null && break
	sleep 1
done
run_with_timeout 400 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$oport" --join --scenario=talk_orders 	--report="$out/orders_client.json" --profile=talk_client > "$oclient" 2>&1
wait "$ohost_pid" 2>/dev/null

echo "=================== SPOKEN ORDERS (brain: $brain) ==================="
grep -h "\[orders-host\]" "$ohost" | sed 's/^/  /'
echo "--- Reflexes (no gun): threat, perceived order, what each NPC did at once (host) ---"
grep -h "\[talk\] reflex peer=" "$ohost" | sed -E 's/.*reflex peer=[0-9]+ /  /' | cut -c1-220
grep -h "\[orders\] host-state" "$ohost" | sed -E 's/.*host-state /  host   /'
grep -h "\[orders\] client-state" "$oclient" | sed -E 's/.*client-state /  client /'
echo "--- Each order at gunpoint: NPC, perceived order, chosen action (host) ---"
grep -h "\[talk\] order peer=" "$ohost" | sed -E 's/.*order peer=[0-9]+ /  /' | cut -c1-220
grep -h "\[talk\] order \(point\|arrived\|brain\|drop\)" "$ohost" | sed -E 's/.*\[talk\] /  /'
echo "--- What the client saw (synced) ---"
grep -h "\[orders\] client" "$oclient" | sed -E 's/.*\[orders\] client /  /' | cut -c1-200
oreq="$(grep -c "\[talk\] request id=[0-9]* kind=order" "$ohost")"
echo "  model requests for orders: $oreq (session total $(grep -h "\[orders-host\] done" "$ohost" | sed -E 's/.*model_requests=([0-9]+).*/\1/'))"
fast="$(grep -h "\[talk\] order peer=.*via=fast" "$ohost" | sed -E 's/.*match_ms=([0-9.]+).*/\1/' | sort -n | tail -n 1)"
blat="$(grep -h "\[talk\] order peer=.*via=\(brain\|timeout\)" "$ohost" | sed -E 's/.*brain_ms=([0-9]+).*/\1/' | head -n 1)"
echo "  latency: matcher worst ${fast:-?} ms (classify to applied, same frame); brain ${blat:-?} ms"
grep -h "\[talk\] recv utt=" "$ohost" | sed -E 's/.*recv //' | sort -t= -k2 -n > "$out/orders_host_recv.txt"
grep -h "\[talk\] recv utt=" "$oclient" | sed -E 's/.*recv //' | sort -t= -k2 -n > "$out/orders_client_recv.txt"
on_host="$(wc -l < "$out/orders_host_recv.txt")"
omis=0
while read -r line; do
	utt="$(cut -d' ' -f1 <<< "$line")"
	theirs="$(grep -h "^$utt " "$out/orders_client_recv.txt" || true)"
	if [[ "$theirs" == "$line" ]]; then echo "  match   $line"; else echo "  MISMATCH host: $line / client: ${theirs:-<missing>}"; omis=1; fi
done < "$out/orders_host_recv.txt"
echo "--- Checks (orders) ---"
grep -q "\[talk\] reflex peer=.*threat=medium .*robbery=true .*result=[A-Za-z]" "$ohost" 	&& pass "U1. unarmed robbery announcement: $(grep -h "\[talk\] reflex peer=.*robbery=true" "$ohost" | head -n 1 | sed -E 's/.*result=([^ ]+).*/\1/')" 	|| fail "U1. the robbery announcement made nobody react"
hs="$(grep -h "\[orders\] host-state" "$ohost" | sed -E 's/.*npc=([A-Za-z0-9]+) floored=([a-z]+).*/\1 \2/' | sort)"
cs="$(grep -h "\[orders\] client-state" "$oclient" | sed -E 's/.*npc=([A-Za-z0-9]+) floored=([a-z]+).*/\1 \2/' | sort)"
[[ -n "$hs" && "$hs" == "$cs" && "$(grep -c "true" <<< "$hs")" -eq 4 ]] 	&& pass "U2. 'Everybody get on the ground!' (no gun): all 4 lobby civilians down on host and client" 	|| fail "U2. group 'get on the ground' differs or not everyone down (host: $(tr '
' ' ' <<< "$hs") client: $(tr '
' ' ' <<< "$cs"))"
[[ "$on_host" -gt 0 && $omis -eq 0 && "$on_host" -eq "$(wc -l < "$out/orders_client_recv.txt")" ]] 	&& pass "O1. same result everywhere: $on_host order lines, identical hashes on host and client" || fail "O1. host and client order lines differ"
grep -q "\[talk\] order peer=.*perceived=get_down order=get_down target=Customer1 result=Customer1:floor" "$ohost" 	&& pass "O2. 'Get on the floor!' at Customer1: perceived get_down, she lies down" || fail "O2. Customer1 didn't get down"
grep -q "\[talk\] order peer=.*perceived=go_there order=go_there target=Customer1 result=Customer1:go_there" "$ohost" 	&& grep -q "\[talk\] order arrived npc=Customer1" "$ohost" 	&& pass "O3. 'Go stand over there.' at a floor point: Customer1 walked there" || fail "O3. Customer1 didn't go there"
grep -q "order=get_down target=Customer2 result=Customer2:refuse" "$ohost" && grep -q "order=get_down target=Customer2 result=Customer2:floor" "$ohost" 	&& pass "O4. bold Customer2 refused once, then got down" || fail "O4. the bold refusal didn't play out"
crowd_line="$(grep -h "\[talk\] order peer=.*order=crowd_floor target=crowd" "$ohost" | head -n 1)"
[[ -n "$crowd_line" ]] && pass "O5. 'Everybody down!': $(sed -E 's/.*result=([^ ]+).*/\1/' <<< "$crowd_line")" || fail "O5. no crowd order"
[[ "$oreq" -ge 1 ]] && grep -q "\[talk\] order peer=.*via=\(brain\|timeout\)" "$ohost" 	&& pass "O6. the unsure order went to the brain ($oreq request(s)): $(grep -h "\[talk\] order peer=.*via=\(brain\|timeout\)" "$ohost" | sed -E 's/.*(via=[a-z]+ perceived=[a-z_-]+ order=[a-z_-]+).*result=([^ ]+).*/\1 \2/' | head -n 1)" 	|| fail "O6. no model request for the unsure order"
worst="$(grep -h "\[talk\] reflex peer=" "$ohost" | sed -E 's/.*total_ms=([0-9.]+).*/\1/' | sort -n | tail -n 1)"
awk -v w="${worst:-999}" 'BEGIN { exit !(w < 2.0) }' && pass "R. reflex applied in under 2 ms on the host (worst ${worst} ms, logging off the main thread)" 	|| fail "R. reflex took ${worst:-?} ms on the host"
grep -qE "\[talk\] reflex peer=.*result=.*Teller:follow" "$ohost" && pass "V1. 'Teller, come with me.' led her away" || fail "V1. the teller wasn't led"
grep -qE "\[talk\] say root=[0-9]+ peer=[0-9]+ mode=direct target=Teller" "$ohost" && ! grep -q "drop say .*Teller" "$ohost" \
	&& pass "V2. the led teller (a hostage) heard the question and answered" || fail "V2. talking to the led teller was dropped"
grep -qE "\[talk\] reflex peer=.*result=.*Teller:open_vault" "$ohost" && pass "V3. 'Open the vault.' is an order she takes" || fail "V3. 'Open the vault.' did nothing"
grep -q "\[heist\] the teller opened the vault" "$ohost" && pass "V4. led to the door, the teller opened the vault" || fail "V4. the vault stayed shut"
grep -q '"status": "pass"' "$out/orders_client.json" 2>/dev/null && pass "O7. client scenario talk_orders passed" || fail "O7. client scenario talk_orders failed (see $oclient)"
! grep -qE "SCRIPT ERROR|Parse Error" "$ohost" "$oclient" && pass "O8. no script errors (orders)" || fail "O8. script errors (orders)"

if [[ $failed -ne 0 ]]; then
	echo "TALK CHECK FAILED (logs: $out)"
	exit 1
fi
echo "TALK CHECK PASSED"
