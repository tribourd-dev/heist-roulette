# Known issues

> Verified problems only. Each says how it was observed. Fixed items move to `PROGRESS.md`. Updated 2026-11-29 (after #257).

## Gameplay and UX

| # | Issue | Evidence | Severity |
|---|---|---|---|
| K1 | The **role card covers about a quarter of the view** for the first seconds of a real heist. The mask-up prompt is no longer under it (#225). | Re-checked 2026-11-29: windowed bank start at 1280×720. The card spans y 79–270 (≈26 % of the height), the "UNMASKED — Hold X to mask up" prompt sits clear below it, and the card repeats the side objective shown bottom left. | Low–Medium: nothing you must act on is hidden. Auto-fade or shrink is scorecard item 4 |
| K2 | ~~Interiors had no ceilings (sky inside).~~ Phase 8: a greybox ceiling over each building (no shadow, no collision); real ceilings and lights are art (#70). | `docs/screenshots/phase8/before_*.png` / `after_*.png` | Low (greybox) |
| K3 | **Too many text areas at once at the start**: the controls line, the banner, the role card, the mask prompt, the objective corner and the status corner. The banner itself is one line now (#225). | Same 2026-11-29 screenshot as K1: six text blocks on screen at once | Low–Medium: fades as the card goes; shorten the controls line |
| K5 | ~~Guards didn't search or alert each other.~~ Fixed in #224: guards search the last-known spot and call nearby guards. Open, from the Phase 10 review: all three bank guards close in within about 3 s of an alarm, with no escalation ramp. | `guard.gd` search and call_nearby; `bank_stealth` events | Medium (tuning; needs a human playtest) |
| K6 | **Most interactions are still "hold E, wait".** The drill jams and lockpicks have pins (#228, #237); doors, panels, tapes, frisking and the rest have no skill or failure state. | `test_skill_checks.gd`; `get_interaction` returns `{prompt, time}` elsewhere | Low–Medium (was Medium) |
| K7 | ~~**No animation system.**~~ **NPCs fixed 2026-11-29:** guards, police, civilians and staff are rigged, animated mannequins (`NpcBody`: walk, run, idle, talk, cower, tied, out cold, hands up, phone, kneeling at the vault). **Held items partly fixed 2026-11-29 (#262, #265):** the ten non-weapon van tools and all loot are generated low-poly models, and what you carry shows in the lower right of your view (a static pose). **Still open:** the crew are capsules, no first-person hands or use animations, the pistol and taser are boxes. | `test_npc_life.gd`, `test_item_models.gd`, the `npc_life` and `held_items` scenario screenshots | Medium (crew and hands: #68, #69) |
| K8 | **Progression is cosmetic only**: rank and cash buy looks. | `unlocks.gd` | Medium: long-term motivation. Partly addressed in Phase 7: 5 gear perks (#231) change how you play |
| K10 | ~~A loud solo escape barely ever worked.~~ Fixed in Phase 7: during the alarm the van leaves 0.75 s after E (2 s while casing), and the prompt says how many are aboard. `jewelry_heist` escapes in 4 of 4 runs (was 0 of 4). | `jewelry_heist` scenario; `test_perks.gd` | — |
| K11 | ~~The bank office guard got stuck in the hall.~~ Fixed in Phase 6. The cause was wider: path points sit 0.5 m above an NPC's feet, so the agent never moved past a point it was standing on, and the NPC walked straight at its goal, into walls. Now it steers for the next point (`steer_point`), and a guard that makes no progress for 3 s moves on to his next waypoint. | `test_guard_return.gd` fails on the old code and passes now. (`bank_stealth` also watches for it, but the scripted bot usually trips the alarm first, so the scenario rarely measures it.) | — |
| K12 | ~~Captions covered the results buttons.~~ Fixed in Phase 8: captions move to the top while a menu or the results are up. | `after_results.png`; `test_captions_dock.gd`; the scenarios check it at every Play again | — |
| K9 | **System count versus onboarding.** About 20 systems. Advanced training (#232, #252) now teaches casing, masks, tapes and takedowns; phones and frisking, negotiation, weapons, the planning board and the police assault are still untaught. | `tutorial.gd` steps against the README controls | Medium |
| K13 | **Menus had no gamepad navigation**: nothing took focus. | Phase 10 review (grep) | ~~Steam Deck blocker~~ Fixed in Phase 10: the first button takes focus in every menu (`ui_focus.gd`, `test_ui_focus.gd`) |
| K14 | **The Steam app id is 480** (Valve's Spacewar test app). | Phase 10 engineering review | Release blocker: needs the owner's real app id |
| K15 | ~~**Client RPCs (`any_peer`) not audited** for host-side validation.~~ Audited in #253 (`docs/qa/rpc-audit.md`): sender identity, offer re-checks and range were fine. Fixed: holds are now **host-timed** (`HoldGate`), so a modded client can't skip one, and struggle taps are capped at 15/s. Movement (#255): the host now ignores a player's actions for 2 s after an impossible move (`MoveGuard`); scouting and wall-clipping remain (see the audit). | `test_rpc_validation.gd`; a two-instance run (an instant request refused, an honest hold accepted) | Low (was High): scouting and wall-clipping remain |
| K16 | **The demo's `.pck` holds every target's level scripts** (all 4 presets' packs are 13.8 MB). The demo can't *load* them: `set_level` refuses, even from dev flags (`tools/release_check.sh`). But data-miners could read the unreleased layouts. Dev flags (`--dev-*-run`, `--level`) also work in release builds, on purpose: that's how the shipped binary gets tested. They're host-local. | Release build check, 2026-11-29 | Low (spoilers only); exclude non-demo levels from the demo preset if it matters |
| K17 | ~~**Guards froze for joined players after Play again** (playtest 2026-11-29, Steam lobby).~~ Fixed: a client acked a rebuilt level only when its target changed, so after a new layout or tier the host never resumed the guards' updates. Now every rebuild is acked (target, layout, tier). | `tools/session_check.sh` case C (fails without the fix); a host + client run: 0.1 m apart after Play again | — |
| K18 | ~~**Guards and cameras raised the alarm almost instantly**~~ (0.4–0.8 s, playtest 2026-11-29). Now they notice over ~1–2 s, then **warn** (a shout, a red camera light, red arcs); the alarm only goes off after ~3 s more in sight. Break line of sight and a guard searches instead. Bodies still alarm on sight. | `test_detection_warning.gd`, updated rail/search/casing tests | Tune with more playtests |
| K19 | **Voice chat is untested between two homes.** Steam Voice capture, codec and noise suppression only run with the Steam client; the automated checks use a test tone over ENet (`tools/voice_check.sh`). The ≤ 250 ms mouth-to-ear target (#127) and clarity are unmeasured. Voice needs Steam: LAN games have none (owner's decision, no fallback). | `docs/TESTING.md` "Voice over Steam: the two-machine test" | Medium until measured |
| K20 | **Obstacle models narrower than their box (#271).** The tape recorder, pay phone and security panel models are fitted to the box's front face (widened at most 1.4×), so part of the gameplay box is solid but empty: you can bump into air beside the tape recorder, and the prompt shows when aiming just next to it. The safe and vault door fill their boxes. | `ObstacleDress.MAX_WIDEN`; the `f_panel_tapes` screenshot | Low: purely visual mismatch; fix with models generated at the box's proportions (the hinged-box route takes exact sizes) |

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
