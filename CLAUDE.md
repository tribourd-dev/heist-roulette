# CLAUDE.md

Heist Roulette is a first-person co-op heist game in **Godot 4.7.2 / GDScript**. Several people work on it in parallel, each with their own Claude on their own machine. GitHub is the only shared space. Design: `docs/DESIGN.md`. Production plan (milestones, disciplines, definition of done, how to find work): `docs/ROADMAP.md`. Each milestone has a `type:epic` issue listing its tasks; anything bigger than a few files starts as a `type:design` spec.

## Permanent rules (improvement project, 2026-11-29)

This is an existing, substantially built game: improve it, don't restart it.

1. **Preserve working systems.** Inspect before changing. Rewrite only with evidence that the replacement is better; keep a rollback path (`baseline-2026-11-29` tag; small PRs).
2. **Fun first:** enjoyment, originality, responsiveness and replayability beat feature count. Comedic caper; fictional abstractions, never real-world criminal procedure.
3. **Verified or it isn't done:** a test **and** a real run (`docs/TESTING.md`). Never claim a result you didn't observe, and say what a test couldn't cover.
4. **Every visual asset is built in Blender with the blender-skills pack, zero exceptions** (owner, 2026-12-04; replaces "ComfyUI, outside the repo"). Run `tools/setup_blender.sh` once per machine, start from the `blender-director` skill, export with `godot-export` to `assets/`, record it in `docs/ASSET_MANIFEST.md` (`docs/BLENDER_SETUP.md`). Placeholders are fine while a feature is built.
5. **Dependencies:** check the licence, maintenance, Godot 4.7.2 compatibility, install scripts and permissions first; pin versions; no paid services without approval (`docs/DEPENDENCIES.md`).
6. **Ask only** for irreversible decisions, external permissions, costs or a major change of creative direction. Otherwise work independently in reversible steps.

**Per feature:** inspect → weaknesses → design → measurable acceptance criteria → implement → tests → launch and observe → independent review (`.claude/agents/qa-reviewer.md`) → fix → retest → document → commit.

**End of every phase, report:** what changed, what was preserved, what was tested and the results, limitations, remaining problems, the commit, and the recommended next phase.

**Project memory** (read only what the task needs):

| Doc | What |
|---|---|
| `docs/GAME_DESIGN.md` → `docs/DESIGN.md` | Identity, pillars, loop → full design |
| `docs/ARCHITECTURE.md` | Engine, autoloads, scene tree, patterns, debt |
| `docs/ROADMAP.md`, `docs/audit/` | Milestones; the latest audit, feature inventory and backlog |
| `docs/PROGRESS.md`, `docs/DECISIONS.md` | What's done and verified; why we chose things |
| `docs/KNOWN_ISSUES.md`, `docs/PLAYTEST_REPORT.md`, `docs/QUALITY_SCORECARD.md` | Verified problems, observations, assessment with evidence |
| `docs/TESTING.md`, `docs/PERFORMANCE.md` | How to verify; baselines |
| `docs/DEPENDENCIES.md`, `docs/ASSET_MANIFEST.md` | What we depend on; what art and audio is needed |
| `.claude/README.md` | Specialist agents and skills; load only the relevant ones |

**Credit efficiency:** targeted searches, not whole-project reads; load skills only when relevant; use at most a few specialist agents per task; prefer `--log`/`--perf` telemetry over screenshots; batch related changes and tests; record results in the docs above instead of re-deriving them.

## Commands (bash; on Windows use Git Bash)

