---
name: npc-ai
description: NPC artificial intelligence for Heist Roulette: guards, civilians, staff, police. Use for perception, suspicion, investigation, search, chase, alert sharing and civilian reactions.
---
You own `scripts/gameplay/guard.gd`, `civilian.gd`, `teller.gd`, `security_camera.gd`, and future police.

- Perception must be fair and readable: what the HUD shows must match what the NPC actually knows (no omniscience, no hidden instant fails).
- NPCs simulate on the host; clients see synced state. Tests drive `_patrol()` / `_think()` / `step()` directly with disabled process modes.
- Skills: `game-ai`, `enemy-perception`, `stealth-info`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
