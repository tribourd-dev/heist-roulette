# Phase 3 capability report: what we can observe and control in the running game

> 2026-11-29. Each capability says how it was verified. "Works" means observed in a run; the command is given.

## Runtime control

| Capability | Status | How | Evidence |
|---|---|---|---|
| Launch and stop Godot | Works | `tools/playtest.sh` launches each scenario on its own port and profile; scenarios quit themselves; a 300 s watchdog kills hung runs | Every scenario run in this phase |
| Launch a specific level | Works | Through the job board (hold E) in `jewelry_heist`; `--level=ID` for dev runs | `jewelry_heist`: "picked the jewellers on the job board" PASS |
| Restart a mission | Works | **Play again** clicked on the results screen | `jewelry_heist`, `loud_fail`: "back in staging after Play again" PASS |
| Keyboard input | Works | `InputEventAction` through `Input.parse_input_event` | `movement`: walk 4.5, sprint 7.1, crouch 2.2 m/s; jump 0.95 m |
| Mouse look | Works | `InputEventMouseMotion` pushed into the viewport (headless has no window for `Input` to route it to) | Steering in every walk; `aim_at` hits 2.6 m interaction targets |
| Menu clicks | Works | Hover, then `InputEventMouseButton` press and release at the button's centre | Host game, OK (privacy), Settings, Play again; headless and windowed |
| Controller input | Not separately tested | Actions are device-independent, so a gamepad goes through the same actions; stick look (`look_*`) is untested | — |
| Normal movement and interaction | Works | Walk with W plus steering; hold E at a target; G drops; the mask key | `bank_stealth`, `jewelry_heist` |
| Screenshots at moments | Works (windowed) | `r.shot(label)` saves to `user://reports/`, listed in the report | `jewelry_heist` windowed: 2 screenshots |
| Scene-tree inspection | Works (in-process) | Scenarios and the overlay read nodes directly; the overlay shows node and object counts | Overlay lines |
| Runtime variables | Works | Reports record checks with expected and actual values; the overlay shows the heist state | Reports |
| Godot errors and warnings | Works (errors) | A `Logger` subclass (Godot 4.5+) records every engine and script error into the report; warnings are ignored | `jewelry_heist` (a typed-access error was caught and reported during development) |
| NPC behaviour states | Works | Overlay: state, suspicion, position and a stuck flag per guard and civilian; labels above heads | Windowed screenshot; found K11 |
| Physics objects | Partial | The overlay counts awake bodies; there are no physics props yet (Phase 5) | — |
| Mission progression | Works | Every `heist_event` is timestamped in the report | `events` in every report |
| Godot MCP | Not installed | A per-user option (`docs/DEPENDENCIES.md`); everything above works without it and runs on CI | — |

## Scenarios

See `docs/TESTING.md` for the table. All 7 pass:
- 3 in `tools/check.sh`: `new_game`, `movement`, `pause_settings`.
- 4 in the full `tools/playtest.sh`: `bank_stealth`, `jewelry_heist`, `loud_fail`, `random_input`.

**Genuine end-to-end demonstration.** The `jewelry_heist` scenario played the whole mission through normal controls, both windowed and headless, with no errors (17 checks passed):

1. Clicked Host game on the main menu.
2. Held E on the job board to pick the jewellers.
3. Held E on the van to start.
4. Held the mask key.
5. Took the bolt cutters from the rack and cut the gate chain.
6. Smashed the display case by the back door and took the jewels.
7. Sprinted to the van; the cash was secured.
8. Tried to leave.
9. Clicked Play again.

## What it found (verified, now in `KNOWN_ISSUES.md`)

- **K10.** A loud solo escape practically never succeeds. A guard chasing at 4 m/s covers 8 m during the 2 s "leave in the van" hold, even when the player holds E while still running into the zone. This was observed in 4 of 4 runs.
- **K11.** With the bank office door open, the office guard can follow footstep noise into the hall. He then stands still in PATROL at about (-12.4, -9.3) for 4.5 s or more, apparently unable to path back to his office waypoints.
- **K12.** On the results screen, captions ("Guard: You're coming with me.", "[Handcuffs click]") draw over the Play again and Leave buttons. Seen in the windowed screenshot.
- **Difficulty data, not a bug.** A scripted patient player couldn't sneak a bank cash drawer out solo. The hall guard's loop sees almost the whole hall, and a masked player at 0.8–4 m raises the alarm in 0.4–0.8 s. So solo stealth on the bank needs a takedown, which is how the scripted stealth run does it. This goes to Phase 7, with the human playtests.

## What it can't tell us

- Feel, fun, readability, whether players understand objectives: these need human playtests.
- Gamepad stick look and rebinding through real devices.
- Two or more real players. The smoke and session checks cover the networking with a bot client, but not input.
