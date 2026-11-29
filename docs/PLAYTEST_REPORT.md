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