| Command | What it does |
|---|---|
| `tools/setup.sh` | First-time setup: installs Godot 4.7.2 outside the repo, writes `.godot-bin`, imports the project. Safe to re-run. |
| `tools/test.sh` | GUT unit tests (`tests/unit/`), headless, in parallel shards balanced by `tests/test_timings.tsv` (own port and user data dir each). `TEST_JOBS=N` sets the shards (default half the cores, at most 9); `TEST_JOBS=1` is one process. Checks the count of tests run; logs and per-file times in `.smoke/unit/`. |
| `tools/smoke_test.sh` | Headless host + bot client; checks they connect and sync. Logs go to `.smoke/`. |
| `tools/session_check.sh` | Headless session rules: a mid-heist joiner spectates (no body, no role); a client dropping mid-heist doesn't break the host; after Play again on a new layout a client's guards keep moving; a client's ping reaches the host and the other client; a client plays the skill beats under 150 ms lag; the host punches a client (stagger, knock-out, up again, seen on the client); the host and a client sprint into each other and both go down (#417); two clients vote at the Grand Bank's route board and see the host's lock within 0.5 s, and the prep pips agree on every peer. Logs go to `.smoke/session/`. |
| `tools/voice_check.sh` | Headless voice path over ENet with the test tone: host, player and a mid-heist spectator hear the right people (players never hear spectators). Logs go to `.smoke/voice/`. Not part of `check.sh`. |
| `tools/talk_check.sh [--llama]` | Talk to anyone (#383): host (`--dev-talk-host`) + `talk_lobby` client headless; conflicting stories, earshot, a group shout, a silent statue lift. Prints what each NPC perceived and chose, model requests per test, and host/client line hashes; non-zero on mismatch. Scripted brain unless `--llama`. Logs in `.smoke/talk/`. Not part of `check.sh`. |
| `tools/talk_lines.sh [--list\|--write]` | NPC voice lines (pre-recorded talk): how many of the clips in `docs/audio/npc-voice-lines.csv` are recorded (`assets/audio/shared/talk_*.ogg`) per voice; `--list` names the missing ones, `--write` regenerates the CSV from `scripts/talk/talk_lines.gd`. Warns only. |
| `tools/check_assets.sh` | Asset folders, names and Git LFS under `assets/` (see ROADMAP §4). Part of `check.sh`. |
| `tools/check_audio.sh` | Loudness of audio files vs the audio spec's targets (needs ffmpeg; warns only). |
| `python3 tools/i18n/extract.py` | Collect player-facing text into `locale/` (run after adding text; `--check` is part of `check.sh`). See `docs/localisation.md`. |
| `tools/export.sh` | Release builds of every preset (full game + demo, Windows + Linux) into `build/`. Needs `tools/install_export_templates.sh` once. CI: the `export` workflow (tags `v*` or `gh workflow run export.yml`). |
| `tools/release_check.sh [BUILD] [--window]` | Plays the **exported** game (after `tools/export.sh`): connect, every scripted dev run, the demo's bank-only lock; `--window` adds a screenshot and perf. Logs in `.smoke/release/`. CI: the `release-check` workflow (Linux). |
| `tools/playtest.sh [NAME…]` | Input-driven scenarios, headless and in parallel; JSON reports in `.smoke/reports/`. `check.sh` runs the quick four (new_game, movement, pause_settings, punch). |
| `tools/bench.sh [--no-window]` | Performance baseline: every target headless plus the bank windowed (avg/p95/p99, memory, draw calls, machine). Compare with `docs/PERFORMANCE.md`. |
| `tools/lint.sh` | GDScript lint (gdtoolkit 4.5.0, `gdlintrc`). `pip install gdtoolkit==4.5.0` once; skipped locally if missing, required on CI. |
| `tools/check.sh` | Asset check + localisation + lint + one Godot import + unit tests, then the smoke test, session check and quick playtests (side by side on 12+ cores; logs in `.smoke/check/`; `CHECK_SERIAL=1` for one after another). The session check runs its sections in 4 lanes on 8+ cores (`SESSION_LANES=1\|2\|4`). About 6 min on a 16-thread machine. **Must print `CHECK PASSED` before every PR.** CI runs the same thing. |

- **Git LFS** is required for `assets/` (`tools/setup.sh` sets it up). Without it, assets are pointer files and `test_assets.gd` fails with a hint.
- Godot binary: `source tools/lib.sh; godot_bin` (or set `GODOT=/path/to/godot`).
- **New git worktree?** Run `tools/setup.sh` in it first. `.godot-bin` and the `.godot/` import cache are per checkout. It finds the installed Godot (no download) and takes seconds.
- **Parallel checks:** each checkout's smoke test, session check, networked unit tests and playtests use their own ports (`check_port` in `tools/lib.sh`, derived from the checkout's path), so two worktrees can run `tools/check.sh` at once. `HR_PORT=N` pins the base port.
- **Never** use `godot --check-only` to verify scripts. It skips autoloads and falsely reports `Identifier not found: Network`. Use `tools/check.sh` or a headless run.

