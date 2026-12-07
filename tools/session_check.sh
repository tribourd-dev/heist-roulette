#!/usr/bin/env bash
# Headless session-rule checks (#63), over ENet:
#   A. Spectator: a client that joins a running heist spectates and has no body.
#   B. Client drop: two clients join at staging, the heist starts, one quits
#      mid-heist; the host deals all three and carries on without errors.
#   C. Play again: a client joins, the host plays again on a fresh layout; the
#      client's guards keep moving (playtest 2026-11-29: they froze at spawn
#      because the client never re-acked the rebuilt level).
#   D. Ping: a client's ping reaches the host and the other client (#275).
#   D3. Loose things (#413): the host throws three bags; the host and a client
#      agree where each comes to rest (within 0.3 m).
#   E. Skill beats by a client under 150 ms lag (#279): the `skill_beats`
#      scenario played on a joined client (the laptop's password, tonight's tape off the shelf (#634),
#      a knot tied by flicks and a knot slipped (#635), then the cut pay phone spliced through
#      the wires puzzle, #628) against a --dev-beats-host host. Also
#      guards the fix that let clients use scripted obstacles (the tapes) at all.
#   F. Punching between players under 150 ms lag (#332): the host masks up and
#      punches a client twice: the client staggers, is knocked out, gets up, and
#      sees both on its own screen.
#   D2. Limp players (#411): the host knocks a client out, picks them up, walks
#      4 m and throws them (--dev-carry): both machines log the body in the same
#      place at rest, the client wakes where it landed, no MoveGuard violation.
#   D4. Knock-downs (#416): the host knocks a client flat as a thrown chair would
#      (--dev-knock-after): both machines log the body in the same place, the
#      client gets up where it lay, not knocked out, no MoveGuard violation.
#   D5. Sprint collisions (#417): the host and a client sprint at each other
#      down the street (--dev-sprint-at on both): the host logs both down for
#      1.5 s, both machines have the client's body in the same place, the client
#      gets up where it lay, no MoveGuard violation.
#   G. The ride (#400) under 150 ms lag: a client joins the moving van, the
#      host picks the job and calls the driver; the client rides in the cargo,
#      feels the brake, arrives in the cargo at the target, and Play again puts
#      both back on the ride (--dev-ride-run on both).
#   H. The route board and the prep board with two clients (#580; vault-routes
#      spec A6, A13): on the Grand Bank the clients vote card 1, the host card 2,
#      then the host locks: every peer goes with card 2 (the host's lock wins),
#      each client sees it within 0.5 s of the lock; once the heist runs the host
#      takes the day-gate key and every peer's prep pips agree (--dev-route-vote).
# Logs go to .smoke/session/. Exits 0 on pass, 1 on fail.
# HR_SESSION_LEVEL=ID runs A-D and F on that target (e.g. grand_bank, #353); E
# is the bank's skill-beats scenario and runs only on the bank.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GODOT_BIN="$(godot_bin)" || exit 1
godot_import "$GODOT_BIN" || exit 1

out="$REPO_ROOT/.smoke/session"
rm -rf "$out"
mkdir -p "$out"
failed=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failed=1; }
LVL=(); [[ -n "${HR_SESSION_LEVEL:-}" ]] && LVL=(--level="$HR_SESSION_LEVEL")
run() {  # run LOG ARGS... (each instance quits itself; timeout is a safety net)
	local log="$1"; shift
	run_with_timeout 30 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" "$@" > "$log" 2>&1
}
client_id() { grep -oE 'Connected! My id: [0-9]+' "$1" | head -n 1 | grep -oE '[0-9]+$' || true; }
no_errors() { ! grep -qE "SCRIPT ERROR|Parse Error|Node not found" "$@"; }  # a sync that never finds its node too (#353)
# The last place a body was logged at rest (D2 and D4, which run in different lanes).
last_rest() { grep -E "\[limp\] $2 body last at \(" "$1" | tail -n 1 | grep -oE '\(-?[0-9.]+, -?[0-9.]+, -?[0-9.]+\)' | tr -d '()' ; }

