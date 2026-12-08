# Playtest report

> What has actually been observed in the running game, and by whom. Automated runs prove function, not fun. **No human playtest with real players has been recorded yet.**

## Tool puzzles (#627-#638): pending: human

**For humans** (#639): Claude does not run, simulate or tick these. A crew of 4 on the Branch Office and the Head Office.

- Is each puzzle fun the first time, and still fine the tenth? (The pins, the password, the circle, the pump, the phone's wires, tangle and rewire, the tapes, the jammer's wave, the drill's rock, the knot, the safe's dial.)
- Does each feel like its tool? Could you tell them apart with the art off?
- Practised length: 3-10 s each? Any that drag or feel trivial?
- Did you notice guards coming while in a puzzle? Did a cancel ever feel unfair?
- Did mistakes' costs (noise, sparks, squeaks, the clank, the whine) make you laugh, or annoy you?
- Easier timing, Hold instead and a gamepad: anything unplayable? Keyboard only?
- The laptop's sticky note: did anyone read it out to a teammate?
- The safe's dial: did turning by hand and listening for the click feel like cracking a safe? Was the waveform strip readable?

Automated cover so far: GUT per puzzle and the `puzzle_*` scenarios (headless and windowed), by Claude; they prove function, not fun.

## An easier bank (#874): pending: human

For humans to tick; an agent never ticks these. No bot can measure this change (K58): the crew bot is stuck in the hall on main, and the scripted stealth route doesn't react to being noticed.

- [ ] On Normal, does a careful loyal crew usually get away? Does the bank now feel too easy?
- [ ] With the slower "?" and witness meter, do players notice in time and back off?
- [ ] When the alarm rings, do the guards arriving one after another feel recoverable, not toothless?
- [ ] Do games now end more often on the Informant (caught red-handed or found out) than on the bank?

## The Informant (#511-#519): pending: human

For humans to tick; an agent never ticks these. The loop runs by script (`--dev-informant-run`: `done: 3/3`); none of this has been played by people.

- [ ] Does the informant feel like the main threat? Do crews talk about phones, the florist van and who's been where?
- [ ] Saboteur win rate in 4-player bank games: target 35-50 %.
- [ ] Is 4-8 minutes for the two missions right? Is the 25 s / 75 s sting window fair to both sides?
- [ ] Do crews actually leave someone behind, and how often do they get it wrong?

## Knock-downs (#416): pending: human

For humans to tick; an agent never ticks these.

- [ ] Are knock-downs funny or annoying?
- [ ] Is 4 s of immunity long enough?
- [ ] Is a thrown chair too strong against guards, given that it's loud?
- [ ] Does the blast knocking your own crew flat feel fair?

## Sprint collisions and double bonks (#417): pending: human

For humans to tick; an agent never ticks these. Checked by script only (session check D5, unit tests).

- [ ] Do two crewmates crashing into each other read as funny, or as a punishment for sprinting?
- [ ] Do players start sprinting into each other on purpose? Is that fun or griefing?
- [ ] Is a double bonk (two throws within 3 s) a satisfying payoff, or too easy a way to drop a guard?
- [ ] Is 1.5 s down about right?

## Knocked-out bodies (#409-#412): pending: human

For humans to tick; an agent never ticks these.

- [ ] Does a flung body read as funny, not grim?
- [ ] Is carrying a body (T, then walking at carry speed) too slow?
- [ ] Is being carried while knocked out (up to 10 s) fun or frustrating for the carried player?
- [ ] Does the wriggle (mash Jump) land, and is 8 taps right?
- [ ] Is T to pick up a body discoverable next to E to tie them?
- [ ] Windowed: do the limbs flop believably with the toon kit, without popping on clients?

## The Head Office, full runs (Grand Bank stage 6, #356): pending: human

The spec's stage 6 accept asks for two human playtests with 3–4 players: the median successful run 12–18 minutes, and at least one reel moment from a set piece in each. Claude can't run them. A timed checklist for the owner and two or three friends, two runs, about 50 minutes in all.

**Launch** (host; friends `--join=<host IP>`, or `--steam` / `--join-lobby=ID`): start normally, pick **The Prosperous & Unassailable Bank: Head Office** on the job board in the van, hold E on the radio. Run 1 on any layout; run 2 add `--seed=` a different even number (another renovation, open shortcuts and night).

| Minute | Do | Write down |
|---|---|---|
| 0 | Read the brief panel in the van (the night, the vault door, the time lock, the renovation) | Which line did each player read? Did anyone plan around the night? |
| 0–3 | Case it unmasked: walk in as customers, find the wall clocks, look down from the mezzanine | Did anyone find the master clock? Who noticed the renovation or an open shortcut? |
| 3 | Mask up and go | Which way in did you pick, and why? |
| 3–9 | The six layers: staff line, day gate, time lock, man-trap, vault door, cage | Time at each layer. Did anyone wait for the time lock's window, or wind the clock? |
| ~9 | **The vault.** Stop for five seconds and look round | Does it feel like the big moment? (gold shelving, the round door from inside, the drawers, the light) |
| 9–15 | Carry out: bags by hand, bars on the cart and the hoist | Time from the vault to the van per trip. Closing time (minute 12): did anyone notice the chime and the night guards? |
| end | The results screen | Run length, take, score line met? Which set piece made a blooper reel line? |
| after | Talk | What was the funniest moment? What dragged? Would you pick the Head Office over the Branch Office again? |

**Pass:** the median successful run of the two is 12–18 minutes; each run has at least one reel moment from a set piece; nobody was stuck behind a gate with no way out; at least two different ways in were used across the two runs.

**The timed check (#429): is the waiting fun?** Bots can measure how long a careful run takes against moving guards (`--dev-grand-run`, docs/PERFORMANCE.md "Grand Bank guard routes"), not whether the waiting is any fun. One player keeps a stopwatch with splits (a phone is fine) and calls them out:

| Split | When | Bots (crew 3, median) | Write down |
|---|---|---|---|
| A | Masks on (the first gate) | see PERFORMANCE.md | |
| B | In the vault (the door swings) | see PERFORMANCE.md | Longest single wait for a guard before it, and what you did (waited, threw something, took him down, went round) |
| C | Closing time (the chime, minute 12) | 12:00 | Were you still carrying? Did the night guards' rounds catch anyone out? |
| D | The van leaves | see PERFORMANCE.md | |

- After the run, each player answers: "the longest wait felt **tense / fine / boring**", and "did you ever know where a guard would walk next?" (patrol loops should be learnable).
- **Pass:** the run is 13–17 minutes; no single wait felt boring to more than one player; at least one player predicted a patrol and used it. If B comes well after the bots' time, note which guard held you up: that round may want a gap.

## Grand Bank, grey shell with gates (stage 2, #352): pending: human

The spec (section 9, stage 2) asks for the first human playtest here, before any dressing. Claude can't run it. A checklist for the owner and 1–3 friends, about 25 minutes in all.

**Launch** (host; friends `--join=<host IP>`, or the same with `--steam` / `--join-lobby=ID`):

```
"$(source tools/lib.sh; godot_bin)" --path . -- --host --level=grand_bank --seed=0
```

Add `--seed=2` for a second layout (a different day cash, vault lock and time-lock schedule). There is one guard (at the B1 checkpoint) and one head teller; everything else is empty rooms and gates.

| Minute | Do | Write down |
|---|---|---|
| 0 | Start the heist at the van. Nobody reads anything. | — |
| 0–2 | Everyone walks in by a different way (front door, mail door, scaffolding, the tunnel kiosk) | Time to the first locked door. Was it obvious it was locked, and what opens it? |
| **2** | **Stop. Each player, without moving: point at the street.** | Right or wrong, and how far off (degrees). Which storey they think they're on |
| 2–8 | Find the vault. The wall clocks say when the time lock opens | Did anyone look at a clock? Did anyone find the master clock (mezzanine, north wall, over the hall)? |
| 8–12 | Through the man-trap and the vault door. Try the wheel alone, then with two | Did the man-trap's "one at a time" make anyone laugh or swear? Did two on the wheel feel better than one? |
| 12–18 | Six bars on the cart, out by the hoist to the car bay, the van | Time from cage to van. Did the hoist bell, the cart in the man-trap or the slow bars (1.7 m/s by hand) feel fun or tedious? |
| **18** | **Point at the street again, from wherever you are.** | As above |
| 18–25 | Talk | What did you get lost looking for? What would you cut? Which way in would you pick next time? |

**Pass:** most players point within 45° of south at minute 2 and at minute 18; a crew reaches the vault inside 12 minutes; nobody stuck behind a gate with no way out.


### How
- Headless runs of every level (`--host --start-heist --perf=10 --log`).
- Every scripted dev run (`--dev-tools-run` ×4 targets, `--dev-stealth-run`, `--dev-tutorial-run`).
- Windowed screenshots: main menu, bank hall, casino entrance, a crouched view, the planning board.
- Nothing was played with real mouse or keyboard input. The screenshots are static views from `--start-at` positions.

### Observed (verified)
- **First launch** opens a privacy dialog (crash reports ticked, stats unticked) over the main menu.
- **Start of a heist:** the role card ("CREW", objective) appears centre-screen and covers the mask-up prompt (K1). The top banner shows 2–4 lines of state.
- **Spaces:** readable greybox; distinct counters, desks and doors; no ceilings (K2); every character is a capsule with a floating name label.
- **Crouch** (new) drops the camera to desk height; the view stays clean once own-body meshes are shadow-only.
- **Planning board:** three hires readable as a stacked list on the van's side.
- **Scripted runs:** every tool path, keyholder path, the stealth path and the tutorial finish without script errors.
- **Stability:** no runtime warnings or errors in any headless run.

### Not observed (needs humans)
- Movement and camera feel; whether crouch, walk and sprint distances feel fair.
- Whether players understand casing → mask up → act without being told.
- Saboteur deduction: do crews suspect the right person, and is it fun to be the saboteur?
- Pacing: boring stretches, the length of the police timer, whether surprises land.
- Whether the robbery extras (tapes, negotiation, phones, hires) add decisions or just add rules.

## 2026-11-29: Phase 3, input-driven scenarios (automated, by Claude)

Seven scenarios played the game through real input events: `docs/TESTING.md`, `docs/qa/phase3-capabilities.md`. A full jewellers heist, from the main menu to Play again, passed both windowed and headless.

**Observed:**
- A patient scripted player can't sneak a bank cash drawer out solo. The hall guard's loop covers the hall, and the alarm fills in 0.4–0.8 s once a masked player is seen.
- Loud escapes end at the van (K10).
- The office guard gets stuck in the hall (K11).
- Captions cover the results buttons (K12).
- The results screen of a failed heist says "Job done +$500", which reads oddly for a failure.

These are automation observations; they still need confirming with people.

## 2026-11-29: Phase 5, first-person feel (measured)

**Before:** the camera was rigid. It didn't move with steps, it didn't react to landing, and the field of view was the same at a walk and a sprint. Movement itself was already responsive: about 0.11 s to top speed (acceleration 40 m/s²), stick dead zones of 0.2, and crouch smoothed.

**After:** `CameraFeel`:
- a head bob that follows the distance walked (3.5 cm walking, 5.5 cm sprinting, 1.8 cm crouched);
- a landing dip of up to 14 cm that springs back within a second;
- +6° field of view at a sprint.

A "Camera motion" slider scales all of it, and 0% switches it off.

**Measured in the real game** (`movement` scenario):
- the view widens over 3° while sprinting;
- the camera dips while moving;
- the field of view returns to the setting after stopping.

**The same scenario at forced 30, 60 and 144 fps:** identical walk (4.5), sprint (7.0) and crouch (2.2) m/s, jump 0.95 m, and the crouch toggle registers at every rate.

**After the independent feel critique:**
- The bob now lands on the footstep sounds: 2 dips a second walking and 3.1 sprinting, the same as `footstep_audio.gd`.
- A crouched walk bobs a little. Before the fix it didn't bob at all, because a crouched walk reads as still.
- The interaction ray casts from the head, not the bobbing camera, so prompts don't flicker.
- Jumps forgive timing: a 0.12 s buffer and 0.1 s of coyote time. Verified: a press 0.08 s before landing jumps again (`movement` scenario).
- Heavy loot is slower to start (acceleration 18) and to stop (28).

**Deferred:** physics interpolation, so the camera doesn't step at 60 Hz on 144 Hz screens. That's a project-wide setting, so it goes to Phase 9 with measurements.

**Not observed:** whether the bob feels good or makes anyone queasy. That needs people.

## 2026-11-29: Phase 6, NPCs (automated)

**Navigation:**
- The guard and civilian steering bug behind K11 is fixed: they no longer walk at walls when a path bends.
- A guard pulled into the bank hall now walks back through the doorway into his office within 10 s (`test_guard_return.gd`, which fails on the old code).

**Temperaments:** civilians are calm, nervous, bold or nosy, picked per layout. While casing unmasked, looking at someone within 5 m tells you which.
- A nervous civilian's scream raises the alarm if a guard can see them. Otherwise nearby guards come to look, and the civilian calms down after 9 s.
- Nosy civilians don't hear through walls that guards can't.
- In the `crowd_read` scenario, seeds 0 and 2 read "Calm", seed 3 "Nervous" and seed 5 "Nosy". The suite runs it on seed 3 and checks for "Nervous".
- Before the fix, every layout read "Calm": civilians built by a level swap never got one. A unit test missed that, and the end-to-end scenario caught it.

**Cost:** unchanged. On seed 3, the jewellers take 0.63 ms process plus 0.78 ms physics with 7 civilians; the bank takes 0.59 plus 0.70.

**After the independent review:**
- Fixed: the scream state never ended; nosy civilians heard through walls; the steering could flip between two points; the stuck counter wasn't cleared.
- Made nervous a real threat near guards.
- The reviewer's main criticism stands: bold has no visible tell. A posture or bark per temperament is the next step and needs no art.

**Not observed:**
- Whether players notice and use the reads.
- Whether a screaming civilian feels fair.

Both need people.

## 2026-11-29: Phase 7, creative pass (automated)

- **K10 fixed.** The solo loud jewellers run escapes in 4 of 4 runs; it was 0 of 4. The van prompt now says how many are aboard ("1 of 1 aboard").
- **Gear perks (#231).** There are 5 perks, one equipped and locked in for the whole heist. Each changes a tactic. Unit-tested per perk; not yet tried by people.
- **A bust's payout line** reads "Consolation", not "Job done".
- **The creative review** is in `docs/audit/2026-11-29-creative-review.md`.
- **Add to the human playtest:**
  - Did reading the crowd change your plan?
  - Did your perk change how you played?
  - Was the bank fair solo?

## 2026-11-29: Phase 8, presentation (windowed screenshots, `docs/screenshots/phase8/`)

- **Ceilings (K2).** Before, the sky showed inside all four targets. With a shaded ceiling the interior went flat and dark, because sunlight was blocked and only ambient remained, and objects were harder to read. The shipped version hides the sky and casts no shadow, so the walls keep their shading. Casino windowed: 59 fps, frame p95 21.9 ms (baseline 58 fps); the ceiling's cost is not measurable.
- **Captions (K12).** On the results screen, the "[Van doors slam, engine roars]" caption sits at the top, under the status line, and both buttons are clear.
- **Menus** scale cleanly at 1024×768, 1280×720 and 1920×1080 (the canvas_items stretch).
- **After the independent review:**
  - The depot's ceiling covered the alley between its two buildings. Each building now gets its own ceiling, and the alley shows sky (`after_depot_alley.png`).
  - The role card stayed over the results screen. It now hides when the heist ends.
  - The results backdrop is darker (82%, was 65%), so the text reads over any scene.
  - The scenarios now also check that the captions don't overlap the Play again button.
- **Still open:** the role card plus the stacked status lines dominate the first seconds of a heist. That belongs to the #225 owner's banner design.
- **Flashing:** checked, nothing to change. `lighting.gd` already keeps every flash and pulse under 3 Hz, and the alarm also reads from motion, sound and the HUD.
- **Not done here, because others own them:** audio direction and adaptive music (#71, #72, #120, WildE-dev) and the UI art pass (#73).

## Human playtest protocol (draft, to run first)

- **Who and how:** 4 players, 3 heists each on the bank. Then a 10-minute interview.
- **Measure:**
  - time until the controls are understood;
  - time until the first mask-up;
  - objective comprehension (ask: "what was your goal?");
  - boring or confusing moments (note the timestamps);
  - completion and abandonment;
  - favourite and most frustrating mechanic;
  - "would you play another round right now?";
  - "Could you tell who was nervous or bold before reading them?" (temperament tells, #276; ask before they've used the read prompt);
  - one memorable story from each player.
- **Record:** `--log` output and the heist log; screen capture if consented.
