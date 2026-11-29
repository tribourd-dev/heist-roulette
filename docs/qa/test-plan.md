# QA test plan

What a person has to check by playing, because the unit tests and the smoke test can't see it: does it *feel* right, does it *show* right on every screen, and does it work across real machines.

- **Per-feature cases** (§3): run the ones for whatever a PR or milestone touched.
- **Release regression checklist** (§4): before any build goes to players (demo, Playtest, release candidates).
- **Bug bash** (§5): how we run a focused group session.
- **Milestone playtests** (§6): the cases that close the M4 and M5 epics.

The numbers below come from the code (`heist.gd`, `restraints.gd`, `teller.gd`, `civilian.gd`, `hostages.gd`, the obstacles and levels). If a case fails because the number changed on purpose, fix this file in the same PR.

## 1. Before you start

- Everyone on the same `main` commit. Run `tools/setup.sh` after pulling; it updates Godot and the LFS assets.
- Delete or rename `heist_log.csv` (see [heist-log.md](heist-log.md)) so the session's log starts clean. Keep it afterwards, because it's balancing data.
- One person **records**: case ids run, pass/fail, and anything odd. Paste it as a comment on the milestone's epic.
- A failure becomes a `bug` issue titled `P0/P1/P2: <what>` (priority per ROADMAP §4). Include: case id, steps, expected vs. actual, who was host, and a screenshot or clip. P0 = crash, a soft-lock or a desync that ruins the heist.

## 2. Setups

| Setup | How | Good for |
|---|---|---|
| **Solo** | `--host --start-heist`, optionally `--level=jewelry --start-at=X,Z` | Rules, prompts, numbers |
| **Two windows** | Editor: Debug → Customize Run Instances → 2 (Host + Join) | Sync, prompts on both sides, restraints, take |
| **LAN 3–4** | One host, others join by IP | Roles, saboteur, real playtests |
| **Lag** | Client with `--net-delay=150` | Smoothness of remote players, guards, civilians |

Useful dev flags (full table in the README): `--log` (positions, state, level and guards every second), `--saboteur=PEER|none`, `--dev-heist-run`, `--dev-tools-run [--level=jewelry]`, `--dev-restraint-run`.

## 3. Per-feature cases

Format: **ID** — steps → expected. Unless a case says otherwise, run it as both the host and a client.

### 3.1 Session, staging and the job board
- **SES-01** — Host; a second player joins → both spawn at the van, and the banner reads "STAGING — 2/4 crew at the van" plus the brief.
- **SES-02** — Host holds E on the van (1 s) → "Start heist" only for the host. Everyone switches to CASING.
- **SES-03** — Host holds E on the **job board** (left side of the van, 0.5 s) → "Next job: Lumière Jewellers". Everyone's level, brief board and banner switch, and everyone is back at the van.
- **SES-04** — Switch the job, *then* have a third player join → they load the current job (not the bank). There are no errors in their console.
- **SES-05** — A client tries the job board → no prompt. Mid-heist the board does nothing.
- **SES-06** — A client leaves mid-heist → the heist continues. Anything they carried drops where they were.
- **SES-07** — Results → **Play again** → back in STAGING on the same job, with everything reset: doors locked, the gate chained, cases whole, the safe and vault shut, tools on the rack, civilians home, nobody tied.

### 3.2 Movement, carrying and the hand slot
- **MOV-01** — Walk, sprint, jump feel responsive. Remote players move smoothly, also with `--net-delay=150` on the viewer.
- **CAR-01** — Pick up a loot bag (E, 0.35 s) → slowed to carry speed, no sprint or jump. A guard on alarm (4 m/s) catches you; drop it (G) and you outrun him.
- **CAR-02** — Pick up **jewelry** (Jewelry Store) → no slowdown, sprint and jump still work.
- **CAR-03** — Holding a tool, look at loot → no pickup prompt (one hand). Drop the tool (G) → the prompt appears.
- **CAR-04** — Throw (Q) a bag or a tool → it arcs and lands. Thrown loot landing in the green zone is **not** secured.
- **CAR-05** — Hold T on a teammate who holds something (1 s) → it's now yours. That works as a hand-off or a theft.
- **CAR-06** — Carry loot into the green zone → it stacks on the van roof and the cash goes up.

### 3.3 Tools (van rack)
- **TOOL-01** — Six tools on the rack (drill, laptop, lockpicks, bolt cutters, glass cutter, jammer), each with a floating name. They can't be picked up during STAGING.
- **TOOL-02** — **Jammer**: aim at a camera within ~8 m and hold E (1 s) → that camera goes blind for **30 s**, then the jammer shows "recharging" for **60 s**. Hand it to a teammate → the recharge keeps counting.

