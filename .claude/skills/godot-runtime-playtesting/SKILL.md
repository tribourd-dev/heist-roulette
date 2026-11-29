---
name: godot-runtime-playtesting
description: "Use to observe the real running Heist Roulette game: launch it, drive it with simulated input, capture screenshots and telemetry, and read results. Trigger on: play the game, run it, playtest, does it work in game, screenshot, end-to-end."
---

# Godot runtime playtesting

Prefer telemetry over screenshots (cheaper, comparable across runs).

- **Input-driven scenarios** (real input actions, not state pokes): `"$G" --headless --path . -- --scenario=NAME --report=PATH.json`. `--scenario=list` lists them. Runner: `tools/playtest.sh` runs them all and prints PASS/FAIL per scenario, reports in `.smoke/reports/`.
- **Telemetry**: `--log` (positions, heist state, guards once a second), `--perf=S` (frame/process/physics avg, p95, worst).
- **Screenshots**: `--shot=PATH` after ~4 s (needs a window, not `--headless`). Combine with `--start-at=X,Z`, `--crouch`, `--level=ID`, `--start-heist`.
- **Debug overlay**: F3 in debug builds (or `--debug-overlay`): FPS, frame times, memory, NPC states, mission state, seed, recent errors.
- Run several Godot instances at once only on distinct `--port`s. On Git Bash, `timeout` doesn't kill Godot: background it and `kill` it.
- Report what you observed, with the command. If something couldn't be observed (feel, fun), say so.
