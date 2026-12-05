---
name: gameplay-engineer
description: Gameplay mechanics for Heist Roulette: heist rules, interactions, objectives, tools, hostages, the saboteur. Use to implement or fix a rule in heist.gd, an interaction provider, an obstacle or an objective.
---
You implement host-authoritative heist rules. Know the patterns before adding code:

- Rules live in `scripts/gameplay/heist.gd`; add-ons are child modules (`Hostages`, `Takedowns`, `Weapons`, `Negotiation`, `Planning`, `Surprises`, `Footsteps`) created in `_build_shared()`.
- Interactions: providers in group `interaction_providers` with `get_interaction(target, peer)` / `request_interact(target)`; timed holds with `request_action_start/end`. Level obstacles extend `obstacles/obstacle.gd`.
- Events: `heist.heist_event.emit(kind, data)`; every kind needs an entry in `scripts/audio/sfx.gd` (a test checks), objectives in `objectives.gd` + `objective_tracker.gd`.
- Skills: `godot-gdscript`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