# --- A. Spectator ------------------------------------------------------------------
sec_a() {
	run "$out/a_host.log" --host "${LVL[@]}" --start-heist --saboteur=none --log --quit-after=10 &
	host_pid=$!
	sleep 2
	run "$out/a_client.log" --join --log --quit-after=7
	wait "$host_pid"
	cid="$(client_id "$out/a_client.log")"
	if [[ -n "$cid" ]] && grep -q "\[session\] spectating" "$out/a_client.log"; then
		pass "mid-heist joiner spectates (id $cid)"
	else
		fail "mid-heist joiner didn't log '[session] spectating'"
	fi
	if [[ -n "$cid" ]] && ! grep -q "player=$cid " "$out/a_host.log"; then
		pass "spectator has no body on the host"
	else
		fail "spectator got a Player node on the host"
	fi
	if grep -q "\[roles\] my role" "$out/a_client.log"; then
		fail "spectator was dealt a role"
	else
		pass "spectator got no role"
	fi
	no_errors "$out/a_host.log" "$out/a_client.log" && pass "A: no script errors" || fail "A: script errors"
}

# --- B. Client drop mid-heist ---------------------------------------------------------
sec_b() {
	run "$out/b_host.log" --host "${LVL[@]}" --start-heist-in=4 --log --quit-after=14 &
	host_pid=$!
	sleep 1.5
	run "$out/b_c1.log" --join --start-at=20,12 --log --quit-after=12 &
	c1_pid=$!
	sleep 0.5
	run "$out/b_c2.log" --join --start-at=22,12 --log --quit-after=7  # drops ~3 s into the heist
	wait "$c1_pid" "$host_pid"
	c2="$(client_id "$out/b_c2.log")"
	# Both joiners were dealt a role (a deal may have no saboteur since #322, so
	# "saboteur=-1" alone doesn't mean anyone was left out).
	if grep -q "\[roles\] saboteur=" "$out/b_host.log" && grep -q "\[roles\] my role:" "$out/b_c1.log" \
			&& grep -q "\[roles\] my role:" "$out/b_c2.log"; then
		pass "heist dealt between 3 players (both joiners got a role)"
	else
		fail "deal didn't include both staging joiners"
	fi
	if [[ -n "$c2" ]] && grep -q "Player $c2 left" "$out/b_host.log"; then
		pass "host saw the client leave mid-heist"
	else
		fail "host never logged the client leaving"
	fi
	# The host keeps running the heist after the drop: position lines after the leave.
	after="$(awk -v id="$c2" 'found && /\[pos\]/ {n++} $0 ~ "Player " id " left" {found=1} END {print n+0}' "$out/b_host.log")"
	if [[ "$after" -ge 2 ]]; then
		pass "host carried on after the drop"
	else
		fail "host stopped after the drop"
	fi
	no_errors "$out/b_host.log" "$out/b_c1.log" "$out/b_c2.log" && pass "B: no script errors" || fail "B: script errors"
}

# --- C. Play again on a fresh layout ----------------------------------------------------
sec_c() {
	run "$out/c_host.log" --host "${LVL[@]}" --start-heist-in=3 --restart-after=7 --saboteur=none --log --quit-after=22 &
	host_pid=$!
	sleep 1.5
	run "$out/c_client.log" --join --start-at=25,12 --log --quit-after=19
	wait "$host_pid"
	if grep -q "play again" "$out/c_host.log"; then
		pass "host played again on a new layout"
	else
		fail "host never played again"
	fi
	# The client's last 5 guard lines (the new heist): did any guard move?
	moved="$(grep -E '^\[guard\]' "$out/c_client.log" | grep -oE 'Guard[A-Za-z]+ at \([-0-9.]+, [-0-9.]+\)' | tail -n 15 | sort -u | wc -l | tr -d ' ')"
	if [[ "$moved" -gt 4 ]]; then
		pass "client's guards keep moving after Play again ($moved distinct positions)"
	else
		fail "client's guards froze after Play again ($moved distinct positions)"
	fi
	no_errors "$out/c_host.log" "$out/c_client.log" && pass "C: no script errors" || fail "C: script errors"
}

