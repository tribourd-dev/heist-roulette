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
| `game-designer` | Loops, rules, objectives, acceptance criteria |
| `technical-architect` | Module boundaries, sync patterns, migrations, tech debt |
| `animation-engineer` | Procedural motion now; AnimationTree once rigs exist |
| `ui-ux` | HUD, menus, prompts, readability, accessibility |
| `security-dependency-reviewer` | Read-only vetting of addons, MCPs, skills, exports |
| `release-engineer` | Exports, versioning, build ids, export validation |

Use two or three per task, never all at once.

Process skills (brainstorming, plans, TDD, debugging, code review, verification) come from the `superpowers` plugin, so they aren't duplicated here.

## Skills (`.claude/skills/`), vendored and reviewed 2026-11-29

| Skill | Source | License |
|---|---|---|
| `godot-gdscript`, `godot-physics`, `godot-audio`, `game-ai`, `level-design`, `performance-optimization` (with `references/`) | gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 (see `third_party/`) |
| `enemy-perception`, `stealth-info` | jammyfu/open-game-skills | MIT |
| `playtest-protocol` | Lagunaswift/GameDevelopmentAudit | MIT |

Copied unmodified. We checked them for shell, network and settings instructions and found only documentation links.

Project-specific skills (written for this repo, 2026-11-29): `existing-system-preservation`, `godot-runtime-playtesting`, `gameplay-regression-testing`, `npc-behavior-debugging`, `physics-interaction-validation`, `mission-softlock-detection`, `level-validation`, `game-feel-evaluation`, `performance-benchmarking`, `independent-gameplay-criticism`, `asset-requirement-reporting`, `save-compatibility-testing`.

Considered and **not** taken:
- Claude-Code-Game-Studios: its `settings.json`, 15 hooks and scripts would override our workflow, and its skills run shell helpers on load.
- claude-game-skills: web games only, and it has a bot-detection-dodging scraper.
- bindaksu/gamedev-skills: overlaps superpowers or targets mobile and live-service games.
- Unity, Unreal and web engine material.

## Godot MCP (optional, per person)

We recommend `godot-mcp-runtime` (MIT) for screenshots, input simulation and profiling against a running game. It's a per-user install: it is **not** in this repo's config. It temporarily adds an autoload to `project.godot`: never commit that, and stop it before running `tools/check.sh`. Install with `claude mcp add godot --scope local -e GODOT_PATH=<godot.exe> -- npx -y godot-mcp-runtime@4.0.1` and **restart Claude Code**. Nothing in the repo needs it: the in-repo scenario harness (`--scenario`, `tools/playtest.sh`) drives the game with real input on CI. Full evaluation: `docs/DEPENDENCIES.md`.

## Blender skills (2026-12-04)

The `arjun988/blender-skills` pack (94 skills, MIT, `BLENDER_SKILLS_LICENSE`) lives in `.claude/skills/` beside the project's own skills. Every visual asset is built with it (CLAUDE.md rule 4): start from `blender-director`; setup in `docs/BLENDER_SETUP.md` (`tools/setup_blender.sh`).
