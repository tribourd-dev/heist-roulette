# Playtest report

> What has actually been observed in the running game, and by whom. Automated runs prove function, not fun. **No human playtest with real players has been recorded yet.**

## 2026-11-29: Phase 1 baseline (automated and windowed observation by Claude)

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
  - one memorable story from each player.
- **Record:** `--log` output and the heist log; screen capture if consented.