# --- D. Ping reaches everyone ------------------------------------------------------------
sec_d() {
	run "$out/d_host.log" --host "${LVL[@]}" --start-heist-in=4 --saboteur=none --quit-after=16 &
	host_pid=$!
	sleep 1.5
	run "$out/d_c1.log" --join --start-at=-2,2.5 --dev-ping-after=2 --quit-after=14 &
	c1_pid=$!
	sleep 0.5
	run "$out/d_c2.log" --join --start-at=-1,2.5 --quit-after=14
	wait "$c1_pid" "$host_pid"
	p1="$(client_id "$out/d_c1.log")"
	if [[ -n "$p1" ]] && grep -q "\[ping\] me=1 from=$p1 " "$out/d_host.log"; then
		pass "the host got client $p1's ping"
	else
		fail "the host never logged client ${p1:-?}'s ping"
	fi
	if [[ -n "$p1" ]] && grep -qE "\[ping\] me=[0-9]+ from=$p1 " "$out/d_c2.log"; then
		pass "the other client saw it too"
	else
		fail "the other client never saw the ping"
	fi
	no_errors "$out/d_host.log" "$out/d_c1.log" "$out/d_c2.log" && pass "D: no script errors" || fail "D: script errors"
}

# --- D3. Thrown bags lie in the same place for everyone (#413) ----------------------------
sec_d3() {
	# The host throws three bags about (--dev-loose); both print each moved bag's
	# place once a second (--log). Where each last lies must agree within 0.3 m.
	run_with_timeout 40 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --host "${LVL[@]}" --start-heist-in=3 \
		--saboteur=none --dev-loose=3 --log --quit-after=18 > "$out/d3_host.log" 2>&1 &
	host_pid=$!
	sleep 1.5
	run_with_timeout 40 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --join --start-at=-2,2.5 --log \
		--quit-after=16 > "$out/d3_client.log" 2>&1
	wait "$host_pid" 2>/dev/null
	last_loose() {  # NAME x z, the last place each bag was logged at rest
		grep -E '^\[loose\] [A-Za-z0-9_]+ at \(' "$1" | grep -v ' flying' \
			| sed -E 's/^\[loose\] ([A-Za-z0-9_]+) at \(([-0-9.]+), [-0-9.]+, ([-0-9.]+)\).*/\1 \2 \3/' \
			| awk '{ last[$1] = $2 " " $3 } END { for (n in last) print n, last[n] }' | sort
	}
	last_loose "$out/d3_host.log" > "$out/d3_host.txt"
	last_loose "$out/d3_client.log" > "$out/d3_client.txt"
	d3="$(join "$out/d3_host.txt" "$out/d3_client.txt" | awk '{ d = sqrt(($2-$4)^2 + ($3-$5)^2); if (d > m) m = d; n++ } END { printf "%d %.2f", n, m }')"
	d3_n="${d3% *}"; d3_m="${d3#* }"
	if grep -q "\[loose\] dev: threw 3" "$out/d3_host.log" && [[ "${d3_n:-0}" -ge 3 ]] && awk -v m="$d3_m" 'BEGIN { exit !(m <= 0.3) }'; then
		pass "D3: $d3_n thrown bags lie where the host has them on the client too (worst ${d3_m} m)"
	else
		fail "D3: thrown bags disagree or weren't logged (bags ${d3_n:-0}, worst ${d3_m:-?} m; d3_*.txt)"
	fi
	no_errors "$out/d3_host.log" "$out/d3_client.log" && pass "D3: no script errors" || fail "D3: script errors"
}

