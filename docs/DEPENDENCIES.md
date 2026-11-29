# Dependencies

> Everything the project runs on or was built with, with its version, licence and why it's here. Phase 2 extends this with the MCP and framework evaluations. Rule: verify the Godot version, licence, install scripts and permissions **before** adding anything; pin versions; document rollback.

## Runtime and engine

| Dependency | Version | Kind | Licence | Status | Notes |
|---|---|---|---|---|---|
| Godot Engine | 4.7.2.stable.official (`ed1daf0bf`) | Engine | MIT | Installed outside the repo by `tools/setup.sh` | Path in `.godot-bin` (per checkout) |
| GodotSteam GDExtension | 4.24 (Steamworks SDK 1.65, Godot 4.4+) | Runtime addon (`addons/godotsteam`) | MIT | Vendored, trimmed (win64, linux64, osx) | SHA-256 in `addons/godotsteam/VERSION`. Updater plugin removed (#125). Inert without Steam |
| Sentry Godot SDK | GDExtension, Godot 4.5+ | Runtime addon (`addons/sentry`) | MIT | Vendored | `auto_init=false`; only `telemetry.gd` talks to it; `docs/privacy.md` |
| Noto Sans SC | — | Font | OFL | Vendored | `docs/licenses/noto-sans-sc-OFL.txt` |

## Development and test

| Dependency | Version | Kind | Licence | Status | Notes |
|---|---|---|---|---|---|
| GUT | 9.7.1 | Unit-test framework (`addons/gut`, editor plugin) | MIT | Vendored, don't edit | The primary test framework: 146 test files, about 700 tests |
| Git LFS | — | Asset storage | — | Required for `assets/` | `tools/check_assets.sh` |
| Python 3 | any 3.x | `tools/i18n/extract.py` | — | System | Text extraction and checks |
| ffmpeg | any | `tools/check_audio.sh` | — | Optional | Loudness warnings only |
| GitHub Actions | — | CI (`ci.yml`, `export.yml`, `sentry-check.yml`) | — | Active | Runs `tools/check.sh` |

## Claude Code tooling (development only, not shipped)

| Source | What | Kind | Licence | Status | Reason |
|---|---|---|---|---|---|
| obra/superpowers | Process skills (brainstorming, plans, TDD, debugging, review, verification) | Plugin, per user | MIT | Installed as a plugin | Process discipline |
| gamedev-skills/awesome-gamedev-agent-skills | `godot-gdscript`, `godot-physics`, `godot-audio`, `game-ai`, `level-design`, `performance-optimization` | Vendored skills in `.claude/skills/` | Apache-2.0 (NOTICE kept) | In #214 | Godot 4.7-specific |
| jammyfu/open-game-skills | `enemy-perception`, `stealth-info` | Vendored skills | MIT | In #214 | Stealth perception and readability |
| Lagunaswift/GameDevelopmentAudit | `playtest-protocol` | Vendored skill | MIT | In #214 | Playtest planning |
| Donchitos/Claude-Code-Game-Studios | — | — | MIT | **Rejected** (as an install) | Its settings.json and 15 hooks would replace our workflow, and its skills run shell helpers on load. Patterns only |
| Xyloforge/claude-game-skills | — | — | MIT | **Rejected** | Web games only; includes a scraper that dodges bot detection |
| bindaksu/gamedev-skills | — | — | MIT | **Rejected** | Overlaps superpowers; mobile and live-service focus |
| Godot MCP (`godot-mcp-runtime` recommended) | — | Per-user MCP | MIT | **Not installed** | Evaluated in Phase 2. It would temporarily edit `project.godot`, so it must never be committed |

## Rollback

- A vendored addon or skill: delete its folder and revert its commit. Nothing outside the folder depends on the `.claude/` skills.
- GodotSteam or Sentry: both are optional at runtime (`SteamService` and `Telemetry` degrade gracefully). Removal is covered by `test_steam_service.gd` and `test_telemetry.gd`.
