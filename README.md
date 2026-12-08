# Heist Roulette

![ci](https://github.com/tribourd-dev/heist-roulette/actions/workflows/ci.yml/badge.svg)

Co-op heist game with secret objectives and a possible saboteur. Built with **Godot 4.7**.

See [docs/DESIGN.md](docs/DESIGN.md) for the full design, and [CONTRIBUTING.md](CONTRIBUTING.md) to start working on it.

## Getting started

Needs Git (Git Bash on Windows) and, for contributing, the GitHub CLI.

```bash
git clone https://github.com/tribourd-dev/heist-roulette.git
cd heist-roulette
tools/setup.sh     # installs Godot 4.7.2 for your OS and imports the project
tools/check.sh     # unit tests + multiplayer smoke test → CHECK PASSED
```

Open the editor with `"$(cat .godot-bin)" --path . -e` and press **F5** to run.

## Test multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → set to 2. Press F5, click **Host** in one window and **Join** in the other.

**New here?** Press **Tutorial** in the main menu for the training heist (about 10 minutes, solo with bot crewmates). You play both sides: crew first, then saboteur.

## Controls

Click into the window, then:

| Key | Action |
|-----|--------|
| WASD / arrows | Move |
| Mouse | Look |
| Shift | Sprint (not while carrying loot) |
| Space | Jump (not while carrying loot) |
| **E (hold)** | Use: pick up a tool or loot, crack the vault (drill), work the security panel (laptop), open the office door (lockpicks, or break it loudly), jam a camera (jammer), grab and escort the teller (keep holding), grab, tie up or untie a civilian, take the security tapes, free a caught teammate, leave in the van |
| **E (hold), staging, host** | At the van: start the heist, pick the next job and the difficulty |
| **G** | Drop what you're holding (a tool, loot or a dragged hostage: one hand) |
| **Q** | Throw what you're holding where you're looking (it lands as a dropped bag; landing in the green zone doesn't secure it) |
| **C** (R3) | Crouch / stand: slow, low and silent. Walking is heard by guards within 3 m and sprinting within 9 m once you're masked (walls muffle it); crouched you make no noise and guards spot you from only 60% as far |
| **X (hold 1 s)** | Mask up. Every heist starts unmasked: walk in like a customer and case the place (guards only mind you in staff-only areas), but you can't do anything until your mask is on |
| **Left mouse** (RT), empty hands, masked | **Punch** (#332). A guard or civilian is knocked out for 45 s (loud: nearby guards come to look; during the alarm a guard only staggers, police always). A crewmate staggers and drops what they hold; a second punch within 4 s knocks them out for 3 s (then 6 s of immunity). Punching someone who's grabbing a teammate breaks the grab |
| **F (hold), empty hands** | Take someone down silently, from behind and unseen. On a held, tied or out-cold civilian: frisk them for a mobile phone |
| **F (hold), weapon in hand** | Pistol: aim at someone within 8 m to hold them up (they surrender for 20 s; tie them to keep them), or at nobody for a warning shot (in stealth: the alarm; chasing guards take cover). Taser: knock someone out from 7 m, even a chasing guard (3 charges) |
| **Right mouse (hold)** (LT), weapon in hand | Aim down sights: the view zooms, you move and turn slower, and you reach 2 m farther. **Left mouse** (RT) fires, like F |
| **While aiming the pistol** | Hold-up lines beside the crosshair: **wheel** (D-pad left) picks, **F / left mouse** says it, **1-9** say one directly. At someone: Hands up! · Phone. Slide it over. · Walk with me / Stay here. · Count to a hundred. · (the teller or manager) You — open the vault/safe. At the room: Everybody on the floor! (loud; bold customers run unless you've fired a warning shot) · Nobody move, nobody gets hurt. (quiet, short) · Phones on the floor. Now. · Warning shot. Calm, nervous, bold and nosy people, staff and guards each answer and react their own way |
| **F (hold)** | Take down a guard or civilian, empty-handed, from behind and unseen: silent (1.5 s). If they notice you, it fails (punch instead: left mouse). They're out cold for 45 s (a guard who wakes calls it in): tie them (E) to keep them out |
| **T (hold)** | Drag a tied civilian, an out-cold or tied guard, or a tied teammate (G puts them down), or take what a teammate is holding (look at them; 1 s). Hand-off or theft: only you know |
| Tab | Show/hide your secret corner: your objective, or the saboteur's tasks |
| **V (hold)** (D-pad right) | Talk (proximity voice, Steam games only): crew within 20 m hear you, fading with distance and muffled through walls. Settings → Voice switches to open mic; the pause menu mutes a crewmate |
| **Y** / **Shift+Y** / **Y (hold)** (Share/mic button) | Talk to NPCs (#383): tap to type to the NPC under the crosshair within 4 m (or, with none, everyone nearby; Shift+Y always everyone), Enter sends, Esc cancels; hold to say it out loud (speech-to-text runs on your PC with the optional whisper files, `tools/fetch_local_ai.sh`). NPCs answer with pre-recorded lines: a caption, and their recorded voice where the clip exists |
| Esc | Pause (Resume / **Locker** at staging: buy and equip cosmetics / Leave game) |

Controllers work too (Steam Deck): left stick move, right stick look, A jump, X use, B drop, Y throw, RB take, L3 sprint, Back secret corner, Start pause. **Settings** (main menu or pause menu) has graphics, audio volumes, mouse/stick sensitivity, invert Y, field of view, key rebinding and the voice mode; changes apply at once and are saved in your profile.

## The bank job

Everyone starts **staging at the van**: guards are idle until the host holds E on the van to **start the heist** (Play again brings everyone back to the van). The **job board** on the van's side shows the target; once there's more than one, the host holds E on it to pick the next job. Before starting, grab what the job needs from the **tool rack** by the van's back doors. The brief on the van's side lists it. You have one hand, so a tool *or* a loot bag. Then sneak in the back door:
- The **office door** (west) is locked. **Lockpicks** open it quietly; without them you can break it, but nearby guards hear that and come to look.
- In the office, use the **laptop** on the **security panel** to kill the cameras. Or aim the **signal jammer** at one camera to blind it for 30 s.
- The **thermal drill** cracks the **vault** (north-east, 6 s hold). No drill? **Grab the teller** behind the counter and walk her to the vault door. She opens it in 20 s, but grabbing her trips the alarm.
- Carry the loot bags out to the **green zone** behind the van. Hold E on the van's back door to leave — everyone standing in the green zone escapes.

**The Jewelry Store** (`jewelry`): the back yard gate is chained (**bolt cutters** cut it quietly, or force it loudly). The six **display cases** hold light jewelry bags that don't slow you down: the **glass cutter** opens a case quietly, while **smashing** one trips the alarm at once. The **safe** in the locked manager's office needs the **drill**, or grab the **manager** and walk him to it (15 s, trips the alarm). The front door on the east side is open, but in view of a camera.

**The Golden Ace** (`casino`):
- **Getting in**: the public entrance is under a camera; the staff door is locked (lockpicks, or break it).
- **The floor** is crowded: 6 gamblers and 2 dealers who notice anything suspicious.
- **The cash cage** is a keycard door. Clone a dealer's card from behind them, force the door loudly, or walk the **pit boss** to it (12 s, trips the alarm).
- **The count room** is a keycard door, then **lasers** in front of two heavy carts. The laptop on the security panel turns the cameras *and* the lasers off; an EMP darkens them for 20 s.
- **Hostages** go in the staff room.

**Ironclad Depot** (`depot`):
- **The yard**: an open yard with a chained gate (bolt cutters, or force it), a guard booth, a yard camera, and guards on patrol.
- **The trucks**: three armoured trucks in the garage, and **only one is loaded**. The **hydraulic spreader** opens one quietly (10 s); the drill opens one loudly (12 s); or walk the **driver** to his own truck (10 s, trips the alarm).
- **The office**: the **dispatch board** there tells everyone which truck it is (2 s).
- **Hostages** go in the break room.

**City Museum** (`museum`), a night gala over five levels (basement to roof):
- **The gala** fills the atrium (three storeys high, balconies on L1 and L2, a glass roof): guests, waiters and the **curator**. The galleries around it are closed for the night.
- **The prize**: three paintings in sealed cases (one is the job's marked painting; the layout picks its gallery) and the antiquities on the ground floor.
- **Ways in**: as a gala guest through the **staff door** off the L1 balcony (clone the curator's badge); up the alley's **fire escape** to the roof and down the **sculpture hall skylight** (its lasers go dark with the cameras); down the **loading bay** ramp to the basement; or force the **fire door** and smash the cases next to the party.
- **The basement**: the security office (the panel, the tapes), the archive and the **strongroom**, which the **registrar** opens if you walk him there (trips the alarm). One stairwell's L1 door is locked on each layout.
- **Hostages** go in the catering kitchen.

**Marina Yacht Club** (`marina`), a members' club and the owner's yacht over four levels (the water to the roofs):
- **The prize**: the owner's safe, below deck on the *Golden Parachute* (the layout picks the cabin; the owner's suite is behind lasers). Drill it, or walk the **owner** down from the salon (trips the alarm).
- **Ways in**: as a **member's guest** through the clubhouse (clone a member's card for the members' door); **under the boardwalk** from the dinghy slip, along a pier to the yacht's crew door; up the alley's **kayak racks** to the boathouse roof and its skylight; or **storm the yacht** through the yard gate and the salon door.
- Only **one gangway** is down on each layout, and the yacht is tied to one of the two piers. Fall in the harbour and you wade back to a ladder.
- **Hostages** go in the clubhouse lounge.

**Every heist is a little different.** The tier sign under the job board sets the difficulty (Easy, Normal or Hard: detection speed, police timer, an extra guard on Hard, the payout). Each Play again picks a new **layout**: other guard routes, where the best loot is, and sometimes the whole target mirrored left to right. The results screen shows the layout number; replay one with `--seed=N`. On the bank every layout also has its **night**, announced on the brief by the van ("TONIGHT: …"): an armoured delivery out back (bonus cash, one more guard), a power cut (45 s of dark: cameras down, drills dead), a staff birthday on the mezzanine (balloons that go bang, a cake to steal) or a fire drill (everyone files out; bare faces blend in, masks stand out). Force one with `--night=ID`.

**More tools** (on the second row of the rack):
- The **keycard cloner** copies a staff member's card if you get close without them seeing you; the card opens one keycard door.
- The **EMP** and the **smoke grenade** are thrown with Q. The EMP blacks out cameras and lasers nearby for 20 s; the smoke hides you from guards, cameras and civilians for 15 s.
- The **hydraulic spreader** is for armoured trucks.

**Civilians** (customers, clerks, window-shoppers) don't mind you walking around empty-handed. But if one sees you **carrying a tool or loot, or grabbing someone**, a **!** fills over 1.5 s. When it's full they **run to the nearest guard** (**!!**), and reaching one sets off the alarm. Get out of sight before it fills, or catch them on the way. Once the alarm is on, they cower.

**Hostages**: hold E on a civilian to grab them; while you hold them, a teammate can tie them up (3 s). Civilians cowering in the alarm can be tied by one person. A tied civilian can't report you. Press T to drag one (it fills your hand, G puts them down). Every tied civilian you bring into the red **HOSTAGES** zone (bank: behind the counter; jewelry: the stock room) adds **+10 s** to the police timer once the alarm is on, up to +30 s. Untying one there takes the 10 s back off.

Guards build suspicion (**?**) when they see you; full suspicion or a camera spotting you sets off the **alarm**: guards chase and catch anyone they reach, and the police arrive in 90 s. Carrying loot makes you slower than a chasing guard — drop it (G) to outrun them. Caught teammates can be freed by holding E on them.

## Dev flags

Add after `--` on the command line, or in each run instance's arguments:

| Flag | Effect |
|------|--------|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--port=N` | Use port N instead of 7777 |
| `--bot` | Your player walks forward in a circle by itself |
| `--crouch` | Your player starts crouched (stealth movement checks, screenshots) |
| `--log` | Print every player's position, the heist state and level, the guards' positions and a `[net]` traffic line (bytes sent/received a second, stale NPCs) once a second |
| `--start-at=X,Z` | Spawn your player at X,Z (e.g. `0,-2` = in the hall); `X,Y,Z` spawns on a floor at height Y (a mezzanine, a roof, a basement); `X,Y,Z,YAW` also faces YAW degrees (0 = north, 90 = west), and `X,Y,Z,YAW,PITCH` looks up PITCH degrees (negative: down), for screenshots |
| `--dev-open=ID[,ID...]` | (host) Open these obstacles as the heist starts (e.g. `vault_floor`), for screenshots of a level's opened state |
| `--shot=PATH` | Save a PNG screenshot after 4 s |
| `--shot-at=SECONDS` | Take that screenshot after SECONDS instead (e.g. once clients have joined) |
| `--dev-heist-run` | (host) Teleport through a scripted successful heist and print the results (implies `--start-heist`) |
| `--start-heist` | (host) Skip staging: start the heist as soon as you're hosting |
| `--start-heist-in=SECONDS` | (host) Start the heist that long after hosting, so clients can join at staging first |
| `--restart-after=SECONDS` | (host) Press Play again on a fresh layout that long after hosting, and start the new heist 3 s later (checks clients follow a new layout) |
| `--dev-ping-after=SECONDS` | Once in a heist, ping the floor a few metres ahead after that long (headless ping check in `tools/session_check.sh`, #275) |
| `--challenge=ID` | This week's challenges include ID (`Challenges.LIST`), e.g. `--dev-heist-run --challenge=ghost_run` prints `[challenges] completed ghost_run` (#277) |
| `--dev-punch-after=SECONDS` | Once in a heist, mask up and punch the nearest player twice (headless punch check in `tools/session_check.sh` F, #332) |
| `--dev-limp=N` | (host) Once the heist runs, knock out N NPCs (guards first, then civilians) so their limp bodies can be watched and measured (#409); with `--log`, every peer prints each body's place once a second (`[limp] …`) |
| `--dev-loose=N` | (host) Once the heist runs, throw N loot bags about from where the first player stands (#413); with `--log`, every peer prints each moved loose thing's place once a second (`[loose] NAME at (x, y, z)`); session check D3 compares them |
| `--dev-carry` | (host, with `--dev-punch-after`) Then pick up the knocked-out player, walk 4 m and throw them (`tools/session_check.sh` D2, #411) |
| `--dev-knock-after=SECONDS` | (host) Once in a heist with another player, wait that long, then knock every other player down as a thrown chair would (`tools/session_check.sh` D4, #416) |
| `--dev-sprint-at=SECONDS` | Once in a heist with another player, wait that long, then sprint straight at the nearest other player for up to 4 s (every peer with the flag drives its own player): two players sprinting into each other both go down for 1.5 s (`tools/session_check.sh` D5, #417) |
| `--dev-beats-host` | (host) For the `skill_beats` scenario played by a joined client (#279): once the heist runs, guards stand still and every free civilian is held by a stand-in (`tools/session_check.sh` E) |
| `--talk-brain=scripted\|llama` | (host) Who decides what NPCs say when talked to (#383): `scripted` (default) keyword rules answering with the pre-recorded line table (`scripts/talk/talk_lines.gd`); `llama` is the old live-AI experiment, dev only: the local llama-server plus live Kokoro voices (needs `tools/fetch_local_ai.sh --live`). `auto` is accepted and means `scripted` |
| `--talk-lobby` | (host) The bank lobby set up for talking (#383): implies `--one-more-thing`, a plain night, guards walking the back offices, cameras off, the teller facing the hall, the old witness meter never full |
| `--dev-talk-host` | (host) The host's half of the `talk_lobby` scenario played by a joined client (implies `--talk-lobby`; `tools/talk_check.sh`) |
| `--dev-orders-host` | (host) The host's half of the `talk_orders` scenario (#383): spoken orders at gunpoint, played by a joined client that is handed the pistol (implies `--talk-lobby`; `tools/talk_check.sh`) |
| `--dev-restraint-run` | (host) Once 2 clients join, knock out → tie from the floor → pick up → work the ropes loose → wriggle free, printing each step |
| `--dev-stealth-run` | (host) Scripted stealth run on the bank: laptop → panel, silent takedown of a guard, tie and drag him, bolt cutters → pay phone, lockpicks → a cash drawer → van (implies `--start-heist`). Ends `done: … alarm=false`, then a restart for the weapons: hold-up, taser, warning shot, taser on a chasing guard |
| `--dev-informant-run` | (host, plus any `--join` client with the flag) The Informant's loop by script on the bank (#519): the host is the informant with 2 bots (Rook, Ace). Heist 1: face time and two tools (the missions), a bot cuts the pay phone, the informant splices it and makes the call, the florist van parks (25 s, real time), the sting set up, the spark plug pulled, a drawer aboard, the van leaves → `winner=saboteur`; heist 2: the bots tie the informant and leave → `winner=crew`; heist 3: the alarm and SWAT → `winner=none`. Ends `[informant-run] done: 3/3`. A client stands by the host for the face time, boards the van and prints the florist van and the phone's "(spliced)" sign as it sees them. Pass `--level=bank --seed=0` |
| `--dev-tools-run` | (host) Scripted run: lockpicks → office door, laptop → panel, drill → vault, restart, then the teller opens the vault (implies `--start-heist`). With `--level=jewelry`: bolt cutters → gate, glass cutter → case, lockpicks, laptop, drill → safe, restart, the manager opens the safe, a smashed case |
| `--dev-assault-run` | (host) Scripted police assault in the bank: alarm, the timer forced out, the first wave from two entries, an escape from the van; restart, then an officer catches the player deep inside (implies `--start-heist`) |
| `--dev-job-run` | (host) Scripted run through every job of every target: sets each of the four jobs per level, does it (carry, frisk, cut, pull) and prints `[dev-job] done: 28/28 jobs completed` (implies `--start-heist`) |
| `--dev-route-run` | (host) Check every way in of the current target (#259): opens each approach's gates, sweeps a player capsule along its path and prints `[route] bank/roof ok` per approach, then `[dev-route] done: N/N ways in clear` (implies `--start-heist`; pick with `--level` and `--seed`). First it checks the pay phone (#519): `[phone] bank reachable (20 legs, 27 m)`, or `... once in by <way in>` for a phone inside a fence |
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
| `--level=ID` | (host) Start on target ID: `bank`, `jewelry`, `casino`, `depot`, `chemical`, `museum`, `mansion`, `marina`, or `training` (the tutorial's practice warehouse); and `grand_bank`, the Head Office (the Grand Bank: the launch board's headline; `bank` is the Branch Office) (see `scripts/levels/levels.gd`) |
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
| `--quit-after=SECONDS` | Leave the game and quit after that long (clean exit for scripts/CI) |

## Layout

```
scenes/          .tscn scenes (main.tscn, levels/, ui/)
scripts/
  autoload/      global singletons (Network)
  ui/            menus, HUD, results screen
  gameplay/      players, guards, cameras, loot, heist rules
assets/          models, textures, audio, fonts
addons/          third-party plugins (GUT; GodotSteam later)
tests/unit/      GUT unit tests
tools/           setup, test, smoke-test and check scripts
docs/            design docs
```