# --- E. Skill beats played by a client, under lag -----------------------------------------
sec_e() {
	run_with_timeout 140 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --host --dev-beats-host \
		--start-heist-in=6 --seed=0 --saboteur=none --net-delay=150 --profile=session_beats_host --quit-after=95 > "$out/e_host.log" 2>&1 &
	host_pid=$!
	sleep 1.5
	run_with_timeout 130 "$GODOT_BIN" --headless --path "$REPO_ROOT" -- --port="$port" --join --scenario=skill_beats \
		--report="$out/e_client.json" --net-delay=150 --profile=session_beats_client > "$out/e_client.log" 2>&1
	# Let the host quit by itself: in Git Bash killing the timeout wrapper leaves
	# Godot running, holding the port for the next section.
	wait "$host_pid" 2>/dev/null
	if grep -q '"status": "pass"' "$out/e_client.json" 2>/dev/null; then
		pass "E: a client hacked the panel, took tonight's tape and tied two hostages (150 ms lag)"
	else
		fail "E: the client's skill beats failed (see e_client.log)"
	fi
	grep -q "\[heist\] the knot slipped" "$out/e_host.log" && pass "E: the host owned the slipped knot (a yelp)" || fail "E: no slipped knot on the host"
	grep -q "\[heist\] phone spliced" "$out/e_host.log" && pass "E: the client spliced the phone through the wires puzzle (the host accepted it)" || fail "E: no splice on the host"
	no_errors "$out/e_host.log" "$out/e_client.log" && pass "E: no script errors" || fail "E: script errors"
}

# --- F. The host punches a client, under lag ----------------------------------------------
sec_f() {
	run "$out/f_host.log" --host "${LVL[@]}" --start-heist-in=3 --saboteur=none --net-delay=150 --dev-punch-after=1 --quit-after=17 &
	host_pid=$!
	sleep 1.5
	# The host spawns in the moving van's cargo (#400): the client stands a step in front of it.
	run "$out/f_client.log" --join --start-at=-0.65,11.1 --net-delay=150 --quit-after=15
	wait "$host_pid"
	pc="$(client_id "$out/f_client.log")"
	if [[ -n "$pc" ]] && grep -q "\[punch\] 1 punched player:$pc: stagger" "$out/f_host.log"; then
		pass "F: the first punch staggered the client"
	else
		fail "F: no stagger on client ${pc:-?}"
	fi
	if [[ -n "$pc" ]] && grep -q "\[punch\] 1 punched player:$pc: ko" "$out/f_host.log"; then
		pass "F: the second punch within 4 s knocked the client out"
	else
		fail "F: no knock-out from the second punch"
	fi
	if grep -q "\[punch\] me: knocked out" "$out/f_client.log" && grep -q "\[punch\] me: up again" "$out/f_client.log"; then
		pass "F: the client saw itself knocked out, then up again (synced, no stale knock-out)"
	else
		fail "F: the client never saw its knock-out start and end"
	fi
	no_errors "$out/f_host.log" "$out/f_client.log" && pass "F: no script errors" || fail "F: script errors"
}

# --- D2. A knocked-out client goes limp, is carried and thrown (#411) ---------------------
sec_d2() {
	run "$out/d2_host.log" --host "${LVL[@]}" --start-heist-in=3 --saboteur=none --dev-punch-after=1 --dev-carry --log --quit-after=24 &
	host_pid=$!
	sleep 1.5
	run "$out/d2_client.log" --join --start-at=-0.65,11.1 --log --quit-after=22
	wait "$host_pid"
	pc="$(client_id "$out/d2_client.log")"
	hr="$(last_rest "$out/d2_host.log" "$pc")"; cr="$(last_rest "$out/d2_client.log" "$pc")"
	if [[ -n "$pc" ]] && grep -q "\[limp\] dev: threw $pc" "$out/d2_host.log" && [[ -n "$hr" && -n "$cr" ]] \
			&& awk -v a="$hr" -v b="$cr" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[3])^2); exit !(d <= 0.5) }'; then
		pass "D2: the client was carried and thrown; host and client have its body in the same place at rest ($hr / $cr)"
	else
		fail "D2: no matching body at rest for client ${pc:-?} (host: ${hr:-none}, client: ${cr:-none})"
	fi
	woke="$(grep -oE "\[limp\] $pc woke at \(-?[0-9.]+, -?[0-9.]+\)" "$out/d2_client.log" | tail -n 1 | grep -oE '\(.*\)' | tr -d '()')"
	if [[ -n "$woke" && -n "$cr" ]] && awk -v a="$cr" -v b="$woke" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[2])^2); exit !(d <= 1.5) }'; then
		pass "D2: the client woke where it landed ($woke)"
	else
		fail "D2: the client didn't wake within 1.5 m of its body (${woke:-never})"
	fi
	if [[ -n "$pc" ]] && ! grep -q "\[move-guard\] peer $pc moved" "$out/d2_host.log"; then
		pass "D2: no MoveGuard violation for the thrown client"
	else
		fail "D2: MoveGuard flagged the limp client"
	fi
	no_errors "$out/d2_host.log" "$out/d2_client.log" && pass "D2: no script errors" || fail "D2: script errors"
}

