# Testing

> How we know the game works. The rule: **a feature is verified only by a test plus a real run** (headless or windowed). Compiling isn't verification. Capability report: `docs/qa/phase3-capabilities.md`.

## The gate: `tools/check.sh`

It must print `CHECK PASSED` before every PR. CI runs the same script. In order:

| Step | Script | What it proves |
|---|---|---|
| Assets | `tools/check_assets.sh` | Folder layout, names, Git LFS under `assets/` |
| Lint | `tools/lint.sh` | gdtoolkit 4.5.0: parse errors, naming, suspicious code |
| Localisation | `python3 tools/i18n/extract.py --check` | Player-facing text is translatable, and `locale/` is current |
| Unit tests | `tools/test.sh` | GUT, `tests/unit/` (201 files, 2,463 tests), headless, in parallel shards (below) |
| Smoke | `tools/smoke_test.sh` | A headless host and a bot client connect and sync (logs in `.smoke/`) |
| Session | `tools/session_check.sh` | A mid-heist joiner spectates; a client dropping doesn't break the host; after Play again on a new layout, a client's guards keep moving; a client's ping reaches everyone; a client plays the skill beats (`skill_beats`) against a `--dev-beats-host` host under 150 ms lag, ending with a cut pay phone spliced through the wires puzzle (#628); the host punches a client under 150 ms lag (stagger, knock-out, up again, all seen on the client; F); the host knocks a client out, carries them 4 m and throws them (`--dev-carry`): both machines log the body's last place within 0.5 m, the client wakes where it landed, no MoveGuard violation (D2, #411); the host throws three bags (`--dev-loose=3`) and the host and a client log where each lies within 0.3 m (D3, #413); the host knocks a client down as a thrown chair would (`--dev-knock-after`): the body in the same place on both, the client up where it lay and not knocked out, no MoveGuard violation (D4, #416); two players sprint into each other and both go down, the client up where it lay (D5, #417) | |
| Playtest (quick) | `tools/playtest.sh new_game movement pause_settings punch` | The menu, movement speeds, the pause menu and a punch on a customer and a guard (#446) through real input |

Voice (not in `check.sh`): `tools/voice_check.sh` runs host, player and a mid-heist spectator over ENet with `--voice-test` (a test tone instead of the microphone) and checks who hears whom, 3D playback and the latency log. It can't judge Steam Voice itself: real latency and clarity need two machines on Steam (protocol below).

Run one test file: `"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_x.gd -gexit`. It reads `.gutconfig.json`, whose pre-run hook (`tests/timing_hook.gd`) makes navigation synchronous (`tests/nav_sync.gd`, #542): a map answers with exactly the levels in the tree a physics step after a build, never a freed one. A run with `-gconfig=` needs `-gpre_run_script=res://tests/timing_hook.gd` (as `tools/test.sh` passes). The editor's GUT panel reads `.gut_editor_config.json` instead: set its pre-run hook to the same script there, or `test_nav_sync.gd` fails. **Rule:** after building or freeing a level, wait a physics frame or two (`await wait_physics_frames(2)`, or `NavSettle.settle`) before asking the map anything: in the frame of a build it still answers with what was there before.

### Unit-test shards (#437)

`tools/test.sh` imports once, then splits the test files into `TEST_JOBS` shards (default half the cores, at most 9; CI sets 4) and runs each in its own headless Godot:

**How `tools/check.sh` stays quick (2026-12-04: ~13.7 min → ~6 min on 16 threads).** It imports once (then sets `HR_IMPORTED=1`, which only it may set, so its stages skip their own ~10 s import). The asset check batches its Git LFS check into one `git cat-file`; lint runs `gdlint` in parallel chunks. The session check runs its sections in lanes, each lane with its own port (`check_port 1..4`) and its own user data (`.smoke/session/data_laneN`): 4 lanes on 8+ cores, one below (CI), `SESSION_LANES` to pick; every section must end with a `DONE` line or it fails. On 12+ cores the smoke test, session check and quick playtests run side by side (logs in `.smoke/check/`), else one after another (`CHECK_SERIAL=1` forces that). After adding or slowing tests, rebalance the shards with `TEST_TIMINGS_UPDATE=1 tools/test.sh`.

- **Balanced by measured time**: `tests/test_timings.tsv` lists each file's seconds (a GUT pre-run hook, `tests/timing_hook.gd`, records them). A file not in the table is estimated from its size. Each file goes, longest first, to the least-loaded shard. Refresh the table after big test changes: `TEST_TIMINGS_UPDATE=1 tools/test.sh` (times from a parallel run are a little inflated, which is fine for balancing).
- **Isolated**: each shard has its own `HR_TEST_PORT` (`check_port` +4..+9: clear of the smoke test's +0, the session check's +1..+3 and the playtests' +10 up, and of other worktrees) and its own user data dir (`APPDATA` on Windows, `XDG_DATA_HOME` on Linux), so `user://` saves can't collide. A file always runs whole in one shard, so `before_all` and file-level state work as before.
- **Checked**: it fails if any shard fails, a script doesn't parse (`Parse Error`, `Ignoring script`, `Nothing was run`), a shard runs no tests, or the total run isn't the number of top-level `func test_` in `tests/unit/` (a file silently dropped). Failing shards' logs are printed; every shard's log, the plan and the per-file times are in `.smoke/unit/`.
- `TEST_JOBS=1` is the old single process (port `check_port` +2, the normal user dir, output streamed).

A test that passes alone but fails sharded is an isolation bug (shared files, ports, a global): fix it, don't skip it.

## Input-driven scenarios (Phase 3): the real game through real controls

`tools/playtest.sh [NAME…]` runs them headless in parallel (own port and profile each) and writes `.smoke/reports/NAME.json` and `.log`. One run: `"$G" --headless --path . -- --scenario=NAME --report=PATH`. Add `--debug-overlay` and drop `--headless` to watch it.

**How input is driven.** Keys and buttons are `InputEventAction` through `Input.parse_input_event`. Mouse look is `InputEventMouseMotion` and menu clicks are `InputEventMouseButton`, pushed into the viewport (`Viewport.push_input`): headless has no window to route mouse events. While a headless scenario plays, `Network.dev_virtual_capture` stands in for the captured mouse. Nothing sets objectives directly. Scenarios read game state to *observe* (positions, whether a guard can see a point), as a player watches the screen.

| Scenario | Covers | Status (2026-11-29) |
|---|---|---|
| `new_game` | Training offer if shown → **Host game** click → spawned at the van in staging | Pass |
| `movement` | W/Shift/C/Space: walk 4.5, sprint 7.1, crouch 2.2 m/s; jump 0.95 m; lands | Pass |
| `pause_settings` | Esc pauses → **Settings** click → Esc closes it → Esc resumes → moving works | Pass |
| `tutorial_then_heist` | Main menu → Tutorial (the warehouse) → Esc → Leave game → Host game | The bank, the job board opens, no forced saboteur left over (#406) |
| `bank_stealth` | Hold E at the van → mask key → lockpicks → wait for the hall guard → pick the office door with no alarm → G drops | 5/5 layouts quiet through the door and back out (#848: Customer1 strolls to the hall's far desk and back, north-south, away from the front strip; 3/5 at #843, when his loop just inside the door faced the crossing). Waits until no guard, customer or lobby post can see the way. Records K11 when the run gets that far |
| `jewelry_heist` | Job board (hold E) → start → mask → bolt cutters on the gate → smash the case by the back door → jewels to the van (cash secured) → leave → **Play again** | Pass. The escape under pursuit is recorded, not asserted (K10) |
| `loud_fail` | Break the office door without lockpicks → alarm → a guard **grabs** you (never cuffed without a grab) → real Jump taps wriggle free → grabbed again and cuffed → the heist fails → **Play again** → staging | Pass |
| `guard_catch` | Bank, alarm, one guard: he grabs you (NABBED prompt, cuffs closing, no instant cuffs) → Space taps wriggle free, he's dizzy → he grabs again (more taps) → nobody helps, the cuffs click → solo, the heist is lost. Windowed: `guard_catch_nabbed.png`, `guard_catch_wriggled.png` | Pass |
| `level_soak` | The job board through every target three times (12 level swaps): nodes return to the same count, and memory plateaus after the first cycle | Pass |
| `random_input` | 40 s of seeded random actions and mouse look in a live heist: no errors, finite position, never below the floor, valid state | Pass |
| `heist_start_hud` | Bank heist start (#278): the role card waits, then a shot collapses it into the objective corner; E (used at the van) leaves the status line; 4 text blocks at 10 s; Tab hides the corner and showing it recalls the card | Pass (headless and windowed) |
| `skill_beats` | Bank (#279), guards still: the laptop's password at the panel (#630), tonight's tape off the shelf (#634), then two held customers tied: a knot tied over, under, through by mouse flicks (#635), a knot slipped by wrong arrow keys (a yelp; the tie still finishes); then the cut pay phone spliced through the wires puzzle with a spark first (#628; a client waits for the `--dev-beats-host` host to cut it) | Pass (headless, windowed, and as a client under `--net-delay=150` in `session_check.sh` E, which also checks the host logged `[heist] phone spliced`) |
| `puzzle_jammer` | Bank, guards and civilians still, cameras off (#636): the jammer from the van rack, a camera with open floor 5 m in front; the prompt is a press; E opens the jammer's screen; both knobs dragged onto the camera's wave and held: jammed, the screen closed. Charged again (set-up): left alone 4 s: the whine (a 3 m noise), 15 s more recharge, the screen closed, the camera not jammed, the prompt "recharging". Charged again: Easier timing, opened with the pad's X, the D-pad for speed and the stick held for height: jammed | Pass (headless and windowed) |
| `puzzle_rock` | Depot, guards and staff still, cameras off (#637): the drill from the van rack at a truck whose drill has jammed (set-up: at its jam); the prompt is a press; E opens the jam; a flick across clanks (a 6 m noise, nothing loosened); three steady drags side to side free it, the drilling resumes, the panel closes. Jammed again: Easier timing, opened with the pad's X, two swings with the stick, no clank | Pass (headless and windowed) |
| `puzzle_tapes` | Bank, guards and civilians still (#634): the prompt is a press; E at the tape recorder opens the shelf of 8; a wrong tape plays its clip (no noise, no alarm, still recording, the panel locked a moment) and is crossed off, kept over Esc and E; tonight's tape, read off the display, stops the recording. Again with Easier timing (5 tapes) by the pad: the stick and A | |
| `puzzle_phone` | Jewellers, guards, staff and cameras still (#633): the prompt is a press; E with the bolt cutters at the pay phone opens the tangle; a wrong snip rings the phone (the host's 8 m noise, no alarm, still working) and that wire stays gone over Esc and E; the right snip cuts the line. Ripped out: E opens the rewire, 6 wires dragged in, the handset let go short clatters (3 m), then hung on its cradle: taped together with the rewire's clunk. Cut again with the pad (a fresh tangle after the repair): the stick and A | |
| `puzzle_pump` | Jewellers, guards, staff and cameras still (#632): the prompt is a press; E with the bolt cutters opens the pump at the back gate; one snap shut squeaks (the host's 6 m noise, no alarm, the gate still chained, no bite); one steady squeeze bites; Esc and E again within 10 s keep the bite; three more steady squeezes cut the chain quietly; the cellar hatch's padlock by pad events (the right trigger pulled smoothly four times). `jewelry_heist` and the utility way in pump their gates too | |
| `puzzle_circle` | Jewellers, guards, staff and cameras still (#631): the prompt is a press; E with the glass cutter opens the circle; the wheel dragged off the line fills the meter until it cracks (the host's 8 m noise, no alarm, the case still shut, the cut lost); half traced, Esc, E again within 10 s keeps the half; round the rest and a click on the suction cup open the case quietly; the next case by pad events (left stick round, right trigger down, A pops) | |
| `puzzle_password` | Bank, guards still (#630): a sticky note within 3 m of the security panel at head height shows tonight's password; the prompt is a press; E with the laptop opens the password puzzle; a wrong guess first (beeps on the host, no noise, no alarm), then the rest worked out from the marks (at most 4 guesses in all): cameras off and the panel closes as solved; back on by typing the note's password in one guess (about 1.5 s, the minimum); off again with pad events (stick and A). `skill_beats` and `lemon_tools` hack the panel through it too | |
| `puzzle_pins` | Bank, guards still (#629): lockpicks at the office door; the prompt is a press; E opens the pins puzzle; a loose pin goes nowhere; the binding pin set at its height; the next pushed too far: *boing* (the host's `pin_boing`, no noise, no alarm) and the set pin pops out; set again, Esc keeps it; E reopens, the rest pushed home: the door opens. Shut again and picked with pad events (stick and right trigger). `bank_stealth` and `lemon_tools` now pick through the pins too (the lemon snaps on the third boing) | |
| `puzzle_wires` | Bank, guards still (#628): the pay phone's line cut; E opens the wires puzzle within two physics steps, the mouse freed, the panel at most 45 % of the screen wide; a wrong drag sparks (3 m noise, no alarm) and springs back; one wire in, Esc closes it (not the pause menu) and keeps it; E reopens, the rest dragged in: spliced. Cut again and solved with pad events (stick and A); then W closes it. Windowed, it notes the process time a frame with the panel closed and open | Pass (headless and windowed) |
| `hot_drill` | Bank, guards still (tools with personality): E held with the drill on the vault door: the heat meter on the gauge, the drill's loop, easing off cools it and keeps the progress; held through the red the view shakes and the drill jumps out of the hands; then the manager's safe by ear: E held with the mouse still turns nothing (the dial's panel up, by hand), dragging right turns the dial and not the view; then three tumblers, each turned its own way by mouse motion and caught in the gold. The drill's settle check passes 10 runs in 10 since #866 (a box rocking on an edge now counts as at rest) | Pass (headless and windowed; since #866 the drill's settle passes 10 in 10) |
| `knock_downs` | Bank (#416), the hall guard live: a cafe chair picked up (E) and thrown (Q) at his back from 3 m: he's limp but not out (down_left 0), the noise is 8 m, he's up after 2.4 s and goes to look where it came from; then a customer punched out, carried (T) and thrown at a second customer: knocked down (not just tumbling), then up | Pass (headless) |
| `body_motion` | Bank (the jiggle, 2026-12-03), guards and cameras held for the crew part: a stand-in crew member moved like a remote copy (snapshots at the 30/s send rate) walks up the staff stairs and sprints down (no landing, squash < 1 %), jumps (one landing, squash 5-20 %), walks and stops three times (<= 6 %); then the guards let go and 11 guards and civilians watched from the hall for 12 s (<= 6 %), the bank still quiet. Squash = the spring's depth (the torso this far below its eased height). Measured before the fix (as the torso's height below its pose's, 129-157 fps): stairs 48-53 %, landing 51 %, stops 22-25 %, NPCs 20-21 % | Pass (headless 145 fps; windowed 125 fps, also `--bean-bodies`): stairs 0.1 %, landing 10 %, stops 3.7 %, NPCs 3.6 % |
| `limp_throw` | Bank, guards still (#410): LMB knocks a customer out; hold T on her body (held in front since #859, hands full); walk 3 m with W; Q at the hall guard 3 m off: she lands 2.2 m from the thrower (measured from the thrower since #875: she's held 0.65 m ahead), he's bonked (dizzy) but not out; she gets up 0.1 m from where she landed | Pass (headless) |
| `limp_guard` | Bank, guards still but the hall guard (#409): LMB knocks him out and a limp body lies where he fell; walking into it with W shoves it (4.4 m), LMB on the body sends it 1.5 m (he stays out); his knock-out cut short, he gets up 0.1 m from where it lay and walks again. Two machines: `--host --dev-limp=3 --log` plus a `--join` client: every `[limp] … body at` line matches to the centimetre at rest | Pass (headless; host + client) |
| `bonk` | Bank, guards still (#335): a tool thrown with Q staggers the hall guard (about a second, not out); the bin knocked over, picked up with E and thrown at a customer knocks her over, then she gets up | Pass (headless) |
| `loose_things` | Bank, guards still (#413-#415): Q throws the drill down the hall (it tumbles and lies 4.9 m off on its side); hold E picks it up where it lies; a vault bag thrown up the grand stair comes to rest reachable; walking into a cafe chair shoves it over; it picks up and a throw floors a customer | Pass (headless, 2026-12-03) |
| `ping` | Bank (#275): stand 5 m from a guard, press the ping key at him → a guard ping; turn round → an edge arrow; the ping fades within 8 s | Pass (windowed, also at UI scale 1.5 + colour-blind) |

**Report fields:** `scenario`, `kind` (`end_to_end_input`), `status` (pass, fail or unverified), `game_version`, `commit`, `godot`, `seed`, `level`, `duration_s`, `checks` (expected, actual, pass), `inputs` (every action, mouse move and click, timed), `events` (every `heist_event`), `errors` (engine and script errors caught by a `Logger`), `notes`, `performance` (frames, avg, p95, worst ms) and `screenshots` (windowed runs).

**Softlock and stuck detection:** every scenario has a time limit. If it hasn't finished, the check `finished within N s` fails and the report keeps the last heist events. The F3 overlay flags any NPC that should be walking but hasn't moved 0.25 m in 3 s.

## Benchmarks and release safety

- `tools/bench.sh` runs every target headless, plus the bank in a window. It prints average, p95 and p99 (1% low) frame times, process and physics times, memory, video memory, draw calls and the machine. `docs/PERFORMANCE.md` has the baseline.
- `npc_life` (`tools/playtest.sh npc_life`, layout 12): casing unmasked in the bank, every NPC has a rigged body (windowed), hold E to chat up a customer and the hall guard (speech bubbles, he stops), then two NPCs chat by themselves. `tools/npc_contact_sheet.gd` renders animation clips side by side.
- Cartoon NPCs (#333): `tools/toon_npc_sheet.gd` renders every role and every NPC pose, labelled (windowed). The `temperament_tells` and `npc_life` scenarios run on the cartoon bodies.
- `achievements` (`tools/playtest.sh achievements`): the main menu shows this week's three challenges; the Achievements button opens the list (every achievement, locked or unlocked, progress for the counted ones, the challenges); Back closes it (#277). Shots `achievements_menu`, `achievements_screen`. `--dev-heist-run --challenge=ghost_run --profile=NAME` completes a challenge and prints `[challenges] completed ghost_run`; the results screen's UNLOCKED block lists it.
- `slip_trip` (`tools/playtest.sh slip_trip`): the bank basement with real Shift+W input: sprint over the mop bucket's puddle with the lockpicks and slip (a ragdoll: flat for 1.5 s, "Slipped!", the lockpicks within 1.5 m, up again where the body lay); a full sprint back across its middle under 3 s later doesn't trip; walking over it both ways doesn't; the next sprint does; the bucket stays standing (#337). Shots `spill`, `tripped`.
- `lemon_tools` (`tools/playtest.sh lemon_tools`): the bank with real input: the lemon laptop's sticker, its blue screen at the panel, LMB smacks it back and the hack finishes; then the lemon lockpicks snap on the third missed pin at the office door and a spare set is back on the van rack 30 s later (#336). Shot `bluescreen`.
- The gold cart (#339), two instances: `"$(godot_bin)" --headless --path . -- --host --dev-cart-run --port=N --quit-after=45` and a `--join --dev-cart-run --port=N` client. Compare the `[cart-run] cart at (x, z)` lines of both logs (the same within a tenth of a metre), and the host's `alone`, `together`, `lurched` and `done: secured=true` lines.
- `slapstick` (`tools/playtest.sh slapstick`): the bank, the host forced to be the saboteur with a stand-in bot as crew: hold T on the drill at the rack (it's the lemon now, the sticker stays on the laptop, nothing announced), hold T on a bag to rig it (when tonight's missions include the tracker, #514, the first hold slips the tracker in and a second one rigs it; #876), pick it up, throw it: confetti, and it lands a short way off (#341). Shot `confetti`.
- `lineup` (`tools/playtest.sh lineup`): the host and two stand-in bots, a bot the saboteur; the heist ends, the Lineup opens before the reveal, a real click on the saboteur's name, the reveal shows the ballot and "caught", and the payout the right-guess line (#376). Three instances: `--host --start-heist-in=8 --dev-end-heist-after=6 --saboteur=1 --dev-lineup-vote=none --log` and two `--join --dev-lineup-vote=1 --log` clients: every log's reveal has the same verdict.
- **Across layouts** (#380): `PLAYTEST_SEEDS="0 1 2 3 4" tools/playtest.sh NAME` runs NAME on each layout seed (reports `NAME@SEED.json`) and prints `RATE NAME: k/n layouts passed`. Seeds run one batch after another (one game per scenario at a time). So far `bank_stealth` checks its real goal (quiet through the office door): a run that misses it fails even if every step worked. It passes on 5 of seeds 0–4 (#848; 3 at #843, 4 at #384, 0 after the lobby posts of #383 until #843). The on-foot runs per way in (below) check theirs too.
- **The High Street's mine, the look** (#870): the kit's pieces one by one, `blender -b --python tools/blender/build_hs_mineshaft.py -- --preview=PREFIX [--only=kind,kind]`; in the game, windowed, `-- --host --port=79NN --start-heist --level=high_street --seed=N --start-at=X,Y,Z,YAW,PITCH --shot=PATH --shot-at=7 --quit-after=9` (the pit bottom `-27.5,-3.7,-27.2,0,-5`, the squeeze `-23,-3.7,-36.5,-90,0 --crouch`, the incline `-11.5,-7,-36,-90,-12`, the drift `0.4,-11.1,-34.9,90,12`, the footing `0.9,-11.1,-34.3,180,-3`, the chamber `-2,-11.1,-29,90,0`). Unlit rock must fall to a warm dark, never blue: the ambient there is `ArtProfile.ambient_at` (`test_art_profile.gd`, `test_high_street_atmosphere.gd`).
- **The High Street's mine on foot** (#863, `scripts/dev/hs_scenarios.gd`): `hs_mine_walk`, run hosted on the level (`-- --host --start-heist --level=high_street --seed=N --start-at=-24,0,-17 --scenario=hs_mine_walk`; `--start-at=24,0,-17` on an odd seed). Kitchen, freezer hatch (held E), ladder (S), cellar boards (held E), the whole mine with the squeeze crouched, the crates (Space), the rope ladder, a cash bag carried back to the coal hoist and sent up. Assisted, and noted in its report: the freezer's boxes and the cellar's rack are moved aside, the vault's floor is opened (the drill job is `--dev-vault-route-run`'s), guards, cameras and customers stand still. Not in `tools/playtest.sh`'s default list (it needs the host flags).
- **On foot through every way in** (#385, `scripts/dev/way_in_runs.gd`): `way_in_<id>` plays a whole bank heist solo through one way in (`inside`, `roof`, `vent`, `cafe`, `dock`, `utility`, `mezzanine`, the ways `approaches()` lists).
  - **How it plays:** real input, no teleports, from the van to the loot and back. A pure planner (`test_way_in_runs.gd`) turns the way's path and gates into steps for one carry slot: fetch a tool, walk to the gate, open it, drop the tool, back for the next one. A bare-hands gate takes the next tool along. Then it hauls.
  - **What the bot doesn't do:** it's a naive bot.
    - It masks as late as it can.
    - On quiet ways it waits up to a minute for the **guards** to clear each masked stretch, reading their positions, which a player can't. It ignores cameras and customers, and walks on when the minute is up.
    - On loud ways it runs.
    - It never uses the panel, a takedown, ties or the crowd.
  - **Goals:** the game's own win, escaped with the haul (`haul_ok()`: the score line secured, or the job done). Quiet and social ways must also raise no alarm.
  - **`way_in_<id>_calm`:** the same with guards, cameras and customers on hold, and one bag home. It checks the way's mechanics end to end: every gate with real input, the loot, the van.
  - **`way_in_<id>_crew`** (#393, `scripts/dev/crew_tactics.gd`): the same plan played by a patient, well-informed solo bot, to see what a skilled solo player can do. Same goal as the live run.
    - **The panel first** (not on the social ways, which cross the hall unmasked as customers; masks don't come off): the laptop through the janitor's vent (its grates open with a tool in hand), the office guard taken down from behind and tied, the cameras off, back to the closet, and out through the hall once nobody faces it.
    - **Eyes:** before each stretch, every 2 m along it, no guard facing it (within 75° of his facing and in sight range, or within footstep range), no camera looking, and no customer looking while it carries something. If someone could see where it stands, it steps back a path point to wait.
    - **Takedowns:** a guard in the way with his back to it is taken down and tied; one still in the way after 30 s, or standing where it has to work, is tried too. It walks up to just outside footstep range (3 m), then crouches (silent) and closes in as he turns a corner (a crouch only matches his walk).
    - **Quiet doors:** the dock door with the barista's cloned card (cloned from behind her), not forced. After a gate that drew guards, it walks back two path points and waits for them to give up.
    - Like the naive bot it reads every NPC's position and facing, which a player can't.
    - Its scenarios time out at 720 s, past `tools/playtest.sh`'s 480 s watchdog: run them with `PLAYTEST_WATCHDOG=760`.
  - Not in `check.sh` (a few minutes each). Run them with `PLAYTEST_SEEDS="0 1 2 3 4" tools/playtest.sh way_in_inside way_in_roof …`.
  - The runs repeat by layout, so seeds 0–4 are fewer distinct trials than 5.

  | Way in | Calm (mechanics) | Live, naive solo bot (a win) | Where it's caught (seeds 0–4) |
  |---|---|---|---|
  | inside (teller) | 5/5 | 0/5 | Leading her to the vault: grabbing her raises the alarm (by design) and a guard nabs you before she opens it |
  | roof | 5/5 | 0/5 | At the vault door with the drill: the vault guard and CamVault. It would also have to carry the bag home through the public hall (no climbing back up) |
  | vent | 5/5 | 0/5 | Out of the duct into the office: the office guard. And the office's loot is two $1,000 drawers, short of the score line: a win needs the vault or the job too |
  | cafe | 5/5 | 0/5 | Masked through the public cafe (the drill needs a mask): a customer reports you. Same office loot as the vent |
  | dock | 5/5 | 0/5 | At the vault door with the drill: CamAlley and CamVault, then the vault guard |
  | utility | 5/5 | 0/5 | Hauling the bag out: the yard cameras, then guards after the charge's bang |
  | mezzanine | 5/5 | 0/5 | Seeds 0, 1, 4 (no staff door): witnessed on the hall stairs and the mezzanine. Seeds 2, 3: masked in the cafe cloning the barista's keycard |

  The calm runs show every way in works. The live runs show a naive solo bot wins through none. That doesn't show a skilled player can't (`bank_stealth` gets through the office door quietly on 5 of 5 layouts). See #393.

  **With crew tactics** (`PLAYTEST_WATCHDOG=760 PLAYTEST_SEEDS="0 1 2 3 4" tools/playtest.sh way_in_<id>_crew …`, 2026-12-03; the naive runs re-measured the same day: still 0/35): **2/35** wins, the utility steps on seeds 0 and 1 ($12,500, no alarm). Where it's caught instead:

  | Where | Runs | What happens |
  |---|---|---|
  | The hall, laptop in hand, on the way to the janitor's closet (seeds 2, 3: cafe, dock, roof, utility, vent) | 10 | The hall guard turns the corner by the closet as it arrives (17 s in). His patrol runs 1.5 m from the route |
  | The teller (inside, every seed) | 5 | Grabbing her raises the alarm (by design); a guard nabs it before she opens the vault (10 s in) |
  | The mezzanine (every seed) | 5 | Seeds 0, 1, 4: witnessed on the hall stairs or the mezzanine. Seeds 2, 3: cloning the barista's card in the cafe |
  | Cloning the barista's card for the dock door (seeds 0, 1, 4) | 3 | A tool in hand in the public cafe is "acting": a customer reports it, even cloning from behind her |
  | The vent way itself, after the panel (seeds 0, 1, 4) | 3 | Back across the hall masked to the closet a second time: the hall guard |
  | Hauling the office drawers home (cafe, seeds 0, 1, 4) | 3 | Back through the public cafe with a drawer. (Two $1,000 drawers are short of the score line anyway) |
  | The roof (every seed but 2, 3) | 3 | The vault guard at the drill (seed 0); seen on the way round (seeds 1, 4) |
  | Hauling home from the basement (utility, seed 4) | 1 | Seen on the utility steps with the bag |

  What it shows:
  - **What works:** the panel detour. In all 15 runs that reached the office it took the office guard down from behind, tied him and turned the cameras off. The cloned-card swipe at the dock door was never reached (every dock run was reported while cloning).
  - **No takedown outside the office succeeded:** the guards it met elsewhere were facing it or had already seen it.
  - **The wall is the public hall and cafe, masked with a tool in hand:** tools need a mask, masks don't come off, the hall guard's patrol covers the route, and customers report a tool. A crew splits that (one watches or distracts, one carries); a solo player can't.
  - The design call (solo tuning or "solo is practice") is #393's step 2.
- `punch` (`tools/playtest.sh punch`; screenshots need a window): the bank, masked with empty hands: LMB at nothing (a whiff), at a customer (knocked out: a bonk, "[Bonk]", stars), at a guard (knocked out, guards nearby come to look) (#332). Shots `punch_punch_bonk`, `punch_punch_stars`. `tools/toon_contact_sheet.gd` renders every cartoon-body pose side by side.
- `temperament_tells` (`tools/playtest.sh temperament_tells`, layout 2: one customer of each temperament; screenshots need a window): casing unmasked, the four customers stand in a row in the bank hall (NPC chats paused) and idle for 8 s: each shows only its own poses, the nervous one glances about, the nosy one turns to watch the player, calm and bold don't turn (#276). Screenshot `temperament_tells_tells_100` (left to right: calm, nervous, bold, nosy).
- `holdup_lines` (`tools/playtest.sh holdup_lines`; screenshots need a window): the bank with guards and cameras paused; the pistol from the van, aimed with RMB (zoom, sights, slower walk), "Hands up!" said with F, "Count to a hundred" by its number key, "Walk with me" picked with the wheel (the customer follows), "Nobody move" on another customer's crowd; then the taser aimed and fired with LMB. Screenshots: `holdup_lines_pistol_hip`, `_pistol_aimed_lines`, `_hands_up_answer`, `_walk_with_me`, `_crowd_freeze`, `_taser_aimed`, `_taser_fired`. Guard reactions, "Everybody on the floor" by temperament and every validation rule are in `test_holdup_lines.gd`.
- `held_items` (`tools/playtest.sh held_items`, needs a window for the screenshots): at the bank van, the generated tool models on the rack (`held_items_rack.png`), then each of the ten non-weapon van tools picked up in turn shows in the lower right of the view and goes when dropped (`held_items_held_<tool>.png`). `test_item_models.gd` checks the models and that the held item stays inside the capsule and clear of the crosshair.
- Crew bodies (#68): `tools/crew_contact_sheet.gd` (windowed) renders every locker mask on the crew body; a two-instance check is a windowed host (`--start-at=-2,4.3 --crouch --dev-restraint-run --shot=PATH --shot-at=7`, 10 for tied) with two headless clients joining at `--start-at=-2,2.5` and `-1,2.5`: the host's screenshot shows a remote body knocked out, then tied (at 10 s). Your own body never shows in first person.
- First-person hands (#69): `tools/held_contact_sheet.gd` (windowed) renders every held item, the aimed pistol and the bags with the gloves, one cell each.
- `tools/release_check.sh` plays the exported build (run `tools/export.sh` first; templates: `tools/install_export_templates.sh`): host and client connect, every scripted dev run succeeds, the demo stays on the bank. `--window` adds a screenshot and perf. CI runs it on Linux (`release-check` workflow) when the export setup changes.
- `test_release_safety.gd` checks three things:
  - every export preset excludes tests, tools, docs, GUT, `.smoke` and `.claude`;
  - the dev overlay and scenarios are installed only in debug builds;
  - no Sentry DSN is committed.

## Developer overlay (F3)

Debug builds only (`OS.is_debug_build()`); a release export never creates it. It shows fps, frame, process and physics ms, static memory, node, object and draw-call counts, awake physics bodies, the heist state, level, seed, difficulty, alarm, police timer and cash, every NPC's state, suspicion, position and stuck flag, and the last 5 errors. Labels above each NPC repeat its state.

## Scripted runtime runs (component level: they teleport and call host functions)

| Run | Covers | Pass line |
|---|---|---|
| `--host --dev-heist-run` | The original scripted heist | Prints the results |
| `--host --dev-tools-run --level=bank\|jewelry\|casino\|depot` | Every tool and keyholder path per target; on the bank also the drill's heat meter and jump-off, the safe by ear and the floor plug's charge | `[dev-tools] done: … =true, … =true` |
| `--host --dev-assault-run` | The police assault (#226): waves from two entries, an escape from the van, a catch deep inside | `[dev-assault] done: escaped_near_van=true caught_deep=true` |
| `--host --dev-job-run` | Every job of every target (#227): carried, frisked, cut, pulled | `[dev-job] done: 28/28 jobs completed` |
| `--host --dev-stealth-run` | Takedown, tie, drag, phone, getaway; then the weapons | `done: silent=true tied=true line_cut=true alarm=false` |
| `--host --dev-informant-run --level=bank --seed=0` (+ any `--join --dev-informant-run` client) | The Informant (#519): missions, a cut and spliced phone, the call, the florist van, the sting, the stall; the sting's win, the informant left behind, SWAT | `[informant-run] done: 3/3 (saboteur, crew, none)`; on a client `client: done van=true sign=true` (about 75 s) |
| `--host --dev-route-run --level=ID --seed=N` | Every way in of a target, and its pay phone reachable from the street (#519) | `[phone] ID reachable ...` and `[dev-route] done: N/N ways in clear` |
| `--host --dev-restraint-run` (+2 clients) | Knock out, tie from the floor, pick up (in front), loosen, wriggle free | Each step printed |
| `--dev-tutorial-run --tutorial-part=4` | Field training (#280): start at the van, punch the mannequin out, frisk it, tie it (knot auto-pulled), take the pistol and hold up the guard, drag the mannequin onto the street for the negotiator, the police assault (two officers), the van. About 16 s | `[dev-tutorial] field training done: finished=true` |
| `--dev-tutorial-run` | Both tutorial parts with bots, then on to Advanced training from the end-of-tutorial offer. With a window it saves each new part 1 lesson's screen to `.smoke/tutorial/` | `[dev-tutorial] done: finished=true`, then `[dev-tutorial] advanced done: finished=true` |
| `--host --dev-ride-run` (+ any `--join --dev-ride-run` clients) | The ride to the job (#400): riding in the cargo with the target hidden, the job board (with `--all-levels` another target, then the bank), the radio, the brake, the arrival in CASING with everyone in the cargo, Play again back on the ride; each client prints what it saw | `[ride-run] done: ok=true crew=N` on the host; `client arrived at bank: in cargo=true shown=true` on each client |
| `--host --perf=S` (no `--start-heist`) | The ride's frame time and draw calls (staging is the ride) | `[perf] …` (2026-12-02, bank, 1600x900, RTX 2060: 60 fps, 107 draw calls; the bank in casing 1,512) |
| `--host --start-heist --perf=S` | Performance sample | `[perf] …` lines (see `PERFORMANCE.md`) |

Run several at once on different `--port`s. On Git Bash `timeout` doesn't kill Godot: run in the background and `kill` after N seconds.

**The Grand Bank (#353):** every run above takes `--level=grand_bank`. On it, `--dev-assault-run` adds a jailbreak (a bot friend waits on the street, the host is caught deep inside, marched to the Clink, and the friend picks its door and frees him: `[dev-assault] 5 jailbreak: freed=true jailed=false`), and `--dev-stealth-run` sends every guard but the hall's off duty first (it checks the rules, not thirteen patrols). Two more checks:
- **The stuck soak:** `HR_GB_AWAKE=1` keeps every NPC awake (no sleep on rails), so every patrol walks its real path. Run `--host --level=grand_bank --difficulty=hard --start-heist --log --quit-after=610` and read the `[guard]` lines: no guard that should be walking stays within 0.35 m for 3 s or more.
- **`HR_SESSION_LEVEL=grand_bank tools/session_check.sh`** runs the session checks A–D, F and G on the Grand Bank (E is the bank's skill-beats scenario).

**The ride (#400):** every session but the tutorial and `--one-more-thing` starts in the moving van's cargo, so `--start-at` and dev runs that teleport are unaffected, but anything that walks from the spawn now starts in the van: the scenarios' `start_heist_at_van` holds the radio, waits for the arrival, and walks out of the back to the green zone. `tools/session_check.sh` G plays the ride with a client under 150 ms lag. `tests/unit/test_ride.gd` covers spawning, the tailgate, picks, the brake and arrival, Play again, spectators and the visual-only sway; motion comfort and the arrival's feel need a human.

**Limitations:** these dev runs prove the rules, not the controls; the scenarios above prove the controls. Neither proves feel or fun.

## Voice over Steam: the two-machine test (needs people)

Steam Voice (capture, codec, noise suppression) only runs with the Steam client, so no automated check covers it. Two people, two homes, both running from source (`tools/setup.sh`, Steam running and signed in):

1. A hosts with `--steam --log` (or Host online in the menu); B joins from A's lobby (menu friends list or the Steam overlay). Both stand at the van.
2. **Latency:** B holds V and counts "one, two, three" while A watches A's console. Each second it prints `[voice] from <B>: N packets/s, mouth-to-ear ~X ms (queued Y ms)`. Write down X over 20 s (the median and the worst). Target **≤ 250 ms**. Swap roles. X is an estimate: the wire time comes from a clock offset learned from pings (good to about half the ping), plus the jitter buffer and the audio output latency. For a rough check by ear, B taps the mic while on a call with A in another app.
3. **Clarity:** read a sentence each; note choppiness, robotic sound, clipped starts (`underruns` and `caught up` counts in the same line help explain it).
4. **Proximity:** B walks away while talking: full volume up to 3 m, fading, silent at 20 m. B steps behind a wall: muffled and quieter, still audible. The ((•)) icon over B shows only within 20 m with a clear line.
5. **Push-to-talk vs open mic:** Settings → Voice → Open mic: B is heard without V.
6. **Mute:** A pauses and ticks "Mute <B>": B goes silent for A only.
7. **Spectator (3 people):** C joins mid-heist: C hears A and B; A and B never hear C.

Report the numbers in the PR or issue. If latency is over 250 ms, the knobs are `VoiceJitter.START_MS` / `HIGH_MS`, `VoiceChat.GEN_AHEAD_MS` and `VoiceChat.SEND_EVERY`.

## Visual checks

`--shot=PATH` (needs a window) saves a screenshot after about 4 s; the window losing focus doesn't pause a screenshot run. Combine it with `--start-at=X,Z` (or `X,Y,Z` for another storey), `--crouch`, `--level=ID` and `--start-heist`. Screenshots are evidence for presentation and feel, and they go in `docs/screenshots/` when kept.

**Share a walkthrough (Grand Bank, optional).** To let someone without the game walk round the Grand Bank in a browser, export it with `tools/export_grand_bank_tour.gd` (Godot only, headless: a GLB plus a layout JSON) and pack it into one HTML with `tools/grand_bank_tour/` (Node.js; `npm install --ignore-scripts` in a copy outside the repo). Steps in `tools/grand_bank_tour/README.md`. It is a sharing aid, not a test: its walking and colliders are simplified.

## Writing tests

- `extends GutTest`; build a real `heist.gd` with stand-in players (see `test_tapes.gd`, `test_stealth_movement.gd`).
- Disable NPC `process_mode` and step them directly (`_patrol`, `_think`, `step`), so results don't depend on wall-clock time. Known trap: code that sets `velocity = step / delta` then calls `move_and_slide()` moves by the engine's frame time, not your `delta` (#211).
- Inside the bank hall use z between −10 and 0. The front wall at z = 0 and the back-room wall at z = −10 block sight.
- New dev flags: `Network.parse_dev_args()` + `tests/unit/test_network.gd` (including the defaults dict) + the CLAUDE.md and README tables.
