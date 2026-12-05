# A puzzle of its own for every tool: build plan

> **Team note:** each task below is one GitHub issue under the epic #640. Claim the issue, then follow `CLAUDE.md`: branch, GUT tests, `tools/check.sh` → `CHECK PASSED`, PR with `Closes #N`, self-merge when green and up to date. **Depends on** says which tasks must be merged first.

**Spec:** [`../specs/2026-12-04-tool-puzzles-design.md`](../specs/2026-12-04-tool-puzzles-design.md). Read it first: the rules and numbers live there, and change there first. Nothing here starts before the spec is approved (#627).

**Goal:** every tool has a short puzzle with its own verb, instead of the shared gold gauge or a plain hold. Fumbles are funny and cost noise or seconds, never the heist.

## Global constraints

- Each puzzle's rules are a pure class in `scripts/gameplay/tool_puzzles/` (no nodes; seeded by puzzle id, target id and layout seed). Its panel is a small UI script in `scripts/ui/tool_puzzles/`, built in code. Don't grow `player.gd`, `heist.gd`, `game.gd` or `main.tscn` beyond a few hook lines.
- Judged on the player's machine, like the pins today; the host enforces each puzzle's minimum time and place with `HoldGate` and owns every cost. Host-timed actions (the knot, the drill, the safe) stay host-timed.
- Bots, dev runs and tutorial bots keep their plain `request_interact`.
- Tuning numbers (minimum times, tolerances, noise radii) are named constants at the top of their rule class, with the spec's values.
- Lemon tools (#336) keep working through each puzzle that replaces their tool's beat.
- New text: `tr()` / `I18n`, then `python3 tools/i18n/extract.py`. Colour always has a shape or symbol too.
- New sounds and art: placeholders, listed in `docs/ASSET_MANIFEST.md`.
- Rollback: one puzzle per PR. Until a puzzle lands, its action plays as today.

## Tasks

### 1. The shared puzzle panel, plus the wires (#628)

Depends on: the spec's approval.

- [ ] The offer's `"puzzle"` key; interact opens the panel; the mouse freed and recaptured; Esc, interact and movement close it.
- [ ] Closes on a grab, a taser hit, a knock-down, cuffs, the alarm, or the target becoming unusable; a guard's warning pauses its clock (#379).
- [ ] Progress kept per player and target (discrete) or for 10 s (continuous), cleared by Play again.
- [ ] `HoldGate` start on open, minimum time and `MOVE_LIMIT` on the solve; mistakes reported to the host, which applies the cost.
- [ ] The working player's target in their public state; every peer shows the tool working at the prop and the mistake effects.
- [ ] Gamepad: stick snaps between a puzzle's targets; the panel's own focus handling.
- [ ] The **Easier timing** hooks and the new **Hold instead** setting (Settings, save-compatible default off).
- [ ] The first-time help line per puzzle (profile key, default empty).
- [ ] The wires puzzle on "Splice the line" (`pay_phone.gd`).
- [ ] Mistake reports only with an open start at that target, at most 2 a second; scripted actors exempt from the minimums.
- [ ] Tests: `test_tool_puzzle_panel.gd` (open/close rules, progress, HoldGate), `test_puzzle_wires.gd` (seeding, solver over 200 seeds, spark cost); a `puzzle_wires` scenario with mouse and joypad events; a session check section with a client under 150 ms lag. `--dev-informant-run` still `done: 3/3`. `--perf` with the panel open.

### 2. Lockpicks (#629)

Depends on: 1. Push-the-pins on `"beat": "pick"` (bank office doors, `gb_door.gd`; the deposit boxes stay a hold). The lemon's snap on the third overshoot. Tutorial lines that teach the pins. Tests, a scenario with joypad events, the lag check. `--dev-tools-run` still passes.

### 3. Laptop password and the sticky note (#630)

Depends on: 1. The password on `"beat": "hack"` (the security panel, `gb_terminal.gd`), after the lemon's blue-screen. The sticky note on the bank and the Grand Bank (seeded, on a real surface, readable); other targets later. Tests include the worst case over every password (at most 4 guesses) and "the bank and the Grand Bank place a readable note". Part 4 of the tutorial (the panel) still passes.

### 4. Glass cutter (#631)

Depends on: 1. The traced circle on `display_case.gd` and `skylight.gd`; the crack's noise; never the case's alarm. Tests and a scenario.

### 5. Bolt cutters on chains (#632)

Depends on: 1. The pump on `chained_gate.gd` and the other bolt-cutter obstacles except the pay phone; the squeak on speed; the lemon squeak on the first squeeze. Tests and a scenario.

### 6. The phone: cut and rewire (#633)

Depends on: 1. The tangle puzzle on "Cut the phone line"; 6-wire wires plus the handset clip on "Rewire the phone". The repair sign and the Informant's clues unchanged. `--dev-informant-run` still `done: 3/3`.

### 7. Security tapes (#634)

Depends on: 1. The shelf on `"beat": "tapes"` (`tape_recorder.gd`). Tests and a scenario; `skill_beats` and tutorial part 3 updated.

### 8. The knot (#635)

Depends on: 1. Over/under/through at the host's knot point (`hostages.gd` only; `gal_rope.gd` stays a hold); the slack bar; `KNOT_WAIT` to the spec's value. `--dev-restraint-run`, `skill_beats` and tutorial part 4 still pass.

### 9. Jammer (#636)

Depends on: 1. The wave tuning after the aim (`jammer.gd`); the whine and the longer recharge. Tests and a scenario.

### 10. Drill jam and safe dial (#637)

Depends on: 1. Rocking the bit free on a jam (`skill_checks.gd` drill jams, `drill_heat.gd`); the dragged dial and the click waveform (`safe_ear.gd`). `--dev-tools-run` (bank and jewelry) still passes.

### 11. Review, retire the gauge, docs (#638)

Depends on: 2-10. The qa-reviewer pass and fixes; retire `pick_step`, `stop_prompt` and `"beat"` once unused, keeping the HUD gauge drawing (the cuffs, the safe) and the needle helpers the safe uses; close K6; update `docs/DESIGN.md`, `docs/PROGRESS.md`, `docs/TESTING.md`, `docs/ASSET_MANIFEST.md`; write #639's questions into `docs/PLAYTEST_REPORT.md`, marked for humans.

### 12. Human playtest (#639)

Depends on: 11. For humans only.