# --- D4. A client knocked down by a hard hit (#416) ----------------------------------------
sec_d4() {
	run "$out/d4_host.log" --host "${LVL[@]}" --start-heist-in=3 --saboteur=none --dev-knock-after=2 --log --quit-after=16 &
	host_pid=$!
	sleep 1.5
	run "$out/d4_client.log" --join --start-at=-0.65,11.1 --log --quit-after=14
	wait "$host_pid"
	pc="$(client_id "$out/d4_client.log")"
	hr="$(last_rest "$out/d4_host.log" "$pc")"; cr="$(last_rest "$out/d4_client.log" "$pc")"
	if [[ -n "$pc" ]] && grep -q "\[knock\] dev: knocked $pc down: true" "$out/d4_host.log" && [[ -n "$hr" && -n "$cr" ]] \
			&& awk -v a="$hr" -v b="$cr" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[3])^2); exit !(d <= 0.5) }'; then
		pass "D4: the client was knocked down; host and client have its body in the same place ($hr / $cr)"
	else
		fail "D4: no matching body for knocked-down client ${pc:-?} (host: ${hr:-none}, client: ${cr:-none})"
	fi
	woke="$(grep -oE "\[limp\] $pc woke at \(-?[0-9.]+, -?[0-9.]+\)" "$out/d4_client.log" | tail -n 1 | grep -oE '\(.*\)' | tr -d '()')"
	if [[ -n "$woke" && -n "$cr" ]] && awk -v a="$cr" -v b="$woke" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[2])^2); exit !(d <= 1.5) }' \
			&& ! grep -q "punched player:$pc" "$out/d4_host.log"; then
		pass "D4: the client got up where it lay ($woke), knocked down, not out"
	else
		fail "D4: the client didn't get up within 1.5 m of its body, or was knocked out (${woke:-never})"
	fi
	if [[ -n "$pc" ]] && ! grep -q "\[move-guard\] peer $pc moved" "$out/d4_host.log"; then
		pass "D4: no MoveGuard violation for the knocked-down client"
	else
		fail "D4: MoveGuard flagged the knocked-down client"
	fi
	no_errors "$out/d4_host.log" "$out/d4_client.log" && pass "D4: no script errors" || fail "D4: script errors"
}