### 3.4 The bank
- **BANK-01** — Vault without the drill → "Needs a thermal drill", no progress bar. With the drill → "Crack the vault" (6 s), and the door disappears.
- **BANK-02** — Security panel without the laptop → "Needs a laptop". With it: 4 s disables the cameras, and holding again turns them back **on**.
- **BANK-03** — Office door with lockpicks → "Pick the lock" (3 s), quiet. Without → "Break the door open (loud)" (1.5 s), with the hint line → the guards within ~15 m walk over and look around (~8 s), then go back to their routes. No alarm by itself.
- **BANK-04** — **Teller**: hold E (0.5 s) → **alarm** ("The teller hit the panic button!"). Keep holding: she follows you. Bring her and yourself to the vault door → it opens in **20 s**. Let go or walk off → her progress resets.
- **BANK-05** — Two customers wander the hall (see CIV).

### 3.5 The Jewelry Store
- **JWL-01** — Gate with bolt cutters → "Cut the chain" (2 s), quiet. Without → "Force the gate (loud)" (4 s), with the hint "Bolt cutters open it quietly" → the guard within ~12 m comes to look.
- **JWL-02** — The front door (east side street) is open; the front camera can spot you there.
- **JWL-03** — Case with the glass cutter → "Cut the glass" (3 s), quiet, and the bag becomes grabbable. Without → "Smash the case (alarm!)" (1 s) → **alarm** at once.
- **JWL-04** — The bag inside a closed case can't be grabbed (no prompt through the glass).
- **JWL-05** — Office door: lockpicks or break (as BANK-03). Panel: laptop (as BANK-02).
- **JWL-06** — Safe without the drill → "Needs a thermal drill". With it → "Drill the safe" (8 s) → two heavy cash bags.
- **JWL-07** — **Manager**: grab (0.5 s) → **alarm** ("The manager hit the panic button!"). Escort him to the safe → it opens in **15 s**.

### 3.6 Guards and cameras
- **SEC-01** — Walk into a guard's flashlight cone → "?" builds (faster up close); full → **alarm**. Break line of sight → it decays.
- **SEC-02** — A camera sweeping over you → its LED goes red, then the alarm. With the cameras disabled → nothing.
- **SEC-03** — During the alarm: guards chase and **catch** (cuff) you. A teammate holds E on you (3 s) → freed.
- **SEC-04** — The police timer (90 s) is visible to everyone. At 0 → FAILED, "The police arrived."

### 3.7 Civilians
- **CIV-01** — Walk past a civilian **empty-handed** → nothing happens.
- **CIV-02** — Carry a tool or loot (or grab someone) in front of one → a "!" fills (~1.5 s). Step out of sight before it's full → it fades.
- **CIV-03** — Let it fill → "!!", they **run to the nearest guard**; reaching him → **alarm** ("A civilian alerted security!").
- **CIV-04** — Catch a runner (grab, see HOST-01) before they reach a guard → no alarm.
- **CIV-05** — On any alarm → every civilian cowers (crouched, "×") and stops reacting.
- **CIV-06** — Clients see civilians move smoothly, and in the same place as the host sees them.

### 3.8 Hostages
- **HOST-01** — Hold E on a civilian (0.5 s, keep holding) → "Grab the customer/clerk/shopper". They follow you. Let go during CASING → they run to report (CIV-03).
- **HOST-02** — While A holds a civilian, B holds E on them → "Tie them up" (3 s) → tied, sitting, "TIED". A's hold ends.
- **HOST-03** — During the alarm, one player alone can tie a cowering civilian (3 s).
- **HOST-04** — E on a tied civilian → "Untie them" (3 s) → they run (CASING) or cower (alarm).
- **HOST-05** — T on a tied civilian → "Drag them" → they follow you; you're at carry speed and can't pick anything up. G → you put them down.
- **HOST-06** — The red **HOSTAGES** zone: bank = behind the counter, jewelry = the stock room. Drag 1 tied civilian in, then trip the alarm → the timer gains **+10 s**. More hostages → up to **+30 s** total. Moving one out and back → no extra time.
- **HOST-07** — Untie a hostage who counted, inside the zone → the timer **loses 10 s** (once).
- **HOST-08** — T on a **tied teammate** → drag them. On *their* screen they're pulled along smoothly. G drops them. Tied players add no time.

