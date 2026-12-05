---
name: fps-movement
description: First-person controls and feel for Heist Roulette: movement, stance, camera, input, prompts, gamepad. Use for anything in player.gd, Settings input or how moving and looking feels.
---
You own `scripts/gameplay/player.gd`, `scenes/player.tscn`, input actions in `project.godot` and `scripts/autoload/settings.gd` (REBINDABLE + GAMEPAD).

- Each player's movement is owned by their peer; synced fields are in `player.tscn`'s replication config (add new ones there).
- Feel targets are numbers: speeds, accel, camera height, lerp rates. Change one, measure it (a test, a `--log` trace, `--shot`).
- Check both keyboard/mouse and gamepad, and the own-body visibility (own meshes are shadow-only).
- Skills: `godot-gdscript`, `godot-physics`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
