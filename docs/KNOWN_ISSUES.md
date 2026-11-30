# Known issues

> Verified problems only. Each says how it was observed. Fixed items move to `PROGRESS.md`. Updated 2026-11-29 (Phase 3).

## Gameplay and UX

| # | Issue | Evidence | Severity |
|---|---|---|---|
| K1 | The **role card covers the mask-up prompt and the banner** for the first seconds of a real heist. | Windowed screenshots of the bank and casino: "CREW" card over "UNMASKED — Hold X to mask up" | Medium: the first thing a new player must do is hidden Partly fixed in #225 (the prompt sits under the card). The Phase 10 review still finds the card covering about 25% of the view in the first seconds. |
| K2 | ~~Interiors had no ceilings (sky inside).~~ Phase 8: a greybox ceiling over each building (no shadow, no collision); real ceilings and lights are art (#70). | `docs/screenshots/phase8/before_*.png` / `after_*.png` | Low (greybox) |
| K3 | **The banner is a wall of text**: 3–4 lines of state at the top centre, plus the status line and the objective corner. | Screenshots | Medium |
| K4 | **The loud phase has no opposition.** The police timer reaching zero is an instant fail screen, with no police in the level. | `heist.gd _physics_process` | High: the alarm half is an anticlimax. The police assault has an owner-approved spec (#226, #242); the solo escape is fixed (K10) |
| K5 | ~~Guards didn't search or alert each other.~~ Fixed in #224: guards search the last-known spot and call nearby guards. Open, from the Phase 10 review: all three bank guards close in within about 3 s of an alarm, with no escalation ramp. | `guard.gd` search and call_nearby; `bank_stealth` events | Medium (tuning; needs a human playtest) |
| K6 | **Every interaction is "hold E, wait"**: no skill, no failure state. | `get_interaction` returns `{prompt, time}` | Medium |
| K7 | ~~**No animation system.**~~ **NPCs fixed 2026-11-29:** guards, police, civilians and staff are rigged, animated mannequins (`NpcBody`: walk, run, idle, talk, cower, tied, out cold, hands up, phone, kneeling at the vault). **Still open:** the crew are capsules, no first-person hands, nothing held in hand. | `test_npc_life.gd`, the `npc_life` scenario screenshots | Medium (crew and hands: #68, #69) |
| K8 | **Progression is cosmetic only**: rank and cash buy looks. | `unlocks.gd` | Medium: long-term motivation. Partly addressed in Phase 7: 5 gear perks (#231) change how you play |
| K10 | ~~A loud solo escape barely ever worked.~~ Fixed in Phase 7: during the alarm the van leaves 0.75 s after E (2 s while casing), and the prompt says how many are aboard. `jewelry_heist` escapes in 4 of 4 runs (was 0 of 4). | `jewelry_heist` scenario; `test_perks.gd` | — |
| K11 | ~~The bank office guard got stuck in the hall.~~ Fixed in Phase 6. The cause was wider: path points sit 0.5 m above an NPC's feet, so the agent never moved past a point it was standing on, and the NPC walked straight at its goal, into walls. Now it steers for the next point (`steer_point`), and a guard that makes no progress for 3 s moves on to his next waypoint. | `test_guard_return.gd` fails on the old code and passes now. (`bank_stealth` also watches for it, but the scripted bot usually trips the alarm first, so the scenario rarely measures it.) | — |
| K12 | ~~Captions covered the results buttons.~~ Fixed in Phase 8: captions move to the top while a menu or the results are up. | `after_results.png`; `test_captions_dock.gd`; the scenarios check it at every Play again | — |
| K9 | **System count versus onboarding.** About 20 systems; the tutorial teaches only the original basics (no masks, takedowns, tapes, phones or negotiation). | `tutorial.gd` steps against the README controls | Medium |

| K13 | **Menus had no gamepad navigation**: nothing took focus. | Phase 10 review (grep) | ~~Steam Deck blocker~~ Fixed in Phase 10: the first button takes focus in every menu (`ui_focus.gd`, `test_ui_focus.gd`) |
| K14 | **The Steam app id is 480** (Valve's Spacewar test app). | Phase 10 engineering review | Release blocker: needs the owner's real app id |
| K15 | ~~**Client RPCs (`any_peer`) not audited** for host-side validation.~~ Audited in #253 (`docs/qa/rpc-audit.md`): sender identity, offer re-checks and range were fine. Fixed: holds are now **host-timed** (`HoldGate`), so a modded client can't skip one, and struggle taps are capped at 15/s. Movement (#255): the host now ignores a player's actions for 2 s after an impossible move (`MoveGuard`); scouting and wall-clipping remain (see the audit). | `test_rpc_validation.gd`; a two-instance run (an instant request refused, an honest hold accepted) | Low (was High): scouting and wall-clipping remain |
| K16 | **The demo's `.pck` holds every target's level scripts** (all 4 presets' packs are 13.8 MB). The demo can't *load* them: `set_level` refuses, even from dev flags (`tools/release_check.sh`). But data-miners could read the unreleased layouts. Dev flags (`--dev-*-run`, `--level`) also work in release builds, on purpose: that's how the shipped binary gets tested. They're host-local. | Release build check, 2026-11-29 | Low (spoilers only); exclude non-demo levels from the demo preset if it matters |

## Technical

| # | Issue | Evidence | Severity |
|---|---|---|---|
| T1 | ~~Follow steps scaled by the engine frame time.~~ Fixed in Phase 4 for the guard and the civilian, with tests in and out of the physics frame. | `test_hostages.gd` | — |
| T2 | `heist.gd` is 1,439 lines and holds rules, the van boards, the tool rack and level wiring. | `wc -l` | Medium (maintainability) |
| T3 | Every synchronizer uses `REPLICATION_MODE_ALWAYS`, including dictionaries that rarely change. | `net_util.gd` | Low now; watch at 4 players online |
| T4 | ~~No end-to-end test through real input.~~ Fixed in Phase 3: input-driven scenarios (`tools/playtest.sh`). Gamepad stick look is still untested. | `docs/qa/phase3-capabilities.md` | Low |
| T5 | ~~No GDScript lint in CI.~~ Fixed in Phase 2 (`tools/lint.sh`, gdtoolkit 4.5.0). There's no formatter on purpose: 68 files would change for cosmetics only. | — | — |
| T6 | ~~No runtime debug overlay.~~ Fixed in Phase 3: the F3 overlay (NPC states, stuck flags, heist state, errors). Navigation paths and interaction zones aren't drawn yet. | `scripts/dev/debug_overlay.gd` | Low |

## Not issues (checked)

- Headless runs of all 5 levels produce **no warnings or errors**.
- The save is versioned JSON with corrupt-file recovery (`profile.gd`).
- Crash reporting is on by default by design (`docs/privacy.md`, `DECISIONS.md`).
