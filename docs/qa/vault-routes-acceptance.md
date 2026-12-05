# Vault routes: acceptance criteria A1-A15 (#579)

Spec: `docs/superpowers/specs/2026-12-03-grand-bank-vault-routes-design.md`, section 10. Epic #509.
Checked 2026-12-04 on main (after #557, #559, #560, #562, #566, #568, #576), Godot 4.7.2, Ryzen 7 3700X.

| # | Criterion | Result | Evidence |
|---|---|---|---|
| A1 | 62 major rooms with a role; every `gives` defined | **Proven** | `test_grand_bank_room_roles.gd` (`test_every_major_room_has_a_role`: exactly 62 rows; `test_gives_are_defined`) |
| A2 | Every built room's interactable within 0.6 m of the navmesh, seeds 0, 1, 2, 7 | **Proven** | `test_spots_are_reachable` (those four seeds, 0.6 m flat, 1 m vertical) |
| A3 | Two answers per layer on seeds 0-19 | **Proven** | `test_every_layer_has_two_answers_on_every_seed` |
| A4 | Three routes, styles, 8-14 steps, Jaccard <= 0.4, prep on >= 3 storeys, layers covered, seeds 0-19 | **Proven** | `test_gb_vault_routes.gd` (`SEEDS := 20`: three styles, step counts, routes differ, prep spreads out, layers covered) |
| A5 | `--dev-vault-route-run` prints `done: 3/3` on seeds 0, 1, 2, 7 | **Proven** | #564/#566: 3/3 on each seed with every room built (seed 7 needed the company secretary's driver fix) |
| A6 | Route choice syncs to every peer within 0.5 s; lock / votes / tie rules | **Proven** | `test_route_board.gd` (the rules); `tools/session_check.sh` H (#580): a host and two clients, the host's lock wins on every peer and reaches both clients in 81-85 ms. Without a lock the departure decides while clients build the target behind the loading card (#561): they see it ~2.4 s later, when nobody can look at the board |
| A7 | One step's short text (<= 48 chars), updates within 0.5 s | **Proven after a fix** | `test_gb_route_tracker.gd` (one step, length). The rates added up to ~0.6 s on a client (check 4 Hz + sync 0.1 s + line 4 Hz + network): now the tracker checks 8 a second and the line refreshes 10 a second, worst case 0.43 s with 0.1 s of network (`test_vr_acceptance.gd`, `test_a7_route_line_within_half_a_second`) |
| A8 | Passing a layer by another answer skips its steps | **Proven** | `test_layer_pass_skips` |
| A9 | Step lists only at staging (board) and in the open manual | **Proven** | `test_lists_only_while_riding`; the manual's page only while read (`test_manual_item.gd`, `test_manual_book.gd`) |
| A10 | The manual takes the hand; reading blocks interact, throw, fire; 60% speed | **Proven** | `test_takes_the_hand`; new `test_a10_reading_slows_and_locks_actions` drives the real player scene: 1.341 m reading vs 2.235 m free (60.0%), no prompt beside a tool while reading |
| A11 | A guard who sees the loose manual takes it to the tray within 30 s on the navmesh | **Proven** | New `test_a11_guard_fetches_the_manual_within_30s`: real physics and navigation, a guard on duty, the book 5 m away on the navmesh: on the lost-property tray after 3.3-4.0 game s |
| A12 | Every lever's numbers, nothing in the alarm, the checker investigates | **Proven** | One test per lever (`test_gb_room_{hal,can,trd,lng,srv,ctl,pln,pmp,caf,gbr_donuts,cld}.gd`) |
| A13 | Prep board pips match on host and client | **Proven** | `test_prep_board.gd` (host); `tools/session_check.sh` H (#580): after a key is taken, the host and both clients show the same pips |
| A14 | No new per-frame host cost above 0.1 ms, four players | **Not met** | See below; #581 |
| A15 | All new text through `tr()`/`I18n`; `extract.py --check` passes | **Proven** | CI's i18n check on every merged PR; passes on main |

All the listed unit tests: 18 files, 137/137 on main; the new `test_vr_acceptance.gd` 3/3.

## A14 in detail

Host headless, `--level=grand_bank --seed=0 --saboteur=none`, three `--join --bot` clients joined at staging, the heist started at 8 s, `--perf=30` sampled from 16 s (a local, uncommitted warm-up hook: the probe's default 2 s warm-up would include the target's build at the brake, #561, a one-off ~2.4 s frame).

| Build | process ms avg (p95) | physics ms avg (p95) |
|---|---|---|
| Before vault routes (60dd1f92, #510) | 5.79 (6.58), 5.80 (6.40), 5.81 (6.74), 5.81 (6.57), 5.89 (6.41), 5.77 (6.09) | 4.62-4.81 (5.0-5.3) |
| Main | 6.64 (7.19), 6.54 (7.16) | 4.96, 4.90 (5.3) |
| Host alone, before / main | 2.93, 2.94 / 3.63, 3.32 | 3.53, 3.37 / 3.87, 4.15 |

The cost grew a little with each batch of rooms (one run per commit, process ms avg): #523 5.85, #524 5.95, #531 6.07, #548-era 6.45, #548 6.40, #561 6.50, #562 6.78. Not one feature.

What it isn't: switching off every vault-routes script node (53: rooms, levers, errands, tracker, boards, the manual) gave no consistent saving (noise about +/-0.4 ms on a busy machine), and sending the 97 new synchronizers at 1 Hz when idle gave no measurable gain; both experiments were reverted. The likely cause is content: about +480 nodes, +32 static bodies, +86 collision shapes. Frame budget is fine (60 fps is 16.7 ms), but the criterion isn't met; #581 follows it up.

### Re-measured 2026-12-05 (#581)

Same set-up, now repeatable with `--perf-after=16` instead of the local warm-up hook: host headless `--level=grand_bank --seed=0 --saboteur=none --start-heist-in=8 --perf=30 --perf-after=16`, three `--join --bot` clients, nothing else running. Seven runs each, alternated:

| Build | process ms avg, per run | median | physics ms avg |
|---|---|---|---|
| main (2a526dd0) | 6.90, 6.70, 6.64, 7.16, 6.85, 6.98, 6.95 | 6.90 | 4.82-4.94 (one run 6.24, a noisy p95) |
| main + #581's three trims (the breaker looks once, Pigeon Court follows only nearby bags, room spots stop ticking) | 7.84, 6.93, 6.90, 7.04, 6.90, 6.74, 6.85 | 6.90 | 4.82-4.92 (two runs 5.7-6.0, one-off spikes) |

The trims make no measurable difference, so they were not merged (rule 1: no change without evidence it's better). A14 stays **not met**: about +1.1 ms over the pre-vault-routes 5.8 ms, spread over the content (nodes, bodies, shapes) rather than any one script. At 6.9 ms of a 16.7 ms frame the host has plenty of budget.
