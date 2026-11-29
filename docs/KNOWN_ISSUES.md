# Known issues

> Verified problems only. Each says how it was observed. Fixed items move to `PROGRESS.md`. Updated 2026-11-29 (Phase 1).

## Gameplay and UX

| # | Issue | Evidence | Severity |
|---|---|---|---|
| K1 | The **role card covers the mask-up prompt and the banner** for the first seconds of a real heist. | Windowed screenshots of the bank and casino: "CREW" card over "UNMASKED — Hold X to mask up" | Medium: the first thing a new player must do is hidden |
| K2 | **Interiors have no ceilings**: sky visible inside the bank and casino. | Casino entrance screenshot | Medium: immersion; this is greybox (`ASSET_MANIFEST.md`) |
| K3 | **The banner is a wall of text**: 3–4 lines of state at the top centre, plus the status line and the objective corner. | Screenshots | Medium |
| K4 | **The loud phase has no opposition.** The police timer reaching zero is an instant fail screen, with no police in the level. | `heist.gd _physics_process` | High: the alarm half is an anticlimax |
| K5 | **Guards don't search** after losing sight, and **don't alert each other**. | `guard.gd`: noise investigation only | High: stealth tension resets |
| K6 | **Every interaction is "hold E, wait"**: no skill, no failure state. | `get_interaction` returns `{prompt, time}` | Medium |
| K7 | **No animation system.** Capsules, no first-person hands, nothing held in hand. | No AnimationPlayer or AnimationTree in the project | High for polish; needs assets (#68, #69) |
| K8 | **Progression is cosmetic only**: rank and cash buy looks. | `unlocks.gd` | Medium: long-term motivation |
| K9 | **System count versus onboarding.** About 20 systems; the tutorial teaches only the original basics (no masks, takedowns, tapes, phones or negotiation). | `tutorial.gd` steps against the README controls | Medium |

## Technical

| # | Issue | Evidence | Severity |
|---|---|---|---|
| T1 | `civilian.gd:199` and `guard.gd:220` set `velocity = step / delta` before `move_and_slide()`. That's only correct inside the physics frame, so tests that step them manually can be timing-dependent (same bug as the teller flake fixed in #211). | Code; CI flake history | Low to medium (a test-flake risk) |
| T2 | `heist.gd` is 1,407 lines and holds rules, the van boards, the tool rack and level wiring. | `wc -l` | Medium (maintainability) |
| T3 | Every synchronizer uses `REPLICATION_MODE_ALWAYS`, including dictionaries that rarely change. | `net_util.gd` | Low now; watch at 4 players online |
| T4 | Dev runs teleport and call host functions. There's **no end-to-end test through real input**. | `dev_*_run.gd` | Medium (Phase 3) |
| T5 | No GDScript lint or format check in CI. | `.github/workflows/ci.yml` runs only `tools/check.sh` | Low |
| T6 | No runtime debug overlay (NPC state, paths, interaction zones). Debugging is via `--log` prints and floating labels. | Code | Medium for AI work (Phase 3) |

## Not issues (checked)

- Headless runs of all 5 levels produce **no warnings or errors**.
- The save is versioned JSON with corrupt-file recovery (`profile.gd`).
- Crash reporting is on by default by design (`docs/privacy.md`, `DECISIONS.md`).
