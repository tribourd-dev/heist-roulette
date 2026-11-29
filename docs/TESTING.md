# Testing

> How we know the game works. The rule: **a feature is verified only by a test plus a real run** (headless or windowed). Compiling isn't verification. Phase 3 extends this with runtime control, structured JSON reports and end-to-end input tests.

## The gate: `tools/check.sh`

It must print `CHECK PASSED` before every PR. CI runs the same script. In order:

| Step | Script | What it proves |
|---|---|---|
| Assets | `tools/check_assets.sh` | Folder layout, names, Git LFS under `assets/` |
| Localisation | `python3 tools/i18n/extract.py --check` | Player-facing text is translatable, and `locale/` is current |
| Unit tests | `tools/test.sh` | GUT, `tests/unit/` (146 files, about 700 tests), headless |
| Smoke | `tools/smoke_test.sh` | A headless host and a bot client connect and sync (logs in `.smoke/`) |
| Session | `tools/session_check.sh` | A mid-heist joiner spectates; a client dropping doesn't break the host |

Run one test file: `"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gselect=test_x.gd -gexit`.

## Scripted runtime runs (the real game, headless)

| Run | Covers | Pass line |
|---|---|---|
| `--host --dev-heist-run` | The original scripted heist | Prints the results |
| `--host --dev-tools-run --level=bank\|jewelry\|casino\|depot` | Every tool and keyholder path per target | `[dev-tools] done: … =true, … =true` |
| `--host --dev-stealth-run` | Takedown, tie, drag, phone, getaway; then the weapons | `done: silent=true tied=true line_cut=true alarm=false` |
| `--host --dev-restraint-run` (+2 clients) | Grab, tie, untie, struggle | Each step printed |
| `--dev-tutorial-run` | Both tutorial parts with bots | `[dev-tutorial] done: finished=true` |
| `--host --start-heist --perf=S` | Performance sample | `[perf] …` lines (see `PERFORMANCE.md`) |

Run several at once on different `--port`s. On Git Bash `timeout` doesn't kill Godot: run in the background and `kill` after N seconds.

**Limitations (Phase 1 baseline):** dev runs **teleport and call host functions**. They prove the rules, not the controls. Nothing yet drives the game through real keyboard or mouse input end to end. That's Phase 3.

## Visual checks

`--shot=PATH` (needs a window) saves a screenshot after about 4 s. Combine it with `--start-at=X,Z`, `--crouch`, `--level=ID` and `--start-heist`. Screenshots are evidence for presentation and feel, and they go in `docs/screenshots/` when kept.

## Writing tests

- `extends GutTest`; build a real `heist.gd` with stand-in players (see `test_tapes.gd`, `test_stealth_movement.gd`).
- Disable NPC `process_mode` and step them directly (`_patrol`, `_think`, `step`), so results don't depend on wall-clock time. Known trap: code that sets `velocity = step / delta` then calls `move_and_slide()` moves by the engine's frame time, not your `delta` (#211).
- Inside the bank hall use z between −10 and 0. The front wall at z = 0 and the back-room wall at z = −10 block sight.
- New dev flags: `Network.parse_dev_args()` + `tests/unit/test_network.gd` (including the defaults dict) + the CLAUDE.md and README tables.
