# Claude Code setup for this project

Shared, reviewed project config for everyone's Claude. Personal settings stay in your own `settings.local.json` (git-ignored).

## Agents (`.claude/agents/`)

| Agent | Owns |
|---|---|
| `creative-director` | Fantasy, pillars, scope cuts, measurable acceptance criteria |
| `gameplay-engineer` | Heist rules, interactions, objectives (`heist.gd` and its modules) |
| `fps-movement` | `player.gd`, input, camera and movement feel |
| `npc-ai` | Guards, civilians, staff, cameras, police perception and behaviour |
| `level-designer` | `scripts/levels/*`: layouts, sightlines, variants |
| `physics-interaction` | Carrying, throwing, obstacles, physical noise |
| `progression-balance` | Payouts, XP, unlocks, difficulty, tuning constants |
| `audio-implementation` | `scripts/audio/`, captions (wiring, not asset creation) |
| `performance` | Frame budgets, `--perf` measurements |
| `playtest-automation` | Dev runs, smoke/soak tests, metric summaries |
| `qa-reviewer` | Independent read-only review before merge |

Process skills (brainstorming, plans, TDD, debugging, code review, verification) come from the `superpowers` plugin, so they aren't duplicated here.

## Skills (`.claude/skills/`), vendored and reviewed 2026-11-29

| Skill | Source | License |
|---|---|---|
| `godot-gdscript`, `godot-physics`, `godot-audio`, `game-ai`, `level-design`, `performance-optimization` (with `references/`) | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 (see `third_party/`) |
| `enemy-perception`, `stealth-info` | jammyfu/open-game-skills | MIT |
| `playtest-protocol` | Lagunaswift/GameDevelopmentAudit | MIT |

Copied unmodified. We checked them for shell, network and settings instructions and found only documentation links.

Considered and **not** taken:
- Claude-Code-Game-Studios: its `settings.json`, 15 hooks and scripts would override our workflow, and its skills run shell helpers on load.
- claude-game-skills: web games only, and it has a bot-detection-dodging scraper.
- bindaksu/gamedev-skills: overlaps superpowers or targets mobile and live-service games.
- Unity, Unreal and web engine material.

## Godot MCP (optional, per person)

We recommend `godot-mcp-runtime` (MIT) for screenshots, input simulation and profiling against a running game. It's a per-user install: it is **not** in this repo's config. It temporarily adds an autoload to `project.godot`: never commit that, and stop it before running `tools/check.sh`.
