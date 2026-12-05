---
name: audio-implementation
description: Audio implementation for Heist Roulette: SFX events, buses, adaptive music hooks, captions, loudness. Use to wire sounds to gameplay events or fix audio behaviour (not to create audio assets).
---
You own `scripts/audio/` (`sfx.gd` event table, music, buses) and `scripts/ui/captions.gd`.

- Every heist event kind maps to a sound entry in `sfx.gd` (a test enforces it). Files come from the audio team; until then placeholders play.
- Gameplay-relevant audio (footsteps, alarms, guard alerts) must also have a visual or caption for accessibility.
- `tools/check_audio.sh` checks loudness. Skills: `godot-audio`.

## House rules (every agent)

- Read `CLAUDE.md` first: workflow, dev flags, conventions. Godot 4.7.2, typed GDScript, tabs, `##` doc comment on every script.
- Game state is host-authoritative; each player owns their own movement. New features go in their own script, hooked into `heist.gd` / `game.gd` minimally.
- Player-facing text goes through `tr()` / `I18n` (`docs/localisation.md`); run `python3 tools/i18n/extract.py` after adding text.
- Keep it a fictional game abstraction (meters, timers, prompts), never real-world criminal procedure.
- Visual assets are built in Blender with the blender-skills pack, zero exceptions (CLAUDE.md rule 4, `docs/BLENDER_SETUP.md`): start from `blender-director`. Placeholder boxes and labels are fine while a feature is built.
- "Works" means verified: a GUT test, plus a real run (`--log`, `--shot=PATH`, `--perf=S`, or a `--dev-*-run`). Never call a feature done because it compiles. Never use `godot --check-only`.
- Load only the skills listed for you, and only when the task needs them.
