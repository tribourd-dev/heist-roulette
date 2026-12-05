# Dependencies

> Everything the project runs on or was built with, with its version, licence and why it's here. The Phase 2 evaluation matrix is below. Rule: verify the Godot version, licence, install scripts and permissions **before** adding anything; pin versions; document rollback.

## Runtime and engine

| Dependency | Version | Kind | Licence | Status | Notes |
|---|---|---|---|---|---|
| Godot Engine | 4.7.2.stable.official (`ed1daf0bf`) | Engine | MIT | Installed outside the repo by `tools/setup.sh` | Path in `.godot-bin` (per checkout) |
| GodotSteam GDExtension | 4.24 (Steamworks SDK 1.65, Godot 4.4+) | Runtime addon (`addons/godotsteam`) | MIT | Vendored, trimmed (win64, linux64, osx) | SHA-256 in `addons/godotsteam/VERSION`. Updater plugin removed (#125). Inert without Steam |
| Sentry Godot SDK | 2.5.1+d30e663 (GDExtension, Godot 4.5+) | Runtime addon (`addons/sentry`) | MIT | Vendored | `auto_init=false`; only `telemetry.gd` talks to it; `docs/privacy.md`. `crashpad_handler.exe` is excepted from `.gitignore`'s `*.exe`; `test_sentry_addon_files_are_all_present` checks nothing the addon needs is missing |
| Noto Sans SC | — | Font | OFL | Vendored | `docs/licenses/noto-sans-sc-OFL.txt` |
| Kenney Blaster Kit | 2.1, downloaded 2026-11-29 from kenney.nl | Pistol and taser models (`assets/models/shared/tool_pistol.glb`, `tool_taser.glb`, LFS; #267) | CC0 1.0 | Vendored: two models, the kit's colour map embedded | Credit "Kenney" is optional; see `docs/ASSET_MANIFEST.md` |
| Quaternius Universal Animation Library 1 + 2 (Standard) | Downloaded 2026-11-29 from opengameart.org | NPC mannequins and clips (`assets/models/shared/npc_*.glb`, LFS) | CC0 1.0 | Vendored, processed by `tools/process_npc_models.py` (decimated to the char_ budget) | Retargeted at import (`scenes/npc/bone_map_*.tres`); see `docs/ASSET_MANIFEST.md` |
| best-tts-godot | commit `47dee581ac62b332d0a842d0d478937df637d781` (no releases yet) | Runtime addon (`addons/best-tts`, gitignored; fetched by `tools/fetch_local_ai.sh`) | Apache-2.0 (bundles Kokoro-82M, Apache-2.0, and misaki lexicons) | Dev only since 2026-12-03 (`--talk-brain=llama`; fetched with `tools/fetch_local_ai.sh --live`; never needed or downloaded by default) | The old live NPC voices (#383), replaced by pre-recorded lines: pure GDScript + compute shaders on Forward+, no native binary. Never named statically (`TalkLocalAI` loads it by path), so CI and builds without it run on subtitles. Settings `gpu_submit_nodes` 64 / `chunk_phonemes` 64 (spike: defaults hitch ~385 ms). Licences in `THIRD_PARTY_NOTICES.md` |
| whisper.cpp (`whisper-server`, `whisper-cli`) + `ggml-tiny.en.bin` (default) and `ggml-base.en.bin` (fallback) | release b5907, Windows x64 zip; weights from ggerganov/whisper.cpp on Hugging Face (all SHA-256 pinned in `tools/fetch_local_ai.sh`) | Executables beside the `.exe` (`local_ai/bin/whisper/`, gitignored) | MIT (ggml authors); weights MIT (OpenAI) | Optional, Windows full game only | Push-to-talk to NPCs (#383): a resident `whisper-server` on 127.0.0.1 on the speaker's own PC (`whisper-cli` per utterance as the fallback); only the two executables, `whisper.dll` and the `ggml*.dll` ship. Base.en routing for long sentences is parked (`DUAL_MODEL := false`) |
| llama.cpp (`llama-server`) + Qwen3-4B Q4_K_M | release b12900, Vulkan and CPU Windows x64 zips; Qwen/Qwen3-4B-GGUF (SHA-256 pinned) | Executable beside the `.exe` (`local_ai/bin/llama-*`, gitignored) | MIT (ggml authors), LLVM OpenMP (Apache-2.0 with LLVM exceptions); weights Apache-2.0 | Dev only since 2026-12-03 (`--talk-brain=llama`; `tools/fetch_local_ai.sh --live`; never started or downloaded by default) | The old live NPC brain experiment (#383, host side; ~2.5 GB weights, Vulkan on the GPU, CPU build as the fallback). Qwen3's licence is Apache-2.0 (the Qwen/Qwen3-4B-GGUF model card and LICENSE file); no usage restrictions beyond attribution and the NOTICE. Binds 127.0.0.1 only. Only `llama-server.exe` and the DLLs it imports plus ggml's run-time backends ship |

**Pre-recorded NPC lines (2026-12-03, owner's decision):** NPCs answer from the recorded line table (`scripts/talk/talk_lines.gd`), so the default game and the default launch need neither llama.cpp nor best-tts: `tools/fetch_local_ai.sh` fetches only whisper.cpp and its two small models (~220 MB, optional speech input), and `--live` adds the old experiment (~5 GB). No player download of the 5 GB remains.

**Offline AI (#383) checks, 2026-12-03:** every download is fetched by `tools/fetch_local_ai.sh` at a pinned release, Hugging Face file or git commit, verified by SHA-256 (best-tts by commit hash), into a cache outside the repo (`%LOCALAPPDATA%/HeistRoulette/ai-cache`), then copied into the gitignored `local_ai/` and `addons/best-tts/`. The script runs no installers and needs no admin: `curl`, `unzip`, `git clone`, `cp`. Nothing is paid and nothing calls a remote service at run time (llama-server and whisper-server bind 127.0.0.1). No model or runtime is in git. Without them the game runs on the scripted brain with subtitles (CI's case). Maintenance: llama.cpp and whisper.cpp release continuously (ggml org); best-tts-godot has no tagged release yet (pinned commit, Apache-2.0, pure GDScript + compute shaders, so no native code to vet), the one to watch.

## Asset generation (outside the repo; their outputs ship)

The local ComfyUI pipeline at `F:\Claude\asset-pipeline` (its own repo, local only, no cloud or paid services) made the batch-1 tool and bag models (#262, `docs/ASSET_MANIFEST.md`). The models themselves aren't in the game, only the meshes they produced. Licences as recorded by the pipeline (`README.md`, `.model_hashes.json` there):

| Model | Used for | Licence | Conditions that touch the game |
|---|---|---|---|
| Z-Image-Turbo (int8) + Qwen3-4B + VAE | Concept image from the prompt | Apache-2.0 | None |
| Pixal3D (int8) | Image → 3D mesh | MIT | None |
| TRELLIS.2 VAEs, BiRefNet, MoGe-2 | Mesh decoding, background removal, geometry | MIT | None |
| DINOv3 ViT-L + NAF | Image conditioning inside Pixal3D | DINOv3 License (custom; commercial use allowed) | Asks for a **"Built with DINOv3"** attribution and forbids military and weapons uses. So: no weapon models from this pipeline (the pistol and taser stay out), and the attribution goes in the game's credits before a release that ships these models (**open decision: a credits screen or the store page**; also noted in `docs/ASSET_MANIFEST.md`) |
| Stable Audio 3 Medium + T5Gemma text encoder (local ComfyUI audio workflow) | Sound effects and music (`assets/audio/`, `assets/music/`; `docs/audio-credits.md`) | Stability AI Community License (weights); T5Gemma under the Gemma Terms of Use | Commercial use free only under USD 1M annual revenue and **after registering with Stability AI** (owner to register before release, agreed 2026-11-30); the licence says we own the outputs; by our reading the "Powered by Stability AI" notice applies only if the model itself ships, not its outputs (`docs/audio-credits.md`). Outputs must follow Stability's acceptable use policy and may not be used to train another foundation model |

## Development and test

| Dependency | Version | Kind | Licence | Status | Notes |
|---|---|---|---|---|---|
| GUT | 9.7.1 | Unit-test framework (`addons/gut`, editor plugin) | MIT | Vendored, don't edit | The primary test framework: 146 test files, about 700 tests |
| Git LFS | — | Asset storage | — | Required for `assets/` | `tools/check_assets.sh` |
| Python 3 | any 3.x | `tools/i18n/extract.py` | — | System | Text extraction and checks |
| ffmpeg | any | `tools/check_audio.sh` | — | Optional | Loudness warnings only |
| Blender | 5.3.0 (the version the GLBs were built and checked with, 2026-12-02) | Rebuilds the Grand Bank's working machines (`tools/build_grand_bank_machines.py` → `assets/models/grand_bank/*.glb`; the owner's Codex work, #401). `tools/process_npc_models.py` also runs in it | GPL-2.0-or-later (the tool only: nothing of Blender ships, and the GLBs it writes are ours) | Optional, dev only; installed per user outside the repo; no repo script calls it | Run `blender -b --factory-startup -P tools/build_grand_bank_machines.py`. The committed GLBs are what the game uses: Blender is needed only to change a machine. `.blend` sources aren't kept in the repo (ROADMAP §4); `HR_BLEND_OUT=<folder>` saves them elsewhere |
| gdtoolkit (`gdlint`) | 4.5.0, pinned (`pip install gdtoolkit==4.5.0`) | Lint (`tools/lint.sh`, `gdlintrc`) | MIT | Installed per user; CI installs it | Pure Python (lark, docopt-ng, pyyaml, radon). Catches parse errors and naming; style rules off. `gdformat` deliberately **not** applied (68 files would change for cosmetics only) |
| Godot export templates | 4.7.2-stable (official, SHA512-checked by `tools/install_export_templates.sh`) | Release builds (`tools/export.sh`, `tools/release_check.sh`) | MIT | Installed outside the repo, per user; CI caches them | About 1.2 GB download; only the Windows and Linux templates are kept |
| GitHub Actions | — | CI (`ci.yml`, `export.yml`, `sentry-check.yml`) | — | Active | Runs `tools/check.sh` |
| Godot Windows release template with debug symbols | 4.7.2-stable (`ed1daf0bf`), built by `godot-templates.yml` (MSVC, `production=yes debug_symbols=yes`) | Windows export template + `.pdb` (#155) | MIT | Release `godot-templates-4.7.2` (exe, pdb, SHA256SUMS) | `export.yml` uses it for the Windows presets (checksum-verified) and falls back to the official template if the release is missing. Rebuild on every engine upgrade: `gh workflow run godot-templates.yml` (~1 h); each build has a new debug id and uploads its own `.pdb` to Sentry. Rollback: delete the "Use the Windows template" step |
| three.js (`three`) | 0.186.0, pinned exactly in `tools/grand_bank_tour/package.json` | The Grand Bank walkthrough's 3D viewer (`tools/grand_bank_tour/`, optional dev tool; owner's pack, 2026-12-02) | MIT (the licence text is appended to the built HTML) | Dev only, never shipped; not installed by any repo script | Install outside the repo with `npm install --ignore-scripts`. No `package-lock.json` is committed, so transitive versions are not locked (three has none) |
| Rolldown (`rolldown`) | 1.2.10, pinned exactly | Bundles the walkthrough's script into its single HTML (`pack.mjs`) | MIT | Dev only, never shipped | Ships platform-specific native bindings as optional npm packages. Install with `--ignore-scripts`; whether the pack step then works is unverified (no npm on the machine that added it, 2026-12-02) |
| Sentry CLI (`@sentry/cli`) | 3.8.2 (pinned, run with `npx` in CI) | Debug-symbol upload in `export.yml` (#155) | FSL-1.1-MIT | CI only, not shipped | Needs the `SENTRY_AUTH_TOKEN` secret; skipped without it. Rollback: delete the "Upload debug symbols" step |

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

## Phase 2 evaluation matrix (2026-11-29)

Each was checked on GitHub for existence, licence and last activity. Installed means present in this repo or the CI image. Kinds: **R** runtime dependency, **D** development tool, **Ref** reference only.

### Godot MCP and runtime tools

| Repository | Purpose | Version | Status | Compatibility | Licence | Kind | Reason |
|---|---|---|---|---|---|---|---|
| Erodenn/godot-mcp-runtime | Runtime MCP: launch, input, screenshots, scene tree, profiling | 4.0.1 (reviewed) | **Recommended, not installed** | Godot 4.x; Node 18+ | MIT | D (per user) | The most complete runtime option. It injects an autoload into `project.godot` while running, so it must stay a per-user install and never be committed. Install: `claude mcp add godot --scope local -e GODOT_PATH=<godot.exe> -- npx -y godot-mcp-runtime@4.0.1`, then **restart Claude Code**. Our in-repo scenario harness (Phase 3) covers the same needs deterministically on CI, so nothing depends on it |
| Coding-Solo/godot-mcp | Editor MCP: run project, debug output, create scenes | latest 2026-04 | Rejected | Godot 4.x | MIT | — | Popular, but editor-side only: no runtime input or screenshots. Would conflict with the runtime MCP (two servers) |
| Tann2019/godot-mcp-server | MCP server | — | Rejected | Unverified | MIT | — | 1 star, unproven |
| evangelato/godot-mcp | MCP server | — | Rejected | Unverified | **No licence** | — | Can't be used without a licence |
| WASDEngine/WASD-Engine | Engine / tooling | — | Rejected | Not Godot-compatible as a plugin | GPL-3.0 | — | GPL would bind our distribution; overlaps the engine |

### Gameplay frameworks

| Repository | Purpose | Status | Licence | Kind | Reason |
|---|---|---|---|---|---|
| OvercastInteractive/OI-Cogito (a fork of COGITO) | Immersive-sim template: interaction, carry, doors, inventory | Reference | MIT | Ref | Single-player template with its own player and interaction system; integrating it would replace ours. Patterns used in Phase 5 (interactable components, carry/throw feel). The fork is 1 star and stale since 2024 |
| limbonaut/limboai | Behaviour trees and HSMs (C++ module / GDExtension) | Reference (Phase 6 decision) | MIT | Ref | Actively maintained. A binary GDExtension pinned to Godot versions; our guards and civilians are tested hand-written FSMs. Phase 6 adopts its ideas (blackboard, utility) without the binary |
| nathanhoad/godot_dialogue_manager | Branching dialogue | Rejected for now | MIT | — | We have barks and captions, no branching dialogue. Revisit if one is designed |
| the-dunk/Godot-Destruction | Pre-fractured mesh destruction | Reference | MIT | Ref | Needs fractured art we don't have; a simple breakable-prop component covers greybox needs |
| Stand43/godot_breakable_glass_custom | Breakable glass | Reference | MIT | Ref | The jewelry display cases already shatter; glass art comes later |
| Whimfoome/godot-FirstPersonStarter | FPS controller | Reference | MIT | Ref | Stale since 2024; our controller is networked and tested. Head bob and landing ideas used in Phase 5 |
| foxssake/netfox | Rollback / lag-compensated networking | Rejected | MIT | — | Multiplayer *is* the direction, but our host-authoritative co-op sync works and is tested (smoke + session checks); rollback adds complexity a co-op stealth game doesn't need |

### Level design, audio, menus

| Repository | Purpose | Status | Licence | Kind | Reason |
|---|---|---|---|---|---|
| blackears/cyclopsLevelBuilder | In-editor block level building | Rejected | MIT | — | Our levels are built in code with seeded variants and mirroring; an editor-built level format would fork the pipeline |
| func-godot/func_godot_plugin | TrenchBroom map import | Rejected | MIT | — | Needs TrenchBroom and a .map workflow; same reason |
| claudehohl/SpatialAudio3D | Raycast reverb and occlusion | Reference (Phase 8) | MIT | Ref | Its idea (a few raycasts for occlusion) is implemented natively in Phase 8 instead of adding a per-emitter node |
| Maaack/Godot-Menus-Template | Menus, settings, loading screens | Reference | MIT | Ref | Our menus, settings and accessibility already exist; patterns only |

### Testing and code quality

| Repository | Purpose | Status | Licence | Kind | Reason |
|---|---|---|---|---|---|
| bitwes/Gut | Unit tests | **Installed** (9.7.1, vendored) | MIT (LICENSE.md) | D | The primary framework: about 700 tests |
| godot-gdunit-labs/gdUnit4 | Unit tests | Rejected | MIT | — | A second framework would split the suite |
| godot-gdunit-labs/gdUnit4-action | CI action for gdUnit4 | Rejected | MIT | — | Goes with gdUnit4 |
| DmitriySalnikov/godot_debug_draw_3d | Debug drawing | Rejected | MIT (binaries) | — | A binary GDExtension; the Phase 3 overlay uses native `ImmediateMesh` and labels, which needs no binary or export exclusion |
| Scony/godot-gdscript-toolkit | Lint, format | **Installed** (4.5.0) | MIT | D | See above: lint in `tools/check.sh` and CI |

### Reference libraries (not imported)

| Source | Use |
|---|---|
| godotengine/godot-demo-projects (MIT) | Look up official examples (3D, navigation, physics) when implementing |
| Calinou/awesome-godot (CC0) | Discovery list; anything found goes through this vetting first |
| godotengine/godot-docs, docs.godotengine.org/en/stable | The documentation for the installed version (4.7) |

**Rollback for Phase 2:** delete `tools/lint.sh` and `gdlintrc` and revert their lines in `tools/check.sh` and `ci.yml`; the agents and skills are plain Markdown under `.claude/`.

## Rollback

- A vendored addon or skill: delete its folder and revert its commit. Nothing outside the folder depends on the `.claude/` skills.
- GodotSteam or Sentry: both are optional at runtime (`SteamService` and `Telemetry` degrade gracefully). Removal is covered by `test_steam_service.gd` and `test_telemetry.gd`.

## Blender integration (2026-12-04, owner: every visual asset from Blender)

| Dependency | Version | Licence | Install | Notes |
|---|---|---|---|---|
| Blender | 3.0+ (tested 5.3.0) | GPL-3.0 (the tool; our assets are ours) | blender.org, by hand | outside the repo |
| uv | 0.13.13 | MIT / Apache-2.0 | `pip install --user uv==0.13.13` (setup script) | runs the MCP server via `uvx` |
| blender-mcp (server) | 2.0.0 | MIT | `uvx blender-mcp==2.0.0`, registered at user scope | telemetry off (`DISABLE_TELEMETRY`) |
| MCP for Blender add-on | commit 69efd711, SHA-256 pinned | MIT | `tools/setup_blender.sh` (hash-checked) | localhost only; runs Python sent by the agent; update check off; telemetry opt-in, off |
| blender-skills | 1.3.0 (904f095) | MIT | copied into `.claude/skills/` | 94 Markdown skills; scanned 2026-12-04: no network, shell or override instructions |

Reviewed: licences, pins, what each runs. No paid services: the add-on's optional third-party generators and asset sites stay off without the owner's approval. See `docs/BLENDER_SETUP.md`.

## Godot AI (2026-12-05, owner: "download godot-ai"; developer tool only)

| Dependency | Version | Licence | Install | Notes |
|---|---|---|---|---|
| Godot AI editor add-on (`hi-godot/godot-ai`) | v4.5.0 (tag commit `9804f2fd`, released 2026-12-04), `godot-ai-v4-plugin.zip` SHA-256 `742ab937469db709c05637f64afdf2824b5c7e2eaccc7e09b1cc157ccb178a8e` | MIT | `tools/setup_godot_ai.sh` (hash-checked) into `addons/godot_ai/`, **git-ignored**, excluded from every export preset, `tools/check_pack.sh` fails if it is in a pack | Not enabled by the script. Needs Godot 4.7+ (we run 4.7.2: it loads clean). **It can run arbitrary editor operations**: create, edit and delete scenes, nodes, scripts and files, edit project settings and autoloads, compile and run GDScript in the editor and in the running game, press play, type input into the game. |
| `godot-ai` server (PyPI) | 4.5.0, wheel SHA-256 `fb34e3288e50262c7f1eb0c404dce1c5a0463a2ab2a7a5b5f37d80571947f940` | MIT | `uvx` (uv 0.13.13, as for Blender) with `--isolated --no-build --exclude-newer 2026-11-29T00:00:00Z`; every transitive dependency is `==` pinned in its metadata | Runs on 127.0.0.1 (HTTP 8000, WebSocket 9500, token-authenticated), registered at user scope as `godot-ai` |

Vetted 2026-12-05: active (pushed daily, ~3.9k stars, signed releases); the only outbound traffic is (a) anonymous telemetry to a Cloud Run endpoint, **off** here (`GODOT_AI_DISABLE_TELEMETRY=true` user variable, in the MCP `env`, and `--disable-telemetry`), (b) a read-only GitHub API call for the latest release on editor start, which cannot be switched off (it only shows an Update button in the dock: never press it, re-running the script restores the pin), (c) PyPI by uvx. It reads `netsh`/`lsof`/`ps` to find its own server's port and stops only exactly-identified processes of its own. No install scripts piped into a shell. See `docs/GODOT_AI_SETUP.md`.

Removal: `tools/setup_godot_ai.sh --remove`, then `git checkout project.godot` if you had enabled the plugin.
