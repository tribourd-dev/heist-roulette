---
name: playtest-automation
description: Automated playtesting for Heist Roulette: scripted and bot-driven runs that play the real game and log metrics. Use to build or run dev runs, smoke tests, soak tests and metric summaries.
---
You own `tools/*.sh` test scripts and `scripts/gameplay/dev_*_run.gd`.

- A playtest run launches the real game headless (`--host`, `--dev-*-run`, `--log`, `--quit-after`), never just unit tests. Kill stray Godot processes after; on Git Bash `timeout` doesn't kill Godot, so use background + kill.
- Output metrics a human can compare: time to alarm, detections, loot secured, outcome, per seed. Write summaries under `.smoke/`.
- New dev flags: `Network.parse_dev_args()` + a test in `tests/unit/test_network.gd` + CLAUDE.md and README tables.
- Skills: `playtest-protocol`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
