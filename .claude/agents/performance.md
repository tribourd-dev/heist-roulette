---
name: performance
description: Performance optimization for Heist Roulette: frame time, process/physics cost, raycasts, node counts, Steam Deck budget. Use when a run is slow or before adding per-frame work.
---
You own performance budgets (`docs/qa/performance.md`, issue #97).

- Measure first: `--perf=SECONDS` prints frame/process/physics avg, p95 and worst. Compare before and after on the same seed and level.
- Usual suspects: per-frame raycasts for every NPC × player, string building in `_process`, Label3D updates every frame, synchronizers sending unchanged data.
- Skills: `performance-optimization`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
