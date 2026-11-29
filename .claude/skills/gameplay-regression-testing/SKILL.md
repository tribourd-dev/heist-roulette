---
name: gameplay-regression-testing
description: "Use after any gameplay change in Heist Roulette to choose and run the right regression checks. Trigger on: did I break anything, regression, before PR, after refactor."
---

# Gameplay regression testing

| Changed | Run |
|---|---|
| Anything | `tools/check.sh` (lint, assets, i18n, unit, smoke, session) |
| Heist rules, tools, obstacles | `--host --dev-tools-run --level=bank` (and jewelry, casino, depot) |
| Guards, takedowns, phones, weapons | `--host --dev-stealth-run` |
| Movement, input, interaction | `tools/playtest.sh` (input-driven scenarios) |
| Restraints, hostages | `--host --dev-restraint-run` with 2 clients |
| Tutorial | `--dev-tutorial-run` |
| Hot paths, NPC count | `tools/bench.sh` vs `docs/PERFORMANCE.md` |

Write the GUT test first for new logic (stand-in players; NPC `process_mode` disabled and stepped directly). Pass lines are in `docs/TESTING.md`.