Dev flags go after `--`, e.g. `"$(godot_bin)" --headless --path . -- --host --log --quit-after=10`:

| Flag | Effect |
|---|---|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--port=N` | Use port N instead of 7777 |
| `--bot` | Your player walks forward in a circle by itself |
| `--crouch` | Your player starts crouched (stealth movement checks, screenshots) |
| `--log` | Print every player's position, the heist state and level, the guards' positions and a `[net]` traffic line (bytes sent/received a second, stale NPCs) once a second |
| `--start-at=X,Z` | Spawn your player at X,Z (`X,Y,Z`: on a floor at height Y, e.g. a roof or basement; `X,Y,Z,YAW`: facing YAW degrees, 0 = north, 90 = west; `X,Y,Z,YAW,PITCH`: looking up PITCH degrees, negative down) |
| `--dev-open=ID[,ID...]` | (host) Open these obstacles as the heist starts (e.g. `vault_floor`), for screenshots of a level's opened state |
| `--shot=PATH` | Save a screenshot after ~4 s (needs a window, not `--headless`) |
| `--shot-at=SECONDS` | Take the `--shot` screenshot after SECONDS instead of 4 |
| `--dev-heist-run` | (host) Teleport through a scripted successful heist and print the results (implies `--start-heist`) |
| `--start-heist` | (host) Skip staging: start the heist as soon as you're hosting |
| `--start-heist-in=SECONDS` | (host) Start the heist that long after hosting, so clients can join at staging first |
| `--restart-after=SECONDS` | (host) Press Play again on a fresh layout that long after hosting, and start the new heist 3 s later (checks clients follow a new layout) |
| `--dev-ping-after=SECONDS` | Once in a heist, ping the floor a few metres ahead after that long (headless ping check in `tools/session_check.sh`, #275) |
| `--challenge=ID` | This week's challenges include ID (`Challenges.LIST`), e.g. `--dev-heist-run --challenge=ghost_run` prints `[challenges] completed ghost_run` (#277) |
| `--dev-punch-after=SECONDS` | Once in a heist, mask up and punch the nearest player twice (headless punch check in `tools/session_check.sh` F, #332) |
| `--dev-beats-host` | (host) For the `skill_beats` scenario played by a joined client (#279): once the heist runs, guards stand still and every free civilian is held by a stand-in (`tools/session_check.sh` E) |
| `--talk-brain=scripted\|llama` | (host) Who decides what NPCs say when talked to (#383): `scripted` (default) keyword rules answering with the pre-recorded line table (`scripts/talk/talk_lines.gd`); `llama` is the old live-AI experiment, dev only: the local llama-server plus live Kokoro voices (needs `tools/fetch_local_ai.sh --live`). `auto` is accepted and means `scripted` |
| `--talk-lobby` | (host) The bank lobby set up for talking (#383): implies `--one-more-thing`, a plain night, guards walking the back offices, cameras off, the teller facing the hall, the old witness meter never full |
| `--dev-talk-host` | (host) The host's half of the `talk_lobby` scenario played by a joined client (implies `--talk-lobby`; `tools/talk_check.sh`) |
| `--dev-orders-host` | (host) The host's half of the `talk_orders` scenario (#383): spoken orders at gunpoint, played by a joined client that is handed the pistol (implies `--talk-lobby`; `tools/talk_check.sh`) |
| `--dev-restraint-run` | (host) Once 2 clients join, knock one out → the other ties them from the floor → the host picks them up (prints where the body sits: `ahead=… up=…`) → a wriggle while tied is ignored → they work the ropes loose (20 s) → they wriggle free; then the guard-grab run (clients: `--start-at=-2,2.5` / `-1,2.5`, plus `--log`) |
| `--dev-stealth-run` | (host) Scripted stealth run on the bank: laptop → panel, silent takedown of a guard, tie and drag him, bolt cutters → pay phone, lockpicks → a cash drawer → van (implies `--start-heist`). Ends `done: … alarm=false`, then a restart for the weapons: hold-up, taser, warning shot, taser on a chasing guard |
| `--dev-informant-run` | (host, plus any `--join` client with the flag) The Informant's loop by script on the bank (#519): the host is the informant with 2 bots (Rook, Ace). Heist 1: face time and two tools (the missions), a bot cuts the pay phone, the informant splices it and makes the call, the florist van parks (25 s, real time), the sting set up, the spark plug pulled, a drawer aboard, the van leaves → `winner=saboteur`; heist 2: the bots tie the informant and leave → `winner=crew`; heist 3: the alarm and SWAT → `winner=none`. Ends `[informant-run] done: 3/3`. A client stands by the host for the face time, boards the van and prints the florist van and the phone's "(spliced)" sign as it sees them. Pass `--level=bank --seed=0` |
| `--dev-tools-run` | (host) Scripted run: lockpicks → office door, laptop → panel, drill → vault, restart, then the teller opens the vault (implies `--start-heist`). With `--level=jewelry`: bolt cutters → gate, glass cutter → case, lockpicks, laptop, drill → safe, restart, the manager opens the safe, a smashed case |
| `--dev-assault-run` | (host) Scripted police assault in the bank: alarm, the timer forced out, the first wave from two entries, an escape from the van; restart, then an officer catches the player deep inside (implies `--start-heist`) |
| `--dev-job-run` | (host) Scripted run through every job of every target: sets each of the four jobs per level, does it (carry, frisk, cut, pull) and prints `[dev-job] done: 28/28 jobs completed` (implies `--start-heist`) |
| `--dev-route-run` | (host) Check every way in of the current target (#259): opens each approach's gates, sweeps a player capsule along its path and prints `[route] bank/roof ok` per approach, then `[dev-route] done: N/N ways in clear` (implies `--start-heist`; pick with `--level` and `--seed`). First it checks the pay phone (#519): `[phone] bank reachable (20 legs, 27 m)`, or `... once in by <way in>` for a phone inside a fence |
| `--dev-loose=N` | (host) Once the heist runs, throw N loot bags about from where the first player stands (#413); with `--log`, every peer prints each moved loose thing's place once a second (`[loose] NAME at (x, y, z)`); session check D3 compares them |
| `--dev-limp=N` | (host) Once the heist runs, knock out N NPCs, guards first, so their limp bodies can be watched and measured (#409). With `--log`, every peer prints each body's place once a second (`[limp] …`) |
| `--dev-carry` | (host, with `--dev-punch-after`) Then pick up the knocked-out player, walk 4 m and throw them (`tools/session_check.sh` D2, #411) |
| `--dev-knock-after=SECONDS` | (host) Once in a heist with another player, wait that long, then knock every other player down as a thrown chair would (`tools/session_check.sh` D4, #416) |
| `--dev-sprint-at=SECONDS` | Once in a heist with another player, wait that long, then sprint straight at the nearest other player for up to 4 s (every peer with the flag drives its own player): two players sprinting into each other both go down for 1.5 s (`tools/session_check.sh` D5, #417) |
| `--dev-walk-run` | (host) Grand Bank (stages 0-1): measures the target and prints it: build and navmesh bake times, regions, nodes and memory (`[walk] build: ...`); a guard's path between every pair of storeys (`[walk] path B2->roof ok 139.2 m`); the van-to-vault and roof-to-lower-lobby paths in metres and seconds at a walk, each also walked by a player-sized capsule; every way in's path, street to vault, in metres and seconds at a player's speeds (`[walk] way in roof (quiet, storey 3): ...`); then `[dev-walk] done: storeys joined 15/15, van->vault ... (in 115-145 m) ...`. Use with `--level=grand_bank` (other targets have no measuring points) |
| `--bean-bodies` | Draw players and NPCs with the old bean-shaped `ToonBody` shapes instead of the toon character kit (the default since #423, `docs/art/toon-kit.md`). Local to the machine that passes it; your saved look isn't shared. `--toon-kit` is still accepted and does nothing |
| `--customize[=TAB]` | Open the Character screen (build your crew member from the toon kit) as soon as the menu shows, on tab TAB if given (`body`, `head`, `eyes`, `mouth`, `extras`, `awards`). The other players see the look you saved |
| `--dev-award=ID` | Pretend your crew award at the next results was ID (`escape_artist`, `jailbird`, `loudest`, `butterfingers`, `muscle`, `pack_mule`, `helpful`, `ghost`), to unlock its kit item without earning it (#443; not in the tutorial) |
| `--dev-setpiece-run=ID` | (host) Grand Bank stage 4 (#354): plays one set piece by script with the real rules and prints `[setpiece-run] <id>: ...` lines, then `[setpiece-run] done: <id> ok`. IDs: `door`, `tubes`, `polisher`, `conveyor`, `vault`, `chandelier`, `roulette`, `clock`, `freezer`, `sign`, `gags`, `bell` (the trading floor's SELL! bell, #430); `all` plays every one and ends `[setpiece-run] done: 12/12 set pieces ok` (implies `--start-heist` and `--level=grand_bank`; no casing) |
| `--dev-grand-run[=CREW]` | (host) Grand Bank stage 6 (#356): a scripted full run of the Head Office at real walking, crawling, climbing and carrying speeds by a crew of CREW (default 3: the host plus bots; `=1` solo). Casing walk, tonight's cheapest way in (a planner over the layout's variants and night), every gate's hold, the time lock's window (or the master clock wound), the man-trap jammed, the vault door and its wheel, then trips with the loot until the score line is met and the bank has closed (solo: the solo line and a piece), and the van. The guards walk their rounds (#429): the crew masks up at its first gate, waits out of sight, backs off, throws a coin, stalks and ties a guard who keeps his post (dragging him out of sight), and after that slips past; the guards' eyes are the run's own (it counts close calls) so a clumsy bot doesn't end a measurement. Staff, customers and cameras parked; tools not fetched (a gate's hold stands for its answer). Prints `[grand-run] M:SS ...` steps and `[grand-run] done: crew 3, way in front, 13:40 heist time, take $..., line $25000, met=true ...`, then quits (implies `--level=grand_bank`; `--seed` picks the layout, default 0). With `--level=high_street` (#624): the High Street crew run instead: tonight's routes (or route `--dev-vault-route-run=R`) in turn, each step driven at walking speed on the navmesh (crept on The Night Shift, through the coal tunnel's hatch at a crouch, tools fetched from the van's rack, the trusted escort walked, the time lock's window waited out at the gate), then the crew's loot trips at carrying speed (vault cash, gold, every deposit box picked) until nothing is left; prints `[hs-run] done: seed S route R <id> crew N: vault at M:SS, line $L met at M:SS, grab-and-go M:SS, greedy M:SS take $T (trips K, alarm=false, off-mesh 0)`. The guards walk their rounds and the crew walks as the Grand Bank's does (`DevCarefulCrew`, #621: cover, back-offs, coins, takedowns; the done line adds hid, coins, takedowns, slipped past and close calls); civilians and cameras parked and the lockpicks shared. Off-mesh above 0 means a walk went straight and that route's times aren't real. Engine flag `--fixed-fps 60` (before `--`) makes it deterministic per layout and faster than real time; give each route its own process (`--dev-vault-route-run=R`) to measure in parallel |
| `--dev-vault-route-run[=ROUTE]` | (host, `--level=grand_bank` or `--level=high_street`) Vault routes (#468; High Street's three, #610, by `HSDevVaultRouteRun` with real interactions, walks between them teleported): plays each of tonight's three routes into the vault (or route 1-3) step by step: Play again on the same layout, lock the route on the van's board, start, then drive each step (walk into its room, take its key, pull its lever; an assisted gate, layer, bag or van otherwise) and wait for the route tracker. Prints `[vault-route] seed S route R step K <id> ok|FAIL|SKIP unbuilt <room>` and `[dev-vault-route] done: N/3 routes completable` (a route counts when every built step passes). Implies `--start-heist` |
| `--dev-manual[=N]` | (host) Heisting for Dummies as a book (#571): Play again on the same layout, lock route 1, start, mark the first N steps done (default 2), take the manual off the rack and read it. Turns the pages at 4, 8 and 12 s (title, last spread, back to the current step) and prints `[manual] spread=S step=C overflow=O photos=P` every 2 s. Use with `--shot`/`--shot-at` to look at a spread. Implies `--start-heist` and `--level=grand_bank` unless a `--level` is given (`high_street` works too, #609) |
| `--dev-route-vote=N` | (host and joined clients, `--level=grand_bank`) The route board with real peers (#580): each peer votes for card N at the van; once everyone has voted the host locks its own card; every peer prints what it sees with wall-clock ms (`[route-vote] <id> sees votes <n> chosen <c> at <ms>`), and once the heist runs the host takes the day-gate key and every peer prints its prep pips (`tools/session_check.sh` H) |
| `--one-more-thing` | (host) The Founder's Statue encounter at once: the bank on layout 0 with no saboteur, started immediately with the score line's worth of loot already in the van, and everyone (late joiners too) spawned in the hall by the statue. Play again restarts by itself. `--seed` and `--saboteur` still apply |
| `--dev-statue-run` | (host and one `--join` client, both with the flag) Scripted Founder's Statue run with real input on both machines: client carries (clang at the door, host steadies, sideways through, drop), host carries (clang, client steadies, clang, crash), client secures it, the van leaves. Prints `[statue-run] …` on both to compare, ending `[statue-run] done` on the host (implies `--one-more-thing`) |
| `--dev-cart-run` | (host and one `--join` client, both with the flag) The two-person gold cart with real input on both machines (#339): the host pushes it alone (the crawl), the client grabs the other side (the pair's pace), the client steers away (a lurch), the host takes it to the van. Both print `[cart-run] cart at (x, z) ...` every second to compare; ends `[cart-run] done: secured=true` on the host. The host starts the heist once the client has joined |
| `--dev-ride-run` | (host, plus any `--join` client with the flag) Scripted ride to the job (#400): the crew rides in the moving van, the host picks the job at the board (another target first, the Head Office on the launch board, then the bank), holds the radio, the van brakes and arrives; then Play again puts everyone back on the ride. Each peer prints `[ride-run] ...` per step; the host ends `[ride-run] done: ok=true` |
| `--scenario=NAME` | Play an input-driven end-to-end scenario (real key, mouse and menu-click events; `--scenario=list` lists them) and quit with 0 (pass) or 1 (fail). Debug builds only. See `docs/TESTING.md` |
| `--report=PATH` | Where `--scenario` writes its JSON report (default `user://reports/NAME.json`) |
| `--debug-overlay` | Start with the F3 developer overlay on: frame times, memory, NPC states (stuck flags), heist state, seed, recent errors. Debug builds only |
| `--perf=SECONDS` | Sample frame, process and physics times for that long and print average / p95 / worst (see `docs/qa/performance.md`) |
| `--perf-after=SECONDS` | With `--perf`: start sampling that long after launch instead of the probe's 2 s warm-up (past the ride's brake, where the target builds in one long frame; #581) |
| `--tutorial` | Host the solo tutorial: the practice warehouse with 3 bots (Rook, Ace, Mouse) |
| `--dev-tutorial-run` | Play both tutorial parts headless and print each step (implies `--tutorial`) |
| `--tutorial-part=N` | Start the tutorial at part N: `3` = Advanced training (masks, tapes, takedowns; #232), `4` = Field training (planning, punches, phones, the knot, weapons, the negotiator, the police; #280). Implies `--tutorial`; with `--dev-tutorial-run` it plays that part |
| `--seed=N` | (host) Layout seed: `0` = the original layout, odd = mirrored; otherwise random each heist |
| `--night=ID\|none` | (host) Force tonight's bank night (`delivery`, `power_cut`, `party`, `fire_drill`) whatever the seed, or `none` for a plain night (`scripts/gameplay/bank_nights.gd`) |
| `--lemon=ID\|none` | (host) Force tonight's lemon tool (`lockpicks`, `laptop`, `bolt_cutters`, `drill`; `scripts/gameplay/lemon_tools.gd`) whatever the seed, or `none` (#336) |
| `--difficulty=ID` | (host) Start on a tier: `easy`, `normal` or `hard` |
| `--profile=NAME` | Use a separate save, `user://profile_NAME.json` (two windows on one machine, or dev runs) |
| `--level=ID` | (host) Start on target ID: `bank`, `jewelry`, `casino`, `depot`, `chemical`, `museum`, `mansion`, or `training` (the tutorial's practice warehouse); and `grand_bank`, the Head Office (the Grand Bank: the launch board's headline; `bank` is the Branch Office) (see `scripts/levels/levels.gd`) |
| `--saboteur=PEER\|none` | (host) Force who the saboteur is, e.g. `1` = the host, `none` = no saboteur |
| `--dev-lineup-vote=PEER\|none` | This machine votes in the Lineup (#376) for PEER, or "no saboteur", a second after it opens (headless multi-instance checks) |
| `--dev-end-heist-after=SECONDS` | (host) The van leaves that long after a heist starts, for quick multi-instance checks of what follows (#376: `--host --start-heist-in=8 --dev-end-heist-after=6` plus two `--join` clients) |
| `--steam` | (with `--host`) Host online: create a friends-only Steam lobby (prints `[steam] lobby=<id>`) |
| `--join-lobby=ID` | Join a Steam lobby by id (use the id the host printed) |
| `--net-delay=MS` | Pretend every received movement update arrives MS ms late, to try the interpolation under lag |
| `--open-mic` | Voice chat is always on (no push-to-talk), whatever the setting says |
| `--voice-test` | Voice chat sends a quiet test tone instead of your microphone, on any transport (LAN too), so the voice path can be checked without Steam (implies open mic; debug builds only). `tools/voice_check.sh` uses it |
| `--dev-stt-file=PATH` | Once in the heist, feed a 16-bit PCM WAV through the push-to-talk path (resample to 16 kHz, whisper.cpp from `local_ai/`) and say the transcript to everyone nearby; prints `[stt] ms=… text="…"` (#383). Needs `tools/fetch_local_ai.sh` (whisper only). Works in exported builds |
| `--dev-talk-voices` | (host) Once the heist runs, two NPCs in different rooms (concierge + janitor, else the Teller and the Barista) speak a new test line every 6 s through TalkNet, so NPC voices can be measured: `[voice] … first_audio_ms=…` on every peer, plus `--perf` (#383). Works in exported builds |
| `--voice-shout` | Like `--voice-test`, but the test tone is a shout: the host's ShoutNoise makes a noise each time (`[shout] 1 shouted (N guard(s) within 5 m)`), so shouting drawing guards can be checked without a microphone (#340; debug builds only) |
| `--telemetry` | Start crash reporting / stats in a dev build, using the `SENTRY_DSN` environment variable (see `docs/privacy.md`) |
| `--crash-test` | With `--telemetry`: send one test error to Sentry at start-up and print its id |
| `--native-crash-test` | With `--telemetry`: crash the engine 2 s after start-up, to check native crash reports and their debug symbols in Sentry |
| `--demo` | Behave like the Next Fest demo build: the small bank (the Branch Office) only, plus the tutorial; wishlist button on the results screen |
| `--all-levels` | Put every target on the job board. The launch board offers the two banks, the Head Office first (`Levels.LAUNCH`); the others are post-launch but still load with `--level` |
| `--quit-after=SECONDS` | Leave and quit cleanly after that long |

New dev flags go in `Network.parse_dev_args()` (with a test in `tests/unit/test_network.gd`) and in this table and the README's.

## Workflow

1. Pick an **unassigned** issue (`gh issue list --search "no:assignee"`). Claim it: `gh issue edit N --add-assignee @me`, plus a one-line comment on your plan.
2. Branch from fresh `main`: `git switch main && git pull && git switch -c N-short-slug`.
3. Small, focused commits. Add or extend GUT tests for logic you add.
4. `tools/check.sh` → `CHECK PASSED`. Push, then `gh pr create` with `Closes #N` in the body (the PR template has the sections).
5. **Merge it yourself**, but only when **both** hold:
   - `gh pr checks` is all green, **and**
   - the branch is up to date with `main`. If `main` moved, `git pull --rebase origin main`, re-run `tools/check.sh`, then `git push --force-with-lease` (your own branch only; a rebased branch needs it) and wait for CI again. Two PRs that pass separately can still break `main` together.

   Then: `gh pr merge --squash --delete-branch`.

Branch protection can't be enforced on this private repo, so these rules are on you:
- Never merge a red or pending PR.
- Never push to `main` directly, never force-push `main`.
- **If `main` goes red, fixing it comes before any other work.** The author of the breaking merge reverts it via a PR (`git revert <sha>`). If you notice it and it's not yours, comment on the merged PR.

## Avoiding collisions

- Don't work on an issue assigned to someone else. If you need to, comment and ask.
- Stay inside your issue's scope. If you must touch files outside it, say so in the PR description.
- Put new features in **their own scene/script**. Don't grow `scenes/main.tscn` or `scripts/gameplay/game.gd`; instance or hook into them minimally.
- Always commit `.uid` files together with the resource they belong to.
- `.tscn` merge conflicts: prefer redoing your change in the editor on top of `main` over hand-merging the text.

## Conventions

- Tabs. Typed GDScript (`var x: int`, `-> void`). `##` doc comment at the top of every script saying what it is for.
- Game state (loot, alarms, objectives) is **host-authoritative**. Each player's own movement is owned by that player's peer (see `player.gd`).
- UI is built in code inside small scenes (see `scripts/ui/*.gd`).
- Player-facing text is translatable: `tr()` / `I18n.t()`; host-synced text uses `I18n.pack()` + `I18n.show()` (`docs/localisation.md`).
- Networking goes through the `Network` autoload. Gameplay code doesn't touch transport details.

## Layout

```
scenes/main.tscn      root scene (instances level + UI)
scenes/levels/        level scenes (bank.tscn, test_room.tscn)
scenes/ui/            HUD, pause menu, results screen
scripts/autoload/     Network singleton
scripts/gameplay/     game.gd (session/spawn), player, guards, cameras, loot, heist rules
scripts/ui/           menu, HUD, pause menu
tests/unit/           GUT tests (test_*.gd, extends GutTest)
tools/                setup/test/smoke/check scripts
addons/gut/           GUT 9.7.1 (vendored, don't edit)
```
