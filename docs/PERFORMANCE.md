# Performance

> Budgets, method and history: **`docs/qa/performance.md`** (the authoritative page, #97). This file only records the latest baseline and the open questions.

## Network send rates (2026-12-03): clients behind, NPCs blinking

The owner saw clients far behind the host and NPCs blinking in and out. Every synchronizer had `replication_interval` 0, so it sent every rendered frame (145 fps headless, more on a fast monitor), and since #413-#415 every loose prop, bag and piece of furniture syncs. A client hides an NPC it hasn't heard about for 1 s (`is_stale`), so a congested link shows as blinking. Now `NetUtil.add_sync` sets an interval: state 10/s, interpolated movers (guards, civilians, players, loose bodies while moving) 30/s, the few movers shown without interpolation (teller, cameras, hand truck, polisher, lift, revolving door) 60/s, and a loose body at rest 1/s (bags and tools at rest keep 10/s for their flags).

Host to one client, headless, `--log` (`[net]` line), localhost, seed 0, the client a `--bot`:

| Target | Synchronizers | Before | After |
|---|---|---|---|
| Branch Office (`bank`) | 129 | 780 KB/s | 80 KB/s |
| Grand Bank | 358 | 1,620 KB/s (13 Mbit/s) | 170 KB/s |

A client's own upload: 8.2 KB/s before, 1.7 KB/s after. What's left on the Grand Bank is ~330 state-only synchronizers (doors, bags at rest, knocked props) at 10/s; sending those only on change would cut most of it but needs late joiners checked. **Not measured:** a real Steam or internet link (localhost has no bandwidth limit, so the old blinking didn't show here either).

## Loose things (2026-12-03, #413-#415): measured, not gated

Grand Bank, windowed 1600 × 900, vsync on, seed 0, Normal, `--start-heist --saboteur=none --start-at=0,-3 --perf=15`, the same build with and without `--dev-loose=8` (eight loot bags thrown about the hall a second in), logs to a file, under the shared lock. **Other agents' Godot runs shared the machine**, so these are lower bounds.

| | Frame avg / p95 / p99 | fps (1 % low) | Process / physics avg | Draw calls |
|---|---|---|---|---|
| No loose bags | 17.75 / 19.05 / 26.70 ms | 56 (37) | 22.2 / 6.6 ms | 1,296 |
| 8 bags thrown and tumbling | 17.73 / 21.43 / 25.53 ms | 56 (39) | 22.5 / 6.5 ms | 1,277 |

- Eight loose bags cost nothing measurable here; parked items are frozen static bodies, and an item at rest freezes after 2 s. Every Carryable now has a host-only body (the Grand Bank: one per loot bag, tool, prop and piece of furniture), created the first physics tick.
- Not measured: dozens of things tumbling at once, a client's interpolation cost per item (one NetInterp sample per moving item per frame), the Steam Deck. Caps and interest management are the deferred optimisation pass (#418).

## Limp bodies (2026-12-03, #412): measured, not gated

Headless host, seed 0, Normal, `--start-heist --start-at=0,40 --perf=20`, the same session with and without `--dev-limp=12` (12 NPCs knocked out one second into the heist; the bank has only 9 who can be). Logs go to a file: the printing alone costs 20-40 ms a line through a piped console on this machine, which inflates any knock-out frame measured with piped output.

| Target | Bodies | Process ms avg / p95 / max | Physics ms avg / p95 / max | Nodes |
|---|---|---|---|---|
| Bank | 0 | 1.49 / 1.77 / 2.11 | 1.62 / 1.89 / 1.89 | 2,217 |
| Bank | 9 | 11.20 / 2.26 / 308 (the knock-out frame) | 1.43 / 1.65 / 3.30 | 2,244 |
| Grand Bank | 0 | 2.29 / 2.71 / 10.9 | 2.65 / 3.31 / 3.31 | 5,369 |
| Grand Bank | 12 | 2.55 / 3.16 / 3.16 | 3.14 / 3.91 / 5.52 | 5,405 |

- **Steady state:** 12 bodies, settling and then frozen at rest, add about 0.5 ms of host physics on the Grand Bank and nothing measurable on the bank.
- **Going limp:** spawning the body (new node, add, attach the toon) takes about 0.2 ms. The rest of a knock-out frame's cost was the log line. The bank's 308 ms frame is 9 knock-outs and their prints in one frame, which the game never does.
- **Not measured:** windowed (the flop and the kit skin per body), clients, the Steam Deck. Caps and interest management belong to the optimization issue.

## Unit-test wall time (2026-12-03, #437): parallel shards

`tools/test.sh` (201 files, 2,463 tests), before (one serial Godot) and after (shards balanced by `tests/test_timings.tsv`):

| Where | Before | After | Speed-up |
|---|---|---|---|
| Local, Windows 10, 8 cores (default 4 shards), other agents idle | 1,076 s (17:56) | 379 s GUT, 395 s with the import (6:35) | 2.7-2.8x |
| CI, ubuntu-latest, 4 cores (`TEST_JOBS=4`) | 986 s (16:26, run 47149894158) | 289 s, 390 s, 284 s (run 47176847027, attempts 1-3) | 3.4x typical, 2.5x on the slow runner |
| CI, the whole `check.sh` step | 21:14 | 9:17, 11:19, 9:11 | 2.3x |

The shards finish within about 10 % of each other (local 330-370 s; CI 264-278 s, 360-374 s on the slow attempt). The longest single file, `test_variants.gd` (69 s serial), is far below a shard's share, so more shards would still help on a bigger machine; 6 is the cap (the port block). `test_levels.gd` went from 23.6 s to 10.4 s (its read-only tests share one build per target). Per-file times: `.smoke/unit/timings.tsv` after any run.

## Baseline (2026-11-29, Phase 1, `main` after #212 plus the stealth movement branch)

Same machine and method as `docs/qa/performance.md`. Headless host, seed 0, Normal, `--start-heist --saboteur=none --start-at=0,40 --perf=10`:

| Target | Simulating | Process ms avg / p95 | Physics ms avg / p95 | Nodes |
|---|---|---|---|---|
| Bank | 3 guards, 2 cameras, 2 civilians | 0.68 / 1.08 | 0.73 / 0.90 | 733 |
| Jewelry | 1 guard, 2 cameras, 7 civilians | 0.69 / 1.28 | 0.85 / 0.94 | 779 |
| Casino | 2 guards, 3 cameras, 8 civilians | 0.65 / 1.16 | 0.92 / 1.46 | 788 |
| Depot | 3 guards, 2 cameras, 2 civilians | 0.68 / 1.42 | 0.72 / 0.79 | 765 |
| Training | 1 guard, 1 camera, 1 civilian | 0.66 / 1.45 | 0.66 / 2.38 | 669 |

Windowed (vsync): bank and casino both **58 fps**. Frame-time p95 22–25 ms, worst 69–75 ms; the worst frame is in the first second (the level build).

**Reading it:**
- The host simulation is about 1.4–1.6 ms, inside the 4 ms budget.
- Process time rose from about 0.42 to about 0.68 ms since the earlier baseline. The cause is the batch of host modules added since (tapes, negotiation, phones, planning, surprises, footsteps). That's still small.
- Windowed process/physics columns include the vsync wait: don't read them as cost. (The first audit draft did; corrected.)

## Architecture kit and static batching (2026-11-30)

Same machine and method (bank, seed 0, Normal, standing in the hall at 0,-3, windowed 1280×720, `--perf=12`). Other Godot processes (two map builders' test runs) were running on the machine throughout, as for the T7 measurements.

| Build | Draw calls | Nodes | Vsync on: fps / 1% low | Vsync off: frame avg / p99 / max (fps) |
|---|---|---|---|---|
| `main` (before) | 918–920 | 1761 | 59 / 34–37 | 2.21–2.27 / 2.38–2.48 / 2.4–4.6 ms (441–453) |
| Kit batching only (bank unchanged) | 545 | 1643 | 59 / 34–44 | — |
| This branch (batching + the bank's showcase, ~1,000 more kit meshes before merging) | 651–664 | 1843 | 58–59 / 35–39 | 2.02–2.06 / 2.24–2.78 / 4.1–4.3 ms (485–495) |

**Reading it:**
- **Batching** merges the bank's 364 static visual meshes into 165 (one per material and 16 m cell) in about 20 ms at build time (`test_arch.gd` prints it): draw calls fell 40 % on the unchanged bank, and the dressed bank still draws 28 % fewer than before while showing far more. The uncapped frame is ~9 % faster.
- **The 1% low (T7) isn't rendering cost.** With vsync off the whole frame takes ~2 ms and the worst frame in 12 s is 4–5 ms, before and after: nothing in the frame comes near the 16.7 ms budget. With vsync on, the same build shows a ~30 ms frame every second or two: whole missed vblanks, i.e. frame pacing (the compositor, the swap, or the other processes on the machine), not work. Fewer draw calls can't fix it, and didn't. Vsync-off runs used a dev profile with `"vsync": false` (`--profile=archnovsync`; `--disable-vsync` is overridden by Settings).
- Next for T7: measure on a quiet machine, try exclusive fullscreen and the Mailbox vsync mode, and check the swapchain frame queue size; then Steam Deck.

## NPC voices (#383, talk to anyone), 2026-12-03

Same machine (Ryzen 7 3700X, RTX 2060, Forward+), windowed 1280 × 720, vsync on, `--perf=24`, scripted brain, two rounds each, run under the shared lock (no other windowed run, other agents' headless work going on). Bank: `--talk-lobby` (the statue lobby, the player in the hall); voices: `--dev-talk-voices` (the concierge and the janitor each say a new line every 6 s, both synthesising at once). Grand Bank: `--start-heist --seed=0 --start-at=0,-3`; `--dev-talk-voices` picks the Teller and the Barista, and only the Teller is within the 20 m hearing range, so one voice.

| Run | fps | frame avg / p95 / p99 / worst (ms) | 1 % low |
|---|---|---|---|
| Bank, silent | 60, 60 | 16.67 / 16.67 / 16.67 / 16.67 (both rounds) | 60 |
| Bank, two voices | 47, 46 | 21.5–21.9 / 50.0 / 104–112 / 132–142 | 9–10 |
| Grand Bank, silent | 59, 59 | 16.9–17.0 / 18.1–18.4 / 20.5–25.0 / 25–33 | 40–49 |
| Grand Bank, one voice | 52, 52 | 19.1–19.2 / 32–33 / 59–68 / 119–130 | 15–17 |

- **Criterion 8 (≤ 10 % of the average fps and p95 versus silence) is not met:** the bank loses ~22 % of its fps and triples p95. The cost is GPU contention: best-tts runs Kokoro as compute shaders on the same RTX 2060 that draws the frame. It comes in bursts while a line synthesises (~1.4–3.8 s from the line to its first audio here), not while it plays.
- First audio (line received → audible): bank 1.4–3.8 s (the second voice waits for the first), Grand Bank 1.3–2.1 s.
- The spec's fallback, godot-kokoro on the CPU (ONNX), is an owner decision (they chose best-tts). Recorded as `KNOWN_ISSUES.md` T10.

## Toon kit as the default look (#423), 2026-12-03

Same machine (Ryzen 7 3700X, RTX 2060, Forward+). Windowed 1600 × 900, seed 0, `--start-heist`, `--perf=10` at a fixed free camera (local-only `SHOT_CAM` hack), the kit against `--bean-bodies` in the same session, alternating. **Another agent ran the full test suite on this machine at the same time**, so these are lower bounds; the bean runs read the same noise.

| Viewpoint | Kit: frame ms avg / p99 (fps, 1 % low) | Bean bodies | Draw calls kit / bean | Nodes kit / bean |
|---|---|---|---|---|
| Grand Bank hall (7, 1.7, -3), vsync off | **9.9–10.3 / 10.8–12.3 (97–101, 81–92)** | 6.2–6.5 / 7.9–8.3 (155–161, 120–127) | 1,113 / 975–1,036 | 6,363 / 4,526 |
| Grand Bank bridge looking down, vsync off | 9.5 / 11.6 (105, 86) | — | 1,073 | 6,363 |
| Grand Bank street, vsync off | 8.4 / 9.8 (119, 103) | — | 879 | 6,363 |
| Grand Bank trading floor, vsync off | 9.5 / 11.8 (105, 85) | — | 897 | 6,363 |
| Grand Bank hall, vsync on | 16.95 avg, p95 16.67 (59, 1 % low 57; start-up hitches in the window) | — | 1,113 | 6,363 |
| Bank hall (1, 1.6, -1), vsync off | **5.6–5.9 / 7.0–7.4 (170–180, 135–143)** | 3.5 / 4.6–4.8 (286–288, 210–220) | 644 / 611 | 2,820 / 2,248 |

Memory: Grand Bank 255 MB static (bean 225), video 441 MB (430); bank 201 MB (193).

**In short:** Grand Bank hall 155 → 100 fps and bank 285 → 175 fps with vsync off (bean bodies → the kit); both hold 60 with vsync on.

**Reading it:**
- **About 60 fps holds with room:** the Grand Bank's worst view runs at ~100 fps with vsync off and holds 60 with it on. The kit costs ~4 ms there and ~2.3 ms on the bank.
- **Where the cost goes** (Grand Bank hall, same session): bean 6.4 ms; the kit with its meshes hidden 8.2 ms (script, skeletons); drawn 10.4 ms. Each NPC is ~21 small skinned meshes; 19 are awake and in sight there.
- **What brought it down from 12.8 ms:** hidden bodies (district culling) skip the skin; the pose is copied every 2nd frame past 10 m and every 3rd past 20 m; faces stop past 14 m; bone and blend-shape indices cached; face parts cast no shadow (bank draw calls 759 → 644).
- **Nodes:** +1,840 on the Grand Bank (the full kit is instanced per body, hidden options included). The owner lifted the Grand Bank's node cap; reported, not gated.
- **Triangles:** reported by `test_asset_budgets.gd`, not capped (owner). The 300k-per-level Steam Deck target is **not measured** with the kit; a crowd of kit bodies on the Deck is the open risk.
- **Not measured:** 4 players windowed, the Steam Deck, a headless host (unchanged: no bodies are built headless).

## Grand Bank, the combined branch (gb-grand, 2026-12-03): `tools/bench.sh`

Same machine (Ryzen 7 3700X, RTX 2060), **shared all session with other agents' Godot runs and a local LLM host**. Headless: Normal, seed 0, `--perf=10`; windowed: 1280 × 720, vsync on, at the hall's door (0, -3).

| Run | Simulating | Process avg / p95 ms | Physics avg / p95 ms | Nodes | Memory |
|---|---|---|---|---|---|
| Headless bank | 4 guards, 5 cameras, 5 civilians | 1.77 / 2.28 | 1.83 / 2.09 | 2,192 | 178 MB |
| Headless jewelry / casino / depot / training | | 1.66 / 1.61 / 1.49 / 1.69 | 1.72 / 2.02 / 1.96 / 0.91 | 2,131–2,251 | 186–198 MB |
| Headless Grand Bank | 15 guards, 15 cameras, 15 civilians | 2.62 / 3.01 | 2.85 / 3.27 | 5,309 | 294 MB |
| Headless Grand Bank, Hard | 17 guards, 15 cameras, 13 civilians | 2.26 / 2.94 | 2.81 / 3.03 | 5,313 | 298 MB |
| Window bank | | 60 fps, 1 % low 60, no slow frames | | 2,186 | 206 MB, 931 draw calls |
| Window Grand Bank | | **60 fps, 1 % low 60, no slow frames** | physics 6.08 / 7.28 | 4,412 | 338 MB, 1,139 draw calls |

- The Head Office's host simulation is about 5.5 ms a frame headless, inside the 16.7 ms frame and well over the small maps' ~3.5 ms (four times the NPCs). The 4 ms host budget in `docs/qa/performance.md` was set for the small maps; the owner lifted the Grand Bank's caps (`docs/DECISIONS.md`).
- Windowed at the hall's door the Head Office holds 60 fps with the polish, the vault dressing and stage 6's nights all in. Steam Deck: still unmeasured.

## Grand Bank guard routes (2026-12-03, #429)

`--dev-grand-run` against moving guards (the careful crew; K43), headless with `--fixed-fps 60` (heist time, deterministic per layout), after the master clock's 90 s catch-up (`BankClock.WIND_DELAY`):

| Crew | Layout (night, lock) | Way in | Heist time (guards parked, stage 6) | Heist time now | Take | Hid (s each) | Takedowns | Close calls |
|---|---|---|---|---|---|---|---|---|
| 3 | 0 (none, dial) | subway | 10:40 | **13:08** | $90,000 (18 trips) | 134 | 12 | 1 |
| 3 | 2 (Founder's Day) | front | — | **12:41** | $85,000 (17) | 176 | 11 | 3 |
| 3 | 4 (armoured car, thermal) | subway | 10:43 | **13:03** | $90,000 (18) | 140 | 12 | 4 |
| 3 | 6 (mail day, keys) | subway | 10:35 | **12:45** | $90,000 (18) | 193 | 6 | 0 |
| 1 | 0 (none, dial) | subway | 7:10 | **10:05** | $20,000 (4) | 119 | 4 | 2 |
| 1 | 8 (night shift, thermal) | kitchen | 8:30 | **10:00** | $20,000 (4) | 153 | 3 | 0 |

- **Three bots: 12:41–13:08 (median 12:54), up from 10:35–10:43.** Two of four layouts are inside the spec's 13–17 minutes, two are 15–19 s short. Every run met the line with no alarm.
- **What moved it:** waiting for guards and slipping round them (2–3 minutes each), and one lever. With the clock opening the time lock at once the crew finished in 12:10–12:46; the 90 s catch-up adds about 25 s where the crew winds it (layouts 0 and 4). A 60 s catch-up gave 12:38–13:39 on the same layouts (the bots' paths diverge a little). Shortening the man-trap panel's hold from 60 to 30 s was tried and changed nothing (13:11 / 12:35 / 13:03 / 12:45), so it was reverted.
- **What caps it:** the run's own stopping rule. Three bots stop carrying once the line is met and the bank has closed (minute 12), then walk out; on layouts 2 and 6 that, not the guards, ends the run at about 12:40. A longer run there needs a human crew that wants more than the line; the timed check in `docs/PLAYTEST_REPORT.md` asks.
- **Solo: 10:00–10:05**, up from 7:10–8:30.
- Each run takes 1.5–4 minutes of wall time at `--fixed-fps 60` (up to six at once on the 3700X).

## Grand Bank stage 6: variation, nights, the swap (2026-12-02, #356)

Same local viewpoint probe and machine as stage 5 (Ryzen 7 3700X, RTX 2060, windowed 1600 × 900, seed 0, full population on Normal), at stage 4–5's 26 viewpoints plus three in the vault. The baseline is gb-stage5 measured the same day.

| | Stage 5 | Stage 6 (carried-over work only) | Stage 6, all of it |
|---|---|---|---|
| Nodes, windowed | 4,407 | 3,870 | 3,885 (3,893–3,910 with a night's props) |
| Build (ms) | 2,041–2,090 | 1,369–1,386 | 1,417 |
| Worst viewpoint (draw calls) | 840 (hall floor) | 839 (hall floor) | 839 |
| Vault (in / back / side / door / cage) | 264 / 416 / 252 / — / — | 264 / 416 / 252 | 266 / 409 / 256 / 361 / 217 |

- **Build time: 2.09 s to 1.37 s.** `Arch.batch_static` spent 563 ms reading meshes back from the GPU (`surface_get_arrays` on a rendering peer copies the renderer's buffers back). A mesh built by `Arch.Buf` now keeps its arrays (`Arch.ARRAYS_META`), a primitive is read once per shape (a plain box once at all, scaled), and GBSurfaces and GBShadows read the kept copies. Batching fell from 934 ms to 300 ms and the shadow merge from 50 ms to 9 ms. Screenshots at all 29 viewpoints match stage 5 within 0.43 % of pixels (moving NPCs).
- **Nodes: 4,407 to 3,870.** `GBBatchMerge` gives batches that differ only by material one node with a surface each (500 to 263 nodes; the same surfaces, so the same draw calls). Knock-over props' models are baked into their own mesh node (`ObstacleDress.bake_into`; about 4 nodes each). `ToonBody` makes the dizzy stars when someone first sees stars (6 nodes per NPC). A merged batch is culled as one box, so some viewpoints draw a little more (bridge looking down 723 to 762, Staff Court 196 to 242) and some less (the street 777 to 757). The worst stays the hall floor at 839.
- **Then the owner lifted the caps** ("No limits are needed, build it as grand as you'd like"): no node, draw-call or build budget for the Grand Bank; the floor is about 60 fps at the worst viewpoint and a load under about 5 s (docs/DECISIONS.md).
- **The vault's dressing** (`GBVaultDressing`, after its look pass) adds 3 lights, the door's face, the cage gate's bars and the slot's plate as a few nodes, and its geometry to the vault's batches: the vault's views are 225–410 draw calls.
- **Playable floor:** `--perf=12` windowed (vsync on) at the hall floor, the worst viewpoint: **60 fps, 1 % low 60, no slow frames**, 889 draw calls with the HUD, process 13.3 ms average, physics 5.0 ms, 3,888 nodes, 251 MB static. The level builds in 1.4 s (the floor: about 5 s). Armoured-car night, its yard: 375 draw calls; its side view 732.

**`--dev-grand-run`** (scripted, guards parked; K43), headless, heist time:

| Crew | Layout (night, lock) | Way in (planner) | Heist time | Take | Line | Met |
|---|---|---|---|---|---|---|
| 3 | 0 (none, dial) | deposit | 10:39 | $90,000 (the vault emptied: 18 trips) | $25,000 | yes |
| 3 | 4 (armoured car, thermal) | deposit | 10:43 | $90,000 | $25,000 | yes |
| 3 | 6 (mail day, keys) | deposit | 10:35 | $90,000 | $25,000 | yes |
| 1 | 0 (none, dial) | subway | 7:10 | $20,000 (4 trips) | $15,000 | yes |
| 1 | 8 (night shift, thermal) | kitchen | 8:30 | $20,000 | $15,000 | yes |
| 1 | 2 (Founder's Day, keys), windowed | deposit | 7:04 | $20,000 | $15,000 | yes (the results screen shot) |

- **The three-bot runs take 10:35–10:43, under the spec's 13–17 minutes.** They walk, hold and carry only; the spec's budget has 150 s of waiting and hiding on top, which would make about 13 minutes. The crew of three empties the vault (ten bags and eight bars) before the bank closes at minute 12, so the run's own stopping rule (the line met and closing time, or the vault empty) ends on the empty vault.
- Each three-bot crew walked 2.2–2.4 km. Way in to the vault took about 2 minutes (casing walk 17 s, then the gates; the time lock by the master clock, wound by whoever reached the gate first).
- **The planner over 20 layouts** (seeds 0–38 even, crew 3): at first the deposit appointment 17, the kitchen 2, the tunnel 1 (K42). After the appointment became the clerk's (12 s) and a camera went on the archives: **the tunnel 8 (40 %), the front 5, the appointment 4, the kitchen 3**. The runs in the table above were made before that change (they used the appointment).

## Grand Bank polish pass (gb-polish, 2026-12-02)

The owner lifted the node, draw-call and build-time caps (`docs/DECISIONS.md`): they are reported, not gating. Same local probe as stage 5: one windowed process, 1600 × 900, seed 0, the full population on Normal, 39 viewpoints (stage 5's plus a view per district and the atrium). New: frame times with **vsync off** (the average over 90 frames). The machine (Ryzen 7 3700X, RTX 2060) was shared with stage 6's headless dev runs and a local LLM during both runs, so the fps are a floor, not a baseline.

| | Before (stage 5) | After the polish | Floor |
|---|---|---|---|
| Worst viewpoint (draw calls) | 853 (hall floor) | 1,214 (the loans hall) | reported only |
| Hall floor / bridge down / trading / archives / rotunda / east terrace (the spec's six) | 853 / 682 / 700 / 511 / 290 / 486 | 1,072 / 864 / 965 / 689 / 337 / 599 | |
| Street / atrium from the mezzanine | 776 / — | 1,094 / 1,012 | |
| Slowest viewpoint, vsync off | 109 fps (cash office) | 90 fps (loans hall) | about 60 fps |
| Spec's six, vsync off | 117 / 115 / 115 / 173 / 178 / 150 fps | 98 / 107 / 94 / 145 / 162 / 144 fps | about 60 fps |
| Nodes, windowed | 4,416 | 5,094 | reported only |
| Level build (`build_ms`, the load) | 2,268 ms | 3,402–3,601 ms | about 5 s |
| Of which the polish pass | — | 770–810 ms (scan 45, corners 243, walls and fittings 150, hall and street 300–340) | |
| Static memory | 239 MB | 317 MB | |

- **What the draw calls went on:** about 214 shadowless mood lights don't add draw calls by themselves (Forward+ clusters them); the new batches do: fittings, wall dressing and corner pieces add a few materials per district in sight, the hall trim and balustrades a handful, and the street's cars and lamps cast the sun's shadow (they don't batch: the lamps are taller than a storey).
- **Nodes:** +678. The lights (226), the corner pieces' box colliders (166 shapes in a body per district, outside the navmesh region, not folded), the street's colliders, and the batches.
- **The worst frame spikes** (25–45 ms, before and after alike) come with switching viewpoints in the probe, not with the polish.
- `--dev-route-run --level=grand_bank`: 12/12 ways in and 19/19 layer answers on seeds 0, 1 and 7.

**Round two** (the rooms' middles, `GBPolishRooms`; same probe, machine and load): 264 islands and cabinets. Worst viewpoint **1,230** draw calls (the loans hall), the president's office 1,195; slowest **101 fps** with vsync off (the president's office); nodes 5,129; the build **3,658 ms** (the polish 994 ms, of which the islands 483 ms: each candidate is checked against the routes, the people and the other solids, with a 2 m grid and a per-storey cache of what to keep clear).

## Grand Bank stage 5: dressing (2026-12-02, #355)

Measured with the same local viewpoint probe as stage 4: one windowed process, 1600 × 900, the full population on Normal, at stage 4's 34 viewpoints plus stage 5's district views. Then `--perf=12` windowed with vsync on.

| | Stage 4 | Stage 5, seed 0 | Stage 5, seed 1 | Limit |
|---|---|---|---|---|
| Worst viewpoint (draw calls) | 706 (hall floor) | 851 (hall floor) | 829 (hall floor) | 1,100 |
| Street / bridge looking down / cash office / trading floor | 658 / 614 / 535 / 482 | 763 / 716 / 661 / 595 | 810 / — / — / — | |
| Nodes, windowed | 3,746 | 4,407 | 4,407 | 4,500 |
| Build (ms) | 1,917 | 2,091–2,178 | 2,168 | — |
| `--perf=12` at the hall floor | — | 60 fps, 1 % low 60, no slow frames, 918 draw calls with the HUD | — | 60 fps |
| `--perf=12` on the trading floor | — | 60 fps, 1 % low 60, 855 draw calls | — | |

- **What the nodes went on.** The props are about 410 nodes: 46 props, each a Prop and a PropItem with their shapes, synchronizers, meshes and models for the bins, plants and chairs. The rest is about 165 new batches (one per material per district and storey), 29 labels and 13 collider bodies. The furniture itself adds no node per piece. Its 400-odd collider holders are folded.
- **Build time.** `GBDressing` takes about 70 ms headless. The bands take about 38 ms, from wall boxes collected once and grouped by grid line. The furniture takes about 18 ms: each kind is triangulated once and moved into place. A first version spent 505 ms (box-per-panel bands sampled every 10 cm, and furniture rebuilt box by box).
- Indoor batches cast no sun shadow, as before. Nothing new opts into `GBShadows`' merge. The props, the chandelier's rig and its light hide or move, so they stay out of it.

Measured with the local viewpoint probe (one windowed process, 1600x900, seed 0 and 1, full population on Normal). It covers the 26 viewpoints from #405 plus 8 at the set pieces.

| | Before (#405) | Stage 4, seed 0 | Stage 4, seed 1 | Limit |
|---|---|---|---|---|
| Worst viewpoint (draw calls) | 675 (hall_floor) | 694 (hall_floor) | 692 (s3_street2) | 1,100 |
| Nodes | 3,479 | 3,736 | 3,737 | 4,500 |
| Build (ms) | 1,875 | 1,867 | — | — |

At the set pieces (seed 0): door 274, polisher 488, deposit hall 77, mail cage 326, sign from the street 204, chandelier from the hall 591, freezer 155, archive stacks 363.

- Each piece is a mesh per material: placeholder boxes merged with `Arch.Buf`. They cast no shadow, are drawn within 25–60 m, and are never batched or merged into the shadow meshes (`no_batch`; they move or hide). The forty box fronts are one `MultiMesh`, and so is the wet trail. The chandelier's rig, the polisher and the rolling stack are tracked by `GBDistricts` as things that move.
- Colliders are plain bodies under the pieces, not under `Nav`, so `GBColliderFold` and the navmesh bake are untouched. The one exception is the mail flap's crawl gap, a new `vent` door in the room table.
- `--dev-route-run --level=grand_bank`: 12/12 ways in and 19/19 layer answers on seeds 0 and 1.

## Grand Bank: headroom before stage 4 (2026-12-02, #405)

Measured on main after the owner's Codex work (#404) and the ride (#403). Same machine (Ryzen 7 3700X, RTX 2060, Forward+), windowed 1600 × 900, vsync on, seed 0, `--start-heist`, 15 guards, 14 cameras and 15 civilians.
- **Method:** one process visits 26 fixed free-camera viewpoints in turn (a local-only probe, never committed: 1.5 s at each, then the median draw calls over 30 frames, plus a screenshot). It starts 7 s after the heist does, so the NPCs stand in the same places on every run.
- **Viewpoints:** stage 3's 16, plus the Codex work's 10: the hall floor, the machines' rooms, the fronts and the roofs.
- **Repeatability:** two runs of the same build agree within 1–2 draw calls at every viewpoint.
- **Finding the costs:** the probe pauses the game and hides each group of visuals in turn (or switches off its shadow) to see what it costs.

| Measure | Before (main) | After | Target | Limit |
|---|---|---|---|---|
| Draw calls, worst viewpoint | **1,021** (bridge looking down); hall floor 994 (1,005–1,039 before the ride) | **675** (hall floor) | ≤ 850 | 1,100 |
| Street / street2 / corner / yard / lane west | 862 / 848 / 741 / 734 / 639 | 637 / 628 / 539 / 518 / 415 | | |
| Hall / bridge down / bridge north / trading floor / teller 02 | 926 / 1,021 / 708 / 843 / 741 | 641 / 615 / 468 / 582 / 472 | | |
| East terrace / roofscape / plank / roof west / east lane | 649 / 571 / 466 / 343 / 582 | 398 / 436 / 358 / 242 / 362 | | |
| Archives / archives NE / rotunda / Staff Court | 490 / 477 / 248 / 265 | 413 / 431 / 244 / 167 | | |
| Counting room / mail room / Tube Exchange / fronts E / fronts W / roof east | 84 / 285 / 273 / 236 / 279 / 111 | 77 / 134 / 135 / 156 / 169 / 73 | | |
| Draw calls, seed 1 (mirrored), worst | not measured | 680 (hall floor; measured before the rebase and the review fixes) | | |
| Nodes, windowed | **4,523** | **3,479** | ≤ 3,900 | 4,500 |
| Shadow merge at each build | — | 49–71 ms (140 batches and 7 stair rails into 11 meshes) | | |
| Memory, windowed | static 220 MB, video 430 MB | static 217 MB, video 431 MB | | 400 MB static |

**Where the draw calls went (before):**
- **The sun's shadows were half of every frame.** Switching them off saved 409 draw calls at the street, 515 at the hall floor and 695 at the bridge.
- Each outdoor batch (one per district, storey and material, so `GBDistricts` can hide it) is drawn once more into each shadow cascade it touches. The ashlar batches alone were 110–150 shadow draw calls, the terrazzo 32–62, the steel 27–37.
- After that come the visible passes of the same batches, the NPC bodies (10–36), and the security cameras' heads (3–9 each).

**What changed:**
- **`GBShadows`.** After batching, every batch that casts the sun's shadow (and the fixed stair rails, which opt in with the meta `shadow_merge`) is copied into a shadow-only mesh, one per 24 m of plan and cull mode (11 meshes), and stops casting its own shadow. The copy has the same triangles, the same normals (the shadow's normal bias uses them) and the same cull mode, so the shadows are the same.
  - The screenshots are pixel-identical at all 26 viewpoints (at most 0.1 % of pixels differ, all on NPCs that moved).
  - A shadow mesh casts whatever district the camera is in. Before, a batch hidden with its district cast no shadow.
- **`GBColliderFold`.** The shell's merged-collider bodies (`Shell*`, `ShellB*`, `ShellStairs`, `ShellLinks`, `ShellOutdoors`, `Silhouette`) held 1,055 `CollisionShape3D` nodes.
  - A `CollisionShape3D` only hands its shape and transform to its body. After the navmesh bake, each one's shape goes straight onto its body as a shape owner, and the holder node is freed. The bodies, shapes, transforms, layers and masks are the same, and so are the physics.
  - `test_grand_bank_headroom.gd` checks this two ways: rays hit the same points with the same normals before and after a fold, and the zones re-baked from the folded shell give the same polygons as the real bake, on seeds 0 and 1.

**Not done, and why:**
- Fewer cascades or a shorter shadow distance would cost the look from the street.
- The NPC bodies (about 19 meshes each) are character art.
- Merging the shell's boxes into trimeshes would change collision.

**Headroom now:** 425 draw calls and 1,021 nodes under the limits, for stage 4's twelve set pieces.

**For stage 4 on:** a shadow mesh never changes after the build, so only the batches and meshes marked `shadow_merge` join one. A set piece that hides, moves or breaks a mesh keeps its own shadow, so leave it unmarked. `Arch.wall_boxes` and `Level._ceiling_boxes` read holder nodes, so call them during the build: after the fold they warn on a folded body.

**Not measured:**
- frame time with vsync off;
- 4 players;
- the Steam Deck;
- a guard's shadowed torch next to the street on its own. The shadow meshes cast into torches too, but a torch's range now holds a few shadow meshes where it used to hold every lit batch, so it shouldn't cost more.

**Culling, checked while measuring:** rooms behind a closed door are **not** culled. `GBDistricts` works by district, and a door doesn't split one. Within a district, everything in the camera's view frustum is drawn. With this headroom it isn't needed yet (K32).

## Grand Bank: the owner's Codex machines, neighbour fronts and shell finishes (2026-12-02, #401)

The owner's Codex work on main after the texture pack (#398) and the van (#399): four animated machines, twelve neighbour fronts, stepped treads, skirting and casings, rail caps, handrails, teller stations. Same machine and method as the pack below: windowed 1600 × 900, vsync on, seed 0, `--start-heist`, `--perf=8` at fixed free cameras (local-only `SHOT_CAM` hack), 15 guards, 14 cameras and 15 civilians. The machine was shared with other agents' Godot runs.

| Measure | As Codex made it | After review | The pack alone (below) | Limit |
|---|---|---|---|---|
| Draw calls, worst viewpoint | 1,158, the hall floor (7, 1.7, -3) | **1,038**, the hall floor | 925 | 1,100 |
| Hall / bridge looking down / street / yard / trading floor | 1,070 / 1,088 / 971 / 818 / 938 | 961 / 997 / 867 / 738 / 822 | 893 / 950 / 803 / 678 / 752 | 1,100 |
| The machines' rooms: teller 02 / counting room / mail room / Tube Exchange | — | 717 / 84 / 285 / 275 | — | 1,100 |
| The fronts: the street looking east / west, the roof looking west / east | — | 236 / 279 / 343 / 111 | — | 1,100 |
| Nodes, windowed | 4,553 | **4,473** | 4,370 | 4,500 |
| Frame, vsync on | 16.7 ms avg at every viewpoint, 1 % low 30–60 | 16.7 ms avg, p95 16.67 at all 23, 1 % low 50–60 | 60 fps | 60 fps |

**What brought it back under the limits:** one trim mesh per storey for the skirting, casings and rail caps (not one per wall run, and one material, not two); stair treads in the shell's own stone, steel and trim materials (no new batches); the handrails and teller stations in the hall trim's brass, walnut and stone; one neighbour-front mesh per material per side (21, not 60); no shadows from the machines.

**Trade-off, recorded:** each storey's trim is one mesh, so district culling can't hide part of it: it draws whenever any area on its storey is in sight. That costs triangles (a few thousand per storey), not draw calls; splitting it by district would cost a draw call per visible district instead.

**Host and clients:** the machines animate only where something draws (a headless host doesn't play them): four AnimationPlayers, 14 tracks in all. Nothing about them is networked.

**Not measured:** odd seeds windowed, 4 players, the Steam Deck. Headroom is thin: 62 draw calls and 27 nodes.

## Grand Bank texture and decoration pack (2026-12-02)

The owner's pack on stage 3. It adds textured, normal-mapped finishes on the batched shell (`GBSurfaces`), plus plaques, trim, the frieze, signs and 4 short-range omni lights without shadows (`GBLandmarks`). Everything is culled by stage 3's district visibility (`GBDistricts`). Plaques are merged per picture and district area and drawn within 30 m; the trim casts no shadow.

- **Method:** same machine (Ryzen 7 3700X, RTX 2060, Forward+), windowed 1600 × 900, vsync on, seed 0, `--start-heist`, `--perf=8` at fixed free cameras (local-only `SHOT_CAM` hack).
- **Cameras:** stage 3's own 16 viewpoints, so the numbers compare directly with its table below, plus this pack's 18 cameras and a hall view across the floor at the patrols.
- **Population:** 15 guards, 14 cameras and 15 civilians at every viewpoint.
- **Caveat:** the machine was shared with other agents' Godot runs.

| Measure | With the pack (on stage 3) | Stage 3 alone | Limit |
|---|---|---|---|
| Draw calls, worst viewpoint, with the people | **950**, the bridge looking down. Hall 893, street 803, street2 776, trading floor 752, corner 710, bridge north 695, yard 678, east terrace 595, roofscape 556, east lane 537, archives 499, plank 435, archives NE 434, rotunda 248, Staff Court 222 | 953 (hall, two patrols), bridge down 950, hall 889, street 772, yard 665 | 1,100 |
| Draw calls, the pack's own 18 cameras plus the hall across the floor | worst **925**, the hall across the floor at the patrols (7, 1.7, -3). Hall 887, bridge north 760, street 759, yard 712, bridge down 677, trading floor 656 | — | 1,100 |
| Frame, vsync on | **16.67 ms avg, p95 16.67** at all 35 viewpoints; 1 % low 55–60 | 60 fps | 60 fps |
| Frame, vsync off (the hall, the street, the teller wall; measured on stage 2b) | 2.7–3.3 ms avg; the 4 lights and the normal maps cost nothing measurable | — | — |
| Level build, windowed, batching and finishes included (measured on stage 2b) | 1,321 ms seed 0, 1,026 ms seed 1; the finishes add about 240 ms | — | 2 s |
| Nodes, windowed | **4,370** | 4,323 | 4,500 |
| Memory, windowed | static 210 MB; video 423 MB | 205 MB | 400 MB static |

**Reading it:**
- **The pack costs few draw calls once stage 3 culls by district.** The worst viewpoint is unchanged (950), and the street rises by about 30.
- **Before stage 3 the yard reached 1,125.** On stage 2b nothing culled through walls, so the hall's plaques and trim were drawn from outside, and the trim cast shadows. Draw distances, area merges and shadowless trim brought it to 1,091; districts did the rest.
- **The lights stay.** They have no shadows, cost no draw calls, and show no frame cost with vsync off. Their ranges (3.6–7.5 m) keep them from lighting the storey under a slab.
- **Video memory rose by about 60 MB** with the textures and the UVs and tangents on every shell vertex. Watch it on the Steam Deck.
- **The finishes run in GDScript at every build:** about 240 ms, re-run on each Play again. If the shell grows, move them to a cached or native path first.
- **Not measured:** odd seeds windowed beyond the seed 1 street shot, 4 players, and the Steam Deck.

## Grand Bank stage 3 (2026-12-02): with the people (#353)

Same machine. Headless `--perf=12`, Hard, seed 0, `--start-heist`, the host at the van. Windowed runs are 1600 × 900 with vsync on, at the 16 viewpoints of step 1 below. **The machine was shared with other agents' Godot runs all session**, so headless numbers vary from run to run by up to 2×. While the bench ran, even the small bank read 3.0 + 4.2 ms against its usual 0.7 + 0.7. The table gives medians of three quiet runs, plus a same-session baseline with the population switched off.

| Measure | Stage 3 | Limit |
|---|---|---|
| Host simulation, Hard, idle, alone (process + physics) | **2.1 + 2.1 = 4.2 ms** (three runs: 4.1, 4.2, 4.4). Without the population, same session: 1.8 + 1.0 = 2.8 ms (stage 2's 2.85) | 4 ms: **just over** |
| Host simulation, Hard, four peers on one machine | 5.1 + 6.3 (p95 11.9 / 4.5), measured before the wake range and the camera changes. Four Godot processes share 8 threads here: the small bank reads 3.5 + 2.5 the same way, the Grand Bank without NPCs 4.2 + 6.0 | needs separate machines |
| Host simulation in the assault | Not cleanly measured. `--dev-assault-run`'s `--perf` window takes in two heist restarts and a level rebuild (avg 8–9 + 18 ms, p95 up to 110). Needs a steady-state assault probe | 6 ms |
| Stuck guards, 10 minutes, Hard, every NPC awake (`HR_GB_AWAKE=1`) | **longest still: 2 s** (the booth guard turning at his post) | 3 s |
| Draw calls with the people, worst viewpoint | **953**, the hall with two patrols. Bridge looking down 950, hall 889, street 772, street2 755, trading floor 743, corner 678, bridge north 677, yard 665, east terrace 616, roofscape 532, east lane 528, archives 468, archives NE 415, plank 413, Staff Court 244, rotunda 236 | 1,100 |
| Nodes | **4,323** windowed (batched); 4,517 headless (not batched); 4,567 headless with four players | 4,500 (windowed: in; headless: 1.5 % over) |
| Memory | 205 MB windowed, 180 MB headless | 400 MB |
| Frame, windowed, the hall | 16.7 ms avg, 1 % low 60, no slow frames | 60 fps |
| NPC count on duty | 30 (Normal, four players), 32 (Hard, president in); `test_the_budget_holds_on_every_seed`, seeds 0–20 × tiers × crews × before and after closing | 30 / 32 |

**What the host cost took** (the population cost 3.6 ms at first):
- Sleepers have no physics tick at all. GBDistricts walks their rails at each full pass, and their navigation agents are switched off.
- A calm NPC that nobody sees from the host thinks 10 times a second, and each step covers the time since the last.
- An NPC in sight of a player's area still sleeps past 32 m from every player (`WAKE_RANGE`). That's further than anyone perceives and further than NPC bodies are drawn.
- The full pass runs when a player changes area, or every 0.25 s.
- Dormant cameras only sweep.
- NPC synchronizers send every 0.1 s, and their visibility is re-checked at each full pass, not every frame.
- NPC bodies aren't animated where nobody sees them, nor on a headless host.

**Draw calls with the people:** NPC bodies cast no sun shadow and are drawn within 30 m, and only the two guard torches nearest the camera cast shadows. Before those three changes the hall measured 1,454 and the bridge 1,898.

**Not measured:** the network (64 kbit/s), the Steam Deck, and the assault in a steady state.

## Grand Bank stage 3, step 1 (2026-12-01): district visibility (#353)

`GBDistricts` replaces stage 2's storey cull. Every mesh, label and fixed light is tagged with the areas (a district on a storey, or outside) it touches; a camera hides what its area can't see. What sees what is derived from the room plan: neighbours on the storey, holes in floors, and the atrium and courts as open columns. Batches group one area's meshes per material over 64 m cells (16 m cells with areas tripled the batches), and indoor batches don't cast the sun's shadow (the roof's shadow already covers them). Measured before any NPC is added, same machine and method as stage 2b: windowed 1600 × 900, vsync on, free camera (local-only `SHOT_CAM` hack), seed 0, draw calls at the end of `--perf=9`.

| Viewpoint | Before (stage 2b on today's main) | After |
|---|---|---|
| The street from (10, 1.7, 16) | 1,095 | **645** |
| The street from (14, 1.7, 18) | 1,079 | 640 |
| The hall floor | 1,029 | 713 |
| The bridge looking down (the worst now) | — | **798** |
| The trading floor | — | 627 |
| The yard | — | 628 |
| The round corner | — | 586 |
| The bridge looking north | — | 573 |
| The east lane | — | 501 |
| The archives looking north | — | 483 |
| The east terrace | — | 473 |
| The roofscape | — | 412 |
| The archives looking north-east | — | 361 |
| The plank | — | 349 |
| The rotunda (B2) | — | 205 |
| Staff Court | — | 198 |

- **Worst viewpoint 798, inside the ≤ 900 target** set for before the NPCs, and 1,100 for the greybox. Nodes in the tree fell from 3,513 to 3,411 (fewer batches). The screenshots match stage 2b's at the street and in the hall (nothing pops at these viewpoints).
- **A trade-off:** an area two doors away isn't drawn; looking through two aligned doors you may see the far room's contents appear as you step through the first. Its walls are always drawn (a wall belongs to every area it touches).
- **Network relevance and NPC sleep** share the same areas (see step 2 below).

## Grand Bank stage 2b (2026-12-01): the silhouette, not a box (#373)

Measured at `ba4e77d` (windowed) and at the final commit (headless). Stage 2 plus the new outline, the thick angled and curved walls, the courts, the rotunda, the domes, the pavilion, the colonnade, the screen wall, the humps, the roof clutter, 21 columns in one MultiMesh, 1 spot and 3 omni lights (no shadows).
- **Method:** the same machine as stage 2, with headless `--dev-walk-run`. Windowed runs are 1600 × 900, vsync on, `--perf=8` at fixed free cameras, using a local-only camera hack (`SHOT_CAM`, not committed).
- **The 1 % low:** every windowed run has one slow frame (78–108 ms) about 1 s in, when the hack moves the camera and new materials are first drawn. The 1 % low column includes it.

| Measure | Stage 2b | Stage 2 | Limit |
|---|---|---|---|
| Navmesh bake | **149 ms** (6 ms parse + 60 zones, slowest 10 ms), 55 regions, 2,289 polygons | 106 ms | 5 s |
| Storey pairs a guard paths between | **15/15**, seeds 0 and 1 | 15/15 | all |
| Nodes | **3,381** in the level, 4,091 in the tree, headless | 2,495 / 3,204 | 4,500 |
| Level build | **425 ms** (seed 0), 367 ms (seed 1), bake included | 239 ms | 2 s |
| Memory (static, headless) | 162 MB | 153–157 MB | 400 MB |
| Draw calls, the worst viewpoint found | **1,068**, the street from (10, 1.7, 16). The hall 1,039; the street from (14, 1.7, 18) 1,032; the corner 994; the east lane 908; the roofscape 872; the archives looking north 795; the courts 725; the yard 663; the bridge looking north 651; the archives looking north-east 635; the plank 579; the rotunda (B2) 515; the deck by the drum 506; the vault 405; the trading floor 397; the bridge looking down 281 | 1,072 | 1,100 |
| Frame, vsync on | **16.7–17.0 ms avg, p95 16.7 ms** at all 18 viewpoints. The 1 % low is 55–60, and 36 at the roofscape and the plank (that hitch) | 16.67 ms | 60 fps |

**The walks:** van to vault is 120.4 m on seed 0 and 125.1 m on seed 1, unchanged and inside 115–145 m. The ways in at a walk:
- front 152 m, deposit 138 m, cellar 144 m, mail 183 m;
- kitchen 215 m, staff 187 m, bay 139 m, dock 218 m;
- escape 205 m, scaffold 271 m, roof 295 m, subway 144 m.

**Reading it:**
- **Draw calls held** although the street now sees the domes, the screen wall and the colonnade. Two things did it:
  - The massing is one mesh per material and storey, the columns one MultiMesh, and only the stone and the domes cast shadows. On the first try, one mesh per part put the street at 1,186.
  - The storey cull now hides the shell's own batches by storey. From the street or upstairs no basement wall or slab is drawn; from a basement nothing above the first floor's slab.
  Stage 3's district visibility should still replace the cull before stage 3's NPCs arrive.
- **Nodes rose by about 800:** the thick walls' and railings' chords, and the humps' convex pieces, are collision shapes. They're well inside 4,500.
- **Not measured:** 4 players with NPCs, the network, the Steam Deck, and windowed runs on odd seeds beyond the seed 1 street shot.

## Grand Bank stage 2 (2026-12-01): the vault's layers, the loot and the jobs (#352)

Stage 1's shell plus about 70 scripted obstacles (the six layers, panels, keys, lifts' panels, deposit banks), 60 loot pieces, the cart, the hoist's platform, 10 wall-clock labels and two stand-in NPCs. Same machine and method as stage 1: headless `--dev-walk-run` and `--perf=10` on Hard; windowed 1600 × 900, vsync on, `--perf=6` at fixed cameras (`--start-at` plus a local-only yaw/pitch hack, not committed).

| Measure | Stage 2 | Stage 1 | Limit (spec) |
|---|---|---|---|
| Navmesh bake | **106 ms** (3 ms parse + 58 zones, slowest 7 ms), 53 regions, 1,738 polygons | 105 ms | 5 s |
| Nodes | **2,495** in the level, 3,204 in the tree headless; 2,613 windowed after batching | 1,857 / 2,556 / 1,923 | 4,500 |
| Level build | **239 ms**, bake included | 226 ms | 2 s |
| Memory (static, headless) | 153–157 MB | 148 MB | 400 MB |
| Host idle (headless, Hard, 1 guard) | process **1.80 ms** avg + physics **1.05 ms** | 1.49 + 0.66 | 4 ms |
| Draw calls, worst viewpoint found | **1,072**: the hall floor looking north. The street: 1,050; the archives looking north: 991; the trading floor: 922; the east terrace: 893; the bridge looking north: 863; the archives looking north-east: 804; the rotunda: 628; the vault: 434; the bridge looking down: 333 | 1,040 | 1,100 (greybox) |
| Frame, vsync on | 16.67 ms avg and p95 at all ten viewpoints | 60 fps | no worse than the bank |

**The walks are unchanged** (`--dev-walk-run`, seed 0): van to vault 120.4 m, every way in as in stage 1. The control booth's new door into the rotunda is kept off the navmesh, or the shortest path would skip the time lock and the man-trap (it measured 99.5 m on seed 1 before that).

**Reading it:**
- **Draw calls needed two stopgaps.** Without them stage 2 put the hall at 1,242 and the street at 1,270: nothing culls through floors, so from the hall the whole vault underneath was drawn. Now stage 2's meshes and labels are drawn within 36 m (loot 28 m, no shadows), and only on storeys the camera can see into (`GBStoreyCull`: above ground, every storey above ground; in a basement, that storey only). Stage 3's district visibility should replace both; it must, before stage 3 adds 30 NPCs.
- The archives looking north (991) wasn't among stage 1's viewpoints; stage 1's geometry alone is 928 there.
- **Not measured yet:** 4 players with NPCs (stage 3), the network, the Steam Deck, the 12-swap leak soak.

## Grand Bank stage 1 (2026-12-01): shell and circulation (#351)

Stage 0's shell plus every link between storeys (stairs, ladders, the chute, drops, skylights, vents), the lanes, the scaffolding, the fire escape, the tunnel's stairs and the 12 ways in with their placeholder gates. Still no NPCs, loot or dressing. Same machine and method as stage 0 (headless `--dev-walk-run` and `--perf=10` on Hard; windowed 1600 × 900, vsync on, `--perf=12` at fixed cameras with the local-only camera hack). `tools/bench.sh` now includes `grand_bank` (headless, parked at 0,10).

| Measure | Stage 1 | Stage 0 | Limit (spec) |
|---|---|---|---|
| Navmesh bake | **105 ms**: 3 ms parse + 58 zone bakes (slowest 7 ms), 53 regions, 1,694 polygons. One region: 98 ms | 94 ms | 5 s (thread over 1 s) |
| Storey pairs a guard paths between | **15/15**, seeds 0 and 1 | 15/15 | all |
| Nodes | **1,857** in the level, 2,556 in the tree headless; 1,923 windowed after batching | 1,107 / 1,789 / 1,420 | 4,500 |
| Level build | **226 ms**, bake included | 190 ms | 2 s |
| Memory (static) | 148 MB headless, 165 MB windowed (video 294 MB) | 132 / 158 MB | 400 MB |
| Host idle (headless, Hard, no NPCs) | process **1.49 ms** + physics **0.66 ms** | 0.88 + 0.48 | 4 ms |
| Draw calls, worst viewpoint found | **1,040**: the archives (B1), looking north-east. The bridge looking down: 1,019; the hall floor: 905; the trading floor: 888; the street: 837; the east terrace: 774; the bridge looking north: 725; an aerial view: 656; the rotunda: 484; the atrium looking up: 249 | 613 | 1,100 (greybox) |
| Frame, vsync on | 60 fps, 1 % low 60, no slow frames, at all ten viewpoints | 60 | no worse than the bank |

**The walks (seed 0 / seed 1):**
- **Van to vault, the shortest path: 120.4 m / 124.9 m** (26.8 / 27.8 s at a walk; walked by the capsule in 26.0 / 26.9 s), with every door open. Inside the owner's 115–145 m. Stage 0 was 114.8 m: the vault stair now starts at the far (west) end of the vault lobby.
- The spec's main route (teller gate, cash office, core): 130.5 m, 29.0 s.
- Roof to the lower lobby: 121.7 / 122.0 m, walked in 25.8 / 25.5 s.
- **Each way in, along its declared path, street to vault** (`[walk] way in`), at a walk, 2 m/s on ladders, 0.9 s a drop: revolving door 150 m 33 s; deposit 137 m 31 s; cellar 143 m 33 s; mail 180 m 40 s; kitchen 214 m 48 s; staff entrance 178 m 40 s; armoured-car bay 135 m 32 s; loading dock 214 m 48 s; fire escape 201 m 45 s; scaffolding 263 m 59 s; roof 297 m 67 s; old tunnel 142 m 32 s. These follow the gates and stairs, so they're longer than the shortest path.

**Reading it:**
- **Draw calls are the one to watch.** 1,040 at the worst viewpoint is within the 1,100 greybox budget, but stage 0's 613 has grown with the stairs, rails, ladders' rungs, gates and outdoor structures, and nothing is culled yet. Stage 3's district visibility (spec section 8) must land before dressing (stage 5) adds more.
- Bake, nodes, memory and build time have wide margins.
- **Not measured yet:** 4 players with NPCs (stage 3), the network, the Steam Deck, the 12-swap leak soak.

## Grand Bank stage 0 (2026-12-01): the measuring prototype

The shell of `grand_bank` (spec `docs/superpowers/specs/2026-12-01-grand-bank-design.md`, section 9): every room of the plan on six levels (B2, B1, G, 1, 2 and the roof) at the full 56 × 48 m footprint, with walls, door gaps, slabs, railings, parapets, both stairwells and the vault stair. No doors, NPCs, loot or dressing. Same machine as above (Ryzen 7 3700X, RTX 2060, Forward+, Godot 4.7.2). Headless: `--host --level=grand_bank --seed=0 --dev-walk-run` and `--perf=10`. Windowed: 1600 × 900 at fixed cameras (a local-only free-camera hack, not committed), `--perf=12`, vsync on and off (`--profile=archnovsync`).

| Measure | Result | Limit (spec) |
|---|---|---|
| Navmesh bake | **94 ms**: 2 ms parse + 47 zone bakes of 1–7 ms, 46 regions, about 1,325 polygons. The same colliders as one region: 88 ms | stop if over 5 s; bake on a thread if over 1 s |
| Regions join at every stair | **15/15** storey pairs have a guard path, on seeds 0 and 1. Each pair is a path query: B2 ↔ B1 ↔ G ↔ 1 ↔ 2 ↔ roof. Every door gap is crossable by a guard (a unit test) | all |
| Roof to lower lobby (a test guard path) | 119.7 m through all six levels, walked by a player capsule in 25.2 s | a path exists |
| Nodes | **1,107** in the level, 1,789 in the whole tree headless; 1,420 in the tree windowed after batching | 4,500 target; stop at 6,000 |
| Level build | **190 ms**, all of it, bake included | 2 s |
| Memory (static) | 132 MB headless, 158 MB windowed (video 273 MB) | 400 MB greybox |
| Host idle | process **0.88 ms** + physics **0.48 ms** (bank: 1.24 + 0.53 with its NPCs) | 4 ms |
| Draw calls: the bridge | **211** looking down at the hall; **543** looking north along it | 1,100 |
| Draw calls: the worst viewpoint found | **613**, from the street with the whole block in view. The atrium floor looking up: 505 | 1,100 |
| Frame, vsync off | 1.40–1.50 ms average, p99 1.52 ms at all four viewpoints (660–710 fps) | 60 fps |
| Frame, vsync on | 60 fps; the 1 % low is 59–60 over 12 s (the bank's T7 was 34–42) | no worse than the bank |

**Van to vault (the 135 m in the spec):**
- The shortest path is **114.8 m**: 25.5 s at a walk (4.5 m/s), walked by the capsule in 24.7 s. It goes through the security lobby, Stair B, the day gate and the vault stair.
- The spec's main route, through a teller gate, the cash office and its core door, is **123.9 m** and 27.5 s.
- Both are under the 135 m and about 30 s the spec plans for, by 8–15 %. Stage 1's acceptance (125–145 m) would fail on the shortest path. The rooms are where the spec puts them: the spec's estimate was long, not the build short. That is a design choice for stage 1 (below).
- The capsule's time is a little under path ÷ speed because it cuts each corner by 0.35 m.

**Reading it:**
- **The bake isn't the risk the spec feared.** One parse and 47 small bakes take 94 ms, as fast as one big bake, and the zones join with `border_size` (the bake box grown by it in x and z only: growing it in y reached the next storey's floor and joined rooms through walls).
- **Nodes and draw calls are well inside the budget.** The shell has about 550 boxes, with merged colliders (one `StaticBody3D` per storey) and batching per storey. Dressing and NPCs (stages 3–5) will raise both, so measure again then.
- **Not measured yet:**
  - 4 players on Hard (no NPCs yet: stage 3);
  - the network;
  - the Steam Deck;
  - the 12-swap leak soak.

## Phase 8 check (2026-11-29)

Casino windowed with the greybox ceiling: 59 fps, frame avg 16.95 ms, p95 21.9 ms, worst 32 ms (the first second). That's no measurable change from the 58 fps baseline.

## Phase 9 baseline (2026-11-29): `tools/bench.sh`

**Machine:**
- CPU: AMD Ryzen 7 3700X (Godot reports 8 threads).
- GPU: NVIDIA GeForce RTX 2060.
- Software: Windows 10, Godot 4.7.2 stable, Forward+.
- Window: 1280×720, vsync on, render scale 100%, graphics quality High (4× MSAA, 4096 shadow atlas).

**Method:** seed 0, Normal, no saboteur, 10 s after a 2 s warm-up. This is an **idle host**: one player, no clients, no alarm or chase. Headless runs park the player on the street; the windowed run stands in the bank hall, so the two aren't comparable.
- Headless frame times are a fixed step, so the probe prints "n/a" for them.
- Godot refreshes the process and physics monitors about once a second, so read the **averages**: the p95 and max values are coarse.

| Run | Process ms avg / p95 | Physics ms avg / p95 | Nodes | Memory |
|---|---|---|---|---|
| Bank, headless | 0.58 / 0.96 | 0.68 / 0.80 | 800 | 83 MB |
| Jewellers, headless | 0.55 / 1.15 | 0.72 / 0.89 | — | — |
| Casino, headless | 0.55 / 1.10 | 0.72 / 0.89 | — | — |
| Depot, headless | 0.51 / 1.03 | 0.62 / 0.70 | 813 | 92 MB |
| Training, headless | 0.55 / 1.41 | 0.41 / 0.57 | — | — |
| **Bank, windowed** | (vsync wait) | 0.88 / 1.20 | 800 | 111 MB RAM, 194 MB video, 251 draw calls |

**Windowed bank:** 59 fps average; frame p95 18.1 ms, p99 29.3 ms (a 1% low of 34 fps); worst 32.6 ms.

**Reading it:**
- **CPU:** the idle host's simulation (process plus physics averages) is 1.0–1.5 ms across the targets and runs. The host budget is 4 ms (`docs/qa/performance.md`). Nothing calls for pooling or lower update rates on these measurements. A loaded case (alarm, chases, 4 players) hasn't been measured yet.
- **The 1% low** is the one weak number. On a re-run with timestamps, 12 frames over 25 ms (27–35 ms, about two vblanks) came **spread through the whole run** (0.6 s, 0.9 s, 2.7 s … 9.0 s), not in a burst at the start.
  - So first-use shader compilation is unlikely: that would cluster early.
  - Something periodic occasionally pushes a frame over 16.7 ms, or this is vsync pacing.
  - Not resolved. Next steps: the Godot profiler on this scene, a run with vsync off, and a re-measure with art (#70).
- **Physics interpolation** (the camera stepping at 60 Hz on high-refresh screens; Phase 5) is **deferred, deliberately**. It's a project-wide switch that interacts with the networked interpolation (`NetInterp`) and every teleport (respawns, scenario moves). Enable it only with a dedicated test pass on a 144 Hz screen.

## Phase 9 stability

`level_soak` cycles the job board through every target three times: 12 level swaps, each one freeing one level and building the next.
- **Nodes:** 815 before and after, so nothing leaks.
- **Memory** after each of 4 cycles: 93.02, 93.12, 93.24 and 93.39 MB. That's about **0.12 MB per cycle (about 30 KB per level swap)**: under the 0.5 MB-per-cycle check, but not zero. A session with 100 swaps would add about 3 MB. It's small; I haven't investigated it (candidates: material caches, Label3D fonts).
- **Orphan nodes:** 0 before and after.
- **Other checks:**
  - `random_input`: 40 s of seeded random input, with no errors and no falling out of the world;
  - the session check: a client dropping mid-heist;
  - `test_profile.gd`: save corruption recovery.

**Not tested yet:**
- input device changes;
- window focus and resolution changes during play (only menus at 3 resolutions);
- sessions longer than a few minutes.

## Export check (Phase 9)

**What ran:** `godot --headless --export-pack "Windows" build/pcktest/HeistRoulette.pck`, which needs no export templates and produced 13.7 MB.
- **Contents:** no files from `tests/`, `tools/`, `.smoke/` or `.claude/`.
- **Dev scripts:** `scripts/dev/` ships, gated by `OS.is_debug_build()` (`test_release_safety.gd`).
- **Running it** with `--main-pack` hosted and started a heist with no script errors. Steam and Sentry report their native libraries missing and carry on: those libraries sit next to the `.exe` in a full export.

`tools/check_pack.sh` repeats this check on every CI run. It fails if the pack holds `tests/`, `tools/`, `.claude/`, `.smoke/`, GUT, `build/`, a `.env`, or secret-looking text.

## Release build check (2026-11-29)

The official 4.7.2 export templates were installed locally (`tools/install_export_templates.sh`, SHA512-verified against Godot's release) and `tools/export.sh` built all four presets in 40 s. Each folder holds the game, a 13.8 MB `.pck`, and the GodotSteam, Steam API, Sentry and crashpad libraries.

`tools/release_check.sh` plays the **exported binary**, not the editor:
- **Connect:** a host and a bot client connect and the client's movement reaches the host.
- **Scripted runs:** heist, stealth, tools, police assault and tutorial; the full game also runs tools on the jewelry store, every job (16/16) and loads the casino. Each must print its success line, with no script errors.
- **Demo:** it must refuse the casino and stay on the bank. It does: `Heist.set_level` refuses targets outside `Demo.LEVELS`, even from a dev flag.

| Build | Result |
|---|---|
| Windows, full game | **Passed**: every run, plus `--window` (also re-run after the K15 hold change) |
| Windows, demo | **Passed** |
| Linux, full game | **Passed** on CI (`release-check` workflow, Ubuntu, no secrets; PR #256) |
| Linux, demo | **Passed** on CI |

**Windowed release run** (bank, seed 0, RTX 2060): 59 fps, frame p95 18.1 ms, p99 29.2 ms (1% low 34), 302 draw calls, 255 MB video. This is the same as the editor build, so the 1% low isn't a debug-build cost.
- Memory reads `n/a (release build)`: Godot counts static memory in debug builds only. It used to print a misleading `0.0 MB`.
- The main menu shows the privacy notice first, then "Steam: off — Steam isn't running". The GodotSteam library loaded; only the Steam client was closed.

**Not verified:**
- Sentry sending from a release build: no DSN is baked in locally, by design.
- A Steam lobby from the release build: needs the Steam client and the real app id (K14).
- Signing.
- macOS (no preset).

## Graphics quality (Settings → Video)

| Preset | Sun shadows | Shadow atlas | MSAA |
|---|---|---|---|
| Low | off | 1024 | off |
| Medium | on | 2048 | 2× |
| High (default) | on | 4096 | 4× |

Low also turns the guards' flashlight shadows off. **The presets' cost hasn't been measured**, and High is the default until a minimum spec is set; with a min-spec machine, consider Medium.

Window mode, v-sync, render scale and the frame-rate cap were already there.

## Open questions

- No GPU timing, draw-call or VRAM figures yet: greybox only. Repeat once art lands (#70, #118).
- Not measured yet: 4 players on Hard, and the Steam Deck (#97).
- Per-frame string building in `game.gd _banner_text` and Label3D updates are cheap now. They should be watched once more HUD lines exist.

## Cartoon crew (#332), 2026-12-01

Bank, seed 0, windowed 1280x720 host with 3 headless clients standing in view at the van, `--perf=10`; `main` measured in a worktree on the same machine straight before.

| Build | Frame ms avg / p99 (fps, 1% low) | Draw calls | Nodes |
|---|---|---|---|
| `main` (mannequin crew) | 6.08 / 6.67 (164, 150) | 109 | 1959 |
| #332 (cartoon crew), two runs | 6.06-6.07 / 6.06-6.67 (165, 150-165) | 167 | 2009-2018 |

Frame time is the same (at the monitor's 165 Hz cap). Each cartoon body is ~19 small primitive meshes (about +20 draw calls each); merging them per body is an option if a full lobby on the Steam Deck needs it.

## Cartoon NPCs (#333), 2026-12-01

Bank, seed 0, windowed 1280x720, the host standing in the hall at (0, -1) with the hall's NPCs in view, `--perf=10`, two runs each, alternating; `main` (mannequin NPCs, after #332) in a worktree on the same machine.

| Build | Frame ms avg / p99 (fps, 1% low) | Draw calls | Nodes | Memory |
|---|---|---|---|---|
| `main` (mannequin NPCs) | 17.22-17.45 / 27.9-30.0 (57-58, 33-36) | 162 | 1936 | 167 MB |
| #333 (cartoon NPCs) | 17.33-17.42 / 28.2-28.8 (57-58, 35) | 162 | 2116 | 165 MB |

The same within noise (this run was capped at 60 Hz). About 15 more nodes per NPC; no skeletons or animation players any more.


## High Street atmosphere (#694), 2026-12-05

Windowed 1024x576 on the second monitor (60 Hz cap), host alone, seed 0, `--perf=12` after 6 s, standing at the hall (6, -6), the street front (-6, 17) and the café (-28, -4). No other art agent was running. "Before" is the same build with the atmosphere switched off (measured the same minute), after the walls (#684), signs (#690) and street pieces (#685, #686, #691) landed.

| Where | Before (High) | After, High | After, Medium | After, Low |
|---|---|---|---|---|
| Hall | 58 fps, 1% low 43 | 58, 1% low 48 | 58, 1% low 55 | 58, 1% low 38 |
| Street front | 54, 1% low 46 | 54, 1% low 46 | 54, 1% low 47 | 59, 1% low 40 |
| Café | 58, 1% low 58 | 58, 1% low 37 | 59, 1% low 47 | 59, 1% low 32 |

The atmosphere costs nothing measurable under the cap (frame time 17.25 to 17.29 ms in the hall, 18.39 to 18.57 ms on the street); video memory rises 11 MB on High (the fog volume). The 1% lows swing by run, as before. **The street front is at 54 fps with or without this pass**: 2838 draw calls there against 1948 in the hall. Low, which turns the sun's shadows off, draws 1471 and holds 59, so the cheapest fix is on the shadow side: stop the small street pieces (lamp standards, fascia bays, awning trim) casting sun shadows, or shorten the sun's shadow distance on this map. Not done here (the street's pieces belong to #685/#686/#691).

## High Street: a full crew and the clock (#624), 2026-12-05

**Host cost, 4 players.** Measured after the hall (#618) and the lighting (#620) were merged. The host plus 3 `--join --bot` clients walking, headless, `--perf=20` on the host, two runs each, alternating, same machine:

| Target | Process ms avg | Physics ms avg | Nodes | Memory |
|---|---|---|---|---|
| High Street (seed 0) | 3.19 / 3.17 | 4.15 / 4.50 | 2748 | 226.8 MB |
| Grand Bank (seed 0) | 5.10 / 5.78 | 4.32 / 4.43 | 6591 | 367.7 MB |

Windowed 1280x720 (`tools/bench.sh`'s window run, which now includes High Street; 60 Hz cap), three runs of High Street and two of the Grand Bank:

| Target | fps | 1% low | Draw calls | Nodes | Memory |
|---|---|---|---|---|---|
| High Street | 57-59 | 32-36 | 1644-1645 | 5058 | 290 MB |
| Grand Bank | 59 | 32-44 | 1607 | 8059 | 472 MB |

High Street costs the host less than the Grand Bank on every count. In the window it draws about the same number of calls (38 more) and holds the same frame rate. The 1% lows swing by run on both maps.

**Heist time.** `--dev-grand-run --level=high_street` (`HSDevCrewRun`), crew 3, every route on seeds 0, 1, 2 and 7.
- Steps are walked at the player's speed on the navmesh: crept on The Night Shift, and through the coal tunnel's hatch at a crouch.
- Tools are fetched from the van's rack, the trusted escort is walked, and the crew waits at the gate for the time lock's window.
- Then the crew carries the loot at carrying speed.
- Guards, civilians and cameras are parked, and the deposit-box lockpicks are shared, so these are **lower bounds**: a perfect crew that knows the route and never hides.
- Every route printed `off-mesh 0`: every walk followed a navmesh path.

| Route | Vault reached | Score line ($19,000) met | Grab-and-go (line + the walk home) | Greedy (everything) | Take |
|---|---|---|---|---|---|
| The Customer | 2:53-2:58 | 4:03-4:10 | 4:06-4:12 | 7:19-8:09 | $69,100-71,200 |
| The Night Shift | 7:19-11:14 | 8:30-12:25 | 8:33-12:27 | 11:45-16:24 | $69,100-71,200 |
| The Fire Drill | 3:44-3:45 | 4:32-4:34 | 4:36-4:37 | 8:08-8:41 | $69,600-71,700 |

Greedy takes about 1.3-2× as long as grab-and-go, so the choice between them is real. But the ideal crew finishes grab-and-go on The Customer and The Fire Drill in under 5 minutes. That's half the spec's 9-10-minute run and #621's 10-minute grab-and-go; only The Night Shift reaches it. Guards, staff, mistakes and talking will add time. The human playtest (#625) should measure how much before #621 retunes anything.

## High Street with the guards walking (#621), 2026-12-06

`--dev-grand-run --level=high_street`, crew 3, the guards on their rounds, on main after #826 (the café back) and #829 (routes in walking order).
- The crew walks as the Grand Bank's does: `DevCarefulCrew`, shared since #621, with cover, back-offs, coins and takedowns. A leg whose steps don't happen 600 times in a row (the body pushed back by a floor's edge or a wall) walks the navmesh's path instead, at most 2 replans deep, then the leg is skipped; the done line counts both. Waiting for or backing off from a guard doesn't count.
- Civilians and cameras are parked; the lockpicks are shared.
- Run with `--fixed-fps 60`, which makes each run deterministic per layout. Each route had its own process, seeds 0, 1, 2 and 7.
- High Street's own time-lock table (`HSLayers.TIME_LOCKS`): the one-window night opens at 5:30 for 2.5 minutes.
- All 12 routes completed with no alarm, no script errors, off-mesh 0, no leg replanned or skipped.

| Route | Vault reached | Score line met | Grab-and-go | Greedy | Hid (s each) | Takedowns | Close calls |
|---|---|---|---|---|---|---|---|
| The Customer | 2:23 | 4:25-4:57 | 4:30-5:07 | 9:30-12:00 | 91-204 | 3-4 | 0-1 |
| The Night Shift | 11:18-12:46 | 12:38-14:02 | 12:48-14:05 | 16:24-19:58 | 67-136 | 4-6 | 0 |
| The Fire Drill | 6:19-8:13 | 7:07-9:49 | 7:10-9:52 | 10:47-17:55 | 33-280 | 3-5 | 0-1 |

Grab-and-go averaged over the three routes: 8:18 (seed 0), 9:32 (1), 8:47 (2), 9:15 (7); 8:58 over all four. The owner's call (`docs/DECISIONS.md`, 2026-12-06): the spec's 9-10 minutes is that average, and the routes keep their own pace.

The time lock:
- Seed 7's outlier was the time lock's single window, not a guard. Before #829 the crew reached the gate by minute 3:36 and waited 148 s for the window at minute 6.
- #829 moved the Night Shift's gate after the digits and the breaker, so crews now arrive at about 6:20-7:15. A window at minute 4 (this PR's first trim) had shut by then.
- The window at 5:30-8:00 means seed 7 waits 0 s. Seeds 0-2 (the 4-minute schedule) wait 92-105 s for the window at minute 8.

Greedy takes 1.6-2.4× as long as grab-and-go on The Customer and 1.3-1.8× on the others.

Refactor check: the Grand Bank's `--dev-grand-run` (seed 0, `--fixed-fps 60`) prints the same lines before and after the careful walker moved into `DevCarefulCrew`: 12:45, $90,000, 10 takedowns, 3 close calls.