### 3.9 Restraints (players)
- **RES-01** — Hold E on a teammate (0.5 s) → grabbed (they can't move). A second player holds E on them (4 s) → tied. Anything they held drops.
- **RES-02** — Untie: one player, 5 s.
- **RES-03** — The grabbed player taps Space ~12 times (no tie in progress) → breaks free, then ~3 s of immunity.
- **RES-04** — `--dev-restraint-run` on a host with 2 clients → every step printed, and the same on every screen.

### 3.10 Roles, saboteur, objectives, results
- **ROLE-01** — 3+ players → exactly one saboteur. Each crew member sees one objective (green = loyal, yellow = chaos) on Tab, and the saboteur sees their task list. 1–2 players → no saboteur.
- **ROLE-02** — On the Jewelry Store, no one gets "Crack the vault" or "Grab both cash drawers"; "Secure 3 jewelry bags" and "Smash a display case" can appear. The saboteur's tasks are the store's.
- **ROLE-03** — Nobody can see anyone else's role or objective during the heist, and alarm messages never name a player.
- **ROLE-04** — The end reveal names the saboteur, each objective's result and the winner. Check it against what happened.
- **END-01** — Leave in the van (E, 2 s, needs cash > 0) → everyone in the green zone escapes. Only the saboteur in the van → FAILED.
- **END-02** — The whole crew (not counting the saboteur) caught or tied at once → FAILED.
- **LOG-01** — After each heist, the host's `heist_log.csv` gets one row with the right level, winner and alarm source.

### 3.11 Progression and the Locker (M8)
- **PROG-01** — Finish a heist → the results screen shows YOUR PAYOUT: your cut (half if you were left behind), the objective bonus if done, the saboteur's fixed pay, $500 job done, the total, XP, a rank bar, and RANK UP when it happens. Only your own lines.
- **PROG-02** — Leave mid-heist → you get nothing. A spectator who joined mid-heist gets nothing.
- **PROG-03** — Your rank shows as `[N]` next to your name for everyone.
- **PROG-04** — Esc at staging → **Locker**. Each item shows its rank and price. Buy one: the bank drops, and it's equipped. Not enough rank or cash → the button says why. No Locker mid-heist.
- **PROG-05** — Equip a mask and an outfit → the others see them, also players who join later. The host's van paint shows for everyone. A tool skin shows only in your own hands.
- **PROG-06** — Two windows on one machine with `--profile=a` / `--profile=b` → separate saves. Corrupt `profile.json` by hand → the main menu warns, and a fresh profile starts.

### 3.12 Difficulty and layouts (M9)
- **DIFF-01** — The host holds E on the tier sign under the job board → Easy, Normal or Hard. The banner shows it. Hard adds a guard. The police timer runs 120/90/70 s. The payout's take and job-done lines scale (×0.75/1/1.5).
- **LAY-01** — Play again a few times → guard routes and loot spots change, and sometimes the whole target is mirrored. The results show `Layout N (mirrored) · Tier`. `--seed=N` reproduces a layout exactly, also on a client.

### 3.13 New tools (M9)
- **NT-01** — **Keycard cloner**: walk up behind a staff member (dealer, clerk, mechanic) holding the cloner → "Clone their keycard" (2 s). If they turn and see you, their "!" fills. A loaded card opens one keycard door (1 s, quiet), then it's empty.
- **NT-02** — **EMP** (Q to throw) → cameras near where it lands go dark and lasers switch off for 20 s, then it's spent until Play again.
- **NT-03** — **Smoke** (Q) → a grey cloud for 15 s. Guards, cameras and civilians can't see you through it.
- **NT-04** — All ten tools fit on the rack (two rows), and their labels show only up close.

### 3.14 The Golden Ace (casino)
- **CAS-01** — The public entrance is under a camera; the staff door is locked (lockpicks or break it).
- **CAS-02** — Cage door: swipe a cloned card, force it (loud), or walk the **pit boss** to it → it opens in 12 s, and the grab trips the alarm.
- **CAS-03** — Count room: a keycard door, then **lasers**. Step in while they're live → alarm. The laptop on the security panel (cameras off) or an EMP turns them off.
- **CAS-04** — Crowded floor: carrying a tool past gamblers fills their "!".
- **CAS-05** — `--dev-tools-run --level=casino` finishes both ways.

### 3.15 Ironclad Depot
- **DEP-01** — The gate: bolt cutters (quiet) or force it (loud).
- **DEP-02** — The dispatch board (2 s) lights up the loaded truck for everyone.
- **DEP-03** — A truck: the spreader (10 s, quiet), the drill (12 s, loud), or nothing → "Needs a hydraulic spreader". An empty truck opens with nothing inside.
- **DEP-04** — The driver: escort him to his truck → it opens in 10 s, and the grab trips the alarm.
- **DEP-05** — Play again with new layouts → the loaded truck moves between A, B and C.

### 3.16 Takedowns, bodies, and pay phones (#184–#186, #193)
- **STL-01** — Behind a guard, unseen, empty-handed: "Hold F — Take down quietly" (1.5 s). He drops ("Zzz"); a guard 6 m away doesn't react.
- **STL-02** — In front of him: only "Take down (loud)" (0.5 s), with the hint. Guards within 10 m come to look; a civilian watching runs for help.
- **STL-03** — Start a silent takedown, let him turn round → it stops.
- **STL-04** — Leave him 45 s → he wakes and the alarm goes ("A guard came round and called it in!"). Tie him (E, 3 s) instead → he stays out; untie him → the alarm.
- **STL-05** — Drag a downed guard (T) out of a patrol's sight. Leave one in sight → the patrol stares, "?", then "A guard found someone tied up!". A civilian who sees him runs.
- **STL-06** — No F prompt on guards during the alarm; civilians still can be taken down.
- **STL-07** — A running civilian heads for the pay phone when it's nearer than a guard; "CALLING…" 4 s → "A civilian called the police!" and the timer starts 20 s short. Grab or take them down mid-call → no alarm.
- **STL-08** — Cut the line with bolt cutters (1 s, quiet) or rip it out (2.5 s, a guard 5 m away comes to look) → "LINE CUT"; civilians go to guards instead. Play again → it works again.
- **STL-10** — Rebind F in Settings and on a gamepad (LB): the prompt shows the new key/button.
- **STL-11** — Objectives: silent_pro (2 silent), line_cutter (cut before a call), brawler (one loud) succeed on the results screen.

### 3.17 Weapons (#198)
- **WPN-01** — Pistol and taser are on the van rack; with one in hand, F never offers a takedown.
- **WPN-02** — Pistol at a customer 6 m away: "Hold {F} — Hold them up" (0.6 s) → "HANDS UP" for 20 s, then they run for help. Tie them → they stay.
- **WPN-03** — Hold up a guard face to face → he kneels; after 20 s untied → "A guard you held up raised the alarm!". A patrol that sees him gets suspicious.
- **WPN-04** — Pistol at nobody in stealth: "Fire a warning shot" with the hint → "Shots fired!", nearby civilians cower. In the alarm: chasing guards nearby stop for ~4 s. 8 s before the next shot.
- **WPN-05** — Taser at a guard 5 m away → out cold 30 s; a guard 4 m away comes to look. During the alarm, a chasing guard is down ~10 s. After 3 uses: "taser (empty)", no prompt. Play again refills it.
- **WPN-06** — A remote client sees the prompts, "HANDS UP" and the kneeling guard, and hears the gunshot from across the level.

### 3.18 Casing: masks off, masks on
- **CAS-01** — Start a real heist (no dev run): banner "CASING…", HUD "UNMASKED — … Hold X to mask up", no mask on anyone.
- **CAS-02** — Unmasked: no E/F/T prompts on tools, loot, people or doors.
- **CAS-03** — Unmasked in the bank hall, in front of a guard and a camera: no "?".
- **CAS-04** — Unmasked in the back rooms: a guard's "?" fills slowly → "A guard caught someone snooping!".
- **CAS-05** — Hold X 1 s: the mask appears for everyone, the banner turns to STEALTH, and a guard who sees you gets suspicious as usual.
- **CAS-06** — Play again: everyone unmasked again. The tutorial and `--dev-*-run` start masked.

### 3.19 Robbery extras (#203–#207)
- **TAP-01** — Unmasked, walk past a camera: the banner says your face is on the security tapes. Masked: no.
- **TAP-02** — Masked, hold E on the tape recorder by the security panel 2.5 s: "TAPES TAKEN", the banner line goes away.
- **TAP-03** — Escape with your face on tape: the results show "Your face is on the security tapes" taking half your cut.
- **NEG-01** — In the alarm, drag a tied hostage out the front and let go: they vanish, the timer gains 15 s.
- **NEG-02** — 15 s into the alarm with someone tied: "NEGOTIATOR: release a hostage…" counts down. Release one in time: +25 s. Let it run out: −15 s, and another demand 30 s later.
- **NEG-03** — Play again: released hostages are back. The training warehouse has no negotiator.
- **MOB-01** — Get spotted by each customer in turn: one of them calls on the spot ("CALLING…") instead of running to the phone, even with the line cut.
- **MOB-02** — Tie that customer up and walk away for 12 s: they sneak a call. Stay close: they don't.
- **MOB-03** — F on a tied customer: "Frisk them", 1 s → "TIED · PHONE TAKEN" or "TIED · FRISKED". A frisked carrier never calls.
- **PLN-01** — In staging, the host holds E on the signs on the van's east side: "[x] Inside man (15%)" etc. A client gets "The host hires help here". The brief lists the hires.
- **PLN-02** — Start with all three hired: the office door is open, the phone says "LINE CUT", the recorder says "TAPES TAKEN". Escape: the results show "Hired help" taking 30% of each cut.
- **PLN-03** — Switch target at the job board: the hires are cleared. The depot has no inside man; the training warehouse has no board.
- **SUR-01** — A real heist (no dev flags): somewhere between 45 s and 2 min in, while sneaking, a banner line announces one surprise with a countdown: a patrol car (alarm now = half the police time), a shift change (guards slower to notice), or a power flicker (cameras dark 15 s).
- **SUR-02** — Trip the alarm first: no surprise. Dev runs and the tutorial never get one.

## 4. Release regression checklist

About 30 minutes, 3 people on LAN, before any build leaves the team. Tick every box or file a bug.

- [ ] `tools/check.sh` prints `CHECK PASSED` on the release commit, and CI is green.
- [ ] Fresh clone on a clean machine: `tools/setup.sh` → `tools/check.sh` pass. Assets are real files, not LFS pointers.
- [ ] SES-01, SES-02, SES-03, SES-04, SES-07
- [ ] CAR-01, CAR-03, CAR-05, CAR-06
- [ ] BANK-01, BANK-02, BANK-03, BANK-04
- [ ] JWL-01, JWL-03, JWL-06, JWL-07
- [ ] SEC-01, SEC-03, SEC-04
- [ ] CIV-02, CIV-03, CIV-05
- [ ] HOST-02, HOST-05, HOST-06
- [ ] RES-01, RES-03
- [ ] ROLE-01, ROLE-04, END-01, LOG-01
- [ ] PROG-01, PROG-04, PROG-05, DIFF-01, LAY-01
- [ ] NT-01, NT-02, NT-03, CAS-02, CAS-03, DEP-02, DEP-03, DEP-04
- [ ] One full heist on each of the four targets to the escape, and one ending in the police timer
- [ ] 15 minutes of play with no crash, no soft-lock and no "Node not found" errors in any console
- [ ] (From M6) one session over the internet, not LAN

## 5. Bug bash

A timeboxed group session to find bugs, not to play well.

- **When:** after each milestone's features land, before its epic closes. Also before the demo (M10) and each release candidate (M12).
- **Who:** everyone available, 3–6 people. One person is the **recorder**, and rotates.
- **How long:** 60 minutes of testing, then a 20-minute triage.
- **Charters:** pick one per person or pair, rather than "play around":
  - *Break the hand slot*: try to hold two things by any route (pick up, take, throw and catch, being tied, the job switch).
  - *Desync hunt*: compare host vs. client for every object that moves or changes state.
  - *Soft-locks*: get stuck in geometry; tie everyone; leave mid-action; quit during the reveal.
  - *Saboteur abuse*: can the saboteur end the heist alone, or reveal themselves by a UI tell?
  - *New feature focus*: the milestone's own cases from §3, then everything around them.
- **Logging:** every finding is a `bug` issue during the session (title `P0/P1/P2: …`). Duplicates are fine; triage merges them.
- **Triage:** the recorder walks the new bugs with the group: confirm the priority, link duplicates, assign the P0s right away. A P0 blocks the milestone.
- **After:** comment a summary on the epic: the charters run, the bugs filed (links), and the heist log rows.

## 6. Milestone playtests

### M4 Van tools (epic #51): "a 4-player playtest uses every tool"
On the bank with 4 players, cover over one or two heists: TOOL-01, TOOL-02 (the jammer), BANK-01 to BANK-04, CAR-03, CAR-05. Everyone should have used at least one tool, and the vault should have been opened both ways (drill and teller) across the session.

### M8 Progression & economy (epic #79)
PROG-01 to PROG-06 across a 3–4 player session. Note the payouts and ranks in the epic: are they in line with the economy sheet?

### M9 Content complete (epic #86)
On the Casino and the Depot with 4 players: all of CAS and DEP, NT-01 to NT-03, DIFF-01 on Hard, and LAY-01. Write down which ways in crews chose, and the heist log's alarm sources.

### M5 Levels + hostages (epic #58)
On both targets with 4 players: SES-03, SES-04 (a late join after a switch), all of JWL, all of CIV and HOST, and ROLE-02. The scripted runs already cover the gate, cases, safe and manager; this session is about the **people**: witnesses, interceptions, the two-person tie, dragging, and whether +10 s per hostage is worth the effort (an open question in the spec). Write down how many hostages crews actually took.
