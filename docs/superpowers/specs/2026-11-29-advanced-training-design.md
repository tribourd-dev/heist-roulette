# Advanced training — design

> Date: 2026-11-29 · Status: approved by the owner. Issue #232 (gameplay audit P10). Builds on the tutorial spec (`2026-11-29-tutorial-heist-design.md`). Anything marked **[call]** is the author's proposal and can be overruled in review.

## Intent

The tutorial teaches the original basics. Since then the game has grown casing (start unmasked), masks, security tapes and takedowns, and new players meet them cold in a real heist. The audit's complaint was "system sprawl versus onboarding". The owner chose a **separate "Advanced training"**, so the first-launch tutorial stays short, and players come back when they need the rest.

## Goals

- A main-menu button, **"Advanced training"**, under "Tutorial" (tooltip: "Masks, tapes and takedowns, about 5 minutes"). It hosts a solo session of the practice warehouse that starts at a new **Part 3**.
- Part 3 teaches: start unmasked (casing), mask up, take the security tapes, and a quiet takedown.
- Parts 1–2 and the first-launch prompt are unchanged. Part 2's closing line also says "Advanced training is in the main menu when you want it." **[call]**
- Finishing Part 3 gives tutorial XP once, saved in the profile (`advanced_done`). No new item **[call]**.

## Non-goals

- Changing Parts 1–2 (beyond that closing line).
- Bots in Part 3 **[call]**: it's about the player. In co-op, anyone can do a step, as in the other parts.
- Teaching weapons, phones, hostages or negotiation. Those are possible future chapters.

## Approaches (chosen by the owner)

| | Approach | Trade-offs |
|---|---|---|
| A | Part 3 straight after Part 2, in the same session. | Least new UI, but the first-launch tutorial gets longer. |
| **B** | **A separate "Advanced training" entry in the main menu, starting at Part 3.** | The first tutorial stays short, and players come back when they need it. Needs a menu button and a way to start at Part 3. |

**Picked: B (owner).**

## Part 3, step by step

The same prompt, hint and skip machinery as Parts 1–2 (`tutorial.gd`):

1. **`adv_start`:** "Advanced training: you start UNMASKED, like a customer. Start the heist at the van." Done: `started`. When it starts, every player is unmasked: casing is switched on for this part only. Training is otherwise masked from the start.
2. **`adv_tapes`:** "The camera on the pole recorded your face as you walked in. Mask up out of sight ({mask}), then take the tapes from the recorder by the office panel." Done: event `tapes_taken`.
   - On entering the step, each player still unmasked is put on the tapes (`heist.record_face`), so the lesson works even if the camera missed them.
   - Taking the tapes needs a mask, so this one step teaches both.
3. **`adv_takedown`:** "The training guard has his back to you. Sneak up behind him and take him down ({takedown})." Done: event `takedown`.
4. **`adv_done`:** "That's the advanced course: casing, masks, tapes and takedowns. Good luck out there." Done: wait 8 s, then "Advanced training complete! Leave from the pause menu."

## Build

- **`training_level.gd`:** a tape recorder in the office, by the panel (`_add_tape_recorder`). It doesn't affect Parts 1–2, which are played masked, so nothing gets recorded.
- **`tutorial.gd`:**
  - `PART3`;
  - `steps()` for part 3;
  - start at `Network.tutorial_part`;
  - part 3 spawns no bots;
  - casing and faces as above;
  - finishing it calls `Profile.complete_advanced()`.
- **`profile.gd`:** `advanced_done: bool` (default false, migrated), and `complete_advanced() -> bool` (XP once).
- **`main_menu.gd`:** the button, and `start_advanced_training()`.
- **`network.gd`:** `tutorial_part := 1`, plus the dev flag `--tutorial-part=N` (N = 1 or 3; implies `--tutorial`). Documented in the CLAUDE.md and README tables, with a test.
- **`dev_tutorial_run.gd`:** with `--tutorial-part=3`, it plays Part 3 headless.
- Tests, and translations (5 languages, marked for review).

## Testing

- **Unit:**
  - Part 3's steps and start;
  - the unmasking at start;
  - faces recorded on entering the tapes step;
  - taking the tapes advances, and a takedown advances;
  - finishing grants XP once, and `advanced_done` survives migration;
  - the flag parses;
  - the recorder exists in training.
- **Headless:** `--tutorial-part=3 --dev-tutorial-run` prints each step and "[tutorial] finished".
- **Human playtest** (not for Claude): is Part 3 clear and short enough?
