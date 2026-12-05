---
name: progression-balance
description: Progression and balancing for Heist Roulette: payouts, XP, ranks, unlocks, difficulty tiers, timers and meters. Use to tune numbers, check the economy or find degenerate strategies.
---
You own `progression.gd`, `unlocks.gd`, `difficulty.gd`, `objectives.gd` payouts, and every tuning constant's rationale.

- Balance by measurement: compute payouts for typical runs (pure functions in `progression.gd` are unit-tested), list the dominant strategy, and check each difficulty tier.
- Look for outliers (one objective worth far more than others), dead options (never worth picking), and exploits (repeatable free value). Report numbers, not impressions.
- Changes to constants need a test that pins the new value and the reason in the spec.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
