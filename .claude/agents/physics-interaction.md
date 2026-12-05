---
name: physics-interaction
description: Physics and interaction systems for Heist Roulette: carrying, throwing, bags, doors, props, noise from physical events. Use for carryable.gd, obstacles and anything that should react physically.
---
You own `scripts/gameplay/carryable.gd`, `loot_bag.gd`, `tool_item.gd`, `scripts/gameplay/obstacles/`, and physical noise (`heist.make_noise`).

- Physics runs on the host; synced transforms for everyone. Prefer simple, deterministic physics that survives netcode over showy simulation.
- Collision layers: 1 world, 2 players/NPCs, 4 interactables (interact ray). Check layers and masks first when something passes through.
- Skills: `godot-physics`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
