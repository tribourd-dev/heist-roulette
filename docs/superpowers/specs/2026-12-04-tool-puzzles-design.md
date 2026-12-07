# A puzzle of its own for every tool (design)

> Date: 2026-12-04 · Status: approved by the owner 2026-12-04, with the proposed answers below · Issue #627, epic #640 (tasks #628-#639) · Changes the tool paragraphs of `docs/DESIGN.md` §5 and closes `docs/KNOWN_ISSUES.md` K6. Build plan: [`../plans/2026-12-04-tool-puzzles.md`](../plans/2026-12-04-tool-puzzles.md).

## Why

Owner request, 2026-12-04: the minigames aren't very good. They should be unique to each tool and fun, like a wiring task for fixing a cut phone line.

What the game has today:

- **One gauge for everything.** Lockpicks (3 pins), the laptop on the security panel (2 handshakes), the security tapes (1 eject) and tying someone up (1 knot) all show the same gold gauge: a needle sweeps and you press E in the sweet spot (`scripts/gameplay/skill_checks.gd`, #228, #279). The Grand Bank's doors and terminals reuse it. Once you've done one, you've done them all.
- **Plain holds.** Bolt cutters (chains, the phone), the glass cutter (cases, skylights), splicing and rewiring a phone (#512), the jammer and frisking are "hold E and wait" (K6).
- **Two good ones.** The drill heats, bucks and jumps off the work unless you ease off, and a teammate can brace it (`drill_heat.gd`). The safe by ear is ruined by any noise nearby, so the crew has to shut up (`safe_ear.gd`). Both have character and are kept, with polish.

## Intent

Every tool gets a **short puzzle with its own verb**: you match wires to splice a phone, catch bouncing pins to pick a lock, deduce a password for the laptop, trace a circle with the glass cutter. A practised player finishes in a few seconds. A fumble does something funny in the world (a spark, a *boing*, a squeak a guard hears) and costs a little time, never the heist.

The puzzles are a moment of focus inside a heist, not a break from it: the world stays on screen around the panel, guards keep walking, and the crew still has to watch your back.

## Pillars this serves

- **Fun first:** each tool feels like itself; the tenth lockpick is still a small game, not a wait.
- **Comedic caper, fictional abstractions:** toy mechanisms (springy pins, a cartoon password, wires labelled "Gary's kettle"), never real lock, alarm or wiring procedure.
- **Co-op and paranoia:** some puzzles reward talking (the laptop's sticky note), every fumble is noise the crew hears, and fumbling *on purpose* is a deniable thing a saboteur can do.
- **Responsiveness:** the panel opens on the press, answers every input at once, and closes the moment something in the world needs you.

## Anti-goals

- **Long puzzles.** No puzzle should take a practised player more than about 1.5 times the hold it replaces (table below). The one exception is the laptop, whose sticky note brings it back under. The heist's pacing stays as it is.
- **A puzzle that can fail the heist or lock you out.** A fumble costs noise or seconds; you can always try again. No fumble trips the alarm by itself.
- **Real procedure.** Nothing that teaches how a real lock, alarm, phone line or camera is defeated.
- **The same verb twice.** If two puzzles end up played the same way, one of them changes.
- **Leaking roles.** A puzzle is the same for every player; nothing about it is different for the saboteur, and nothing is shown only to them.
- **Bots doing puzzles.** Dev runs and tutorial bots keep the plain `request_interact` they use today.

## Rules

### The puzzle panel (shared, #628)

- **Opening.** An interaction offer gets a `"puzzle"` key (`"wires"`, `"pins"`, `"password"`, ...), next to today's `"pins"`/`"beat"`. Pressing interact on it opens the panel; there is no holding E. The toggle-hold setting (`_toggle_mode`) has nothing to toggle here.
- **Looks.** A 2D panel built in code (`scripts/ui/tool_puzzles/`) over the middle ~45 % of the screen. The rest of the screen shows the world, live; the camera stops turning. The mouse is freed while the panel is open and captured again when it closes.
- **Closing.** Interact again, Esc (it closes the panel instead of opening the pause menu), or any movement key closes it. So do being grabbed, tased, knocked down or cuffed, the alarm going off, and the target becoming unusable (opened by someone else, the tool dropped or taken). After the alarm the panel can be opened again at once; the alarm only interrupts. A guard's warning nearby (#379) pauses the puzzle's clock but doesn't close it.
- **Progress (a new rule).** Today `player.gd` clears the pins (`_pick`) as soon as you look at another target. Puzzles instead keep discrete steps (wires connected, pins set, password symbols locked in, tapes ruled out) per player and target until Play again. Continuous gestures (a half-traced circle, a half-pumped cut) keep their progress for 10 s after closing, then reset.
- **Reopening and the minimum.** (Changed in #628 after its QA review: counting steps let a fast player be refused after a reopen and let a modded client bank steps in chunks.) The host times how long the puzzle has been **open** at that target, added up over every opening by the same player, on its own clock, and accepts the solve once that total reaches the puzzle's **min** (table below) less `HoldGate`'s jitter slack, counted once. A player who closed with 3 of 4 wires in already has most of the minimum behind them. Reports of steps only animate the worker's mark. There is no age limit on an opening, and the solve must come from within `HoldGate.MOVE_LIMIT` of where the current opening began. A solve or Play again clears the total. Continuous puzzles use the same rule.
- **Seeding.** Each puzzle's layout is a pure function of `(puzzle id, target id, layout seed)`, so every peer would build the same one and tests can replay any of them. Two different targets on the same night get different layouts.
- **Rules are pure.** Each puzzle is a small rule class (`state`, `input -> new state`, `solved?`, `mistakes`), with no nodes, so it can be unit tested and run by a scripted solver. The panel only draws it and feeds it input.
- **Seen by the others.** While a player has a panel open, their public state says which target they are working on; every peer shows their held tool working at the prop (a placeholder bob and a tick per input). Mistakes are host events, so every peer sees and hears the spark, *boing* or squeak at the prop.

### Networking and trust

- **Judged where it's played**, like today's pins and knot: the player's machine runs the puzzle and sends `request_interact` when it is solved, and reports each mistake to the host as it happens.
- **The host enforces time and place** through `HoldGate`: the client reports the start when the panel opens (`request_hold_start`), and the host accepts the solve only after the puzzle's **minimum time** (table below) and within `HoldGate.MOVE_LIMIT` of where it began. A forged instant solve is refused.
- **The host owns the costs**: the noise (`heist.make_noise`), lost seconds, the lemon's snap, the slack in a knot. A modded client could skip reporting a mistake, as it can skip a pin miss today; the minimum time still holds. That's accepted for a co-op party game.
- **Mistake reports are rate-limited.** The host accepts a mistake only from a player with an open start at that target, and at most 2 a second; anything else is dropped. So no client can make phones ring or sparks fly on demand.
- **Scripted actors are exempt.** Dev runs and tutorial bots call `request_interact` without a start (as `jammer.gd`'s `hold_ok` and the tutorial's `rec.request_interact("tapes")` do today); the new minimums don't apply to them, exactly as the holds' don't today.
- **Host-timed actions stay host-timed.** The knot (`hostages.gd`) and the drill (`drill_heat.gd`, `skill_checks.gd` jams) keep the host's clock; the client sends the result of its part as it does for the knot today, with the host's wait extended to fit the new input.

### Accessibility and input

- **Easier timing** (existing setting) applies to every puzzle: larger targets, wider tolerances, slower motion, no precise timing needed. Each puzzle's section says what it changes.
- **Hold instead** (new setting, off by default): every puzzle becomes the plain hold it replaced, at 1.5 times that hold's time. For players who can't use fine mouse control. It is public in the player's profile, like perks, so it gives nothing away.
- **Gamepad.** Every puzzle is playable with a pad. Puzzles have a few discrete targets, so the left stick snaps between them; gestures use a stick (the circle) or a trigger (the cutters).
- **Colour.** Anything coded by colour also has a shape or a symbol (wire ends, password symbols, tape channels).
- **Sound.** Anything you need to hear also shows on screen (the safe's click as a waveform, the lockpick's trembling as a wobble, the drill's clank as a flash).

### Lemon tools and perks

The lemon rules (#336) keep working through the puzzles: lemon lockpicks snap on the third wrong pin; the lemon laptop blue-screens when the panel opens, until smacked (on the bank's security panel only, as today: `lemon_tools.gd` checks the target `"panel"`, not the Grand Bank's terminals); lemon bolt cutters squeak when a cut starts (`SQUEAK_RADIUS`); the lemon drill sticks at full heat. Perks are unchanged; none touches the puzzles.

### The puzzles

Times: **hold** is today's hold; **practised** is the target for a player who knows the puzzle; **min** is what the host enforces (`HoldGate`).

| Action | Verb | Hold | Practised | Min |
|---|---|---|---|---|
| Splice a cut phone (#628) | Drag wires to their partners | 5 s | 4-6 s | 2.5 s |
| Rewire a ripped phone (#633) | More wires, then clip the handset | 10 s | 7-10 s | 5 s |
| Cut the phone (#633) | Follow the tangle by eye, snip one | 1 s | 1.5-2.5 s | 0.8 s |
| Lockpicks (#629) | Push each pin to its height and feel it set | 3 s | 3-4.5 s | 2 s |
| Laptop on a panel or terminal (#630) | Deduce a password | 4 s | 4-6 s (1.5 s with the note) | 1.5 s |
| Glass cutter: case, skylight (#631) | Trace a circle | 3-4 s | 3-4 s | 2 s |
| Bolt cutters on a chain (#632) | Pump the handles smoothly | 2 s | 2-3 s | 1.5 s |
| Security tapes (#634) | Find the right tape | 2.5 s | 2-4 s | 1.2 s |
| Tie someone up: the knot (#635) | Over, under, through | a press | 1.5-2.5 s | host-timed |
| Jammer (#636) | Tune two knobs to a wave | 1 s | 1.5-2.5 s | 1 s |
| Drill jam (#637) | Rock it free, side to side | 1 s hold | 1-2 s | host-timed |
| Safe by ear (#637) | Turn the dial, catch the click | 6-10 s | as now | host-timed |

#### Splice a cut phone: wires (#628)

- 4 wire stubs on the left, fixed; their 4 partners on the right in a seeded order. Each pair shares a colour **and** an end shape (round, square, triangle, star).
- Drag a stub's end onto a partner. A match clicks in and stays. A wrong match **sparks**: a zap at the phone (a 3 m noise), the wire springs back, and the puzzle clock loses 0.5 s.
- Solved when all 4 are in. Connected wires stay connected if you close the panel.
- Easier: partners highlight when you hover a stub with the right one.
- Pad: the stick picks a stub, then a partner.

#### Rewire a ripped-out phone (#633)

- The wires with 6 pairs instead of 4 (same rules), then **clip the handset**: drag the dangling handset onto the cradle. Dropping it short clatters (a 3 m noise) and it swings back.
- Ends with today's `REWIRE_NOISE` clunk. The repair sign (#512) is unchanged.

#### Cut the phone with bolt cutters (#633)

- A tangle of 4 wires runs from the wall box down to 4 snip points. Only one of them comes from the phone's socket; follow it by eye through the tangle (seeded) and snip at its end. No reading: it's a different verb from the tapes, and needs no translation.
- The right one: the line is dead. A wrong one: **the phone rings** once, loudly (today's `NOISE_RADIUS`, 8 m), that wire is gone, and you pick again. Snipped wrong wires stay gone for the rest of that attempt; the puzzle is fresh after a repair or Play again.
- Easier: hovering a wire highlights it along its whole length.
- Pad: the stick picks a snip point, A snips.
- As built (#633): 4 wires as cubic curves with seeded control points; a layout is rolled again until no three wires bunch at one height, none graze without crossing, crossings are steep, and the phone's wire crosses at least one. The tangle's minimum is 0.8 s; the lemon cutters squeak at the first snip (`ToolPuzzles.LEMON_ON_STEP`). Every phone offer carries `"rev"` (its repairs): after a repair the tangle, the splice and the rewire are fresh wiring, and kept progress is forgotten. The rewire's handset must be let go within 7 % of the panel's width of the cradle (14 % made easier); its minimum is 5 s.

#### Lockpicks: push the pins (#629)

- 3 springy pins (`PINS`) in a cartoon cylinder. Each has its own height, seeded. Drag a pin up with the mouse: it gets stiffer, and as it nears its height it trembles and the pick wobbles (a feel, not a marked line). Let go inside its height band and it **sets** with a click. No timing: it's about how far, not when.
- Let go too low and it simply drops back. Push **past** its height and it springs: *boing*, and one pin already set pops out with it (no noise; `MISS_COST` of time).
- One pin is "binding" at a time (seeded order), shown by it being the only stiff one; the others flop. Pushing a floppy pin does nothing.
- An overshoot counts as a missed pin for the lemon's snap.
- Easier: a wider band, and a faint mark at each pin's height.
- Pad: the stick picks a pin, the right trigger pushes it (how far it's pulled = how high).
- Replaces `"beat": "pick"` on bank office doors and the Grand Bank's doors (`gb_door.gd`). The Grand Bank's deposit boxes (`deposit_roulette.gd`) are a plain 4 s hold and stay one: a puzzle on every box would drag.

#### Laptop: the password (#630)

- The password is 3 **different** symbols from a set of 5 cartoon icons (a cat, a cactus, a rubber duck, a donut, a sock), seeded per target. No repeats.
- Pick 3: the third sends the guess (built in #630; no Enter key, so the pad needs no Start, which pauses). A symbol in the right place **locks in** green and stays for the next guess; one in the password but elsewhere shows yellow; one not in it is greyed out of the picker. A wrong guess beeps and locks the keyboard for 0.5 s.
- With locking and greying, a good guesser needs about 3 guesses; a solver run over every possible password measures the worst case, which must be at most 4. A practised player is done in about 4-6 s. That's the one puzzle allowed past 1.5 times its hold, because of the note:
- **The sticky note:** a sticky note near the terminal shows the password (placed from the seed on a wall within 3 m of the terminal, in its own room, found by rays from the terminal: `StickyNotes`, #630; a `WorldSign`, #574; the password as the symbols' names, so it translates and reads out). With it, the laptop takes 1.5 s, and reading it out over voice is the intended co-op moment. The note comes first on the bank and the Grand Bank; other targets get theirs later (a follow-up task), and the puzzle works without one.
- Easier: green and yellow also show a tick and a dot; no lockout.
- Pad: the stick picks a symbol, A adds it, B takes the last one back.
- Replaces `"beat": "hack"` on security panels and Grand Bank terminals. The lemon's blue-screen comes first, as now.

#### Glass cutter: trace the circle (#631)

- A dotted circle on the glass. Hold the mouse button and go round it with the cutter wheel, either way.
- Drifting outside the tolerance fills a **crack meter** and leaves a scratch. A full meter makes a loud **crack** (an 8 m noise), the cut so far is lost and the meter empties. It never smashes the case or trips its alarm.
- Once the circle is closed, a suction cup appears: click it and the disc pops out.
- Easier: double the tolerance, a slower meter.
- Pad: circle the left stick; the trigger holds the wheel down.
- Display cases (`display_case.gd`), skylights (`skylight.gd`) and the glass doors and windows built on them (`glass_door.gd`).
- As built (#631): off the line means more than 10 % of the radius (20 % made easier); the meter fills in about 0.6 s off it (1.25 s made easier) and drains slowly on it; a skylight's crack is heard in the room below, like its kick. The wheel bites at up to one turn in 2.6 s and skips (scores nothing) when rushed, which puts a practised cut, pop included, at about 3.2 s.

#### Bolt cutters on a chain: pump (#632)

- The handles on screen. Drag the mouse **down** to squeeze, **up** to open; each full squeeze bites a little further (4 squeezes cut it).
- Squeezing **too fast** (over a speed limit shown as a strain bar) makes the cutters **squeak** (a 6 m noise) and the bite slips back half a step. Smooth and steady is quiet.
- The lemon bolt cutters squeak on the first squeeze anyway (`SQUEAK_RADIUS`, as now).
- Easier: a higher speed limit.
- Pad: pull and release the right trigger.
- Chained gates and every bolt-cutter obstacle except the pay phone (which has the tangle).
- As built (#632): every `ChainedGate` (gates, hatches, the bullion cages). A squeeze bites at a seeded point (85-95 % shut) and only after the handles were opened past a quarter; the limit is seeded (1.6-2.0 handle travels a second, smoothed over 0.1 s of real time; 1.6 times that made easier). The lemon cutters squeak on the first squeeze of each opening (`PuzzleHost` calls `LemonTools.on_hold_start` at the first bite or squeak reported, not when the panel opens).

#### Security tapes: the right tape (#634)

- The recorder's display shows tonight's channel and time ("CH 3 · 22:00", seeded). A shelf of 8 tapes with labels: the right one, and near misses and jokes ("CH 3 · Dave's birthday", "CH 2 · 22:00", "Do not watch").
- Click a tape to eject it. The right one: done. A wrong one plays a silly clip on the monitor for a moment (no noise; 1 s of the puzzle clock) and is crossed off.
- Each label has a channel symbol as well as text.
- Easier: the shelf has 5 tapes.
- Replaces `"beat": "tapes"` (`tape_recorder.gd`).
- As built (#634): 4 channels (the wires' shapes and colours), 6 hours. The shelf holds tonight's tape, 2 on the right channel at another hour, 2 at the right hour on another channel, and 3 jokes on any channel; Easier keeps tonight's, one of each near miss and two jokes. A wrong tape locks the panel 1 s (Easier too); minimum 1.2 s; `tape_wrong` makes no noise.

#### Tying someone up: the knot (#635)

- At the knot (host-timed, `KNOT_MIN`-`KNOT_MAX` into the tie), the panel shows the rope and three arrows in a seeded order: **over** (up), **under** (down), **through** (right). Flick the mouse (or the stick, or press the arrow keys) in that order.
- The hostage wriggles: a slack bar fills on its own over 4 s, and a wrong flick adds a third of it. A full bar is today's slip: the hostage yelps (`YELP_RADIUS`) and the tie loses `KNOT_SLIP`.
- The host's `KNOT_WAIT` grows to fit (proposed 5 s).
- Easier: the slack fills over 7 s and a wrong flick adds a sixth.
- As built (#635): the mouse stays captured (the knot is a hold, not the tool puzzles' panel); its relative motion over 40 px within 0.15 s is a flick, and the view holds still. The host waits 7.5 s (`SkillChecks.ROPE_WAIT`), not 5 s, to cover Easier's 7 s of slack; the safe by ear keeps the needle and its own `KNOT_WAIT`.
- Only tying people (`hostages.gd`). The Grand Bank's rope (`gal_rope.gd`, tying a rope to a rail, a plain 3 s hold) stays a hold: there's no one to wriggle.

#### Jammer: tune the wave (#636)

- After aiming at a camera as now, the panel shows the camera's signal as a wobbling wave and yours beside it, with two knobs: **speed** and **height**. Drag the knobs until the waves match within tolerance, and hold the match for 0.5 s.
- No match within 4 s: a feedback whine (a 3 m noise) and the jammer's recharge is 15 s longer. You can try again on its next charge.
- The target stays locked once the panel opens; the host rechecks range on the solve, as now.
- This makes jamming 1.5-2.5 s instead of 1 s, with the camera view held still. That's wanted: you jam a camera from out of its sight, and a moment's fiddling is the tool's character. The knobs start near the answer (seeded) so it stays short.
- Easier: a wider tolerance, 7 s.
- As built (#636): the knobs are 0-1; the tolerance is 0.05 on both (0.09 made easier) and each starts 0.12-0.25 off. The 4 s count the screen's open time (paused by a guard's warning) and are kept per camera through closing, winding back 0.2 s a second while shut, so stepping away doesn't buy a fresh try; a match still held when they run out may finish; a whined try is never restored. Hold instead is 3 s (`ToolPuzzles.HOLD_INSTEAD_LEAST`): 1.5 s would beat tuning with none of its risk. The whine is 15 s added to the item's recharge (from 0 when charged), which turns the offer into "recharging" and closes the screen. Minimum 1 s. On opening the host checks what the solve does, range from the eyes (8 m plus 1.5 m slack) and no wall between (`PuzzleHost` asks the provider's `puzzle_reach_ok` and `puzzle_position`). The arrow keys work every panel's puzzle instead of closing it (they are move keys too).

#### Drill jam (#637, polish)

- When the drill jams, the panel shows the bit stuck in the door. **Rock it free**: drag the mouse left and right; each full swing loosens it a notch, and 3 swings free it. No timing; swinging hard and fast makes the drill clank (a 6 m noise) without loosening it faster.
- Inside the jam window as now (`JAM_WINDOW`, `LATE_PENALTY`). Heat, the jump-off and bracing are unchanged.
- Easier: 2 swings, no clank.
- Pad: the left stick side to side.

- As built (#637): the only `SkillChecks` drill jams are the armoured trucks' locks (the vault's drill is `DrillHeat`, whose jump-off is unchanged). A swing is from beyond 85 % one side to beyond 85 % the other; one quicker than 0.15 s (timed from leaving the end, not from arriving at it) clanks and locks the panel 0.5 s. Minimum 1 s; Hold instead is the old 1 s hold times 1.5. The pad swings at most 3.5 swing-widths a second (a swing in 0.24 s), so it never clanks. The jam window is 8 s (was 5 s, sized for a 1 s hold). On the host a lock clanks at most once a second. Turning Easier on between openings frees a half-done jam at two swings (accepted, like a client claiming Easier).

#### Safe by ear (#637, polish)

- The dial turns with the mouse (drag sideways) instead of turning by itself; the direction to turn alternates per tumbler. The click still comes at a seeded point, and a press then catches it.
- A thin waveform strip under the dial shows the click for players who can't hear it.
- Noise still masks the click, exactly as now. Host-timed as now.
- As built (#637): the click still comes after `TURN_TIME` of turning (not a seeded point: the dial's tests and dev runs time on it). The player's machine says "by hand" as the listening starts and reports turning ten times a second; the host turns the dial only within 0.3 s of a report of the tumbler's own direction (right, left, right), on its own step clock. Without "by hand" (scripted actors, dev runs, bots) the dial turns itself as before. The dial's panel sits at the bottom of the screen, under the HUD's needle gauge; the right stick turns it on a pad.

### Frisking

Frisking stays a quick hold in this epic. See the open questions.

### What happens to today's gauge

The pins' rules (`SkillChecks.pick_step`, `stop_prompt`, the `"beat"` key) go in #638, once nothing uses them. Three things stay:

- **The HUD's gauge drawing** (`interact_gauge`): the cuffs' wriggle draws through it (`player.gd`, "NABBED! Mash ... to wriggle free!"), and so does the safe's press-in-the-gold (`safe_ear.gd`, `player.gd` `_knot_beat`).
- **The knot's needle helpers** (`needle_at`, `zone_centre`, `pin_hit`) while the safe uses them.
- **The drill's jam rules** (`drill_offer`, `drill_use`).

**The tutorial** teaches the gauge in part 3 (the tapes) and part 4 (the knot). Each puzzle's PR updates the tutorial lines for its own action and runs `--dev-tutorial-run` for that part, so the tutorial never teaches a puzzle that's gone.

### UI

- The panel's title is the action ("Splice the line"), with one line of help under it the first time a player meets each puzzle ("Drag each wire to its partner"), then never again (stored in the profile; a save-compatible new key with a default).
- Mistakes show at the prop for everyone (spark, *boing*, crack, squeak). The player's own panel shakes a little.
- The blooper reel (`blooper_reel.gd`) gets the best fumbles: the phone ringing, the shattered crack, the third spark.
- All text through `tr()`, then `python3 tools/i18n/extract.py`.

### Assets (record in `docs/ASSET_MANIFEST.md`, don't generate)

Placeholders are drawn in code. Needed later:

- Sounds: wire click-in, spark zap, *boing*, keyboard clack and error beep, glass scratch and crack, suction pop, cutter squeak and snap, tape clunk, rope creak, knob whine, drill clank, dial ratchet, phone ring (one ring).
- 2D art for each panel: the wires and phone box, the pin cylinder, the laptop screen and five symbols, the glass disc, the cutter handles, the tape shelf and labels, the rope, the jammer's screen, the dial.
- A third-person "working at it" pose per tool (an animation note for when rigs exist).

## Measurable acceptance criteria

Automated (unit tests, scenarios, dev runs; `tools/check.sh` → `CHECK PASSED`):

1. **Every action in the table has a puzzle.** A test walks every offer that today has `"pins"` or is one of the listed plain holds and finds a `"puzzle"` key (or, for host-timed ones, the new input). No two table rows share a verb (checked by review against this table).
2. **Seeded.** For each puzzle, the same `(id, target, seed)` gives the same layout twice; over 20 seeds, two different targets differ in at least one property.
3. **Always solvable.** For each puzzle, a scripted solver solves 200 seeded layouts; a sloppy solver (mistakes on purpose) still solves each one, however many mistakes it makes. With Easier timing, a solver with twice the timing error still solves it.
4. **Costs as written.** Each kind of mistake makes the host do exactly the cost in its section (noise radius, seconds, knot slip), and none of them trips the alarm, opens the barrier or locks it.
5. **Host checks.** A solve sent before the minimum time is refused; one at the minimum is accepted; one from beyond `HoldGate.MOVE_LIMIT` is refused. Time open adds up over reopenings, and reopening in short chunks is no faster than one sitting. Mistake reports with no open puzzle at that target, or over 2 a second, are dropped.
6. **Closing.** A grab, a taser hit, a knock-down, the alarm, a movement key, Esc and the target opening for someone else each close the panel; discrete progress is kept and continuous progress reset after 10 s, as written.
7. **Lemons.** The lemon lockpicks snap on the third overshoot; the lemon laptop blue-screens before the password on the bank's panel; the lemon cutters squeak on the first squeeze; the lemon drill sticks.
8. **Real input.** One `--scenario` per puzzle solves it with real mouse and key events, including at least one mistake; the wires and lockpicks scenarios also run with joypad events. `skill_beats` is updated to the new puzzles.
9. **Under lag.** A joined client under 150 ms lag splices a phone and picks a lock (session check, like section E), and the host and the other client see the result.
10. **Nothing else breaks.** `--dev-tools-run` (bank and jewelry), `--dev-stealth-run`, `--dev-informant-run` (`done: 3/3`), `--dev-restraint-run` and `--dev-tutorial-run` (all parts) still pass.
11. **Hold instead.** With the setting on, each action is the plain hold at 1.5 times, and the host's minimum follows it.
12. **Cheap.** An open panel costs under 0.5 ms a frame (`--perf`, windowed).
13. **Translated.** `python3 tools/i18n/extract.py --check` passes.
14. **Practised time, measured.** A "practised" scripted solver with human-like input (250 ms reaction, capped mouse speed, no mistakes) finishes each puzzle inside its practised band in the table, and within 1.5 times its hold (the laptop with its note). The password's worst case over every password is at most 4 guesses.
15. **Responsive.** The panel opens on the frame after the press, and answers input within one frame (16 ms).
16. **Others see it.** On LAN, a fumble's effect at the prop shows on every other peer within 200 ms.
17. **The world shows.** A `--shot` with a panel open shows the world on both sides (the panel at most 45 % of the screen's width).
18. **The gauge's other users.** The cuffs' wriggle bar and the safe's press-in-the-gold still draw and work after #638.
19. **The tutorial.** Each puzzle's PR runs `--dev-tutorial-run` for the part that teaches its action (part 3: the tapes, part 4: the knot and the panel) and passes.

For humans (playtest items in #639: labelled for humans, not simulated or ticked by Claude):

- Is each puzzle fun the first time, and still fine the tenth?
- Does each feel like its tool? Could you tell them apart with the art off?
- Are the practised times right, or does anything drag or feel trivial?
- Did you see guards coming while in a puzzle? Did a close ever feel unfair?
- Did fumbles make you laugh or annoy you? Did anyone fumble on purpose?
- Did anyone read the sticky note out to a teammate?
- Easier timing, Hold instead and the gamepad: anything unplayable?

## Decisions (approved 2026-12-04)

The owner approved the spec with the proposed answers:

- **2D panel**, over the middle of the screen with the world live around it (not in-world 3D).
- **Frisking** stays a quick hold.
- **The sticky note** goes on every target with a panel or terminal, on every difficulty: the bank and the Grand Bank first (#630), the others in a follow-up.
- **Hold instead** costs 1.5 times the old hold.

Still open (decide during #638, no blocker): should puzzle fumbles count towards the crew award `butterfingers` (`blooper_reel.gd`)?
