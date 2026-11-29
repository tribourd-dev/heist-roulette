# Advanced Training Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A main-menu "Advanced training" that starts the practice warehouse at a new Part 3 teaching casing, masks, tapes and takedowns.

**Architecture:** `tutorial.gd` gains `PART3` and can start at `Network.tutorial_part`. Part 3 unmasks players at start, records their faces on the tapes step, and completes through existing heist events (`started`, `tapes_taken`, `takedown`). The profile records completion separately (`advanced_done`).

**Tech Stack:** Godot 4.7.2, GDScript, GUT 9.7.1, `tools/check.sh`.

**Spec:** `docs/superpowers/specs/2026-11-29-advanced-training-design.md` (approved).

## Global Constraints

- Branch `232-advanced-training`; `tools/check.sh` → `CHECK PASSED`; PR `Closes #232`.
- Parts 1–2 behave as today; the only change there is Part 2's closing line.
- New text is translatable and drafted in 5 languages (marked for review).
- Profile saves stay compatible: `advanced_done` defaults to false in `Profile.migrate()`.

## Review Focus

- **Advanced training first, the tutorial later:** Part 1's mask reward must still be granted → Task 1 `test_advanced_first_keeps_part_one_reward`.
- **Leaving mid-Part 3 and hosting a normal game:** `Network.tutorial_part` must reset to 1 → Task 1 `test_tutorial_part_resets_on_exit`.
- **Co-op Part 3:** a client completing the step counts (events by any player) → Task 1 `test_any_player_can_do_part_three`.
- **The recorder in training never tapes anyone in Parts 1–2** (they're masked) → Task 1 `test_parts_one_two_stay_masked`.
- **Skipping (F2) every Part 3 step still finishes and saves** → Task 1 `test_skipping_through_part_three_finishes`.

---

### Task 1: Part 3 rules, profile, flag, recorder

**Files:** `scripts/gameplay/tutorial.gd`, `scripts/autoload/profile.gd`, `scripts/autoload/network.gd`, `scripts/levels/training_level.gd`, `tests/unit/test_advanced_training.gd`, `tests/unit/test_network.gd`, `tests/unit/test_profile*.gd`

**Interfaces:**
- Produces: `Tutorial.PART3: Array[Dictionary]` (ids `adv_start`, `adv_tapes`, `adv_takedown`, `adv_done`); `Network.tutorial_part: int`; the parse key `tutorial_part`; `Profile.complete_advanced() -> bool`; `Profile.data.advanced_done: bool`.

- [ ] Write failing tests:
  - `test_part_three_steps`, `test_starts_at_part_three`;
  - `test_start_unmasks_everyone`, `test_tapes_step_records_faces`;
  - `test_tapes_taken_advances`, `test_takedown_advances`;
  - `test_finishing_grants_xp_once`, `test_advanced_done_migrates`;
  - `test_parse_tutorial_part`, `test_training_has_a_tape_recorder`;
  - plus the five Review Focus tests.
- [ ] Run `tools/test.sh` → fail.
- [ ] Implement the spec's "Build" items for these files.
- [ ] Run → pass.
- [ ] Commit "Advanced training: Part 3 rules, profile, flag, recorder (#232)".

### Task 2: Menu button, headless run, docs, translations

**Files:** `scripts/ui/main_menu.gd`, `scripts/gameplay/dev_tutorial_run.gd`, `CLAUDE.md`, `README.md`, `docs/DESIGN.md`, `locale/*`

- [ ] Write a failing test `test_menu_has_advanced_training`: the main menu builds an "Advanced training" button, and `start_advanced_training()` sets `Network.dev_tutorial` and `Network.tutorial_part == 3` (stub out hosting the same way existing main-menu tests do).
- [ ] Implement the button. `dev_tutorial_run.gd` plays Part 3 when `part == 3`.
- [ ] `--tutorial-part=3 --dev-tutorial-run` prints every step and "[tutorial] finished"; `tools/check.sh` → `CHECK PASSED`.
- [ ] Independent QA review, fix the findings, PR, merge.