# --- D5. Two players sprint into each other (#417) ------------------------------------------
sec_d5() {
	run "$out/d5_host.log" --host "${LVL[@]}" --start-heist-in=6 --saboteur=none --dev-sprint-at=2 --start-at=16,12 --log --quit-after=22 &
	host_pid=$!
	sleep 1.5
	run "$out/d5_client.log" --join --start-at=26,12 --dev-sprint-at=2 --log --quit-after=20
	wait "$host_pid"
	pc="$(client_id "$out/d5_client.log")"
	if [[ -n "$pc" ]] && grep -q "\[knock\] sprint collision: " "$out/d5_host.log" 			&& grep -q "\[knock\] 1 down 1.5 s (sprint)" "$out/d5_host.log" && grep -q "\[knock\] $pc down 1.5 s (sprint)" "$out/d5_host.log"; then
		pass "D5: the host and client sprinted into each other and both went down for 1.5 s"
	else
		fail "D5: no sprint collision with both down (client ${pc:-?}; see d5_host.log)"
	fi
	hr="$(last_rest "$out/d5_host.log" "$pc")"; cr="$(last_rest "$out/d5_client.log" "$pc")"
	if [[ -n "$hr" && -n "$cr" ]] && awk -v a="$hr" -v b="$cr" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[3])^2); exit !(d <= 0.5) }'; then
		pass "D5: host and client have the client's body in the same place ($hr / $cr)"
	else
		fail "D5: the client's body differs between host and client (host: ${hr:-none}, client: ${cr:-none})"
	fi
	woke="$(grep -oE "\[limp\] $pc woke at \(-?[0-9.]+, -?[0-9.]+\)" "$out/d5_client.log" | tail -n 1 | grep -oE '\(.*\)' | tr -d '()')"
	if [[ -n "$woke" && -n "$cr" ]] && awk -v a="$cr" -v b="$woke" 'BEGIN { split(a, p, ", "); split(b, q, ", "); d = sqrt((p[1]-q[1])^2 + (p[3]-q[2])^2); exit !(d <= 1.0) }'; then
		pass "D5: the client got up where it lay ($woke)"
	else
		fail "D5: the client didn't get up within 1 m of its body (${woke:-never})"
	fi
	if [[ -n "$pc" ]] && ! grep -q "\[move-guard\] peer $pc moved" "$out/d5_host.log"; then
		pass "D5: no MoveGuard violation"
	else
		fail "D5: MoveGuard flagged the client"
	fi
	no_errors "$out/d5_host.log" "$out/d5_client.log" && pass "D5: no script errors" || fail "D5: script errors"
}

# --- G. The ride to the job, host and client, under lag (#400) ----------------------------
sec_g() {
	run "$out/g_host.log" --host "${LVL[@]}" --dev-ride-run --net-delay=150 --quit-after=24 &
	host_pid=$!
	sleep 1.5
	run "$out/g_client.log" --join --dev-ride-run --net-delay=150 --quit-after=22
	wait "$host_pid"
	if grep -q "\[ride-run\] client riding: level=[a-z_]* in cargo=true hidden=true" "$out/g_client.log"; then
		pass "G: the client spawned riding in the cargo, the target hidden"
	else
		fail "G: the client never rode in the cargo"
	fi
	if grep -q "\[ride-run\] client: the van brakes" "$out/g_client.log" \
			&& grep -q "\[ride-run\] client arrived at [a-z_]*: in cargo=true shown=true" "$out/g_client.log"; then
		pass "G: the client felt the brake and arrived in the cargo at the target"
	else
		fail "G: the client missed the brake or the arrival"
	fi
	if grep -q "\[ride-run\] client back on the ride: in cargo=true" "$out/g_client.log" \
			&& grep -q "\[ride-run\] done: ok=true crew=2" "$out/g_host.log"; then
		pass "G: Play again put both back on the ride"
	else
		fail "G: not both back on the ride after Play again"
	fi
	no_errors "$out/g_host.log" "$out/g_client.log" && pass "G: no script errors" || fail "G: script errors"
}

