# Gameplay audit and roadmap — 2026-11-29

> Lead/creative-direction pass over `main` at the end of the robbery-extras batch (#203–#207). Sources: the code, a windowed run of the bank (`--host --start-heist --perf=8 --shot`), the design and QA docs. Every claim below was checked in the code or in a run; nothing here was playtested with real players yet.

## The game today, in one paragraph

A 1–4 player co-op heist with a hidden saboteur. The bank is the most complete target (also jewelry, casino, depot, and the training warehouse). The crew cases the place unmasked, then masks up and works hold-E interactions (tools, doors, panel, vault). They manage guards (takedowns, ties, a pistol and taser), civilians (witnesses, pay phone, mobiles, hostages) and cameras (panel, jammer, tapes), then carry bags to the van. An alarm starts a police timer; at zero the heist fails. Most systems are wide but shallow: the run is decided by timers and meters, not by moment-to-moment play.

## The ten biggest weaknesses (ranked by impact on fun)

| # | Weakness | Evidence | Why it hurts |
|---|---|---|---|
| 1 | **No stealth body language.** There's no crouch, and moving makes no noise: sprinting next to a guard is as quiet as standing still. | `player.gd`: walk/sprint/jump only. `make_noise()` is only called by doors, gates, takedowns, the taser and the phone. | Stealth is the core fantasy, but the player has no stealth verbs. Detection depends on the guard, never on how you move. |
| 2 | **The loud half has no opposition.** "The police arrived" is a timer reaching zero and a fail screen: no police enter, no assault, no escape under fire. | `heist.gd` `_physics_process`: `time_left <= 0 → _end(FAILED)`. | Going loud should be a second game mode. It's an anticlimax instead. |
| 3 | **Guards lose you like goldfish.** They patrol, fill a suspicion meter, chase and cuff, and investigate noises. They never search where they last saw you, and they never warn each other. | `guard.gd`: there is an investigate state for noises, but there's no last-known-position search and no guard-to-guard alert. | Breaking line of sight is a full reset, so the tension never builds. |
| 4 | **Feedback is walls of text.** The banner stacks 3–6 lines, the role card covers the prompt (bank screenshot: the role card sits on top of "UNMASKED — Hold X to mask up"), and there's no directional detection indicator. | Screenshot `audit_hall.png`; `game.gd _banner_text`. | Players miss what matters: who sees them, and from where. |
| 5 | **Every interaction is "hold E, wait".** Drill, lockpicks, laptop, tie, tapes: same verb, different timer. No skill, no failure states, no physical feel. | `heist.gd get_interaction` returns `{prompt, time}` for nearly everything. | Repetitive. Nothing to master, nothing to watch. |
| 6 | **Same job every run.** The primary goal is always "secure loot and leave". Variants only shift routes and bag values (2 options each). | `level.choice()` uses 2 options per variant. | Low replayability once the layout is learned. |
| 7 | **Thin physics.** Bags fly on a hand-rolled arc; doors are boxes that vanish; there's nothing to knock over, push or hide behind. | `carryable.gd launch()`; `heist.gd` hides `_office_door`. | The world feels static and unreactive. |
| 8 | **Progression doesn't change how you play.** Rank and cash buy cosmetics only. Hired help (#206) is per-run. | `unlocks.gd`: "Nothing here affects gameplay." | There's no reason to come back beyond cosmetics. |
| 9 | **System sprawl versus onboarding.** About 20 interacting systems (casing, masks, tapes, phones, negotiation, weapons…) and the tutorial covers only the original basics. | `tutorial.gd` steps against the README controls table. | New players drown. The fun is buried under rules. |
| 10 | **No real automated playtesting.** Dev runs teleport through scripted steps. Nothing *plays* the game, so there are no metrics on detection, time to alarm or the escape rate. | `dev_*_run.gd`. | We can't measure fun or balance, only "it didn't crash". |

~~Also seen: windowed process time 36 ms.~~ **Correction:** windowed process times include the vsync wait (`docs/qa/performance.md`), so this isn't a cost. The headless host simulation is about 1.4 ms (`docs/PERFORMANCE.md`).

## Roadmap: polish the bank vertical slice first

Rule: no new systems until 1–4 make the bank fun. Each item has measurable acceptance criteria and is verified in a running game: screenshots, `--log` metrics, and a headless scripted check.

| Priority | Item | Acceptance criteria (measurable) |
|---|---|---|
| **P1** | **Stealth movement:** crouch (C / B), movement noise, visibility by stance (#215) | Crouched: speed 2.2 m/s, guard view range ×0.6, makes no footstep noise. Walking: guards within 3 m hear you (`investigate`), sprinting 9 m; walls muffle it. Gait is reported by the owner, so lag can't inflate it. Unit tests for noise radii and the detection-range factor; a headless check that a guard investigates a sprinting player 8 m behind him and not a crouched one at 2 m; a screenshot of the crouched camera height. |
| **P2** | **Guard search and alerts:** last-known-position search, plus an alerted guard calling nearby guards (#224) | After losing sight, a guard walks to the last seen spot and sweeps for 8 s before resuming patrol. A guard at full suspicion pulls guards within 15 m to investigate. Unit tests plus a `--log` trace. |
| **P3** | **Feedback pass:** a detection arc on the HUD pointing at whoever is filling a meter; a fixed role-card/prompt overlap; a banner trimmed to 2 lines (#225) | The indicator points within 10° of the watcher in tests. Screenshots before and after. |
| **P4** | **Police assault:** when the timer ends, police NPCs come through the entrances in waves; caught = cuffed; the van is still reachable (#226) | Timer at 0: 2 officers per wave every 20 s, from at least 2 entrances; a heist can still be escaped after the timer (scripted run). |
| **P5** | **Randomized primary objective per heist:** e.g. "the marked deposit box", "the manager's ledger", plus a bonus target (#227) | 1 of at least 4 primary objectives per heist, seeded; shown in the brief; completing it is required for the full payout. Tests for each. |
| **P6** | **Interactions with skill:** a drill that jams (re-engage it in time), timing-based lockpicks (#228) | A jam chance per drill run; a missed re-engage costs time. Tested rules; a screenshot of the minigame. |
| **P7** | **Physics props:** pushable and knock-over props that make noise; swinging doors (#229) | Knocking over a prop calls `make_noise` (5 m); doors swing open. A headless check. |
| **P8** | **Automated playtest bot:** a navmesh bot that cases, masks up and attempts the bank, logging metrics (#230) | Logs time to alarm, detections, loot and outcome over N seeds; a JSON summary in `.smoke/playtest/`. |
| P9 | **Gameplay progression:** gear perks (quieter drill, an extra taser charge) on unlock (#231) | Data-driven and balanced against payout tables. |
| P10 | **Onboarding:** tutorial chapters for masks, takedowns and tapes (#232) | Covered by `--dev-tutorial-run`. |

Each item has its own issue, linked in the table (P4 and P5 start as `type:design` specs). Owners: the specialist agents in `.claude/agents/` (see `.claude/README.md`). An independent QA reviewer signs off each item before merge.

## Verified results

### P1 Stealth movement (#215)
- **Tests:** `test_stealth_movement.gd` has 13 tests:
  - footsteps: radii, gait, walls, re-aim, stale positions after being caught, out-cold guards;
  - guard sight of a crouched player: 8 m no, 4 m yes.
- **Runs:**
  - `tools/check.sh` prints CHECK PASSED;
  - `--dev-tools-run` on all four targets, `--dev-stealth-run` (`alarm=false`) and `--dev-tutorial-run` all finish.
- **Screenshot:** `--crouch --start-at=5,-1` shows the camera at desk height.
  - The first crouched shot showed the player's own colour band across the view. Fixed: own bands are now shadow-only.
- **Independent review:** 7 findings, all fixed:
  1. an untied player read as sprinting;
  2. net stutter inflated a walk into a sprint (owners now report their gait);
  3. the crouch flag ran ahead of the movement it applied to;
  4. guards re-aimed every step and heard through walls;
  5. out-cold guards still investigated;
  6. cameras ignored crouching;
  7. test gaps.
- **Not verified yet:**
  - how it feels with real players (walking past guards at 3 m);
  - gamepad R3;
  - two machines over the network.