sec_h() {
	run "$out/h_host.log" --host --level=grand_bank --seed=0 --saboteur=none --dev-route-vote=2 --start-heist-in=10 --quit-after=20 &
	host_pid=$!
	sleep 2
	run "$out/h_c1.log" --join --dev-route-vote=1 --quit-after=18 &
	c1_pid=$!
	run "$out/h_c2.log" --join --dev-route-vote=1 --quit-after=18
	wait "$c1_pid"
	wait "$host_pid"
	local lock_ms; lock_ms=$(grep -oE "\[route-vote\] 1 locked 2 at [0-9]+" "$out/h_host.log" | grep -oE "[0-9]+$" | head -n 1)
	if [[ -z "$lock_ms" ]]; then
		fail "H: the host never locked a card (both clients voted?)"
	else
		local ok=1 c ms
		for c in c1 c2; do
			ms=$(grep -oE "sees votes [0-9]+ chosen 2 at [0-9]+" "$out/h_$c.log" | grep -oE "[0-9]+$" | head -n 1)
			if [[ -z "$ms" ]]; then
				ok=0; echo "  $c never saw card 2 chosen"
			elif (( ms - lock_ms > 500 )); then
				ok=0; echo "  $c saw it $((ms - lock_ms)) ms after the lock"
			else
				echo "  $c saw card 2 chosen $((ms - lock_ms)) ms after the host's lock"
			fi
		done
		(( ok )) && pass "H: the host's lock wins on every peer within 0.5 s" || fail "H: the lock didn't reach every client within 0.5 s"
	fi
	local hp p1 p2
	hp=$(grep -oE "\[route-vote\] [0-9]+ pips [a-z,]+" "$out/h_host.log" | sed 's/.* pips //' | head -n 1)
	p1=$(grep -oE "\[route-vote\] [0-9]+ pips [a-z,]+" "$out/h_c1.log" | sed 's/.* pips //' | head -n 1)
	p2=$(grep -oE "\[route-vote\] [0-9]+ pips [a-z,]+" "$out/h_c2.log" | sed 's/.* pips //' | head -n 1)
	if [[ -n "$hp" && "$hp" == *gold* && "$hp" == "$p1" && "$hp" == "$p2" ]]; then
		pass "H: the prep pips agree on the host and both clients ($hp)"
	else
		fail "H: prep pips differ (host '$hp', clients '$p1' '$p2')"
	fi
	no_errors "$out/h_host.log" "$out/h_c1.log" "$out/h_c2.log" && pass "H: no script errors" || fail "H: script errors"
}

# --- Run: four lanes side by side ---------------------------------------------------------
# Each section starts its own host and clients and waits out their timers, so the
# sections run in lanes at once (was ~5 min one after another): each lane has its
# own port and its own user:// (APPDATA / XDG_DATA_HOME), and runs its sections in
# turn on that port, as they always shared one. E (the longest, and its host may
# linger: see E) has a lane to itself. Four lanes on 8+ cores; below that one lane,
# one section after another as before (CI's 4 cores: the timed checks under lag
# would get flaky with two lanes' Godots on them). SESSION_LANES=1, 2 or 4 picks.
lanes="${SESSION_LANES:-}"
if [[ -z "$lanes" ]]; then
	if (( $(cpu_count) >= 8 )); then lanes=4; else lanes=1; fi
fi
case "$lanes" in
	1) LANES=("a b c d d3 e f d2 d4 d5 g h") ;;
	2) LANES=("e a b d d5 h" "c d3 f d2 d4 g") ;;
	*) LANES=("e" "c d2 d3 h" "g b d d5" "f d4 a") ;;
esac
native_path() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s
' "$1"; fi; }
lane_pids=()
for i in "${!LANES[@]}"; do
	(
		port="$(check_port $((1 + i)))"
		data="$out/data_lane$i"
		mkdir -p "$data"
		export APPDATA="$(native_path "$data")" XDG_DATA_HOME="$data"
		for sec in ${LANES[$i]}; do
			{ "sec_$sec"; echo "DONE $sec"; } > "$out/_$sec.txt" 2>&1
		done
	) &
	lane_pids+=($!)
done
for pid in "${lane_pids[@]}"; do
	wait "$pid" || fail "a lane exited with an error (see .smoke/session/_*.txt)"
done
for sec in a b c d d3 e f d2 d4 d5 g h; do  # the results in the usual order
	grep -v '^DONE ' "$out/_$sec.txt" 2>/dev/null
	grep -q '^FAIL ' "$out/_$sec.txt" 2>/dev/null && failed=1
	grep -q "^DONE $sec\$" "$out/_$sec.txt" 2>/dev/null || fail "$sec: the section didn't run to its end"
done

if [[ $failed -ne 0 ]]; then
	for f in "$out"/*.log; do echo "===== $(basename "$f") ====="; cat "$f"; done
	echo "SESSION CHECK FAILED"
	exit 1
fi
echo "SESSION CHECK PASSED"
